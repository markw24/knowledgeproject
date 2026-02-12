//
//  AIService.swift
//  SaveToKB
//
//  Created: 2026-02-11
//

import Foundation

/// Service for AI-powered content analysis using Claude 3.5 Sonnet
class AIService {
    
    // MARK: - Singleton
    
    static let shared = AIService()
    
    private init() {}
    
    // MARK: - Analysis Result
    
    struct AnalysisResult {
        let fiveWs: String
        let soWhat: String
        let critique: String
        let concepts: [String]
        let exploreNext: String
        let tokensUsed: Int
        let cost: Double
    }
    
    // MARK: - Public Methods
    
    /// Analyze content using Claude 3.5 Sonnet
    func analyzeContent(
        title: String,
        content: String,
        retryCount: Int = 0
    ) async throws -> AnalysisResult {
        
        Logger.log("Starting analysis for: \(title)", level: .info)
        
        let fullPrompt = """
        Title: \(title)
        
        Content:
        \(content)
        
        \(Constants.Prompts.analysisPrompt)
        """
        
        do {
            let response = try await callClaudeAPI(prompt: fullPrompt)
            let analysis = try parseAnalysisResponse(response)
            
            Logger.log("Analysis completed successfully", level: .info)
            return analysis
            
        } catch {
            Logger.log("Analysis failed: \(error.localizedDescription)", level: .error)
            
            // Retry with exponential backoff
            if retryCount < Constants.Processing.retryAttempts {
                let delay = Constants.Processing.retryDelays[retryCount]
                Logger.log("Retrying in \(delay) seconds (attempt \(retryCount + 1))", level: .warning)
                
                try await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
                return try await analyzeContent(title: title, content: content, retryCount: retryCount + 1)
            }
            
            throw error
        }
    }
    
    /// Generate embedding for semantic search using OpenAI
    func generateEmbedding(text: String) async throws -> [Float] {
        Logger.log("Generating embedding", level: .info)
        
        let url = URL(string: "https://api.openai.com/v1/embeddings")!
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("Bearer \(Constants.API.openAIAPIKey)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        
        let body: [String: Any] = [
            "model": Constants.API.embeddingModel,
            "input": text.prefix(8000) // Limit to ~8k characters
        ]
        
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        
        let (data, response) = try await URLSession.shared.data(for: request)
        
        guard let httpResponse = response as? HTTPURLResponse else {
            throw AppError.apiError("Invalid response")
        }
        
        guard httpResponse.statusCode == 200 else {
            let errorMessage = String(data: data, encoding: .utf8) ?? "Unknown error"
            throw AppError.apiError("OpenAI API error (\(httpResponse.statusCode)): \(errorMessage)")
        }
        
        let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        guard let dataArray = json?["data"] as? [[String: Any]],
              let firstItem = dataArray.first,
              let embedding = firstItem["embedding"] as? [Double] else {
            throw AppError.parsingError("Could not parse embedding from response")
        }
        
        Logger.log("Embedding generated successfully", level: .info)
        return embedding.map { Float($0) }
    }
    
    // MARK: - Private Methods
    
    private func callClaudeAPI(prompt: String) async throws -> String {
        let url = URL(string: "https://api.anthropic.com/v1/messages")!
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue(Constants.API.anthropicAPIKey, forHTTPHeaderField: "x-api-key")
        request.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        
        let body: [String: Any] = [
            "model": Constants.API.claudeModel,
            "max_tokens": Constants.API.claudeMaxTokens,
            "messages": [
                [
                    "role": "user",
                    "content": prompt
                ]
            ]
        ]
        
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        
        let (data, response) = try await URLSession.shared.data(for: request)
        
        guard let httpResponse = response as? HTTPURLResponse else {
            throw AppError.apiError("Invalid response")
        }
        
        guard httpResponse.statusCode == 200 else {
            let errorMessage = String(data: data, encoding: .utf8) ?? "Unknown error"
            Logger.log("Claude API error: \(errorMessage)", level: .error)
            throw AppError.apiError("Claude API error (\(httpResponse.statusCode)): \(errorMessage)")
        }
        
        let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        guard let content = json?["content"] as? [[String: Any]],
              let firstContent = content.first,
              let text = firstContent["text"] as? String else {
            throw AppError.parsingError("Could not parse response from Claude")
        }
        
        return text
    }
    
    private func parseAnalysisResponse(_ response: String) throws -> AnalysisResult {
        Logger.log("Parsing analysis response", level: .debug)
        
        // Parse structured response
        var fiveWs = ""
        var soWhat = ""
        var critique = ""
        var concepts: [String] = []
        var exploreNext = ""
        
        let lines = response.components(separatedBy: .newlines)
        var currentSection = ""
        var currentContent = ""
        
        for line in lines {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            
            if trimmed.hasPrefix("5Ws:") || trimmed.hasPrefix("**5Ws**") || trimmed.hasPrefix("The 5Ws") {
                if !currentSection.isEmpty {
                    saveSection(section: currentSection, content: currentContent)
                }
                currentSection = "5ws"
                currentContent = ""
            } else if trimmed.hasPrefix("So What:") || trimmed.hasPrefix("**So What**") {
                if !currentSection.isEmpty {
                    saveSection(section: currentSection, content: currentContent)
                }
                currentSection = "sowhat"
                currentContent = ""
            } else if trimmed.hasPrefix("Critique:") || trimmed.hasPrefix("**Critique**") {
                if !currentSection.isEmpty {
                    saveSection(section: currentSection, content: currentContent)
                }
                currentSection = "critique"
                currentContent = ""
            } else if trimmed.hasPrefix("Concepts:") || trimmed.hasPrefix("**Key Concepts**") || trimmed.hasPrefix("**Concepts**") {
                if !currentSection.isEmpty {
                    saveSection(section: currentSection, content: currentContent)
                }
                currentSection = "concepts"
                currentContent = ""
            } else if trimmed.hasPrefix("Explore Further:") || trimmed.hasPrefix("**Explore Further**") {
                if !currentSection.isEmpty {
                    saveSection(section: currentSection, content: currentContent)
                }
                currentSection = "explore"
                currentContent = ""
            } else if !trimmed.isEmpty {
                currentContent += (currentContent.isEmpty ? "" : "\n") + trimmed
            }
        }
        
        // Save last section
        if !currentSection.isEmpty {
            saveSection(section: currentSection, content: currentContent)
        }
        
        func saveSection(section: String, content: String) {
            let cleaned = content.trimmingCharacters(in: .whitespacesAndNewlines)
            switch section {
            case "5ws":
                fiveWs = cleaned
            case "sowhat":
                soWhat = cleaned
            case "critique":
                critique = cleaned
            case "concepts":
                // Parse comma-separated concepts
                concepts = cleaned
                    .components(separatedBy: ",")
                    .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                    .map { $0.replacingOccurrences(of: "#", with: "") }
                    .filter { !$0.isEmpty }
            case "explore":
                exploreNext = cleaned
            default:
                break
            }
        }
        
        // Validate required fields
        guard !fiveWs.isEmpty, !soWhat.isEmpty, !critique.isEmpty else {
            throw AppError.parsingError("Missing required analysis sections")
        }
        
        // Estimate tokens and cost (rough approximation)
        let totalChars = response.count
        let estimatedTokens = totalChars / 4 // Rough estimate: 1 token ≈ 4 chars
        let inputCost = 0.003 / 1000 // $0.003 per 1k input tokens
        let outputCost = 0.015 / 1000 // $0.015 per 1k output tokens
        let estimatedCost = Double(estimatedTokens) * outputCost
        
        Logger.log("Parsed analysis successfully. Tokens: ~\(estimatedTokens), Cost: ~$\(String(format: "%.4f", estimatedCost))", level: .info)
        
        return AnalysisResult(
            fiveWs: fiveWs,
            soWhat: soWhat,
            critique: critique,
            concepts: concepts,
            exploreNext: exploreNext,
            tokensUsed: estimatedTokens,
            cost: estimatedCost
        )
    }
}

// MARK: - Weekly Digest

extension AIService {
    struct DigestTheme {
        let title: String
        let description: String
        let relatedItemIds: [UUID]
    }
    
