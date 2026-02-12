# Architecture Documentation

## Overview

Save to KB follows a modern iOS architecture combining SwiftUI, SwiftData, and a cloud-sync backend.

## Architecture Principles

1. **Local-First**: All data stored locally in SwiftData, synced to cloud
2. **Async Processing**: Heavy operations (AI, scraping) happen in background
3. **Optimistic Updates**: UI updates immediately, syncs later
4. **Error Resilience**: Retry logic with exponential backoff
5. **Memory Efficiency**: Respect iOS memory limits, especially in extensions

## Component Layers

### 1. Presentation Layer (Views)

**Purpose**: Display data and handle user interactions

**Components**:
- `TimelineView`: Main feed of saved items
- `DetailView`: Full analysis display
- `SearchView`: Semantic search interface
- `DigestView`: Weekly insights
- `SettingsView`: Configuration

**Pattern**: SwiftUI MVVM
- Views are pure (no business logic)
- Bind to ViewModels via `@StateObject`
- Use `@Environment` for shared dependencies

### 2. ViewModel Layer

**Purpose**: Manage view state and coordinate services

**Components**:
- `TimelineViewModel`: Filters, sorting, item management
- `SearchViewModel`: Query handling, debouncing
- `DetailViewModel`: Item editing, sharing

**Responsibilities**:
- Fetch data from ModelContext
- Coordinate service calls
- Transform data for views
- Handle user actions

### 3. Service Layer

**Purpose**: Core business logic and external integrations

**Components**:

#### SyncManager
- Orchestrates local ↔ cloud synchronization
- Manages processing queue
- Handles background tasks
- **Pattern**: Singleton with ModelContext injection

#### AIService
- Claude API integration (analysis)
- OpenAI API integration (embeddings)
- Weekly digest generation
- **Pattern**: Stateless singleton

#### OCRService
- Vision framework wrapper
- Image text extraction
- Screenshot detection
- **Pattern**: Stateless singleton

#### SupabaseClient
- REST API calls
- Database queries
- Semantic search (pgvector)
- **Pattern**: Stateless singleton

### 4. Data Layer (Models)

**Purpose**: Define data structures and persistence

**Components**:

#### SavedItem (SwiftData Model)
```swift
@Model
final class SavedItem {
    // Core properties
    var id: UUID
    var title: String
    var rawText: String
    
    // AI Analysis
    var fiveWs: String?
    var soWhat: String?
    var critique: String?
    var concepts: [String]
    
    // Embeddings
    var embedding: [Float]?
    
    // State
    var processingStatus: ProcessingStatus
}
```

**Pattern**: SwiftData for local persistence
- Automatic change tracking
- iCloud sync (optional)
- Shared container for extensions

### 5. Utilities

**Purpose**: Shared helpers and extensions

**Components**:
- `Constants`: App-wide configuration
- `Extensions`: Swift standard library extensions
- `Logger`: Centralized logging

## Data Flow

### Save Flow (Happy Path)

```
1. User shares URL from Safari
   ↓
2. ShareExtension receives URL
   ↓
3. Create SavedItem (status: pending)
   ↓
4. Save to SwiftData (shared container)
   ↓
5. Close ShareExtension (user sees confirmation)
   ↓
6. Main app wakes (next launch or background)
   ↓
7. SyncManager detects pending item
   ↓
8. Upload to Supabase
   ↓
9. Supabase Edge Function:
   - Scrape content (Jina AI)
   - Analyze (Claude)
   - Generate embedding (OpenAI)
   ↓
10. Update Supabase row
   ↓
11. SyncManager pulls updates
   ↓
12. Update local SwiftData
   ↓
13. UI refreshes automatically
```

### Search Flow

```
1. User types query
   ↓
2. SearchViewModel debounces (300ms)
   ↓
3. Generate embedding for query (OpenAI)
   ↓
4. Fetch local items with embeddings
   ↓
5. Calculate cosine similarity
   ↓
6. Sort by similarity score
   ↓
7. Display top 20 results
```

## Concurrency Strategy

### Main Thread
- All UI updates
- SwiftData operations (ModelContext is main-actor bound)
- User interactions

### Background Tasks
- API calls (async/await)
- Image processing (OCR)
- Data serialization

### Sync Strategy
**Local-First with Eventual Consistency**

