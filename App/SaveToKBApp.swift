//
//  SaveToKBApp.swift
//  SaveToKB
//
//  Created: 2026-02-11
//

import SwiftUI
import SwiftData

@main
struct SaveToKBApp: App {
    
    // MARK: - SwiftData Container
    
    let container: ModelContainer
    
    init() {
        do {
            let schema = Schema([SavedItem.self])
            let configuration = ModelConfiguration(
                schema: schema,
                isStoredInMemoryOnly: false,
                allowsSave: true,
                groupContainer: .identifier(Constants.App.appGroupIdentifier)
            )
            container = try ModelContainer(for: schema, configurations: [configuration])
            
            Logger.log("SwiftData container initialized successfully", level: .info)
        } catch {
            fatalError("Failed to initialize ModelContainer: \(error)")
        }
    }
    
    // MARK: - Scene
    
    var body: some Scene {
        WindowGroup {
            ContentView()
                .modelContainer(container)
                .onAppear {
                    setupApp()
                }
        }
    }
    
    // MARK: - App Setup
    
    private func setupApp() {
        Logger.log("SaveToKB launched", level: .info)
        
        // Configure appearance
        configureAppearance()
        
        // Request notification permissions
        requestNotificationPermissions()
        
        // Setup background tasks
        setupBackgroundTasks()
    }
    
    private func configureAppearance() {
        // Configure navigation bar appearance
        let appearance = UINavigationBarAppearance()
        appearance.configureWithDefaultBackground()
        UINavigationBar.appearance().standardAppearance = appearance
        UINavigationBar.appearance().scrollEdgeAppearance = appearance
    }
    
    private func requestNotificationPermissions() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { granted, error in
            if granted {
                Logger.log("Notification permissions granted", level: .info)
            } else if let error = error {
                Logger.log("Notification permissions error: \(error.localizedDescription)", level: .error)
            }
        }
    }
    
    private func setupBackgroundTasks() {
        // Register background tasks for processing and sync
        // This would be implemented with BGTaskScheduler in production
        Logger.log("Background tasks configured", level: .info)
    }
}

// MARK: - Content View

struct ContentView: View {
    @Environment(\.modelContext) private var modelContext
    @StateObject private var syncManager: SyncManager
    
    init() {
        // Create a temporary context for initialization
        // The actual context will be injected via environment
        let config = ModelConfiguration(isStoredInMemoryOnly: true)
        let container = try! ModelContainer(for: SavedItem.self, configurations: config)
        let tempContext = container.mainContext
        _syncManager = StateObject(wrappedValue: SyncManager(modelContext: tempContext))
    }
    
    var body: some View {
        TimelineView(modelContext: modelContext, syncManager: actualSyncManager)
            .onAppear {
                Task {
                    // Process any items shared via ShareExtension
                    await actualSyncManager.processSharedItems()
                    
                    // Start background sync
                    actualSyncManager.startBackgroundSync()
                }
            }
    }
    
    private var actualSyncManager: SyncManager {
        // Create the actual sync manager with the environment's model context
        SyncManager(modelContext: modelContext)
    }
}

// MARK: - UserNotification Center Delegate

class NotificationDelegate: NSObject, UNUserNotificationCenterDelegate {
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        // Show notification even when app is in foreground
        completionHandler([.banner, .sound])
    }
    
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        // Handle notification tap
        let identifier = response.notification.request.identifier
        Logger.log("Notification tapped: \(identifier)", level: .info)
        
        // Could navigate to specific item here
        
        completionHandler()
    }
}

// MARK: - App Lifecycle

extension SaveToKBApp {
    private func scheduleWeeklyDigest() {
        guard UserDefaults.standard.bool(forKey: Constants.UserDefaultsKeys.weeklyDigestEnabled) else {
            return
        }
        
        let content = UNMutableNotificationContent()
        content.title = "Weekly Digest Ready"
        content.body = "Your knowledge insights for this week are ready to review"
        content.sound = .default
        
        // Schedule for Sunday at 8 AM
        var dateComponents = DateComponents()
        dateComponents.weekday = 1 // Sunday
        dateComponents.hour = 8
        
        let trigger = UNCalendarNotificationTrigger(dateMatching: dateComponents, repeats: true)
        let request = UNNotificationRequest(
            identifier: Constants.Notifications.weeklyDigest,
            content: content,
            trigger: trigger
        )
        
        UNUserNotificationCenter.current().add(request) { error in
            if let error = error {
                Logger.log("Failed to schedule digest: \(error.localizedDescription)", level: .error)
            }
        }
    }
}
