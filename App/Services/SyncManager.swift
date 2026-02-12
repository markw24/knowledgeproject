//
//  SyncManager.swift
//  SaveToKB
//
//  Created: 2026-02-11
//

import Foundation
import SwiftData

/// Manager for syncing data between local SwiftData and Supabase
@MainActor
class SyncManager: ObservableObject {
    
    // MARK: - Published Properties
    
    @Published var syncStatus: SyncStatus = .idle
    @Published var lastSyncDate: Date?
    @Published var pendingItemsCount: Int = 0
    @Published var errorMessage: String?
    
    enum SyncStatus {
        case idle
        case syncing
        case processing
        case completed
        case failed(Error)
        
        var displayText: String {
            switch self {
            case .idle:
                return "Up to date"
            case .syncing:
                return "Syncing..."
            case .processing:
                return "Processing items..."
            case .completed:
                return "Sync completed"
            case .failed:
                return "Sync failed"
            }
        }
    }
    
    // MARK: - Dependencies
    
    private let modelContext: ModelContext
    private let supabase = SupabaseClient.shared
    private let aiService = AIService.shared
    private let ocrService = OCRService.shared
    
    // MARK: - Initialization
    
    init(modelContext: ModelContext) {
        self.modelContext = modelContext
        loadLastSyncDate()
        updatePendingCount()
    }
    
    // MARK: - Public Methods
    
    /// Sync all pending items
    func syncPendingItems() async {
        guard syncStatus != .syncing else {
            Logger.log("Sync already in progress", level: .warning)
            return
        }
        
        Logger.log("Starting sync", level: .info)
        syncStatus = .syncing
        errorMessage = nil
        
        do {
            // Step 1: Upload pending local items to Supabase
            try await uploadPendingItems()
            
            // Step 2: Process items that need analysis
            try await processItems()
            
            // Step 3: Pull updates from Supabase
            try await pullUpdates()
            
            // Update sync timestamp
            lastSyncDate = Date()
            saveLastSyncDate()
            
            syncStatus = .completed
            Logger.log("Sync completed successfully", level: .info)
            
            // Reset to idle after 2 seconds
            try? await Task.sleep(nanoseconds: 2_000_000_000)
            syncStatus = .idle
            
        } catch {
            Logger.log("Sync failed: \(error.localizedDescription)", level: .error)
            syncStatus = .failed(error)
            errorMessage = error.localizedDescription
        }
        
        updatePendingCount()
    }
    
    /// Process a single item (scraping, OCR, AI analysis)
    func processSingleItem(_ item: SavedItem) async throws {
        Logger.log("Processing item: \(item.title)", level: .info)
        
        item.markAsProcessing()
        try modelContext.save()
        
        do {
            // Step 1: Get content based on source type
            var content = item.rawText
            var title = item.title
            
            switch item.sourceType {
            case .url:
                if let url = item.sourceURL {
                    content = try await supabase.scrapeURL(url)
                    let metadata = try await supabase.extractMetadata(from: url)
                    if let extractedTitle = metadata.title {
                        title = extractedTitle
                        item.title = title
                    }
                }
                
            case .screenshot:
                // Content already extracted via OCR in ShareExtension
                break
                
            case .manual:
                // Content provided by user
                break
            }
            
            // Step 2: Analyze with AI
            let analysis = try await aiService.analyzeContent(title: title, content: content)
            
            // Step 3: Generate embedding
            let embeddingText = "\(title) \(analysis.fiveWs) \(analysis.soWhat) \(analysis.critique)"
            let embedding = try await aiService.generateEmbedding(text: embeddingText)
            
            // Step 4: Update item
            item.updateFromAnalysis(
                fiveWs: analysis.fiveWs,
                soWhat: analysis.soWhat,
                critique: analysis.critique,
                concepts: analysis.concepts,
                exploreNext: analysis.exploreNext,
                embedding: embedding
            )
            
            try modelContext.save()
            
            // Step 5: Sync to Supabase
            try await supabase.upsertItem(item)
            
            Logger.log("Item processed successfully", level: .info)
            
        } catch {
            Logger.log("Failed to process item: \(error.localizedDescription)", level: .error)
            item.markAsFailed()
            try modelContext.save()
            throw error
        }
    }
    
