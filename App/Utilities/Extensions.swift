//
//  Extensions.swift
//  SaveToKB
//
//  Created: 2026-02-11
//

import Foundation
import SwiftUI

// MARK: - Date Extensions

extension Date {
    /// Returns a relative time string (e.g., "2 hrs ago", "3 days ago")
    var timeAgoString: String {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .abbreviated
        return formatter.localizedString(for: self, relativeTo: Date())
    }
    
    /// Check if date is today
    var isToday: Bool {
        Calendar.current.isDateInToday(self)
    }
    
    /// Check if date is within the last 7 days
    var isThisWeek: Bool {
        let weekAgo = Calendar.current.date(byAdding: .day, value: -7, to: Date()) ?? Date()
        return self > weekAgo
    }
}

// MARK: - String Extensions

extension String {
    /// Truncate string to specified length with ellipsis
    func truncated(to length: Int, trailing: String = "...") -> String {
        if self.count > length {
            let trimmed = String(self.prefix(length))
            if let lastSpace = trimmed.lastIndex(of: " ") {
                return String(trimmed[...lastSpace]) + trailing
            }
            return trimmed + trailing
        }
        return self
    }
    
    /// Extract domain from URL string
    var domain: String? {
        guard let url = URL(string: self),
              let host = url.host else {
            return nil
        }
        return host.replacingOccurrences(of: "www.", with: "")
    }
    
    /// Convert string to kebab-case for tags
    var kebabCase: String {
        return self
            .lowercased()
            .replacingOccurrences(of: " ", with: "-")
            .replacingOccurrences(of: "_", with: "-")
            .replacingOccurrences(of: "[^a-z0-9-]", with: "", options: .regularExpression)
    }
    
    /// Check if string is a valid URL
    var isValidURL: Bool {
        guard let url = URL(string: self) else { return false }
        return url.scheme != nil && url.host != nil
    }
    
    /// Remove HTML tags
    var strippedHTML: String {
        return self.replacingOccurrences(
            of: "<[^>]+>",
            with: "",
            options: .regularExpression,
            range: nil
        )
    }
}

// MARK: - Array Extensions

extension Array where Element == Float {
    /// Calculate cosine similarity between two vectors
    func cosineSimilarity(to other: [Float]) -> Float {
        guard self.count == other.count else { return 0 }
        
        var dotProduct: Float = 0
        var magnitudeA: Float = 0
        var magnitudeB: Float = 0
        
        for i in 0..<self.count {
            dotProduct += self[i] * other[i]
            magnitudeA += self[i] * self[i]
            magnitudeB += other[i] * other[i]
        }
        
        let magnitude = sqrt(magnitudeA) * sqrt(magnitudeB)
        return magnitude > 0 ? dotProduct / magnitude : 0
    }
}

extension Array where Element == String {
    /// Remove duplicates while preserving order
    var unique: [String] {
        var seen = Set<String>()
        return filter { seen.insert($0).inserted }
    }
}

// MARK: - View Extensions

extension View {
    /// Apply card styling
    func cardStyle() -> some View {
        self
            .background(Constants.UI.cardBackground)
            .cornerRadius(Constants.UI.cornerRadius)
            .shadow(color: Color.black.opacity(0.05), radius: 8, x: 0, y: 2)
    }
    
    /// Conditional view modifier
    @ViewBuilder
    func `if`<Content: View>(_ condition: Bool, transform: (Self) -> Content) -> some View {
        if condition {
            transform(self)
        } else {
            self
        }
    }
    
    /// Add haptic feedback on tap
    func hapticFeedback(_ style: UIImpactFeedbackGenerator.FeedbackStyle = .light) -> some View {
        self.onTapGesture {
            let generator = UIImpactFeedbackGenerator(style: style)
            generator.impactOccurred()
        }
    }
}

// MARK: - URL Extensions

extension URL {
    /// Extract clean domain name
    var cleanDomain: String? {
        guard let host = self.host else { return nil }
        return host.replacingOccurrences(of: "www.", with: "")
    }
    
    /// Check if URL is likely a paywall site
    var isLikelyPaywalled: Bool {
        let paywalledDomains = [
            "nytimes.com",
            "wsj.com",
            "ft.com",
            "bloomberg.com",
            "economist.com"
        ]
        guard let host = self.host else { return false }
        return paywalledDomains.contains { host.contains($0) }
    }
}

// MARK: - Data Extensions

extension Data {
    /// Convert Data to hex string
    var hexString: String {
        return map { String(format: "%02hhx", $0) }.joined()
    }
}

// MARK: - UserDefaults Extensions

extension UserDefaults {
    /// Convenience method for app group UserDefaults
    static var appGroup: UserDefaults? {
        return UserDefaults(suiteName: Constants.App.appGroupIdentifier)
    }
}

// MARK: - Binding Extensions

extension Binding {
    /// Create a binding with a default value for optional properties
    func withDefault<T>(_ defaultValue: T) -> Binding<T> where Value == T? {
        return Binding<T>(
            get: { self.wrappedValue ?? defaultValue },
            set: { self.wrappedValue = $0 }
        )
    }
}

// MARK: - Debouncer

/// Helper class for debouncing operations (e.g., search)
class Debouncer {
    private var workItem: DispatchWorkItem?
    private let delay: TimeInterval
    private let queue: DispatchQueue
    
    init(delay: TimeInterval, queue: DispatchQueue = .main) {
        self.delay = delay
        self.queue = queue
    }
    
    func debounce(action: @escaping () -> Void) {
        workItem?.cancel()
        workItem = DispatchWorkItem(block: action)
        if let workItem = workItem {
            queue.asyncAfter(deadline: .now() + delay, execute: workItem)
        }
    }
    
    func cancel() {
        workItem?.cancel()
    }
}

// MARK: - Error Handling

enum AppError: LocalizedError {
    case networkError(String)
    case apiError(String)
    case parsingError(String)
    case storageError(String)
    case authenticationError(String)
    case invalidInput(String)
    
    var errorDescription: String? {
        switch self {
        case .networkError(let message):
            return "Network Error: \(message)"
        case .apiError(let message):
            return "API Error: \(message)"
        case .parsingError(let message):
            return "Parsing Error: \(message)"
        case .storageError(let message):
            return "Storage Error: \(message)"
        case .authenticationError(let message):
            return "Authentication Error: \(message)"
        case .invalidInput(let message):
            return "Invalid Input: \(message)"
        }
    }
}

// MARK: - Logger

class Logger {
    enum Level: String {
        case debug = "🔍 DEBUG"
        case info = "ℹ️ INFO"
        case warning = "⚠️ WARNING"
        case error = "❌ ERROR"
    }
    
    static func log(_ message: String, level: Level = .info, file: String = #file, function: String = #function, line: Int = #line) {
        let fileName = (file as NSString).lastPathComponent
        let timestamp = Date().formatted(date: .omitted, time: .standard)
        print("[\(timestamp)] \(level.rawValue) [\(fileName):\(line)] \(function): \(message)")
    }
}