```swift
// Read: Always from local
let items = try modelContext.fetch(descriptor)

// Write: Local immediately, sync later
modelContext.insert(item)
try modelContext.save()
Task {
    await syncManager.syncPendingItems()
}
```

## Memory Management

### ShareExtension Constraints
- **Limit**: 120MB (iOS enforced)
- **Strategy**:
  - No AI processing in extension
  - Lightweight OCR only
  - Immediate handoff to main app

### Main App
- **Images**: Release after OCR
- **Large Text**: Truncate before API calls
- **Embeddings**: Store as [Float] (4 bytes × 1536 = 6KB per item)

## Error Handling

### Retry Strategy
```swift
func processItem(retryCount: Int = 0) async throws {
    do {
        try await apiCall()
    } catch {
        if retryCount < 3 {
            let delay = [1, 4, 16][retryCount] // Exponential backoff
            try await Task.sleep(for: .seconds(delay))
            try await processItem(retryCount: retryCount + 1)
        } else {
            throw error
        }
    }
}
```

### User-Facing Errors
- Network errors: "Check your connection"
- API errors: "Processing failed. Tap to retry"
- Validation errors: Inline field errors

## Security

### API Keys
- Stored in Constants.swift (development)
- Use .xcconfig for production (not in git)
- Rotate keys periodically

### Data Privacy
- User data encrypted in transit (HTTPS)
- Supabase RLS policies enforce user isolation
- No third-party analytics

### Authentication (Future)
- Supabase Auth (email/OAuth)
- JWT tokens for API calls
- Automatic token refresh

## Performance Optimizations

### Database
- Indexes on frequently queried fields
- Compound index on (user_id, timestamp)
- Vector index (ivfflat) for embeddings

### UI
- LazyVStack for long lists
- Pagination for search results
- Image caching (if added later)

### Network
- Batch operations where possible
- Debounce search queries
- Cancel in-flight requests on navigation

## Testing Strategy

### Unit Tests
- Service layer (mock API responses)
- ViewModel logic
- Utility functions

### Integration Tests
- SwiftData CRUD operations
- Sync flow (mock Supabase)
- OCR accuracy

### UI Tests
- Critical flows (save, view, search)
- ShareExtension activation
- Error states

## Deployment Architecture

```
┌─────────────────────────────────────┐
│           iOS App                    │
│  ┌──────────────┐  ┌──────────────┐│
│  │  Main App    │  │ShareExtension││
│  └──────────────┘  └──────────────┘│
│         ↓                  ↓         │
│  ┌──────────────────────────────┐  │
│  │      SwiftData (Local)       │  │
│  └──────────────────────────────┘  │
└─────────────────────────────────────┘
              ↓ HTTPS
┌─────────────────────────────────────┐
│         Supabase Cloud               │
│  ┌──────────────┐  ┌──────────────┐│
│  │  PostgreSQL  │  │Edge Functions││
│  │  + pgvector  │  │   (Deno)     ││
│  └──────────────┘  └──────────────┘│
└─────────────────────────────────────┘
       ↓                      ↓
┌──────────┐          ┌──────────────┐
│ Jina AI  │          │  Anthropic   │
│ (Scrape) │          │   (Claude)   │
└──────────┘          └──────────────┘
                             ↓
                      ┌──────────────┐
                      │   OpenAI     │
                      │ (Embeddings) │
                      └──────────────┘
```

## Future Architecture Considerations

### Scalability
- CloudKit for iCloud sync
- Background App Refresh for auto-sync
- Push notifications for completed analyses

### Features
- Browser extension (JavaScript → Supabase directly)
- Collaborative collections (shared user_id)
- Plugin system for custom analysis prompts

### Performance
- Local embedding generation (CoreML)
- Caching layer (Redis)
- CDN for static assets

---

## Questions & Design Decisions

### Why SwiftData over Core Data?
- Modern Swift-first API
- Less boilerplate
- Automatic iCloud sync (future)

### Why Supabase over Firebase?
- PostgreSQL (familiar, powerful)
- Open source
- Better pricing for embeddings (pgvector)

### Why Edge Functions over App Server?
- Serverless (no infrastructure)
- Auto-scaling
- Co-located with database

### Why Local-First?
- Instant UI updates
- Offline capability
- Better user experience

---

For implementation details, see individual file comments.
