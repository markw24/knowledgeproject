//
//  SavedItem.swift
//  SaveToKB
//
//  Created: 2026-02-11
//

import Foundation
import SwiftData

@Model
final class SavedItem {
    // MARK: - Core Properties
    
    @Attribute(.unique) var id: UUID
    var timestamp: Date
    var sourceURL: String?
    var sourceType: SourceType
    var rawText: String
    var title: String
    
    // MARK: - AI Analysis Properties
    
    var fiveWs: String?
    var soWhat: String?
    var critique: String?
    var concepts: [String]
    var exploreNext: String?
    
    // MARK: - Embeddings
    
    /// 1536-dimensional vector from OpenAI ada-002 for semantic search
    var embedding: [Float]?
    
    // MARK: - User Additions
    
    var userNotes: String?
    var isStarred: Bool
    var processingStatus: ProcessingStatus
    
    // MARK: - Retention
    
    /// Timestamp when full text expires (30 days from creation)
    var fullTextExpiresAt: Date
    
    // MARK: - Metadata
    
    var createdAt: Date
    var updatedAt: Date
    var supabaseId: UUID?
    var lastSyncedAt: Date?
    
    // MARK: - Computed Properties
    
    var hasExpired: Bool {
        Date() > fullTextExpiresAt
    }
    
    var isProcessed: Bool {
        processingStatus == .complete
    }
    
    var isPending: Bool {
        processingStatus == .pending || processingStatus == .processing
    }
    
    var displayDomain: String? {
        guard let urlString = sourceURL,
              let url = URL(string: urlString),
              let host = url.host else {
            return nil
        }
        return host.replacingOccurrences(of: "www.", with: "")
    }
    
    var timeAgoString: String {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .abbreviated
        return formatter.localizedString(for: timestamp, relativeTo: Date())
    }
    
    var primaryTags: [String] {
        Array(concepts.prefix(2))
    }
    
    /// Preview text for timeline cards
    var previewText: String? {
        guard let soWhat = soWhat else { return nil }
        let maxLength = 80
        if soWhat.count <= maxLength {
            return soWhat
        }
        let trimmed = String(soWhat.prefix(maxLength))
        if let lastSpace = trimmed.lastIndex(of: " ") {
            return String(trimmed[...lastSpace]) + "..."
        }
        return trimmed + "..."
    }
    
    // MARK: - Initialization
    
    init(
        id: UUID = UUID(),
        timestamp: Date = Date(),
        sourceURL: String? = nil,
        sourceType: SourceType,
        rawText: String,
        title: String,
        fiveWs: String? = nil,
        soWhat: String? = nil,
        critique: String? = nil,
        concepts: [String] = [],
        exploreNext: String? = nil,
        embedding: [Float]? = nil,
        userNotes: String? = nil,
        isStarred: Bool = false,
        processingStatus: ProcessingStatus = .pending
    ) {
        self.id = id
        self.timestamp = timestamp
        self.sourceURL = sourceURL
        self.sourceType = sourceType
        self.rawText = rawText
        self.title = title
        self.fiveWs = fiveWs
        self.soWhat = soWhat
        self.critique = critique
        self.concepts = concepts
        self.exploreNext = exploreNext
        self.embedding = embedding
        self.userNotes = userNotes
        self.isStarred = isStarred
        self.processingStatus = processingStatus
        
        // Set expiration to 30 days from now
        self.fullTextExpiresAt = Calendar.current.date(
            byAdding: .day,
            value: 30,
            to: timestamp
        ) ?? timestamp.addingTimeInterval(30 * 24 * 60 * 60)
        
        self.createdAt = timestamp
        self.updatedAt = timestamp
    }
    
    // MARK: - Methods
    
    func updateFromAnalysis(
        fiveWs: String?,
        soWhat: String?,
        critique: String?,
        concepts: [String],
        exploreNext: String?,
        embedding: [Float]?
    ) {
        self.fiveWs = fiveWs
        self.soWhat = soWhat
        self.critique = critique
        self.concepts = concepts
        self.exploreNext = exploreNext
        self.embedding = embedding
        self.processingStatus = .complete
        self.updatedAt = Date()
    }
    
    func markAsFailed() {
        self.processingStatus = .failed
        self.updatedAt = Date()
    }
    
    func markAsProcessing() {
        self.processingStatus = .processing
        self.updatedAt = Date()
    }
    
    func toggleStar() {
        self.isStarred.toggle()
        self.updatedAt = Date()
    }
    
    func updateNotes(_ notes: String) {
        self.userNotes = notes
        self.updatedAt = Date()
    }
    
