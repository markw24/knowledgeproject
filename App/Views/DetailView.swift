//
//  DetailView.swift
//  SaveToKB
//
//  Created: 2026-02-11
//

import SwiftUI
import SwiftData

struct DetailView: View {
    @StateObject private var viewModel: DetailViewModel
    @Environment(\.dismiss) private var dismiss
    
    init(item: SavedItem, modelContext: ModelContext, syncManager: SyncManager) {
        _viewModel = StateObject(wrappedValue: DetailViewModel(
            item: item,
            modelContext: modelContext,
            syncManager: syncManager
        ))
    }
    
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    // Header
                    headerSection
                    
                    Divider()
                        .padding(.horizontal, -Constants.UI.horizontalPadding)
                    
                    // Content based on processing status
                    if viewModel.item.processingStatus == .complete {
                        analysisContent
                    } else if viewModel.item.processingStatus == .failed {
                        failedContent
                    } else {
                        processingContent
                    }
                }
                .padding(Constants.UI.horizontalPadding)
            }
            .background(Color(.systemGroupedBackground))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button {
                        dismiss()
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "chevron.left")
                            Text("Back")
                        }
                    }
                }
                
                ToolbarItem(placement: .navigationBarTrailing) {
                    HStack(spacing: 16) {
                        Button {
                            viewModel.toggleStar()
                        } label: {
                            Image(systemName: viewModel.item.isStarred ? "star.fill" : "star")
                                .foregroundColor(viewModel.item.isStarred ? Constants.UI.starColor : .primary)
                        }
                        
                        Menu {
                            if viewModel.canOpenSource {
                                Button {
                                    viewModel.openSourceURL()
                                } label: {
                                    Label("Open Source", systemImage: "safari")
                                }
                            }
                            
                            ShareLink(
                                item: viewModel.shareAsMarkdown(),
                                preview: SharePreview(viewModel.item.title)
                            ) {
                                Label("Share as Markdown", systemImage: "square.and.arrow.up")
                            }
                            
                            Button(role: .destructive) {
                                viewModel.showingDeleteAlert = true
                            } label: {
                                Label("Delete", systemImage: "trash")
                            }
                        } label: {
                            Image(systemName: "ellipsis.circle")
                        }
                    }
                }
            }
            .alert("Delete Item?", isPresented: $viewModel.showingDeleteAlert) {
                Button("Cancel", role: .cancel) {}
                Button("Delete", role: .destructive) {
                    Task {
                        await viewModel.deleteItem()
                        dismiss()
                    }
                }
            } message: {
                Text("This action cannot be undone.")
            }
        }
    }
    
    // MARK: - Header Section
    
    private var headerSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(viewModel.item.title)
                .font(.system(.title2, design: .default, weight: .bold))
            
            HStack(spacing: 4) {
                if let domain = viewModel.item.displayDomain {
                    Text(domain)
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                } else {
                    Text(viewModel.item.sourceType.displayText)
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                
                Text("·")
                    .foregroundColor(.secondary)
                
                Text(viewModel.formattedDate)
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }
        }
    }
    
    // MARK: - Analysis Content
    
    private var analysisContent: some View {
        VStack(alignment: .leading, spacing: 24) {
            // Overview (5Ws)
            if let fiveWs = viewModel.item.fiveWs {
                AnalysisSection(
                    icon: "doc.text",
                    title: "Overview",
                    content: fiveWs
                )
            }
            
            // So What
            if let soWhat = viewModel.item.soWhat {
                AnalysisSection(
                    icon: "lightbulb.fill",
                    title: "Why This Matters",
                    content: soWhat
                )
            }
            
            // Critique
            if let critique = viewModel.item.critique {
                AnalysisSection(
                    icon: "magnifyingglass",
                    title: "Critical Lens",
                    content: critique
                )
            }
            
            // Concepts
            if !viewModel.item.concepts.isEmpty {
                VStack(alignment: .leading, spacing: 12) {
                    Label("Concepts", systemImage: "tag.fill")
                        .font(.headline)
                    
                    FlowLayout(spacing: 8) {
                        ForEach(viewModel.item.concepts, id: \.self) { concept in
                            ConceptTag(text: concept)
                        }
                    }
                }
            }
            
            // Explore Further
            if let exploreNext = viewModel.item.exploreNext {
                AnalysisSection(
                    icon: "arrow.right.circle.fill",
                    title: "Explore Further",
                    content: exploreNext
                )
            }
            
            Divider()
            
            // My Notes
            notesSection
            
            Divider()
            
            // Read Original Source
            if viewModel.canOpenSource {
                Button {
                    viewModel.openSourceURL()
                } label: {
                    HStack {
                        Text("Read Original Source")
                            .fontWeight(.medium)
                        Spacer()
                        Image(systemName: "arrow.right")
                    }
                    .padding()
                    .background(Constants.UI.accentColor)
                    .foregroundColor(.white)
                    .cornerRadius(12)
                }
            }
        }
    }
    
    // MARK: - Notes Section
    
    private var notesSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("My Notes", systemImage: "pencil")
                .font(.headline)
            
            if viewModel.isEditingNotes {
                VStack(spacing: 12) {
                    TextEditor(text: $viewModel.notesText)
                        .frame(minHeight: 120)
                        .padding(8)
                        .background(Color(.systemGray6))
                        .cornerRadius(8)
                    
                    HStack {
                        Button("Cancel") {
                            viewModel.isEditingNotes = false
                            viewModel.notesText = viewModel.item.userNotes ?? ""
                        }
                        .foregroundColor(.secondary)
                        
                        Spacer()
                        
                        Button("Save") {
                            viewModel.saveNotes()
                        }
                        .fontWeight(.semibold)
                        .foregroundColor(Constants.UI.accentColor)
                    }
                }
            } else {
                if viewModel.hasNotes {
                    Text(viewModel.item.userNotes!)
                        .font(.body)
                        .padding(12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color(.systemGray6))
                        .cornerRadius(8)
                        .onTapGesture {
                            viewModel.isEditingNotes = true
                        }
                } else {
                    Button {
                        viewModel.isEditingNotes = true
                    } label: {
                        HStack {
                            Text("Tap to add notes")
                                .foregroundColor(.secondary)
                            Spacer()
                        }
                        .padding(12)
                        .background(Color(.systemGray6))
                        .cornerRadius(8)
                    }
                }
            }
        }
    }
    
    // MARK: - Processing Content
    
    private var processingContent: some View {
        VStack(spacing: 16) {
            ProgressView()
                .controlSize(.large)
            
            Text("Processing Content")
                .font(.headline)
            
            Text("AI analysis in progress. This usually takes a few seconds.")
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 60)
    }
    
    // MARK: - Failed Content
    
    private var failedContent: some View {
        VStack(spacing: 16) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 50))
                .foregroundColor(.red)
            
            Text("Analysis Failed")
                .font(.headline)
            
            Text("There was an error processing this item. You can try again.")
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
            
            Button {
                Task {
                    await viewModel.retry()
                }
            } label: {
                Text("Retry")
                    .fontWeight(.semibold)
                    .padding(.horizontal, 24)
                    .padding(.vertical, 12)
                    .background(Constants.UI.accentColor)
                    .foregroundColor(.white)
                    .cornerRadius(10)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 60)
    }
}

