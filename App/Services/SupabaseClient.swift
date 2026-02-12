//
//  SupabaseClient.swift
//  SaveToKB
//
//  Created: 2026-02-11
//

import Foundation

/// Client for interacting with Supabase backend
class SupabaseClient {
    
    // MARK: - Singleton
    
    static let shared = SupabaseClient()
    
    private let baseURL: String
    private let anonKey: String
    private var authToken: String?
    
    private init() {
        self.baseURL = Constants.API.supabaseURL
        self.anonKey = Constants.API.supabaseAnonKey
    }
    
    // MARK: - Authentication
    
    func setAuthToken(_ token: String) {
        self.authToken = token
    }
    
    func clearAuthToken() {
        self.authToken = nil
    }
    
    // MARK: - Saved Items
    
    /// Upload or update a saved item
    func upsertItem(_ item: SavedItem) async throws {
        Logger.log("Upserting item: \(item.title)", level: .info)
        
        let url = URL(string: "\(baseURL)/rest/v1/saved_items")!
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("Bearer \(authToken ?? anonKey)", forHTTPHeaderField: "Authorization")
        request.setValue(anonKey, forHTTPHeaderField: "apikey")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("return=minimal", forHTTPHeaderField: "Prefer")
        
        let body: [String: Any?] = [
            "id": item.id.uuidString,
            "timestamp": ISO8601DateFormatter().string(from: item.timestamp),
            "source_url": item.sourceURL,
            "source_type": item.sourceType.rawValue,
            "raw_text": item.rawText,
            "title": item.title,
            "five_ws": item.fiveWs,
            "so_what": item.soWhat,
            "critique": item.critique,
            "concepts": item.concepts,
            "explore_next": item.exploreNext,
            "embedding": item.embedding,
            "user_notes": item.userNotes,
            "is_starred": item.isStarred,
            "processing_status": item.processingStatus.rawValue,
            "full_text_expires_at": ISO8601DateFormatter().string(from: item.fullTextExpiresAt),
            "updated_at": ISO8601DateFormatter().string(from: item.updatedAt)
        ]
        
        request.httpBody = try JSONSerialization.data(withJSONObject: body.compactMapValues { $0 })
        
        let (_, response) = try await URLSession.shared.data(for: request)
        
        guard let httpResponse = response as? HTTPURLResponse else {
            throw AppError.apiError("Invalid response")
        }
        
        guard (200...299).contains(httpResponse.statusCode) else {
            throw AppError.apiError("Supabase error: \(httpResponse.statusCode)")
        }
        
        Logger.log("Item upserted successfully", level: .info)
    }
    
    /// Fetch updates since last sync
    func fetchUpdates(since date: Date) async throws -> [[String: Any]] {
        Logger.log("Fetching updates since \(date)", level: .info)
        
        let dateString = ISO8601DateFormatter().string(from: date)
        let url = URL(string: "\(baseURL)/rest/v1/saved_items?updated_at=gt.\(dateString)&order=updated_at.desc")!
        
        var request = URLRequest(url: url)
        request.setValue("Bearer \(authToken ?? anonKey)", forHTTPHeaderField: "Authorization")
        request.setValue(anonKey, forHTTPHeaderField: "apikey")
        
        let (data, response) = try await URLSession.shared.data(for: request)
        
        guard let httpResponse = response as? HTTPURLResponse else {
            throw AppError.apiError("Invalid response")
        }
        
        guard httpResponse.statusCode == 200 else {
            throw AppError.apiError("Supabase error: \(httpResponse.statusCode)")
        }
        
        guard let json = try JSONSerialization.jsonObject(with: data) as? [[String: Any]] else {
            throw AppError.parsingError("Could not parse response")
        }
        
        Logger.log("Fetched \(json.count) updates", level: .info)
        return json
    }
    
    /// Delete an item
    func deleteItem(id: UUID) async throws {
        Logger.log("Deleting item: \(id)", level: .info)
        
        let url = URL(string: "\(baseURL)/rest/v1/saved_items?id=eq.\(id.uuidString)")!
        var request = URLRequest(url: url)
        request.httpMethod = "DELETE"
        request.setValue("Bearer \(authToken ?? anonKey)", forHTTPHeaderField: "Authorization")
        request.setValue(anonKey, forHTTPHeaderField: "apikey")
        
        let (_, response) = try await URLSession.shared.data(for: request)
        
        guard let httpResponse = response as? HTTPURLResponse else {
            throw AppError.apiError("Invalid response")
        }
        
        guard (200...299).contains(httpResponse.statusCode) else {
            throw AppError.apiError("Delete failed: \(httpResponse.statusCode)")
        }
        
        Logger.log("Item deleted successfully", level: .info)
    }
    
    // MARK: - Semantic Search
    
    struct SearchResult: Codable {
        let id: UUID
        let title: String
        let timestamp: Date
        let similarity: Float
    }
    