    /// Clears raw text after expiration (keeps analysis)
    func archiveExpiredContent() {
        if hasExpired {
            self.rawText = ""
            self.updatedAt = Date()
        }
    }
}

// MARK: - JSON Export

extension SavedItem {
    struct ExportData: Codable {
        let id: UUID
        let timestamp: Date
        let sourceURL: String?
        let sourceType: String
        let title: String
        let rawText: String
        let fiveWs: String?
        let soWhat: String?
        let critique: String?
        let concepts: [String]
        let exploreNext: String?
        let userNotes: String?
        let isStarred: Bool
        
        var markdown: String {
            var md = "# \(title)\n\n"
            
            if let url = sourceURL {
                md += "**Source:** [\(url)](\(url))\n\n"
            }
            
            md += "**Saved:** \(timestamp.formatted(date: .long, time: .shortened))\n\n"
            md += "**Type:** \(sourceType)\n\n"
            
            if isStarred {
                md += "⭐️ **Starred**\n\n"
            }
            
            md += "---\n\n"
            
            if let fiveWs = fiveWs {
                md += "## Overview\n\n\(fiveWs)\n\n"
            }
            
            if let soWhat = soWhat {
                md += "## Why This Matters\n\n\(soWhat)\n\n"
            }
            
            if let critique = critique {
                md += "## Critical Lens\n\n\(critique)\n\n"
            }
            
            if !concepts.isEmpty {
                md += "## Concepts\n\n"
                md += concepts.map { "#\($0)" }.joined(separator: " ")
                md += "\n\n"
            }
            
            if let exploreNext = exploreNext {
                md += "## Explore Further\n\n\(exploreNext)\n\n"
            }
            
            if let notes = userNotes, !notes.isEmpty {
                md += "## My Notes\n\n\(notes)\n\n"
            }
            
            md += "---\n\n"
            md += "## Original Content\n\n\(rawText)\n"
            
            return md
        }
    }
    
    func toExportData() -> ExportData {
        ExportData(
            id: id,
            timestamp: timestamp,
            sourceURL: sourceURL,
            sourceType: sourceType.rawValue,
            title: title,
            rawText: rawText,
            fiveWs: fiveWs,
            soWhat: soWhat,
            critique: critique,
            concepts: concepts,
            exploreNext: exploreNext,
            userNotes: userNotes,
            isStarred: isStarred
        )
    }
}

// MARK: - Sample Data

extension SavedItem {
    static func sample() -> SavedItem {
        SavedItem(
            timestamp: Date().addingTimeInterval(-3600),
            sourceURL: "http://www.incompleteideas.net/IncIdeas/BitterLesson.html",
            sourceType: .url,
            rawText: """
            The biggest lesson that can be read from 70 years of AI research is that general methods that leverage computation are ultimately the most effective, and by a large margin. The ultimate reason for this is Moore's law, or rather its generalization of continued exponentially falling cost per unit of computation.
            """,
            title: "The Bitter Lesson",
            fiveWs: "Rich Sutton, a prominent AI researcher, reflects on 70 years of AI history. Written in 2019, this essay argues that approaches leveraging computation (like search and learning) consistently outperform hand-crafted human knowledge.",
            soWhat: "Challenges the 'AGI needs human-like reasoning' narrative. Suggests researchers should build systems that can find solutions through compute, not encode solutions ourselves. Critical for understanding modern AI's scaling paradigm.",
            critique: "Oversimplifies the role of inductive biases. Ignores sample efficiency—pure compute isn't always feasible (e.g., robotics). Doesn't address whether 'bitter lesson' applies to domains requiring causal reasoning or out-of-distribution generalization.",
            concepts: ["scaling-laws", "ml-theory", "compute-vs-cleverness", "inductive-bias"],
            exploreNext: "Read François Chollet's response: 'The Measure of Intelligence' paper (2019)",
            isStarred: true,
            processingStatus: .complete
        )
    }
    
    static func sampleProcessing() -> SavedItem {
        SavedItem(
            timestamp: Date(),
            sourceURL: "https://www.nytimes.com/2026/02/11/technology/ai-chips.html",
            sourceType: .url,
            rawText: "Article content being processed...",
            title: "Article from NYT",
            processingStatus: .processing
        )
    }
    
    static func sampleFailed() -> SavedItem {
        SavedItem(
            timestamp: Date().addingTimeInterval(-7200),
            sourceURL: "https://paywalled-site.com/article",
            sourceType: .url,
            rawText: "Could not extract content",
            title: "Failed Article",
            processingStatus: .failed
        )
    }
}
