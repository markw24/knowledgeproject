//
//  OCRService.swift
//  SaveToKB
//
//  Created: 2026-02-11
//

import Foundation
import Vision
import UIKit

/// Service for extracting text from images using Apple's Vision framework
class OCRService {
    
    // MARK: - Singleton
    
    static let shared = OCRService()
    
    private init() {}
    
    // MARK: - OCR Result
    
    struct OCRResult {
        let text: String
        let confidence: Float
        let recognizedLanguages: [String]
    }
    
    // MARK: - Public Methods
    
    /// Extract text from an image using Vision framework
    func extractText(from image: UIImage) async throws -> OCRResult {
        Logger.log("Starting OCR extraction", level: .info)
        
        guard let cgImage = image.cgImage else {
            throw AppError.invalidInput("Could not convert UIImage to CGImage")
        }
        
        return try await withCheckedThrowingContinuation { continuation in
            let request = VNRecognizeTextRequest { request, error in
                if let error = error {
                    Logger.log("OCR failed: \(error.localizedDescription)", level: .error)
                    continuation.resume(throwing: AppError.apiError("OCR failed: \(error.localizedDescription)"))
                    return
                }
                
                guard let observations = request.results as? [VNRecognizedTextObservation] else {
                    continuation.resume(throwing: AppError.parsingError("No text found in image"))
                    return
                }
                
                var extractedText = ""
                var totalConfidence: Float = 0
                var recognizedLanguages = Set<String>()
                
                for observation in observations {
                    guard let topCandidate = observation.topCandidates(1).first else { continue }
                    extractedText += topCandidate.string + "\n"
                    totalConfidence += topCandidate.confidence
                    
                    // Track recognized languages (if available)
                    // Note: Language detection may require additional configuration
                }
                
                let avgConfidence = observations.isEmpty ? 0 : totalConfidence / Float(observations.count)
                
                let result = OCRResult(
                    text: extractedText.trimmingCharacters(in: .whitespacesAndNewlines),
                    confidence: avgConfidence,
                    recognizedLanguages: Array(recognizedLanguages)
                )
                
                Logger.log("OCR completed. Confidence: \(String(format: "%.2f", avgConfidence))", level: .info)
                continuation.resume(returning: result)
            }
            
            // Configure request for best accuracy
            request.recognitionLevel = .accurate
            request.usesLanguageCorrection = true
            request.recognitionLanguages = ["en-US"] // Can be expanded for multi-language support
            
            let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
            
            do {
                try handler.perform([request])
            } catch {
                Logger.log("OCR request failed: \(error.localizedDescription)", level: .error)
                continuation.resume(throwing: AppError.apiError("OCR request failed: \(error.localizedDescription)"))
            }
        }
    }
    
    /// Extract text from image data
    func extractText(from imageData: Data) async throws -> OCRResult {
        guard let image = UIImage(data: imageData) else {
            throw AppError.invalidInput("Could not create image from data")
        }
        return try await extractText(from: image)
    }
    
    /// Extract text from image URL
    func extractText(from imageURL: URL) async throws -> OCRResult {
        let (data, _) = try await URLSession.shared.data(from: imageURL)
        return try await extractText(from: data)
    }
    
    // MARK: - Validation
    
    /// Check if extracted text is sufficient quality
    func isValidExtraction(_ result: OCRResult) -> Bool {
        // Minimum requirements
        let minTextLength = 50
        let minConfidence: Float = 0.5
        
        return result.text.count >= minTextLength && result.confidence >= minConfidence
    }
    
    /// Attempt to detect if image contains meaningful text content
    func containsText(in image: UIImage) async throws -> Bool {
        let result = try await extractText(from: image)
        return !result.text.isEmpty && result.confidence > 0.3
    }
}

// MARK: - Screenshot Detection

extension OCRService {
    /// Detect if image is likely a screenshot vs photo
    func isLikelyScreenshot(_ image: UIImage) -> Bool {
        // Basic heuristic: screenshots often have specific aspect ratios
        // and higher text density
        let aspectRatio = image.size.width / image.size.height
        
        // Common phone aspect ratios
        let phoneAspectRatios: [CGFloat] = [
            16.0/9.0,  // Standard
            19.5/9.0,  // iPhone X/11/12
            20.0/9.0,  // Some Android
            2.16       // iPhone 13/14
        ]
        
        // Check if aspect ratio matches common phone dimensions
        for ratio in phoneAspectRatios {
            if abs(aspectRatio - ratio) < 0.1 || abs(aspectRatio - 1/ratio) < 0.1 {
                return true
            }
        }
        
        return false
    }
}

// MARK: - Post-Processing

extension OCRService {
    /// Clean up extracted text
    func cleanExtractedText(_ text: String) -> String {
        var cleaned = text
        
        // Remove excessive whitespace
        cleaned = cleaned.replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
        
        // Fix common OCR errors
        cleaned = cleaned.replacingOccurrences(of: "\\|", with: "I", options: .regularExpression)
        cleaned = cleaned.replacingOccurrences(of: "0(?=[a-zA-Z])", with: "O", options: .regularExpression)
        
        // Ensure proper sentence spacing
        cleaned = cleaned.replacingOccurrences(of: "\\.([A-Z])", with: ". $1", options: .regularExpression)
        
        return cleaned.trimmingCharacters(in: .whitespacesAndNewlines)
    }
    
    /// Extract title from screenshot (usually first prominent text)
    func extractTitle(from text: String) -> String? {
        let lines = text.components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        
        // First non-empty line is likely the title
        guard let firstLine = lines.first else { return nil }
        
        // Limit title length
        let maxTitleLength = 100
        if firstLine.count > maxTitleLength {
            return String(firstLine.prefix(maxTitleLength))
        }
        
        return firstLine
    }
}
