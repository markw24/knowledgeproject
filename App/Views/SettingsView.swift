//
//  SettingsView.swift
//  SaveToKB
//
//  Created: 2026-02-11
//

import SwiftUI
import SwiftData

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage(Constants.UserDefaultsKeys.weeklyDigestEnabled) private var digestEnabled = true
    @AppStorage(Constants.UserDefaultsKeys.notificationsEnabled) private var notificationsEnabled = true
    
    @State private var showingExportOptions = false
    @State private var showingAbout = false
    @State private var exportData: Data?
    
    var body: some View {
        NavigationStack {
            List {
                // General Section
                Section("General") {
                    NavigationLink {
                        NotificationSettingsView()
                    } label: {
                        Label("Notifications", systemImage: "bell")
                    }
                    
                    NavigationLink {
                        StorageSettingsView()
                    } label: {
                        Label("Storage", systemImage: "internaldrive")
                    }
                    
                    NavigationLink {
                        PrivacySettingsView()
                    } label: {
                        Label("Privacy", systemImage: "hand.raised")
                    }
                }
                
                // Knowledge Base Section
                Section("Knowledge Base") {
                    Button {
                        showingExportOptions = true
                    } label: {
                        Label("Export All Data", systemImage: "square.and.arrow.up")
                    }
                    
                    NavigationLink {
                        ManageTagsView()
                    } label: {
                        Label("Manage Tags", systemImage: "tag")
                    }
                    
                    NavigationLink {
                        ProcessingQueueView()
                    } label: {
                        Label("Processing Queue", systemImage: "list.bullet")
                    }
                }
                
                // Advanced Section
                Section("Advanced") {
                    NavigationLink {
                        BetaFeaturesView()
                    } label: {
                        Label("Beta Features", systemImage: "flask")
                    }
                    
                    Button {
                        showingAbout = true
                    } label: {
                        Label("About", systemImage: "info.circle")
                    }
                }
                
                // Sign Out
                Section {
                    Button(role: .destructive) {
                        // Sign out logic
                    } label: {
                        HStack {
                            Spacer()
                            Text("Sign Out")
                            Spacer()
                        }
                    }
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
            .confirmationDialog("Export Data", isPresented: $showingExportOptions) {
                Button("Export as JSON") {
                    exportAsJSON()
                }
                Button("Export as Markdown") {
                    exportAsMarkdown()
                }
                Button("Cancel", role: .cancel) {}
            }
            .sheet(isPresented: $showingAbout) {
                AboutView()
            }
        }
    }
    
    // MARK: - Export Functions
    
    private func exportAsJSON() {
        // Implementation would use SyncManager.exportAllData()
        Logger.log("Export as JSON", level: .info)
    }
    
    private func exportAsMarkdown() {
        // Implementation would use SyncManager.exportAsMarkdown()
        Logger.log("Export as Markdown", level: .info)
    }
}

// MARK: - Notification Settings

struct NotificationSettingsView: View {
    @AppStorage(Constants.UserDefaultsKeys.notificationsEnabled) private var notificationsEnabled = true
    @AppStorage(Constants.UserDefaultsKeys.weeklyDigestEnabled) private var digestEnabled = true
    
    var body: some View {
        List {
            Toggle("Enable Notifications", isOn: $notificationsEnabled)
            
            Section("Weekly Digest") {
                Toggle("Weekly Digest", isOn: $digestEnabled)
                
                if digestEnabled {
                    Picker("Day", selection: .constant(0)) {
                        Text("Sunday").tag(0)
                        Text("Monday").tag(1)
                    }
                    
                    DatePicker("Time", selection: .constant(Date()), displayedComponents: .hourAndMinute)
                }
            }
        }
        .navigationTitle("Notifications")
    }
}

// MARK: - Storage Settings

struct StorageSettingsView: View {
    @State private var storageUsed: String = "Calculating..."
    
    var body: some View {
        List {
            Section {
                HStack {
                    Text("Storage Used")
                    Spacer()
                    Text(storageUsed)
                        .foregroundColor(.secondary)
                }
            }
            
            Section("Data Retention") {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Full Text Retention")
                        .font(.headline)
                    
                    Text("Original content is kept for 30 days. After that, only the AI analysis is preserved.")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            
            Section {
                Button("Clear Expired Content") {
                    // Implementation
                }
                
                Button(role: .destructive) {
                    // Implementation
                } label: {
                    Text("Clear All Data")
                }
            }
        }
        .navigationTitle("Storage")
        .onAppear {
            calculateStorage()
        }
    }
    
    private func calculateStorage() {
        // Calculate actual storage usage
        storageUsed = "15.2 MB"
    }
}

// MARK: - Privacy Settings

struct PrivacySettingsView: View {
    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 12) {
                    Text("AI Processing")
                        .font(.headline)
                    
                    Text("Your saved content is sent to:")
                        .font(.subheadline)
                    
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundColor(.green)
                            Text("Anthropic (Claude AI) for analysis")
                                .font(.caption)
                        }
                        
                        HStack {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundColor(.green)
                            Text("OpenAI for semantic search embeddings")
                                .font(.caption)
                        }
                    }
                    
                    Text("Data is encrypted in transit. No third-party analytics are used.")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            
            Section {
                Link("Privacy Policy", destination: URL(string: "https://example.com/privacy")!)
                Link("Terms of Service", destination: URL(string: "https://example.com/terms")!)
            }
        }
        .navigationTitle("Privacy")
    }
}