// MARK: - Analysis Section

struct AnalysisSection: View {
    let icon: String
    let title: String
    let content: String
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label(title, systemImage: icon)
                .font(.headline)
            
            Text(content)
                .font(.system(.body, design: .serif))
                .foregroundColor(.primary)
        }
    }
}

// MARK: - Flow Layout for Tags

struct FlowLayout: Layout {
    var spacing: CGFloat = 8
    
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let result = FlowResult(
            in: proposal.replacingUnspecifiedDimensions().width,
            subviews: subviews,
            spacing: spacing
        )
        return result.size
    }
    
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let result = FlowResult(
            in: bounds.width,
            subviews: subviews,
            spacing: spacing
        )
        for (index, subview) in subviews.enumerated() {
            subview.place(at: result.positions[index], proposal: .unspecified)
        }
    }
    
    struct FlowResult {
        var size: CGSize
        var positions: [CGPoint]
        
        init(in maxWidth: CGFloat, subviews: Subviews, spacing: CGFloat) {
            var positions: [CGPoint] = []
            var size: CGSize = .zero
            var currentX: CGFloat = 0
            var currentY: CGFloat = 0
            var lineHeight: CGFloat = 0
            
            for subview in subviews {
                let subviewSize = subview.sizeThatFits(.unspecified)
                
                if currentX + subviewSize.width > maxWidth && currentX > 0 {
                    currentX = 0
                    currentY += lineHeight + spacing
                    lineHeight = 0
                }
                
                positions.append(CGPoint(x: currentX, y: currentY))
                currentX += subviewSize.width + spacing
                lineHeight = max(lineHeight, subviewSize.height)
                size.width = max(size.width, currentX)
            }
            
            size.height = currentY + lineHeight
            self.size = size
            self.positions = positions
        }
    }
}

// MARK: - Preview

#Preview {
    let config = ModelConfiguration(isStoredInMemoryOnly: true)
    let container = try! ModelContainer(for: SavedItem.self, configurations: config)
    let context = container.mainContext
    let syncManager = SyncManager(modelContext: context)
    
    let sample = SavedItem.sample()
    context.insert(sample)
    
    return DetailView(item: sample, modelContext: context, syncManager: syncManager)
}