    /// Retry failed item
    func retryFailedItem(_ item: SavedItem) async {
        do {
            try await processSingleItem(item)
        } catch {
            Logger.log("Retry failed: \(error.localizedDescription)", level: .error)
        }
    }
    
    /// Delete item locally and from cloud
    func deleteItem(_ item: SavedItem) async throws {
        Logger.log("Deleting item: \(item.title)", level: .info)
        
        // Delete from Supabase
        try await supabase.deleteItem(id: item.id)
        
        // Delete from local storage
        modelContext.delete(item)
        try modelContext.save()
        
        updatePendingCount()
    }
    
    // MARK: - Private Methods
    
    private func uploadPendingItems() async throws {
        let descriptor = FetchDescriptor<SavedItem>(
            predicate: #Predicate { $0.lastSyncedAt == nil || $0.updatedAt > $0.lastSyncedAt! }
        )
        
        let pendingItems = try modelContext.fetch(descriptor)
        
        Logger.log("Uploading \(pendingItems.count) pending items", level: .info)
        
        for item in pendingItems {
            try await supabase.upsertItem(item)
            item.lastSyncedAt = Date()
        }
        
        try modelContext.save()
    }
    
    private func processItems() async throws {
        syncStatus = .processing
        
        let descriptor = FetchDescriptor<SavedItem>(
            predicate: #Predicate { $0.processingStatus == .pending }
        )
        
        let itemsToProcess = try modelContext.fetch(descriptor)
        
        Logger.log("Processing \(itemsToProcess.count) items", level: .info)
        
        // Process items sequentially to avoid rate limits
        for item in itemsToProcess {
            do {
                try await processSingleItem(item)
                
                // Small delay to respect API rate limits
                try await Task.sleep(nanoseconds: 500_000_000) // 0.5 seconds
                
            } catch {
                Logger.log("Failed to process \(item.title): \(error.localizedDescription)", level: .error)
                // Continue with other items
            }
        }
    }
    
    private func pullUpdates() async throws {
        guard let lastSync = lastSyncDate else {
            Logger.log("No previous sync date, skipping pull", level: .info)
            return
        }
        
        let updates = try await supabase.fetchUpdates(since: lastSync)
        
        Logger.log("Received \(updates.count) updates from server", level: .info)
        
        for updateData in updates {
            do {
                let updatedItem = try supabase.parseSavedItem(from: updateData)
                
                // Find local item
                let descriptor = FetchDescriptor<SavedItem>(
                    predicate: #Predicate { $0.id == updatedItem.id }
                )
                let localItems = try modelContext.fetch(descriptor)
                
                if let localItem = localItems.first {
                    // Update existing item
                    updateLocalItem(localItem, with: updatedItem)
                } else {
                    // Insert new item
                    modelContext.insert(updatedItem)
                }
                
            } catch {
                Logger.log("Failed to process update: \(error.localizedDescription)", level: .error)
            }
        }
        
        try modelContext.save()
    }
    
    private func updateLocalItem(_ local: SavedItem, with remote: SavedItem) {
        // Last-write-wins strategy
        if remote.updatedAt > local.updatedAt {
            local.fiveWs = remote.fiveWs
            local.soWhat = remote.soWhat
            local.critique = remote.critique
            local.concepts = remote.concepts
            local.exploreNext = remote.exploreNext
            local.embedding = remote.embedding
            local.userNotes = remote.userNotes
            local.isStarred = remote.isStarred
            local.processingStatus = remote.processingStatus
            local.updatedAt = remote.updatedAt
            local.lastSyncedAt = Date()
        }
    }
    
