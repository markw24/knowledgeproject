//
//  TimelineView.swift
//  SaveToKB
//
//  Created: 2026-02-11
//

import SwiftUI
import SwiftData

struct TimelineView: View {
    @StateObject private var viewModel: TimelineViewModel
    @State private var showingSearch = false
    @State private var selectedItem: SavedItem?
    
    init(modelContext: ModelContext, syncManager: SyncManager) {
        _viewModel = StateObject(wrappedValue: TimelineViewModel(modelContext: modelContext, syncManager: syncManager))
    }
    
    var body: some View {
        NavigationStack {
            ZStack {
                Color(.systemGroupedBackground)
                    .ignoresSafeArea()
                
                ScrollView {
                    VStack(spacing: 0) {
                        // Search Bar
                        searchBar
                            .padding(.horizontal, Constants.UI.horizontalPadding)
                            .padding(.top, 12)
                        
                        // Filter Pills
                        filterPills
                            .padding(.horizontal, Constants.UI.horizontalPadding)
                            .padding(.vertical, 12)
                        
                        // Items List
                        if viewModel.isLoading {
                            ProgressView()
                                .padding(.top, 40)
                        } else if viewModel.items.isEmpty {
                            emptyState
                        } else {
                            itemsList
                        }
                    }
                }
                .refreshable {
                    await viewModel.refresh()
                }
            }
            .navigationTitle(Constants.App.name)
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        viewModel.showingSettings = true
                    } label: {
                        Image(systemName: "gear")
                    }
                }
            }
            .sheet(isPresented: $showingSearch) {
                SearchView(modelContext: viewModel.modelContext)
            }
            .sheet(isPresented: $viewModel.showingSettings) {
                SettingsView()
            }
            .sheet(item: $selectedItem) { item in
                DetailView(item: item, modelContext: viewModel.modelContext, syncManager: viewModel.syncManager)
            }
        }
    }
    
    // MARK: - Search Bar
    
    private var searchBar: some View {
        Button {
            showingSearch = true
        } label: {
            HStack {
                Image(systemName: "magnifyingglass")
                    .foregroundColor(.secondary)
                
                Text("Search...")
                    .foregroundColor(.secondary)
                
                Spacer()
            }
            .padding(12)
            .background(Color(.systemBackground))
            .cornerRadius(10)
        }
    }
    
    // MARK: - Filter Pills
    
    private var filterPills: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(TimelineViewModel.Filter.allCases, id: \.self) { filter in
                    FilterPill(
                        title: filter.rawValue,
                        icon: filter.icon,
                        isSelected: viewModel.selectedFilter == filter
                    ) {
                        withAnimation(Constants.UI.springAnimation) {
                            viewModel.changeFilter(filter)
                        }
                    }
                }
            }
        }
    }
    
    // MARK: - Items List
    
    private var itemsList: some View {
        LazyVStack(spacing: 16) {
            ForEach(viewModel.items) { item in
                SavedItemCard(item: item)
                    .onTapGesture {
                        selectedItem = item
                    }
                    .contextMenu {
                        Button {
                            viewModel.toggleStar(item)
                        } label: {
                            Label(
                                item.isStarred ? "Unstar" : "Star",
                                systemImage: item.isStarred ? "star.slash" : "star"
                            )
                        }
                        
                        Button(role: .destructive) {
                            Task {
                                await viewModel.deleteItem(item)
                            }
                        } label: {
                            Label("Delete", systemImage: "trash")
                        }
                    }
                    .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                        Button(role: .destructive) {
                            Task {
                                await viewModel.deleteItem(item)
                            }
                        } label: {
                            Label("Delete", systemImage: "trash")
                        }
                    }
                    .swipeActions(edge: .leading, allowsFullSwipe: true) {
                        Button {
                            viewModel.toggleStar(item)
                        } label: {
                            Label("Star", systemImage: "star.fill")
                        }
                        .tint(Constants.UI.starColor)
                    }
            }
        }
        .padding(.horizontal, Constants.UI.horizontalPadding)
        .padding(.bottom, 20)
    }
    
    // MARK: - Empty State
    
    private var emptyState: some View {
        VStack(spacing: 16) {
            Image(systemName: "tray")
                .font(.system(size: 60))
                .foregroundColor(.secondary)
            
            Text("No Items Yet")
                .font(.title2)
                .fontWeight(.semibold)
            
            Text("Start saving content using the Share Sheet")
                .font(.body)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 40)
        }
        .padding(.top, 100)
    }
}

