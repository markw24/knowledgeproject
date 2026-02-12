//
//  ShareViewController.swift
//  SaveToKB ShareExtension
//
//  Created: 2026-02-11
//

import UIKit
import SwiftUI
import SwiftData
import UniformTypeIdentifiers

class ShareViewController: UIViewController {
    
    private var container: ModelContainer?
    private var modelContext: ModelContext?
    
    override func viewDidLoad() {
        super.viewDidLoad()
        
        setupSwiftData()
        processSharedContent()
    }
    
    // MARK: - SwiftData Setup
    
    private func setupSwiftData() {
        do {
            let schema = Schema([SavedItem.self])
            let configuration = ModelConfiguration(
                schema: schema,
                isStoredInMemoryOnly: false,
                allowsSave: true,
                groupContainer: .identifier(Constants.App.appGroupIdentifier)
            )
            container = try ModelContainer(for: schema, configurations: [configuration])
            modelContext = container?.mainContext
            
            Logger.log("ShareExtension: SwiftData initialized", level: .info)
        } catch {
            Logger.log("ShareExtension: Failed to initialize SwiftData: \(error)", level: .error)
            showError("Failed to initialize storage")
        }
    }
    
    // MARK: - Process Shared Content
    
    private func processSharedContent() {
        guard let extensionItem = extensionContext?.inputItems.first as? NSExtensionItem else {
            Logger.log("ShareExtension: No input items", level: .error)
            closeExtension()
            return
        }
        
        guard let attachments = extensionItem.attachments else {
            Logger.log("ShareExtension: No attachments", level: .error)
            closeExtension()
            return
        }
        
        // Process first attachment
        processAttachment(attachments[0])
    }
    
    private func processAttachment(_ attachment: NSItemProvider) {
        // Check for URL (highest priority)
        if attachment.hasItemConformingToTypeIdentifier(UTType.url.identifier) {
            processURL(attachment)
        }
        // Check for image (screenshot)
        else if attachment.hasItemConformingToTypeIdentifier(UTType.image.identifier) {
            processImage(attachment)
        }
        // Check for text
        else if attachment.hasItemConformingToTypeIdentifier(UTType.text.identifier) {
            processText(attachment)
        }
        else {
            showError("Unsupported content type")
        }
    }
    
    // MARK: - Process URL
    
    private func processURL(_ provider: NSItemProvider) {
        provider.loadItem(forTypeIdentifier: UTType.url.identifier, options: nil) { [weak self] (item, error) in
            if let error = error {
                Logger.log("ShareExtension: URL loading error: \(error)", level: .error)
                self?.showError("Failed to load URL")
                return
            }
            
            guard let url = item as? URL else {
                self?.showError("Invalid URL")
                return
            }
            
            DispatchQueue.main.async {
                self?.saveURL(url)
            }
        }
    }
    
    private func saveURL(_ url: URL) {
        guard let context = modelContext else {
            showError("Storage not available")
            return
        }
        
        // Extract title from URL (will be improved by backend scraping)
        let title = url.host?.replacingOccurrences(of: "www.", with: "") ?? "Web Page"
        
        let item = SavedItem(
            sourceURL: url.absoluteString,
            sourceType: .url,
            rawText: "Content will be scraped...",
            title: title,
            processingStatus: .pending
        )
        
        context.insert(item)
        
        do {
            try context.save()
            Logger.log("ShareExtension: URL saved - \(title)", level: .info)
            
            // Add to shared processing queue
            addToProcessingQueue(itemId: item.id)
            
            showSuccess(title: title)
        } catch {
            Logger.log("ShareExtension: Save failed: \(error)", level: .error)
            showError("Failed to save")
        }
    }
    
    // MARK: - Process Image
    
    private func processImage(_ provider: NSItemProvider) {
        provider.loadItem(forTypeIdentifier: UTType.image.identifier, options: nil) { [weak self] (item, error) in
            if let error = error {
                Logger.log("ShareExtension: Image loading error: \(error)", level: .error)
                self?.showError("Failed to load image")
                return
            }
            
            var image: UIImage?
            
            if let imageData = item as? Data {
                image = UIImage(data: imageData)
            } else if let url = item as? URL {
                image = UIImage(contentsOfFile: url.path)
            }
            
            guard let image = image else {
                self?.showError("Invalid image")
                return
            }
            
            DispatchQueue.main.async {
                self?.processImageWithOCR(image)
            }
        }
    }
    
