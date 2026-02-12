//
//  TimelineViewModel.swift
//  SaveToKB
//
//  Created: 2026-02-11
//

import Foundation
import SwiftData

@MainActor
class TimelineViewModel: ObservableObject {
    
    // MARK: - Published Properties
    
    @Published var items: [SavedItem] = []
    @Published var isLoading = false
    @Published var errorMessage: String?
    @Published var selectedFilter: Filter = .all
    @Published var showingSettings = false
    
    enum Filter: String, CaseIterable {
        case all = "All"
        case starred = "Starred"
        case thisWeek = "This Week"
        case urls = "URLs"
        case screenshots = "Screenshots"
        case manual = "Manual"
        
        var icon: String {
            switch self {
            case .all: return "square.grid.2x2"
            case .starred: return "star.fill"
            case .thisWeek: return "calendar"
            case .urls: return "link"
            case .screenshots: return "photo"
            case .manual: return "text.cursor"
            }
        }
    }
    
    // MARK: - Dependencies
    
    private let modelContext: ModelContext
    private let syncManager: SyncManager
    
    // MARK: - Initialization
    
    init(modelContext: ModelContext, syncManager: SyncManager) {
        self.modelContext = modelContext
        self.syncManager = syncManager
        fetchItems()
    }
    
    // MARK: - Public Methods
    
    func fetchItems() {
        isLoading = true
        errorMessage = nil
        
        do {
            var descriptor = FetchDescriptor<SavedItem>(
                sortBy: [SortDescriptor(\.timestamp, order: .reverse)]
            )
            
            // Apply filter
            switch selectedFilter {
            case .all:
                break
            case .starred:
                descriptor.predicate = #Predicate { $0.isStarred }
            case .thisWeek:
                let weekAgo = Calendar.current.date(byAdding: .day, value: -7, to: Date()) ?? Date()
                descriptor.predicate = #Predicate { $0.timestamp > weekAgo }
            case .urls:
                descriptor.predicate = #Predicate { $0.sourceType == .url }
            case .screenshots:
                descriptor.predicate = #Predicate { $0.sourceType == .screenshot }
            case .manual:
                descriptor.predicate = #Predicate { $0.sourceType == .manual }
            }
            
            items = try modelContext.fetch(descriptor)
            Logger.log("Fetched \(items.count) items", level: .info)
            
        } catch {
            Logger.log("Failed to fetch items: \(error.localizedDescription)", level: .error)
            errorMessage = "Failed to load items"
        }
        
        isLoading = false
    }
    
    func refresh() async {
        await syncManager.syncPendingItems()
        await syncManager.processSharedItems()
        fetchItems()
    }
    
    func toggleStar(_ item: SavedItem) {
        item.toggleStar()
        do {
            try modelContext.save()
            fetchItems() // Refresh to show updated star status
        } catch {
            Logger.log("Failed to toggle star: \(error.localizedDescription)", level: .error)
        }
    }
    
    func deleteItem(_ item: SavedItem) async {
        do {
            try await syncManager.deleteItem(item)
            fetchItems()
        } catch {
            Logger.log("Failed to delete item: \(error.localizedDescription)", level: .error)
            errorMessage = "Failed to delete item"
        }
    }
    
    func retryFailedItem(_ item: SavedItem) async {
        await syncManager.retryFailedItem(item)
        fetchItems()
    }
    
    func changeFilter(_ filter: Filter) {
        selectedFilter = filter
        fetchItems()
    }
    
    // MARK: - Computed Properties
    
    var groupedItems: [Date: [SavedItem]] {
        Dictionary(grouping: items) { item in
            Calendar.current.startOfDay(for: item.timestamp)
        }
    }
    
    var sortedDates: [Date] {
        groupedItems.keys.sorted(by: >)
    }
}
