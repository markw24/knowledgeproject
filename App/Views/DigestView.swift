//
//  DigestView.swift
//  SaveToKB
//
//  Created: 2026-02-11
//

import SwiftUI
import SwiftData

struct DigestView: View {
    let digest: AIService.DigestResult
    let items: [SavedItem]
    @Environment(\.dismiss) private var dismiss
    @State private var selectedItem: SavedItem?
    
    let modelContext: ModelContext
    let syncManager: SyncManager
    
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    // Header
                    headerSection
                    
                    Divider()
                    
                    // Themes
                    if !digest.themes.isEmpty {
                        themesSection
                    }
                    
                    // Contradictions
                    if !digest.contradictions.isEmpty {
                        Divider()
                        contradictionsSection
                    }
                }
                .padding(Constants.UI.horizontalPadding)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Weekly Digest")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
            .sheet(item: $selectedItem) { item in
                DetailView(item: item, modelContext: modelContext, syncManager: syncManager)
            }
        }
    }
    
    // MARK: - Header Section
    
    private var headerSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: "chart.bar.doc.horizontal")
                    .font(.title)
                    .foregroundColor(Constants.UI.accentColor)
                
                VStack(alignment: .leading, spacing: 4) {
                    Text("Weekly Digest")
                        .font(.title2)
                        .fontWeight(.bold)
                    
                    Text("\(digest.weekStart.formatted(date: .abbreviated, time: .omitted)) - \(digest.weekEnd.formatted(date: .abbreviated, time: .omitted))")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
            }
            
            Text("You saved \(items.count) items this week")
                .font(.body)
                .foregroundColor(.secondary)
        }
    }
    
    // MARK: - Themes Section
    
    private var themesSection: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack {
                Image(systemName: "lightbulb.fill")
                    .foregroundColor(.orange)
                
                Text("Themes This Week")
                    .font(.headline)
            }
            
            ForEach(Array(digest.themes.enumerated()), id: \.offset) { index, theme in
                ThemeCard(
                    number: index + 1,
                    theme: theme,
                    relatedItems: items.filter { theme.relatedItemIds.contains($0.id) }
                ) { item in
                    selectedItem = item
                }
            }
        }
    }
    
    // MARK: - Contradictions Section
    
    private var contradictionsSection: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack {
                Image(systemName: "arrow.left.arrow.right")
                    .foregroundColor(.purple)
                
                Text("Contradictions Detected")
                    .font(.headline)
            }
            
            Text("These items present opposing viewpoints:")
                .font(.subheadline)
                .foregroundColor(.secondary)
            
            ForEach(digest.contradictions, id: \.description) { contradiction in
                ContradictionCard(
                    contradiction: contradiction,
                    items: items
                ) { item in
                    selectedItem = item
                }
            }
        }
    }
}

// MARK: - Theme Card

struct ThemeCard: View {
    let number: Int
    let theme: AIService.DigestTheme
    let relatedItems: [SavedItem]
    let onItemTap: (SavedItem) -> Void
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 12) {
                // Number badge
                Text("\(number)")
                    .font(.headline)
                    .fontWeight(.bold)
                    .frame(width: 32, height: 32)
                    .background(Constants.UI.accentColor)
                    .foregroundColor(.white)
                    .clipShape(Circle())
                
                VStack(alignment: .leading, spacing: 8) {
                    Text(theme.title)
                        .font(.headline)
                    
                    Text(theme.description)
                        .font(.body)
                        .foregroundColor(.primary)
                }
            }
            
            // Related items
            if !relatedItems.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Related Items (\(relatedItems.count)):")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    
                    ForEach(relatedItems.prefix(3)) { item in
                        Button {
                            onItemTap(item)
                        } label: {
                            HStack {
                                Image(systemName: "doc.text")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                                
                                Text(item.title)
                                    .font(.subheadline)
                                    .lineLimit(1)
                                
                                Spacer()
                                
                                Image(systemName: "chevron.right")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                            .padding(.vertical, 8)
                            .padding(.horizontal, 12)
                            .background(Color(.systemGray6))
                            .cornerRadius(8)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .padding(16)
        .background(Color(.systemBackground))
        .cornerRadius(Constants.UI.cornerRadius)
        .shadow(color: Color.black.opacity(0.05), radius: 8, x: 0, y: 2)
    }
}

// MARK: - Contradiction Card

struct ContradictionCard: View {
    let contradiction: (item1: UUID, item2: UUID, description: String)
    let items: [SavedItem]
    let onItemTap: (SavedItem) -> Void
    
    var item1: SavedItem? {
        items.first { $0.id == contradiction.item1 }
    }
    
    var item2: SavedItem? {
        items.first { $0.id == contradiction.item2 }
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(contradiction.description)
                .font(.body)
                .foregroundColor(.primary)
            
            HStack(spacing: 12) {
                // Item 1
                if let item1 = item1 {
                    Button {
                        onItemTap(item1)
                    } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(item1.title)
                                .font(.subheadline)
                                .fontWeight(.medium)
                                .lineLimit(2)
                            
                            if let domain = item1.displayDomain {
                                Text(domain)
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(12)
                        .background(Color(.systemGray6))
                        .cornerRadius(8)
                    }
                    .buttonStyle(.plain)
                }
                
                // VS
                Text("VS")
                    .font(.caption)
                    .fontWeight(.bold)
                    .foregroundColor(.secondary)
                
                // Item 2
                if let item2 = item2 {
                    Button {
                        onItemTap(item2)
                    } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(item2.title)
                                .font(.subheadline)
                                .fontWeight(.medium)
                                .lineLimit(2)
                            
                            if let domain = item2.displayDomain {
                                Text(domain)
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(12)
                        .background(Color(.systemGray6))
                        .cornerRadius(8)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(16)
        .background(Color(.systemBackground))
        .cornerRadius(Constants.UI.cornerRadius)
        .shadow(color: Color.black.opacity(0.05), radius: 8, x: 0, y: 2)
    }
}

// MARK: - Preview

#Preview {
    let config = ModelConfiguration(isStoredInMemoryOnly: true)
    let container = try! ModelContainer(for: SavedItem.self, configurations: config)
    let context = container.mainContext
    let syncManager = SyncManager(modelContext: context)
    
    let sample1 = SavedItem.sample()
    let sample2 = SavedItem.sample()
    context.insert(sample1)
    context.insert(sample2)
    
    let digest = AIService.DigestResult(
        themes: [
            AIService.DigestTheme(
                title: "AI Scaling vs Efficiency",
                description: "You explored the trade-offs between scaling compute and improving efficiency in AI systems.",
                relatedItemIds: [sample1.id]
            )
        ],
        contradictions: [],
        weekStart: Calendar.current.date(byAdding: .day, value: -7, to: Date())!,
        weekEnd: Date()
    )
    
    return DigestView(
        digest: digest,
        items: [sample1, sample2],
        modelContext: context,
        syncManager: syncManager
    )
}