    private func updatePendingCount() {
        let descriptor = FetchDescriptor<SavedItem>(
            predicate: #Predicate { $0.processingStatus == .pending || $0.processingStatus == .processing }
        )
        
        do {
            pendingItemsCount = try modelContext.fetchCount(descriptor)
        } catch {
            Logger.log("Failed to count pending items: \(error.localizedDescription)", level: .error)
            pendingItemsCount = 0
        }
    }
    
    // MARK: - Persistence
    
    private func loadLastSyncDate() {
        if let timestamp = UserDefaults.standard.object(forKey: Constants.UserDefaultsKeys.lastSyncTimestamp) as? Date {
            lastSyncDate = timestamp
        }
    }
    
    private func saveLastSyncDate() {
        UserDefaults.standard.set(lastSyncDate, forKey: Constants.UserDefaultsKeys.lastSyncTimestamp)
    }
}

// MARK: - Background Processing

extension SyncManager {
    /// Start background sync timer (every 15 minutes when app is active)
    func startBackgroundSync() {
        Timer.scheduledTimer(withTimeInterval: Constants.Processing.backgroundSyncInterval, repeats: true) { [weak self] _ in
            Task { @MainActor in
                await self?.syncPendingItems()
            }
        }
    }
    
    /// Process items in app group (for ShareExtension)
    func processSharedItems() async {
        // Check for items saved by ShareExtension
        guard let groupDefaults = UserDefaults.appGroup else {
            Logger.log("Could not access app group", level: .error)
            return
        }
        
        // ShareExtension would save item IDs here
        if let sharedItemIds = groupDefaults.array(forKey: "sharedItems") as? [String] {
            Logger.log("Found \(sharedItemIds.count) shared items to process", level: .info)
            
            for idString in sharedItemIds {
                guard let id = UUID(uuidString: idString) else { continue }
                
                let descriptor = FetchDescriptor<SavedItem>(
                    predicate: #Predicate { $0.id == id }
                )
                
                if let items = try? modelContext.fetch(descriptor),
                   let item = items.first {
                    do {
                        try await processSingleItem(item)
                    } catch {
                        Logger.log("Failed to process shared item: \(error.localizedDescription)", level: .error)
                    }
                }
            }
            
            // Clear processed items
            groupDefaults.removeObject(forKey: "sharedItems")
        }
    }
}

// MARK: - Data Cleanup

extension SyncManager {
    /// Archive expired content (keeps analysis, removes raw text)
    func archiveExpiredContent() async {
        let descriptor = FetchDescriptor<SavedItem>(
            predicate: #Predicate { $0.fullTextExpiresAt < Date() && !$0.rawText.isEmpty }
        )
        
        do {
            let expiredItems = try modelContext.fetch(descriptor)
            Logger.log("Archiving \(expiredItems.count) expired items", level: .info)
            
            for item in expiredItems {
                item.archiveExpiredContent()
            }
            
            try modelContext.save()
            
        } catch {
            Logger.log("Failed to archive content: \(error.localizedDescription)", level: .error)
        }
    }
    
    /// Export all data
    func exportAllData() throws -> Data {
        let descriptor = FetchDescriptor<SavedItem>()
        let allItems = try modelContext.fetch(descriptor)
        
        let exportData = allItems.map { $0.toExportData() }
        return try JSONEncoder().encode(exportData)
    }
    
    /// Export as Markdown files (returns dictionary of filename: content)
    func exportAsMarkdown() throws -> [String: String] {
        let descriptor = FetchDescriptor<SavedItem>()
        let allItems = try modelContext.fetch(descriptor)
        
        var files: [String: String] = [:]
        
        for item in allItems {
            let filename = "\(item.timestamp.formatted(date: .numeric, time: .omitted))-\(item.title.kebabCase).md"
            files[filename] = item.toExportData().markdown
        }
        
        return files
    }
}
