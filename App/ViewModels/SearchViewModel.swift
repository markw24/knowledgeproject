//
//  SearchViewModel.swift
//  SaveToKB
//
//  Created: 2026-02-11
//

import Foundation
import SwiftData

@MainActor
class SearchViewModel: ObservableObject {
    
    // MARK: - Published Properties
    
    @Published var searchQuery = ""
    @Published var results: [SavedItem] = []
    @Published var suggestedConcepts: [String] = []
    @Published var isSearching = false
    @Published var errorMessage: String?
    
    // MARK: - Dependencies
    
    private let modelContext: ModelContext
    private let aiService = AIService.shared
    private let debouncer = Debouncer(delay: 0.3)
    
    // MARK: - Initialization
    
    init(modelContext: ModelContext) {
        self.modelContext = modelContext
    }
    
    // MARK: - Public Methods
    
    func performSearch() {
        guard !searchQuery.isEmpty else {
            results = []
            suggestedConcepts = []
            return
        }
        
        debouncer.debounce { [weak self] in
            Task { @MainActor in
                await self?.executeSearch()
            }
        }
    }
    
    func searchByConcept(_ concept: String) {
        searchQuery = concept
        Task {
            await executeConceptSearch(concept)
        }
    }
    
    func clearSearch() {
        searchQuery = ""
        results = []
        suggestedConcepts = []
        errorMessage = nil
    }
    
    // MARK: - Private Methods
    
    private func executeSearch() async {
        isSearching = true
        errorMessage = nil
        
        do {
            // Generate embedding for search query
            let queryEmbedding = try await aiService.generateEmbedding(text: searchQuery)
            
            // Fetch all items with embeddings
            let descriptor = FetchDescriptor<SavedItem>(
                predicate: #Predicate { $0.embedding != nil }
            )
            let items = try modelContext.fetch(descriptor)
            
            // Calculate similarity scores
            var scoredItems: [(item: SavedItem, similarity: Float)] = []
            
            for item in items {
                guard let embedding = item.embedding else { continue }
                let similarity = embedding.cosineSimilarity(to: queryEmbedding)
                scoredItems.append((item, similarity))
            }
            
            // Sort by similarity and take top results
            results = scoredItems
                .sorted { $0.similarity > $1.similarity }
                .prefix(20)
                .map { $0.item }
            
            // Generate suggested concepts
            suggestedConcepts = generateSuggestedConcepts()
            
            Logger.log("Search completed: \(results.count) results", level: .info)
            
        } catch {
            Logger.log("Search failed: \(error.localizedDescription)", level: .error)
            errorMessage = "Search failed. Please try again."
            
            // Fallback to simple text search
            fallbackTextSearch()
        }
        
        isSearching = false
    }
    
    private func executeConceptSearch(_ concept: String) async {
        isSearching = true
        errorMessage = nil
        
        do {
            let descriptor = FetchDescriptor<SavedItem>(
                predicate: #Predicate { item in
                    item.concepts.contains(concept)
                },
                sortBy: [SortDescriptor(\.timestamp, order: .reverse)]
            )
            
            results = try modelContext.fetch(descriptor)
            Logger.log("Concept search: \(results.count) results", level: .info)
            
        } catch {
            Logger.log("Concept search failed: \(error.localizedDescription)", level: .error)
            errorMessage = "Search failed"
        }
        
        isSearching = false
    }
    
    private func fallbackTextSearch() {
        do {
            let query = searchQuery.lowercased()
            let descriptor = FetchDescriptor<SavedItem>(
                predicate: #Predicate { item in
                    item.title.lowercased().contains(query) ||
                    (item.fiveWs?.lowercased().contains(query) ?? false) ||
                    (item.soWhat?.lowercased().contains(query) ?? false)
                },
                sortBy: [SortDescriptor(\.timestamp, order: .reverse)]
            )
            
            results = try modelContext.fetch(descriptor)
            Logger.log("Fallback text search: \(results.count) results", level: .info)
            
        } catch {
            Logger.log("Fallback search failed: \(error.localizedDescription)", level: .error)
        }
    }
    
    private func generateSuggestedConcepts() -> [String] {
        // Extract unique concepts from all items
        let descriptor = FetchDescriptor<SavedItem>()
        guard let allItems = try? modelContext.fetch(descriptor) else { return [] }
        
        let allConcepts = allItems.flatMap { $0.concepts }
        let conceptCounts = Dictionary(grouping: allConcepts, by: { $0 })
            .mapValues { $0.count }
        
        // Filter concepts related to search query
        let query = searchQuery.lowercased()
        let relatedConcepts = conceptCounts
            .filter { $0.key.lowercased().contains(query) || query.contains($0.key.lowercased()) }
            .sorted { $0.value > $1.value }
            .prefix(5)
            .map { $0.key }
        
        return Array(relatedConcepts)
    }
}
