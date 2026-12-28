# Architecture

> System design and data flow for Golf Sync Swing

## System Diagram

```
┌─────────────────────────────────────────────────────────────┐
│                     VIEWS (SwiftUI)                          │
│   MainTabView → HomeView / HistoryView → SingleVideoPlayer  │
│   ComparisonView ← ComparisonTimelineSlider                 │
│                    ← ComparisonControlsView                  │
│   SettingsView ← PaywallView (RevenueCatUI)                 │
│                ← CustomerCenterView (RevenueCatUI)           │
│   RecordingView  ← RecordingTopBar, RecordingControlsView   │
│                  ← RecordingPiPView, RecordingOverlayView   │
│   SingleVideoPlayerView ← SwingDetectionPanel               │
└─────────────────────────────────────────────────────────────┘
                              │
                              ▼
┌─────────────────────────────────────────────────────────────┐
│                      VIEW MODELS                            │
│  RecordingViewModel (orchestrator)                          │
│    ├── FrameProcessingGate   (thread-safe frame gating)     │
│    └── RecordingSaveService  (save to SwiftData)            │
│  VideoPlayerViewModel │ ComparisonViewModel                 │
└─────────────────────────────────────────────────────────────┘
                              │
                              ▼
┌─────────────────────────────────────────────────────────────┐
│                   SERVICES (Orchestrators)                   │
│                                                             │
│  CameraService (facade)                                     │
│    ├── CameraPermissionManager                              │
│    ├── CaptureSessionConfigurator                           │
│    ├── RecordingCoordinator                                 │
│    └── CameraNotificationHandler                            │
│                                                             │
│  ActionClassifierDetector (orchestrator)                     │
│    ├── PoseExtractor → PhaseClassifier                      │
│    ├── PoseFrameBuffer (thread-safe ring buffer)            │
│    └── ImpactDetectionChain (4 strategy objects)            │
│                                                             │
│  VideoSyncEngine (orchestrator)                             │
│    └── VideoFrameIterator                                   │
│                                                             │
│  VideoImportService │ VideoStorageService │ VideoExport     │
│  ThumbnailService                                           │
└─────────────────────────────────────────────────────────────┘
                              │
                              ▼
┌─────────────────────────────────────────────────────────────┐
│                   MONETIZATION                               │
│  PurchaseService (RevenueCat singleton)                      │
│    ├── customerInfoStream → isPremium                        │
│    └── FeatureAccess (delegates to PurchaseService)          │
└─────────────────────────────────────────────────────────────┘
                              │
                              ▼
┌─────────────────────────────────────────────────────────────┐
│                      DATA LAYER                             │
│  SwiftData │ AVFoundation │ Vision │ CoreML │ Photos │ RC  │
└─────────────────────────────────────────────────────────────┘
```

## Design Patterns

**Strategy Pattern** — Impact detection uses 4 interchangeable strategies in a chain of responsibility:
  `DownswingToFollowThroughStrategy`, `BackswingToFollowThroughStrategy`, `DownswingDecayStrategy`, `BackswingDecayStrategy`

**Facade Pattern** — CameraService exposes a simple interface while delegating to 5 collaborators.

**Orchestrator Pattern** — ActionClassifierDetector, VideoSyncEngine, RecordingViewModel are slim orchestrators that wire collaborators together.

## Components

### 1. Models

**SwingVideo** (`Models/SwingVideo.swift`)
- Stores video path relative to Documents directory (survives reinstall/restore)
- Resolves legacy absolute paths for backwards compatibility
- Tracks analysis status: hasBeenAnalyzed, analysisDate
- Has relationship to SwingMarker array
- Helper: detectedImpactTime, hasHighConfidenceDetection

**SwingMarker** (`Models/SwingMarker.swift`)
- Stores swing timing: startTime, contactTime, endTime
- Tracks detection: isAutoDetected, detectionConfidence
- Helper: confidenceDescription (High/Medium/Low)
- Belongs to SwingVideo

**ComparisonSession** (`Models/ComparisonSession.swift`)
- Links two SwingVideo references
- Stores sync offset between videos

### 2. Services

**VideoStorageService** (`Services/VideoStorageService.swift`)
- Copies imported videos to app's Documents directory
- Creates SwingVideo model with metadata
- Manages video file lifecycle