    private func processImageWithOCR(_ image: UIImage) {
        Task {
            do {
                let ocrResult = try await OCRService.shared.extractText(from: image)
                
                guard OCRService.shared.isValidExtraction(ocrResult) else {
                    showError("Could not extract text from image")
                    return
                }
                
                let title = OCRService.shared.extractTitle(from: ocrResult.text) ?? "Screenshot"
                let cleanedText = OCRService.shared.cleanExtractedText(ocrResult.text)
                
                await MainActor.run {
                    saveScreenshot(title: title, text: cleanedText)
                }
                
            } catch {
                Logger.log("ShareExtension: OCR failed: \(error)", level: .error)
                showError("Failed to extract text")
            }
        }
    }
    
    private func saveScreenshot(title: String, text: String) {
        guard let context = modelContext else {
            showError("Storage not available")
            return
        }
        
        let item = SavedItem(
            sourceType: .screenshot,
            rawText: text,
            title: title,
            processingStatus: .pending
        )
        
        context.insert(item)
        
        do {
            try context.save()
            Logger.log("ShareExtension: Screenshot saved - \(title)", level: .info)
            
            addToProcessingQueue(itemId: item.id)
            showSuccess(title: title)
        } catch {
            Logger.log("ShareExtension: Save failed: \(error)", level: .error)
            showError("Failed to save")
        }
    }
    
    // MARK: - Process Text
    
    private func processText(_ provider: NSItemProvider) {
        provider.loadItem(forTypeIdentifier: UTType.text.identifier, options: nil) { [weak self] (item, error) in
            if let error = error {
                Logger.log("ShareExtension: Text loading error: \(error)", level: .error)
                self?.showError("Failed to load text")
                return
            }
            
            guard let text = item as? String else {
                self?.showError("Invalid text")
                return
            }
            
            DispatchQueue.main.async {
                self?.saveText(text)
            }
        }
    }
    
    private func saveText(_ text: String) {
        guard let context = modelContext else {
            showError("Storage not available")
            return
        }
        
        let title = text.components(separatedBy: .newlines)
            .first?
            .trimmingCharacters(in: .whitespaces)
            .prefix(100) ?? "Manual Entry"
        
        let item = SavedItem(
            sourceType: .manual,
            rawText: text,
            title: String(title),
            processingStatus: .pending
        )
        
        context.insert(item)
        
        do {
            try context.save()
            Logger.log("ShareExtension: Text saved - \(title)", level: .info)
            
            addToProcessingQueue(itemId: item.id)
            showSuccess(title: String(title))
        } catch {
            Logger.log("ShareExtension: Save failed: \(error)", level: .error)
            showError("Failed to save")
        }
    }
    
    // MARK: - Processing Queue
    
    private func addToProcessingQueue(itemId: UUID) {
        guard let groupDefaults = UserDefaults.appGroup else {
            Logger.log("ShareExtension: Could not access app group", level: .error)
            return
        }
        
        var queue = groupDefaults.array(forKey: "sharedItems") as? [String] ?? []
        queue.append(itemId.uuidString)
        groupDefaults.set(queue, forKey: "sharedItems")
        
        Logger.log("ShareExtension: Added to processing queue", level: .info)
    }
    
    // MARK: - UI Feedback
    
    private func showSuccess(title: String) {
        let hostingController = UIHostingController(
            rootView: SuccessView(title: title)
        )
        
        hostingController.view.backgroundColor = .clear
        addChild(hostingController)
        view.addSubview(hostingController.view)
        hostingController.view.frame = view.bounds
        hostingController.didMove(toParent: self)
        
        // Auto-dismiss after 1.5 seconds
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { [weak self] in
            self?.closeExtension()
        }
    }
    
    private func showError(_ message: String) {
        let alert = UIAlertController(
            title: "Error",
            message: message,
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: "OK", style: .default) { [weak self] _ in
            self?.closeExtension()
        })
        present(alert, animated: true)
    }
    
    private func closeExtension() {
        extensionContext?.completeRequest(returningItems: nil, completionHandler: nil)
    }
}

// MARK: - Success View

struct SuccessView: View {
    let title: String
    
    var body: some View {
        ZStack {
            Color.black.opacity(0.3)
                .ignoresSafeArea()
            
            VStack(spacing: 16) {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 60))
                    .foregroundColor(.green)
                
                Text("Saved successfully!")
                    .font(.headline)
                
                Text(title)
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .lineLimit(2)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 40)
                
                Text("Processing in background")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            .padding(32)
            .background(
                RoundedRectangle(cornerRadius: 20)
                    .fill(Color(.systemBackground))
                    .shadow(radius: 20)
            )
            .padding(40)
        }
    }
}
