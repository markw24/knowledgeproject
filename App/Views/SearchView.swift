//
//  SearchView.swift
//  SaveToKB
//
//  Created: 2026-02-11
//

import SwiftUI
import SwiftData

struct SearchView: View {
    @StateObject private var viewModel: SearchViewModel
    @Environment(\.dismiss) private var dismiss
    @FocusState private var isSearchFocused: Bool
    @State private var selectedItem: SavedItem?
    
    let modelContext: ModelContext
    let syncManager: SyncManager
    
    init(modelContext: ModelContext) {
        self.modelContext = modelContext
        let syncMgr = SyncManager(modelContext: modelContext)
        self.syncManager = syncMgr
        _viewModel = StateObject(wrappedValue: SearchViewModel(modelContext: modelContext))
    }
    
    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                // Search Bar
                searchBar
                    .padding(.horizontal, Constants.UI.horizontalPadding)
                    .padding(.top, 12)
                    .padding(.bottom, 8)
                
                // Suggested Concepts
                if !viewModel.suggestedConcepts.isEmpty && viewModel.searchQuery.isEmpty {
                    suggestedConceptsSection
                }
                
                // Results
                ScrollView {
                    if viewModel.isSearching {
                        ProgressView()
                            .padding(.top, 40)
                    } else if !viewModel.searchQuery.isEmpty {
                        if viewModel.results.isEmpty {
                            emptyResults
                        } else {
                            resultsSection
                        }
                    } else {
                        initialState
                    }
                }
            }
            .background(Color(.systemGroupedBackground))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
            }
            .sheet(item: $selectedItem) { item in
                DetailView(item: item, modelContext: modelContext, syncManager: syncManager)
            }
            .onAppear {
                isSearchFocused = true
            }
        }
    }
    
    // MARK: - Search Bar
    
    private var searchBar: some View {
        HStack(spacing: 12) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .foregroundColor(.secondary)
                
                TextField("Search...", text: $viewModel.searchQuery)
                    .focused($isSearchFocused)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .onChange(of: viewModel.searchQuery) { _, _ in
                        viewModel.performSearch()
                    }
                
                if !viewModel.searchQuery.isEmpty {
                    Button {
                        viewModel.clearSearch()
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundColor(.secondary)
                    }
                }
            }
            .padding(12)
            .background(Color(.systemBackground))
            .cornerRadius(10)
        }
    }
    
    // MARK: - Suggested Concepts
    
    private var suggestedConceptsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Suggested Concepts")
                .font(.headline)
                .padding(.horizontal, Constants.UI.horizontalPadding)
            
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(viewModel.suggestedConcepts, id: \.self) { concept in
                        Button {
                            viewModel.searchByConcept(concept)
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: "tag")
                                    .font(.caption)
                                
                                Text(concept)
                                    .font(.subheadline)
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(Color(.systemGray6))
                            .foregroundColor(.primary)
                            .cornerRadius(20)
                        }
                    }
                }
                .padding(.horizontal, Constants.UI.horizontalPadding)
            }
        }
        .padding(.vertical, 12)
    }
    
    // MARK: - Results Section
    
    private var resultsSection: some View {
        LazyVStack(spacing: 16) {
            HStack {
                Text("\(viewModel.results.count) Results")
                    .font(.headline)
                Spacer()
            }
            .padding(.horizontal, Constants.UI.horizontalPadding)
            .padding(.top, 12)
            
            ForEach(viewModel.results) { item in
                SavedItemCard(item: item)
                    .padding(.horizontal, Constants.UI.horizontalPadding)
                    .onTapGesture {
                        selectedItem = item
                    }
            }
        }
        .padding(.bottom, 20)
    }
    
    // MARK: - Empty Results
    
    private var emptyResults: some View {
        VStack(spacing: 16) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 50))
                .foregroundColor(.secondary)
            
            Text("No Results Found")
                .font(.headline)
            
            Text("Try different keywords or concepts")
                .font(.subheadline)
                .foregroundColor(.secondary)
        }
        .padding(.top, 80)
    }
    
    // MARK: - Initial State
    
    private var initialState: some View {
        VStack(spacing: 16) {
            Image(systemName: "text.magnifyingglass")
                .font(.system(size: 50))
                .foregroundColor(.secondary)
            
            Text("Semantic Search")
                .font(.headline)
            
            Text("Search by concepts, themes, or natural language")
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 40)
        }
        .padding(.top, 80)
    }
}

// MARK: - Preview

#Preview {
    let config = ModelConfiguration(isStoredInMemoryOnly: true)
    let container = try! ModelContainer(for: SavedItem.self, configurations: config)
    let context = container.mainContext
    
    return SearchView(modelContext: context)
}
