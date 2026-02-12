# Setup Guide - Save to KB

Complete step-by-step setup instructions for developers.

## Table of Contents
1. [Prerequisites](#prerequisites)
2. [Supabase Setup](#supabase-setup)
3. [API Keys](#api-keys)
4. [Xcode Configuration](#xcode-configuration)
5. [Testing](#testing)
6. [Deployment](#deployment)

---

## Prerequisites

### Required Software
- **macOS**: 13.0 (Ventura) or later
- **Xcode**: 15.0 or later
- **iOS Device/Simulator**: iOS 17.0+
- **Node.js**: 18+ (for Supabase CLI)
- **Git**: For version control

### Required Accounts
- [Supabase](https://supabase.com) - Free tier available
- [Anthropic](https://console.anthropic.com) - $5 free credit
- [OpenAI](https://platform.openai.com) - $5 free credit (new users)
- [Jina AI](https://jina.ai) - Free tier for Reader API

### Estimated Costs
- **Development**: $0 (free tiers)
- **Production (per user/month)**: 
  - 50 saves: $0.60
  - 100 saves: $1.20
  - Target pricing: $12-15/month subscription

---

## Supabase Setup

### 1. Create Project

1. Go to [supabase.com/dashboard](https://supabase.com/dashboard)
2. Click "New Project"
3. Fill in details:
   - **Name**: SaveToKB
   - **Database Password**: (Generate strong password)
   - **Region**: Choose closest to target users
   - **Pricing Plan**: Free (upgrade later)
4. Click "Create new project"
5. Wait 2-3 minutes for provisioning

### 2. Install pgvector Extension

1. In Supabase dashboard, go to **Database → Extensions**
2. Search for "vector"
3. Enable **vector** extension
4. Click "Enable" and confirm

### 3. Run Database Schema

1. Go to **SQL Editor** in Supabase
2. Click "New query"
3. Copy entire contents of `Supabase/schema.sql`
4. Paste into editor
5. Click "Run" or press ⌘+Enter
6. Verify success (should see "Success. No rows returned")

### 4. Verify Tables

1. Go to **Database → Tables**
2. You should see:
   - `saved_items` table
   - Indexes listed in "Indexes" section
3. Go to **Database → Functions**
4. Verify:
   - `match_items` function exists
   - `archive_expired_content` function exists

### 5. Configure Authentication (Optional for V1)

1. Go to **Authentication → Providers**
2. Enable **Email** provider
3. For production, consider enabling:
   - Apple Sign-In
   - Google OAuth

### 6. Get API Credentials

1. Go to **Settings → API**
2. Copy these values:
   - **Project URL**: `https://xxxxx.supabase.co`
   - **anon public key**: `eyJhbGc...` (long token)
   - **service_role key**: `eyJhbGc...` (keep secret!)

---

## API Keys

### 1. Anthropic (Claude)

1. Go to [console.anthropic.com](https://console.anthropic.com)
2. Sign up / Log in
3. Go to **API Keys**
4. Click "Create Key"
5. Name it: "SaveToKB Development"
6. Copy the key (starts with `sk-ant-...`)
7. Store securely (you won't see it again)

**Pricing**: $15 per million tokens
- Average save: ~3,100 tokens
- Cost per save: ~$0.012

### 2. OpenAI (Embeddings)

1. Go to [platform.openai.com/api-keys](https://platform.openai.com/api-keys)
2. Sign up / Log in
3. Click "Create new secret key"
4. Name it: "SaveToKB Embeddings"
5. Copy the key (starts with `sk-...`)
6. Store securely

**Pricing**: $0.0001 per 1k tokens (embeddings)
- Average save: ~200 tokens
- Cost per save: ~$0.00002

### 3. Jina AI (Optional)

1. Go to [jina.ai](https://jina.ai)
2. Sign up for Reader API
3. Free tier: 1,000 requests/month
4. No API key needed for basic use

---

## Xcode Configuration

### 1. Create New Xcode Project

```bash
# Open Xcode
# File → New → Project
# Choose: iOS > App
# Fill in:
#   - Product Name: SaveToKB
#   - Team: (Your Apple Developer account)
#   - Organization Identifier: com.yourdomain
#   - Interface: SwiftUI
#   - Storage: SwiftData
#   - Language: Swift
```

### 2. Configure Project Settings

#### a) Deployment Target
1. Select project in Navigator
2. Go to **General** tab
3. Set **Minimum Deployments → iOS**: 17.0

#### b) Bundle Identifier
- Main app: `com.yourdomain.SaveToKB`
- ShareExtension: `com.yourdomain.SaveToKB.ShareExtension`

#### c) App Groups
1. Go to **Signing & Capabilities**
2. Click "+ Capability"
3. Add "App Groups"
4. Click "+" and create: `group.com.yourdomain.savetokb`
5. Enable the checkbox

### 3. Add Source Files

#### Method 1: Drag & Drop
1. Open Finder with the SaveToKB folder
2. Drag folders into Xcode:
   - `App/` → into project navigator
   - Select "Copy items if needed"
   - Select "Create groups"
   - Add to target: SaveToKB

#### Method 2: Add Files
1. Right-click project in navigator
2. Select "Add Files to SaveToKB..."
3. Navigate to folder
4. Select options as above

### 4. Configure API Keys

#### Option A: Update Constants.swift
Edit `App/Utilities/Constants.swift`:

```swift
enum API {
    static let supabaseURL = "https://xxxxx.supabase.co"
    static let supabaseAnonKey = "eyJhbGc..."
    static let anthropicAPIKey = "sk-ant-..."
    static let openAIAPIKey = "sk-..."
}
```

#### Option B: Use .xcconfig (Recommended)
1. Create `Config.xcconfig`:
```
SUPABASE_URL = https:/$()/xxxxx.supabase.co
SUPABASE_KEY = eyJhbGc...
ANTHROPIC_KEY = sk-ant-...
OPENAI_KEY = sk-...
```

2. Add to project
3. Update Constants.swift:
```swift
static let supabaseURL = Bundle.main.infoDictionary?["SUPABASE_URL"] as? String ?? ""
```

### 5. Add ShareExtension Target

1. **File → New → Target**
2. Choose **Share Extension**
3. Product Name: `SaveToKB-ShareExtension`
4. Language: Swift
5. Click "Finish"
6. Click "Activate" when prompted

#### Configure ShareExtension:
1. Select ShareExtension target
2. **Signing & Capabilities**:
   - Add "App Groups"
   - Select same group as main app
3. **Info** tab:
   - Set iOS Deployment Target: 17.0

4. Replace default files:
   - Delete generated ShareViewController.swift
   - Add files from `ShareExtension/`
   - Copy `Info.plist` settings

### 6. Build Settings

1. Select project → Build Settings
2. Search for "Swift Language Version"
3. Set to: Swift 5

### 7. Link Frameworks

Should be automatic, but verify:
- SwiftUI
- SwiftData
- Vision
- UniformTypeIdentifiers

---

## Supabase Edge Functions Setup

### 1. Install Supabase CLI

```bash
npm install -g supabase
```

### 2. Login to Supabase

```bash
supabase login
```

### 3. Link Your Project

```bash
cd SaveToKB
supabase link --project-ref YOUR_PROJECT_REF
```

Find PROJECT_REF in Supabase dashboard URL:
`https://app.supabase.com/project/[PROJECT_REF]`

### 4. Set Secrets

```bash
supabase secrets set ANTHROPIC_API_KEY=sk-ant-...
supabase secrets set OPENAI_API_KEY=sk-...
```

### 5. Deploy Edge Functions

```bash
cd Supabase/edge-functions

# Deploy process-item function
supabase functions deploy process-item

# Deploy generate-digest function
supabase functions deploy generate-digest
```

### 6. Test Edge Function

```bash
curl -i --location --request POST \
  'https://xxxxx.supabase.co/functions/v1/process-item' \
  --header 'Authorization: Bearer YOUR_ANON_KEY' \
  --header 'Content-Type: application/json' \
  --data '{"itemId":"test-uuid"}'
```

---

## Testing

### 1. Build & Run in Simulator

1. Select target: **SaveToKB**
2. Select device: **iPhone 15 Pro (iOS 17.0)**
3. Click **Run** (⌘R)
4. App should launch with empty timeline

### 2. Test ShareExtension

1. Open Safari in simulator
2. Navigate to any article
3. Tap Share button
4. Scroll to find "Save to KB"
   - If not visible: **More → Edit Actions → Add SaveToKB**
5. Tap "Save to KB"
6. Should see success confirmation
7. Switch to SaveToKB app
8. Item should appear with "Processing..." status

### 3. Test OCR (Screenshot)

1. Take screenshot in simulator (⌘S)
2. Open Photos app
3. Select screenshot
4. Tap Share → Save to KB
5. Wait for OCR processing
6. Verify text was extracted

### 4. Test Search

1. Save multiple items (use sample data)
2. Tap search bar
3. Type query (e.g., "machine learning")
4. Verify semantic results appear

### 5. Monitor Logs

In Xcode console, look for:
```
[INFO] SaveToKB launched
[INFO] SwiftData container initialized
[INFO] Processing item: [Title]
[INFO] Analysis completed successfully
```

---

## Deployment

### 1. Prepare for TestFlight

1. Archive app:
   - Product → Archive
2. Wait for archive to complete
3. Window → Organizer
4. Select archive → Distribute App
5. Choose **TestFlight & App Store**

### 2. Configure App Store Connect

1. Go to [appstoreconnect.apple.com](https://appstoreconnect.apple.com)
2. My Apps → "+" → New App
3. Fill in app information:
   - Name: Save to KB
   - Primary Language: English
   - Bundle ID: (select your bundle ID)
   - SKU: SAVETOKB001

### 3. Upload Build

1. In Xcode Organizer:
   - Click "Distribute App"
   - Follow prompts
   - Upload to App Store Connect

### 4. Submit for Review

Required materials:
- App Privacy details
- App screenshots (1-3 per device size)
- App description
- Keywords
- Support URL
- Privacy policy URL

### 5. Production Checklist

- [ ] Remove debug logging
- [ ] Enable analytics (optional)
- [ ] Configure push notifications
- [ ] Set up crash reporting
- [ ] Implement rate limiting
- [ ] Add user feedback mechanism
- [ ] Create support documentation
- [ ] Plan backup/restore strategy

---

## Environment Variables Reference

### Development (.env.development)
```bash
SUPABASE_URL=https://dev-xxxxx.supabase.co
SUPABASE_ANON_KEY=eyJhbGc...
ANTHROPIC_API_KEY=sk-ant-...
OPENAI_API_KEY=sk-...
```

### Production (.env.production)
```bash
SUPABASE_URL=https://prod-xxxxx.supabase.co
SUPABASE_ANON_KEY=eyJhbGc...
ANTHROPIC_API_KEY=sk-ant-...
OPENAI_API_KEY=sk-...
```

**Important**: Never commit `.env` files to git!

---

## Common Issues & Solutions

### Issue: "Cannot find type 'ModelContext' in scope"
**Solution**: Add SwiftData import to file

### Issue: ShareExtension crashes immediately
**Solution**: Check memory usage, ensure OCR is optimized

### Issue: Items stuck in "Processing" status
**Solution**: 
1. Check Supabase Edge Function logs
2. Verify API keys are correct
3. Check rate limits

### Issue: Search returns no results
**Solution**:
1. Verify embeddings are being generated
2. Check pgvector extension is enabled
3. Rebuild vector index if needed

---

## Next Steps

1. ✅ Complete setup
2. ✅ Test all features
3. 📝 Customize branding (colors, icons)
4. 🎨 Create App Store assets
5. 🚀 Deploy to TestFlight
6. 👥 Gather beta feedback
7. 🌟 Launch on App Store

---

## Support

- **Documentation**: See README.md
- **Issues**: Create GitHub issue
- **Email**: support@savetokb.app (placeholder)

---

**Estimated Setup Time**: 2-3 hours for first-time setup

Good luck! 🚀
