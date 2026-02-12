# Save to KB - Personal Intelligence Partner

An iPhone-first "read-it-later" app that transforms saved content into a reflective knowledge base using AI analysis. Built for knowledge workers who value critical thinking over link hoarding.

## 🎯 Vision

- **Goal**: Transform read-it-later chaos into actionable insights
- **Target Audience**: Knowledge workers, researchers, and reflective learners
- **Philosophy**: Calm, thoughtful, minimalist design with high-quality AI analysis
- **Economic Model**: Premium positioning at $12-15/month (~$20/month API costs per power user)

## ✨ Features

### Multi-Modal Capture
- **URL Scraping**: Share from Safari or any app → automatic content extraction via Jina AI
- **Screenshot OCR**: Extract text from screenshots using Apple Vision framework
- **Manual Entry**: Paste text from books, newsletters, or paywalled articles

### AI Analysis (Claude 3.5 Sonnet)
Every saved item receives:
1. **The 5Ws**: Context and background
2. **So What?**: Why it matters and broader implications
3. **Critique**: Potential biases, gaps, and questions
4. **Key Concepts**: 3-5 searchable tags
5. **Explore Further**: One concrete next action

### Semantic Search
- Search by concepts, themes, or natural language
- Powered by OpenAI embeddings + pgvector
- Real-time suggestions based on your knowledge base

### Weekly Digest
- Auto-generated every Sunday
- Identifies themes across your saved items
- Surfaces contradictory viewpoints
- Highlights cross-connections

## 📱 Tech Stack

### Frontend (iOS)
- **SwiftUI** + **SwiftData** (iOS 17+)
- **Combine** for reactive state management
- **Vision framework** for OCR
- **ShareExtension** for capture

### Backend
- **Supabase** (PostgreSQL + Auth + Realtime + Edge Functions)
- **pgvector** for semantic search
- **Deno** for Edge Functions

### AI Services
- **Anthropic Claude 3.5 Sonnet**: Content analysis (~$0.012 per save)
- **OpenAI ada-002**: Embeddings for search (~$0.0001 per save)
- **Jina AI Reader**: Web scraping (free tier available)

## 🚀 Getting Started

### Prerequisites
- Xcode 15+ with iOS 17+ SDK
- Supabase account
- API keys for:
  - Anthropic (Claude)
  - OpenAI (Embeddings)
  - Jina AI (optional, has free tier)

### 1. Clone and Setup Project

```bash
cd SaveToKB
```

### 2. Configure API Keys

Edit `App/Utilities/Constants.swift`:

```swift
enum API {
    static let supabaseURL = "YOUR_SUPABASE_PROJECT_URL"
    static let supabaseAnonKey = "YOUR_SUPABASE_ANON_KEY"
    static let anthropicAPIKey = "YOUR_ANTHROPIC_API_KEY"
    static let openAIAPIKey = "YOUR_OPENAI_API_KEY"
}
```

### 3. Setup Supabase

