//
//  DetailViewModel.swift
//  SaveToKB
//
//  Created: 2026-02-11
//

import Foundation
import SwiftData

@MainActor
class DetailViewModel: ObservableObject {
    
    // MARK: - Published Properties
    
    @Published var item: SavedItem
    @Published var isEditingNotes = false
    @Published var notesText = ""
    @Published var showingShareSheet = false
    @Published var showingDeleteAlert = false
    
    // MARK: - Dependencies
    
    private let modelContext: ModelContext
    private let syncManager: SyncManager
    
    // MARK: - Initialization
    
    init(item: SavedItem, modelContext: ModelContext, syncManager: SyncManager) {
        self.item = item
        self.modelContext = modelContext
        self.syncManager = syncManager
        self.notesText = item.userNotes ?? ""
    }
    
    // MARK: - Public Methods
    
    func toggleStar() {
        item.toggleStar()
        saveChanges()
    }
    
    func saveNotes() {
        item.updateNotes(notesText)
        saveChanges()
        isEditingNotes = false
    }
    
    func deleteItem() async {
        do {
            try await syncManager.deleteItem(item)
        } catch {
            Logger.log("Failed to delete item: \(error.localizedDescription)", level: .error)
        }
    }
    
    func openSourceURL() {
        guard let urlString = item.sourceURL,
              let url = URL(string: urlString) else {
            Logger.log("Invalid source URL", level: .warning)
            return
        }
        
        #if os(iOS)
        UIApplication.shared.open(url)
        #endif
    }
    
    func shareAsMarkdown() -> String {
        return item.toExportData().markdown
    }
    
    func shareAsText() -> String {
        var text = "\(item.title)\n\n"
        
        if let url = item.sourceURL {
            text += "Source: \(url)\n\n"
        }
        
        if let fiveWs = item.fiveWs {
            text += "Overview:\n\(fiveWs)\n\n"
        }
        
        if let soWhat = item.soWhat {
            text += "Why This Matters:\n\(soWhat)\n\n"
        }
        
        if let critique = item.critique {
            text += "Critical Lens:\n\(critique)\n\n"
        }
        
        if !item.concepts.isEmpty {
            text += "Concepts: \(item.concepts.joined(separator: ", "))\n\n"
        }
        
        return text
    }
    
    func retry() async {
        await syncManager.retryFailedItem(item)
    }
    
    // MARK: - Private Methods
    
    private func saveChanges() {
        do {
            try modelContext.save()
            
            // Trigger background sync
            Task {
                await syncManager.syncPendingItems()
            }
        } catch {
            Logger.log("Failed to save changes: \(error.localizedDescription)", level: .error)
        }
    }
    
    // MARK: - Computed Properties
    
    var hasNotes: Bool {
        !(item.userNotes?.isEmpty ?? true)
    }
    
    var canOpenSource: Bool {
        item.sourceURL?.isValidURL ?? false
    }
    
    var formattedDate: String {
        item.timestamp.formatted(date: .long, time: .shortened)
    }
}
