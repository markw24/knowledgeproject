//
//  ProcessingStatus.swift
//  SaveToKB
//
//  Created: 2026-02-11
//

import Foundation

/// Represents the processing state of a saved item
enum ProcessingStatus: String, Codable {
    case pending = "pending"
    case processing = "processing"
    case complete = "complete"
    case failed = "failed"
    
    var displayText: String {
        switch self {
        case .pending:
            return "Pending"
        case .processing:
            return "Processing..."
        case .complete:
            return "Complete"
        case .failed:
            return "Failed"
        }
    }
    
    var icon: String {
        switch self {
        case .pending:
            return "clock"
        case .processing:
            return "arrow.triangle.2.circlepath"
        case .complete:
            return "checkmark.circle.fill"
        case .failed:
            return "exclamationmark.triangle.fill"
        }
    }
}

/// Represents the source type of saved content
enum SourceType: String, Codable {
    case url = "url"
    case screenshot = "screenshot"
    case manual = "manual"
    
    var displayText: String {
        switch self {
        case .url:
            return "Web Page"
        case .screenshot:
            return "Screenshot"
        case .manual:
            return "Manual Entry"
        }
    }
    
    var icon: String {
        switch self {
        case .url:
            return "link"
        case .screenshot:
            return "photo"
        case .manual:
            return "text.cursor"
        }
    }
}