    struct DigestResult {
        let themes: [DigestTheme]
        let contradictions: [(item1: UUID, item2: UUID, description: String)]
        let weekStart: Date
        let weekEnd: Date
    }
    
    /// Generate weekly digest from saved items
    func generateWeeklyDigest(items: [SavedItem]) async throws -> DigestResult {
        Logger.log("Generating weekly digest for \(items.count) items", level: .info)
        
        guard items.count >= 3 else {
            throw AppError.invalidInput("Need at least 3 items for digest")
        }
        
        // Prepare summary of items
        let itemsSummary = items.enumerated().map { index, item in
            """
            Item \(index + 1):
            Title: \(item.title)
            Concepts: \(item.concepts.joined(separator: ", "))
            Summary: \(item.soWhat ?? item.fiveWs ?? "No summary available")
            """
        }.joined(separator: "\n\n")
        
        let prompt = """
        \(Constants.Prompts.weeklyDigestPrompt)
        
        Saved Items:
        \(itemsSummary)
        
        Provide your analysis in this format:
        
        THEMES:
        Theme 1: [Title]
        [Description]
        Items: [1, 3, 5]
        
        Theme 2: [Title]
        [Description]
        Items: [2, 4]
        
        CONTRADICTIONS:
        Item 1 vs Item 3: [Description of contradiction]
        """
        
        let response = try await callClaudeAPI(prompt: prompt)
        
        // Parse themes and contradictions (simplified parsing)
        let themes = parseThemes(from: response, items: items)
        let contradictions = parseContradictions(from: response, items: items)
        
        let calendar = Calendar.current
        let weekEnd = Date()
        let weekStart = calendar.date(byAdding: .day, value: -7, to: weekEnd) ?? weekEnd
        
        return DigestResult(
            themes: themes,
            contradictions: contradictions,
            weekStart: weekStart,
            weekEnd: weekEnd
        )
    }
    
    private func parseThemes(from response: String, items: [SavedItem]) -> [DigestTheme] {
        // Simplified parsing - in production, use more robust parsing
        var themes: [DigestTheme] = []
        
        // This is a placeholder implementation
        // In production, implement proper regex/parsing logic
        
        return themes
    }
    
    private func parseContradictions(from response: String, items: [SavedItem]) -> [(UUID, UUID, String)] {
        // Simplified parsing - in production, use more robust parsing
        return []
    }
}