// MARK: - Manage Tags

struct ManageTagsView: View {
    @Query private var items: [SavedItem]
    
    var allConcepts: [(String, Int)] {
        let concepts = items.flatMap { $0.concepts }
        let counts = Dictionary(grouping: concepts, by: { $0 })
            .mapValues { $0.count }
        return counts.sorted { $0.value > $1.value }
    }
    
    var body: some View {
        List {
            ForEach(allConcepts, id: \.0) { concept, count in
                HStack {
                    Text(concept)
                    Spacer()
                    Text("\(count)")
                        .foregroundColor(.secondary)
                        .font(.caption)
                }
            }
        }
        .navigationTitle("Manage Tags")
    }
}

// MARK: - Processing Queue

struct ProcessingQueueView: View {
    @Query(filter: #Predicate<SavedItem> { $0.processingStatus == .pending || $0.processingStatus == .processing || $0.processingStatus == .failed })
    private var queuedItems: [SavedItem]
    
    var body: some View {
        List {
            if queuedItems.isEmpty {
                ContentUnavailableView(
                    "No Items in Queue",
                    systemImage: "checkmark.circle",
                    description: Text("All items have been processed")
                )
            } else {
                ForEach(queuedItems) { item in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(item.title)
                            .font(.headline)
                        
                        HStack {
                            Image(systemName: item.processingStatus.icon)
                            Text(item.processingStatus.displayText)
                        }
                        .font(.caption)
                        .foregroundColor(.secondary)
                    }
                }
            }
        }
        .navigationTitle("Processing Queue")
    }
}

// MARK: - Beta Features

struct BetaFeaturesView: View {
    var body: some View {
        List {
            Section {
                Text("No beta features available at this time.")
                    .foregroundColor(.secondary)
            }
        }
        .navigationTitle("Beta Features")
    }
}

// MARK: - About

struct AboutView: View {
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    // App Icon
                    Image(systemName: "brain")
                        .font(.system(size: 80))
                        .foregroundColor(Constants.UI.accentColor)
                    
                    // App Name & Version
                    VStack(spacing: 8) {
                        Text(Constants.App.name)
                            .font(.title)
                            .fontWeight(.bold)
                        
                        Text("Version 1.0.0")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                    
                    // Description
                    Text("Your personal intelligence partner. Transform read-it-later chaos into a reflective knowledge base.")
                        .font(.body)
                        .multilineTextAlignment(.center)
                        .foregroundColor(.secondary)
                        .padding(.horizontal, 40)
                    
                    Divider()
                        .padding(.horizontal, 40)
                    
                    // Links
                    VStack(spacing: 16) {
                        Link("Website", destination: URL(string: "https://example.com")!)
                        Link("Support", destination: URL(string: "https://example.com/support")!)
                        Link("Twitter", destination: URL(string: "https://twitter.com/savetokb")!)
                    }
                    .font(.body)
                    
                    Spacer()
                }
                .padding(.top, 40)
            }
            .background(Color(.systemGroupedBackground))
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}

// MARK: - Preview

#Preview {
    SettingsView()
}