    /// Perform semantic search using embeddings
    func semanticSearch(queryEmbedding: [Float], limit: Int = 20) async throws -> [SearchResult] {
        Logger.log("Performing semantic search", level: .info)
        
        // This requires a PostgreSQL function with pgvector
        // Example SQL function:
        // CREATE FUNCTION match_items(query_embedding vector(1536), match_count int)
        // RETURNS TABLE (id uuid, title text, timestamp timestamptz, similarity float)
        // LANGUAGE plpgsql AS $$
        // BEGIN
        //   RETURN QUERY
        //   SELECT saved_items.id, saved_items.title, saved_items.timestamp,
        //          1 - (saved_items.embedding <=> query_embedding) as similarity
        //   FROM saved_items
        //   WHERE saved_items.embedding IS NOT NULL
        //   ORDER BY saved_items.embedding <=> query_embedding
        //   LIMIT match_count;
        // END; $$;
        
        let url = URL(string: "\(baseURL)/rest/v1/rpc/match_items")!
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("Bearer \(authToken ?? anonKey)", forHTTPHeaderField: "Authorization")
        request.setValue(anonKey, forHTTPHeaderField: "apikey")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        
        let body: [String: Any] = [
            "query_embedding": queryEmbedding,
            "match_count": limit
        ]
        
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        
        let (data, response) = try await URLSession.shared.data(for: request)
        
        guard let httpResponse = response as? HTTPURLResponse else {
            throw AppError.apiError("Invalid response")
        }
        
        guard httpResponse.statusCode == 200 else {
            let errorMessage = String(data: data, encoding: .utf8) ?? "Unknown error"
            throw AppError.apiError("Search failed (\(httpResponse.statusCode)): \(errorMessage)")
        }
        
        // Parse results
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let results = try decoder.decode([SearchResult].self, from: data)
        
        Logger.log("Search returned \(results.count) results", level: .info)
        return results
    }
    
    // MARK: - Content Scraping
    
    /// Scrape URL content using Jina AI Reader API
    func scrapeURL(_ urlString: String) async throws -> String {
        Logger.log("Scraping URL: \(urlString)", level: .info)
        
        // Encode URL for Jina AI
        guard let encodedURL = urlString.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) else {
            throw AppError.invalidInput("Invalid URL")
        }
        
        let jinaURL = URL(string: "\(Constants.API.jinaReaderBaseURL)/\(encodedURL)")!
        var request = URLRequest(url: jinaURL)
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        
        let (data, response) = try await URLSession.shared.data(for: request)
        
        guard let httpResponse = response as? HTTPURLResponse else {
            throw AppError.apiError("Invalid response")
        }
        
        guard httpResponse.statusCode == 200 else {
            throw AppError.apiError("Scraping failed: \(httpResponse.statusCode)")
        }
        
        guard let content = String(data: data, encoding: .utf8) else {
            throw AppError.parsingError("Could not decode content")
        }
        
        Logger.log("URL scraped successfully. Content length: \(content.count)", level: .info)
        return content
    }
    
    /// Extract metadata from URL
    func extractMetadata(from urlString: String) async throws -> (title: String?, author: String?) {
        // Basic metadata extraction - in production, use a proper HTML parser
        let content = try await scrapeURL(urlString)
        
        // Extract title (look for # heading in markdown or parse HTML)
        var title: String?
        let lines = content.components(separatedBy: .newlines)
        for line in lines {
            if line.hasPrefix("# ") {
                title = String(line.dropFirst(2)).trimmingCharacters(in: .whitespaces)
                break
            }
        }
        
        return (title, nil)
    }
}

// MARK: - Response Parsing

extension SupabaseClient {
    /// Parse Supabase item JSON to SavedItem (helper for sync)
    func parseSavedItem(from json: [String: Any]) throws -> SavedItem {
        guard let idString = json["id"] as? String,
              let id = UUID(uuidString: idString),
              let timestampString = json["timestamp"] as? String,
              let timestamp = ISO8601DateFormatter().date(from: timestampString),
              let sourceTypeString = json["source_type"] as? String,
              let sourceType = SourceType(rawValue: sourceTypeString),
              let rawText = json["raw_text"] as? String,
              let title = json["title"] as? String else {
            throw AppError.parsingError("Missing required fields in saved item")
        }
        
        let item = SavedItem(
            id: id,
            timestamp: timestamp,
            sourceURL: json["source_url"] as? String,
            sourceType: sourceType,
            rawText: rawText,
            title: title,
            fiveWs: json["five_ws"] as? String,
            soWhat: json["so_what"] as? String,
            critique: json["critique"] as? String,
            concepts: json["concepts"] as? [String] ?? [],
            exploreNext: json["explore_next"] as? String,
            embedding: json["embedding"] as? [Float],
            userNotes: json["user_notes"] as? String,
            isStarred: json["is_starred"] as? Bool ?? false,
            processingStatus: ProcessingStatus(rawValue: json["processing_status"] as? String ?? "pending") ?? .pending
        )
        
        return item
    }
}