**ThumbnailService** (`Services/ThumbnailService.swift`)
- Generates thumbnail from first frame of video
- Uses AVAssetImageGenerator

**VideoExportService** (`Services/VideoExportService.swift`)
- Creates side-by-side video composition
- Uses AVMutableComposition and AVAssetExportSession
- Saves to Photos library

**VideoImportService** (`Services/VideoImportService.swift`)
- Validates video track, timing and a decodable frame off the main actor. Checks the same free-library cap as recording before preparing and before committing.
- Owns the stored copy only. PickedMovie owns its temporary transfer file; the Photos original is never removed.

**RecordingSaveService** (`Services/RecordingSaveService.swift`)
- Saves recorded video + detected swings to SwiftData
- Saves context before deleting source file

**AppLogger** (`Services/AppLogger.swift`)
- Unified `os.Logger` with 6 subsystem categories: detection, storage, camera, sync, general, ui
- Debug/info messages stripped in Release builds

**VideoPathMigrationService** (`Services/VideoPathMigrationService.swift`)
- One-time migration: converts absolute paths to relative paths in SwingVideo records
- Guarded by UserDefaults flag, runs at app launch

**PurchaseService** (`Services/PurchaseService.swift`)
- RevenueCat singleton — single source of truth for premium access
- Configures `Purchases` with API key at app launch
- Observes `customerInfoStream` (AsyncStream) for real-time entitlement updates
- Exposes `isPremium`, `customerInfo`, restore/refresh methods

**FeatureAccess** (`Services/FeatureAccess.swift`)
- Delegates `isUnlocked()` and `isPremiumUser` to `PurchaseService.shared.isPremium`
- Advanced modes, HD export, unlimited library and additional own videos versus pros are gated. Basic synchronized personal playback is free.

#### Camera Service (Facade)

**CameraService** (`Services/CameraService.swift`) — facade over:
- `CameraPermissionManager` — Permission requests and state checks
- `CaptureSessionConfigurator` — Session setup and format negotiation
- `RecordingCoordinator` — Recording lifecycle and duration timer
- `CameraNotificationHandler` — Session interruption/error notifications
- `CameraError` — Error types for camera operations

#### ActionClassifierDetector (Orchestrator)

**ActionClassifierDetector** (`Services/ActionClassifierDetector.swift`) — orchestrates:
- `PoseExtractor` — VNDetectHumanBodyPoseRequest → MLMultiArray keypoints
- `PhaseClassifier` — CoreML GolfSwingClassifier v3 model wrapper
- `PoseFrameBuffer` — Thread-safe ring buffer for pose frames (NSLock)
- `ImpactDetectionChain` → 4 strategies in priority order:
  1. `DownswingToFollowThroughStrategy` — phase transition crossover
  2. `BackswingToFollowThroughStrategy` — fast swing fallback
  3. `DownswingDecayStrategy` — front camera (no follow_through)
  4. `BackswingDecayStrategy` — very fast swings

#### VideoSyncEngine (Orchestrator)

**VideoSyncEngine** (`Services/VideoSyncEngine.swift`) — orchestrates:
- `VideoFrameIterator` — Async frame extraction from video files
- Uses `ActionClassifierDetector` for offline swing detection

### 3. ViewModels

**RecordingViewModel** (`ViewModels/RecordingViewModel.swift`) — orchestrator
- Composes: FrameProcessingGate, RecordingSaveService, CameraService, ActionClassifierDetector
- State machine: idle → countdown → recording → finalizingVideo → reviewing → saving

**FrameProcessingGate** (`ViewModels/Recording/FrameProcessingGate.swift`)
- Thread-safe NSLock-based frame gating (prevents OutOfBuffers)
- Tracks recording timestamps for relative timing

**VideoPlayerViewModel** (`ViewModels/VideoPlayerViewModel.swift`)
- @MainActor, wraps AVPlayer with @Observable
- Provides play/pause, seek, speed control

**ComparisonViewModel** (`ViewModels/ComparisonViewModel.swift`)
- @MainActor, dual-player swing-bound playback with 4 comparison modes
- Sync offset from pre-detected contact times (no re-analysis)
- Default: synced + auto-play, looping within swing bounds
- Drift correction (40ms threshold) in synchronized modes

### 4. Views

