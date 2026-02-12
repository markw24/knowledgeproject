//
//  Constants.swift
//  SaveToKB
//
//  Created: 2026-02-11
//

import Foundation
import SwiftUI

enum Constants {
    // MARK: - App Configuration
    
    enum App {
        static let name = "Save to KB"
        static let bundleIdentifier = "com.savetokb.app"
        static let shareExtensionIdentifier = "com.savetokb.app.ShareExtension"
        static let appGroupIdentifier = "group.com.savetokb.shared"
    }
    
    // MARK: - API Configuration
    
    enum API {
        // Supabase
        static let supabaseURL = "YOUR_SUPABASE_URL" // Replace with actual URL
        static let supabaseAnonKey = "YOUR_SUPABASE_ANON_KEY" // Replace with actual key
        
        // Anthropic Claude
        static let anthropicAPIKey = "YOUR_ANTHROPIC_API_KEY" // Replace with actual key
        static let claudeModel = "claude-3-5-sonnet-20241022"
        static let claudeMaxTokens = 1000
        
        // OpenAI
        static let openAIAPIKey = "YOUR_OPENAI_API_KEY" // Replace with actual key
        static let embeddingModel = "text-embedding-ada-002"
        static let embeddingDimensions = 1536
        
        // Jina AI
        static let jinaReaderBaseURL = "https://r.jina.ai"
    }
    
    // MARK: - Processing Configuration
    
    enum Processing {
        static let retryAttempts = 3
        static let retryDelays: [TimeInterval] = [1.0, 4.0, 16.0] // Exponential backoff
        static let backgroundSyncInterval: TimeInterval = 15 * 60 // 15 minutes
        static let fullTextRetentionDays = 30
    }
    
    // MARK: - UI Configuration
    
    enum UI {
        // Colors
        static let accentColor = Color(hex: "#4A90E2")
        static let cardBackground = Color(.systemBackground)
        static let processingColor = Color(.systemGray3)
        static let failedColor = Color(.systemRed)
        static let starColor = Color(hex: "#FFD700")
        
        // Spacing
        static let cardPadding: CGFloat = 16
        static let horizontalPadding: CGFloat = 20
        static let verticalSpacing: CGFloat = 12
        static let cornerRadius: CGFloat = 12
        
        // Animation
        static let springAnimation = Animation.spring(duration: 0.3, bounce: 0.3)
        static let defaultAnimation = Animation.easeInOut(duration: 0.2)
        
        // Typography
        static let titleFont = Font.system(.title, design: .default, weight: .bold)
        static let bodyFont = Font.system(.body, design: .serif)
        static let captionFont = Font.system(.caption, design: .default)
        
        // Sizes
        static let cardMaxWidth: CGFloat = 600
        static let searchBarHeight: CGFloat = 44
        static let tagHeight: CGFloat = 28
        
        // Limits
        static let previewLength = 80
        static let maxVisibleTags = 2
        static let searchDebounceMs = 300
    }
    
    // MARK: - Prompts
    
    enum Prompts {
        static let analysisPrompt = """
        You are analyzing saved content for a reflective knowledge worker. Provide:

        1. **The 5Ws** (2-3 sentences max): Who wrote this, what it's about, where/when context, why it exists.

        2. **So What?** (2-3 sentences): Why this matters. Connect to broader trends, implications, or the reader's potential growth areas.

        3. **Critique** (2-3 sentences): What's missing? Identify potential biases, oversimplifications, conflicts with known data, or questions the author doesn't address. Be specific and constructive.

        4. **Key Concepts** (3-5 tags): Atomic, searchable concepts. Use specific terminology, not generic words. Examples: "transformer-architecture", "remote-work-productivity", "dopamine-regulation". Return as comma-separated list.

        5. **Explore Further** (1 sentence): One concrete next action - a person to follow, a paper to read, a question to research, or a contrarian source to compare.

        Format your response EXACTLY as follows:
        
        5Ws:
        [Your 5Ws content here]
        
        So What:
        [Your so what content here]
        
        Critique:
        [Your critique content here]
        
        Concepts:
        [concept-1, concept-2, concept-3, concept-4]
        
        Explore Further:
        [Your explore further content here]
        """
        
        static let weeklyDigestPrompt = """
        You are analyzing a user's saved items from the past week to identify themes and connections.
        
        Identify:
        1. 2-3 major themes that emerged (with supporting item titles)
        2. Any contradictions or opposing viewpoints between saved items
        3. Interesting cross-connections between seemingly unrelated items
        
        Be concise and insightful. Focus on helping the user see patterns they might have missed.
        """
    }
    
    // MARK: - UserDefaults Keys
    
    enum UserDefaultsKeys {
        static let lastSyncTimestamp = "lastSyncTimestamp"
        static let weeklyDigestEnabled = "weeklyDigestEnabled"
        static let weeklyDigestDay = "weeklyDigestDay"
        static let weeklyDigestTime = "weeklyDigestTime"
        static let notificationsEnabled = "notificationsEnabled"
        static let hasCompletedOnboarding = "hasCompletedOnboarding"
    }
    
    // MARK: - Notification Identifiers
    
    enum Notifications {
        static let analysisDone = "analysis_done"
        static let weeklyDigest = "weekly_digest"
        static let processingFailed = "processing_failed"
    }
}

// MARK: - Color Extension

extension Color {
    init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        let a, r, g, b: UInt64
        switch hex.count {
        case 3: // RGB (12-bit)
            (a, r, g, b) = (255, (int >> 8) * 17, (int >> 4 & 0xF) * 17, (int & 0xF) * 17)
        case 6: // RGB (24-bit)
            (a, r, g, b) = (255, int >> 16, int >> 8 & 0xFF, int & 0xFF)
        case 8: // ARGB (32-bit)
            (a, r, g, b) = (int >> 24, int >> 16 & 0xFF, int >> 8 & 0xFF, int & 0xFF)
        default:
            (a, r, g, b) = (255, 0, 0, 0)
        }
        
        self.init(
            .sRGB,
            red: Double(r) / 255,
            green: Double(g) / 255,
            blue:  Double(b) / 255,
            opacity: Double(a) / 255
        )
    }
}