// MARK: - Saved Item Card

struct SavedItemCard: View {
    let item: SavedItem
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Header
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    // Title with star
                    HStack(spacing: 6) {
                        if item.isStarred {
                            Image(systemName: "star.fill")
                                .font(.caption)
                                .foregroundColor(Constants.UI.starColor)
                        }
                        
                        Text(item.title)
                            .font(.headline)
                            .fontWeight(.semibold)
                            .lineLimit(2)
                    }
                    
                    // Metadata
                    HStack(spacing: 4) {
                        if let domain = item.displayDomain {
                            Text(domain)
                                .font(.caption)
                                .foregroundColor(.secondary)
                        } else {
                            Text(item.sourceType.displayText)
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                        
                        Text("·")
                            .foregroundColor(.secondary)
                        
                        Text(item.timeAgoString)
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
                
                Spacer()
                
                // Status indicator
                statusIndicator
            }
            
            // Preview or processing state
            if item.processingStatus == .complete {
                if let preview = item.previewText {
                    Text(preview)
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                        .lineLimit(2)
                }
                
                // Concept tags
                if !item.primaryTags.isEmpty {
                    HStack(spacing: 6) {
                        ForEach(item.primaryTags, id: \.self) { concept in
                            ConceptTag(text: concept)
                        }
                        
                        if item.concepts.count > 2 {
                            Text("+\(item.concepts.count - 2)")
                                .font(.caption2)
                                .foregroundColor(.secondary)
                        }
                    }
                }
            } else {
                processingView
            }
        }
        .padding(Constants.UI.cardPadding)
        .background(Color(.systemBackground))
        .cornerRadius(Constants.UI.cornerRadius)
        .shadow(color: Color.black.opacity(0.05), radius: 8, x: 0, y: 2)
    }
    
    private var statusIndicator: some View {
        Group {
            switch item.processingStatus {
            case .pending, .processing:
                ProgressView()
                    .controlSize(.small)
            case .failed:
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundColor(.red)
                    .font(.caption)
            case .complete:
                EmptyView()
            }
        }
    }
    
    private var processingView: some View {
        HStack(spacing: 8) {
            Image(systemName: item.processingStatus.icon)
                .foregroundColor(.secondary)
            
            Text(item.processingStatus.displayText)
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .padding(.vertical, 8)
    }
}

// MARK: - Filter Pill

struct FilterPill: View {
    let title: String
    let icon: String
    let isSelected: Bool
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.caption)
                
                Text(title)
                    .font(.subheadline)
                    .fontWeight(isSelected ? .semibold : .regular)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(isSelected ? Constants.UI.accentColor : Color(.systemGray6))
            .foregroundColor(isSelected ? .white : .primary)
            .cornerRadius(20)
        }
    }
}

// MARK: - Concept Tag

struct ConceptTag: View {
    let text: String
    
    var body: some View {
        Text("#\(text)")
            .font(.caption2)
            .fontWeight(.medium)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(Color(.systemGray6))
            .foregroundColor(.secondary)
            .cornerRadius(6)
    }
}

// MARK: - Preview

#Preview {
    let config = ModelConfiguration(isStoredInMemoryOnly: true)
    let container = try! ModelContainer(for: SavedItem.self, configurations: config)
    let context = container.mainContext
    
    // Add sample data
    let sample1 = SavedItem.sample()
    let sample2 = SavedItem.sampleProcessing()
    context.insert(sample1)
    context.insert(sample2)
    
    let syncManager = SyncManager(modelContext: context)
    
    return TimelineView(modelContext: context, syncManager: syncManager)
}