**MainTabView** - Tab container (Compare, Camera, History, Settings)
**HomeView** - Photos import, camera shortcut and ordered swing selection
**SettingsView** - Subscription management, restore purchases, customer center
**HistoryView** - All videos with swing counts
**ComparisonView** → ComparisonTimelineSlider + ComparisonControlsView
**SingleVideoPlayerView** → SwingDetectionPanel (auto-detect + swing list)
**RecordingView** → RecordingTopBar + RecordingControlsView + RecordingPiPView + RecordingOverlayView
**SwingEditorSheet** - Add/edit swing markers with 3-handle slider

### 5. Components

**VideoPlayerView** - AVPlayerViewController wrapper
**VideoRowView** - Video thumbnail with metadata
**PlaybackControlsView** - Play/pause, speed, frame step buttons
**TimelineSlider** - Scrubbing timeline
**SwingMarkerSlider** - 3-handle slider for swing phases
**SwingRowView** - Single swing display with edit button
**ExportProgressView** - Export progress and share UI
**SwingDetectionPanel** - Auto-detect button, progress, swing list
**ComparisonTimelineSlider** - Timeline for comparison view
**ComparisonControlsView** - Playback controls for comparison
**RecordingTopBar** - Cancel, timer, swing count badge
**RecordingControlsView** - Record/stop/save buttons
**RecordingPiPView** - Picture-in-picture overlay
**RecordingOverlayView** - State-dependent overlays (finalizing, replay, interruption)

## Data Flow

### Video import and comparison

```
Welcome → Choose video → Compare's system Photos picker
Skip / finish → Compare (Camera permission is requested only in Camera)
Compare or History → Photos picker → PickedMovie → VideoImportService → SwiftData
  → VideoFileFrameReader (upright, source PTS) → DetectionOrchestrator
  → ImpactMarkers → first usable swing, or ImpactEditor → one confirmed impact
History row / recording player / selected swing → ComparisonFlow
  → explicit pair OR saved camera angle / ComparisonAnglePicker (one tap)
  → automatic matches: first usable reference for that angle in ProSwingCatalog order
  → ComparisonPair → FirstComparisonAccess → ComparisonView
  → ComparisonCompositionBuilder → one AVPlayer with impact-aligned tracks
```

Cancellation before storage leaves no recording. Once stored the movie remains in
History even if analysis is skipped or no swing is found. Marking or correcting a
personal impact saves the marker identity and rebuilds the alignment used for
playback and export. The full three-handle SwingEditorSheet remains available in
the recording player.

Compare and automatic matching use the same two ordered groups in `ProSwingCatalog`.
If a clip is unavailable, the next match must be from the same camera angle.
The first automatic match for a recording shows its impact frame and both
`GolferStance` silhouettes. `VideoAngles` stores the choice locally by recording
UUID; History can change it or clear it on deletion. No model or schema change.
An explicit second swing takes precedence without changing the saved angle.

Seed version 7 refreshes thumbnails at the catalog times, reuses active records
and removes only the retired bundled paths from SwiftData. After saving, it clears
their cached copies in `Documents/Videos/Pros`. The app target excludes those 13
MP4s; their source files remain available for the original 19-clip review.

### Export Flow
```
ComparisonView → VideoExportService.exportComparison →
AVMutableComposition → AVAssetExportSession → Photos library
```

## Related Documents
- [Project Spec](../project_spec.md)
- [Changelog](./changelog.md)
- [Project Status](./project_status.md)
- [Milestone 2 Research](../plans/milestone-2-research.md)

## 2026-12-28 — Activation and entitlement outcomes

An advancing periodic tick while AVPlayer is playing a ready item triggers
`own_comparison_played` once per comparison containing personal footage.
`first_pro_comparison_played` also persists the first free personal video ID for
pro comparisons. Seeking, failed builds and pro-only pairs do not qualify. Two
personal swings never consume this allowance. The paywall for a different video
uses source `additionalVideo`; closing it preserves the saved movie. The same
verified RevenueCat CustomerInfo publishes Premium and determines purchase
success. Prices shown and access are not evidence of collected revenue.

Offline preview and automated tests do not initialize live analytics, Sentry or
RevenueCat. [Pending funnel definitions](../funnels/registry.yaml) are unreleased.
