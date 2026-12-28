# First swing comparison Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Get from Photos or History to actual playback of a personal comparison.

**Architecture:** Reuse the production detector, SwiftData library, pro seeder, AVPlayer composition and existing RevenueCat gates. Share the comparison path between tabs; keep import, marker persistence and access policy outside the UI.

**Tech Stack:** SwiftUI, PhotosUI, Vision, AVFoundation, SwiftData, RevenueCat.

**Spec:** [First swing comparison](../specs/2026-12-28-first-swing-design.md)

## Global Constraints

iOS 26.1+, existing SwiftData schema, no new dependencies, no new AI, products or prices. No upload or publication.

## Review Focus

- An inactive or missing entitlement must not count as a purchase.
- Seeking, pro-only and broken media must not consume free access.
- Zero detections, cancellation or unreadable media must not invent a swing.
- Changing an impact must update the stored marker and exported timeline.
- Two own swings must remain distinguishable and outside the pro gate.

### Task 1: Verified outcomes

**Files:** `Services/{PurchaseService,FirstComparisonAccess}.swift`, `Views/Paywall/`, `ViewModels/ComparisonViewModel.swift`, `Views/ComparisonView.swift`, `Services/Analytics/AnalyticsEvent.swift` under `golf-sync-swing/`.

**Interfaces:** `PaywallViewModel.purchaseSelected()` returns a conversion only for active Premium. `ComparisonViewModel` exposes the first actual playing tick. `FirstComparisonAccess` preserves the first personal video ID.

- [x] Reproduce inactive Premium and a paused seek; test the first-video/replay and pro-only boundaries.
- [x] Publish verified access, distinguish prices shown from opening, and count only real playback.
- [x] Run the focused simulator tests for both boundaries, then commit with the integrated change after review.

### Task 2: Import, compare and correct

**Files:** `Services/VideoImportService.swift`, `Services/Detection/`, `Services/ProSwingSeeder.swift`, `Views/{HomeView,HistoryView,MainTabView,ComparisonView}.swift`, `Views/Onboarding/`, `Views/Comparison/`, `Localizable.xcstrings`, `funnels/registry.yaml`, `observability/sentry.yaml`, `docs/`.

**Interfaces:** `VideoImportService` returns the saved SwingVideo, the comparison journey uses its markers or requests one manually, then presents the existing player under Task 1's policy.

- [x] Reproduce the missing entry from onboarding, invalid import and missing marker fallback before implementation.
- [x] Wire cancellable Photos import, marker selection/editing, automatic pro comparison, History and before/after. Localize the changes.
- [x] Verify manual correction, no free access consumed by cancel, automatic route with saved swings, second-video gate and own pair on iPhone 17. Run the existing test target, Debug and Release simulator builds.
- [x] Reconcile the unreleased measurement definition and release rights checklist; review the full diff for a PR without merging.

## Verification · 28/12/2026

- Xcode 27.2, iPhone 17 simulator on iOS 26.1: full scheme passed (12 tests in the unit target and one UI test). The build uses the existing test targets. The UI test stops at picker cancellation and never selects a personal asset.
- A separate local XCUITest against the Release executable on an isolated simulator imported the project demo and a synthetic video from Photos. Verified manual marking and correction, playback, History replay, a personal pair, and the second-video pro gate. SDK traffic was disabled. Also checked Russian and Ukrainian layouts.
- Detection-to-comparison routing tested with supplied clip times. Physical-device Vision accuracy, recording, real store transactions, live event delivery and the 10/30 outcome remain unverified. No archive or upload.

## Follow-up · camera angle matching · 28/12/2026

- [x] Limit the app and builder to six reviewed clips. Keep the 13 excluded originals accessible for audit. Check both app bundles and preserve all six timing records.
- [x] Show two ordered groups using GolferStance. Prefer Charley Hull face-on and Rory McIlroy down the line. Never substitute a different angle on failure.
- [x] Offer an illustrated, one-tap choice after automatic or manual impact. Remember the choice by recording, allow correction in History and skip the prompt for explicit pairs.
- [x] Check a version 6 → 7 seed upgrade including one personal record and a missing pro file, preserving active IDs and refreshing the thumbnails at the selected frames.
- [x] Exercise the real picker on a clean Release simulator install, the explicit-reference and before/after paths, replay and correction. Verify Russian and Ukrainian layouts.