#### a) Create Supabase Project
1. Go to [supabase.com](https://supabase.com)
2. Create new project
3. Note your project URL and anon key

#### b) Run Database Schema
```bash
# In Supabase SQL Editor, run:
cat Supabase/schema.sql
```

#### c) Deploy Edge Functions
```bash
# Install Supabase CLI
npm install -g supabase

# Login
supabase login

# Link to your project
supabase link --project-ref YOUR_PROJECT_REF

# Set environment variables
supabase secrets set ANTHROPIC_API_KEY=your_key_here
supabase secrets set OPENAI_API_KEY=your_key_here

# Deploy functions
supabase functions deploy process-item
supabase functions deploy generate-digest
```

### 4. Configure Xcode Project

#### a) Create Xcode Project
1. Open Xcode → Create New Project
2. Choose "iOS App" template
3. Product Name: `SaveToKB`
4. Interface: SwiftUI
5. Storage: SwiftData

#### b) Add Files
- Copy all files from `App/` to your Xcode project
- Create App Group: `group.com.savetokb.shared`
  - Target → Signing & Capabilities → + App Groups

#### c) Add ShareExtension Target
1. File → New → Target → Share Extension
2. Product Name: `SaveToKB-ShareExtension`
3. Add files from `ShareExtension/`
4. Enable App Groups (same identifier as main app)

#### d) Configure Info.plist
Add required keys:
```xml
<key>NSUserTrackingUsageDescription</key>
<string>We don't track you. This is required by App Store.</string>
```

### 5. Build and Run

1. Select target: SaveToKB
2. Select device (iOS 17+ required)
3. Click Run (⌘R)

## 📁 Project Structure

```
SaveToKB/
├── App/
│   ├── SaveToKBApp.swift           # App entry point
│   ├── Models/
│   │   ├── SavedItem.swift         # SwiftData model
│   │   └── ProcessingStatus.swift
│   ├── Views/
│   │   ├── TimelineView.swift      # Main home screen
│   │   ├── DetailView.swift        # Analysis view
│   │   ├── SearchView.swift        # Semantic search
│   │   ├── DigestView.swift        # Weekly digest
│   │   └── SettingsView.swift
│   ├── ViewModels/
│   │   ├── TimelineViewModel.swift
│   │   ├── SearchViewModel.swift
│   │   └── DetailViewModel.swift
│   ├── Services/
│   │   ├── SupabaseClient.swift    # API wrapper
│   │   ├── SyncManager.swift       # Local ↔ Cloud sync
│   │   ├── AIService.swift         # Claude + OpenAI
│   │   └── OCRService.swift        # Vision framework
│   └── Utilities/
│       ├── Constants.swift
│       └── Extensions.swift
├── ShareExtension/
│   ├── ShareViewController.swift   # Share Sheet handler
│   └── Info.plist
├── Supabase/
│   ├── schema.sql                  # Database schema
│   └── edge-functions/
│       ├── process-item/           # Content processing
│       └── generate-digest/        # Weekly digest
└── README.md
```

## 🔧 Configuration

### API Cost Optimization

**Per-Item Costs:**
- Claude 3.5 Sonnet: ~$0.012 (2,500 input + 600 output tokens)
- OpenAI ada-002: ~$0.0001 (1,536 dimensions)
- **Total**: ~$0.012 per save

**Budget Planning:**
- 50 saves/month: ~$0.60
- 100 saves/month: ~$1.20
- 500 saves/month: ~$6.00

### Data Retention
- **Full text**: 30 days (configurable in Constants.swift)
- **AI analysis**: Permanent
- **Embeddings**: Permanent (for search)

### Background Processing
- Sync interval: 15 minutes (when app active)
- Processing queue: Sequential (respects rate limits)
- Retry logic: 3 attempts with exponential backoff

## 🎨 Customization

### Modify Analysis Prompt
Edit `Constants.Prompts.analysisPrompt` to change AI analysis style.

### Adjust Colors
Edit `Constants.UI.accentColor` and other color values.

### Change Retention Period
Edit `Constants.Processing.fullTextRetentionDays`.

## 🐛 Troubleshooting

### Share Extension Not Working
1. Verify App Group is configured in both targets
2. Check ShareExtension Info.plist activation rules
3. Ensure OCR is completing within memory limits (< 120MB)

### Processing Stuck
1. Check Settings → Processing Queue
2. Tap retry on failed items
3. Verify API keys are correct

### Search Not Working
1. Ensure items have embeddings (check Supabase)
2. Verify pgvector extension is installed
3. Check `match_items()` function exists

### Supabase Connection Issues
1. Verify URL and anon key in Constants.swift
2. Check RLS policies are enabled
3. Ensure auth token is set (if using auth)

## 📊 Success Metrics (90-Day Targets)

- **Capture Speed**: 90% of saves complete within 3 seconds
- **Summary Quality**: 75%+ users rate AI as "insightful"
- **Retention**: 60% of users return within 7 days
- **Digest Engagement**: 40% open rate, 20% click-through

## 🚧 Roadmap

### V1.0 (Current)
- ✅ Multi-modal capture (URL, screenshot, manual)
- ✅ AI analysis with Claude
- ✅ Semantic search
- ✅ Weekly digest
- ✅ Export (JSON + Markdown)

### V1.1 (Planned)
- [ ] Push notifications for completed analyses
- [ ] iPad layout optimization
- [ ] Bulk operations (multi-select)
- [ ] Advanced filters (date ranges, tag combos)
- [ ] Browser bookmarklet

### V2.0 (Future)
- [ ] Chrome/Safari extension
- [ ] Collaborative collections
- [ ] Third-party integrations (Notion, Readwise)
- [ ] Custom analysis templates

## 🤝 Contributing

This is a personal project, but suggestions are welcome! File issues or reach out with ideas.

## 📄 License

Copyright © 2026. All rights reserved.

## 🔗 Links

- **Documentation**: See inline code comments
- **API Docs**:
  - [Anthropic Claude](https://docs.anthropic.com/)
  - [OpenAI Embeddings](https://platform.openai.com/docs/guides/embeddings)
  - [Supabase](https://supabase.com/docs)
  - [Jina AI Reader](https://jina.ai/reader/)

## 💡 Philosophy

> "The goal is not to save everything, but to think deeply about what you save."

This app challenges you to engage critically with content rather than passively hoarding links. Every save is an opportunity for reflection and growth.

---

Built with ❤️ for knowledge workers who think deeply.
