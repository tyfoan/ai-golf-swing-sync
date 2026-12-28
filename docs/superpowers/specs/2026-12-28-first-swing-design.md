# First swing comparison — 28/12/2026

**Product brief:** Golf AI section of the 28/12 audit. A golfer with an existing
video should see their own swing beside a reference without granting camera access,
attending practice or buying anything. Target: at least ten unique people in the
next thirty new users actually play their comparison. Count over 60 days, not by
dividing unrelated totals of saves and opens.

## Journey

- The first welcome action opens Photos directly. Skip or finish onboarding →
  Compare. Choose a video from Photos, or explicitly choose Camera. History and
  the recording player offer a direct pro comparison; History also imports.
- Use the existing pose/impact pipeline locally, not a second model or the Debug UI.
  Save a playable film and real markers only. Zero detections → scrub and confirm
  one impact; closing without marking leaves the film available in History. Allow
  correcting the impact from playback and persist it for replays and export.
- Align to a usable seeded pro (explicit selection first, otherwise deterministic
  catalog order). Missing files, failed builds and cancellations are not activation.
  A user can also choose two personal swings in order or select a personal swing
  and import the next one. Distinguish before and after even on the same day.
- Keep the three-video free library. One own video versus any pro is free and
  reusable. Another video versus a pro requires Premium; two personal swings do
  not. Pro-only remains Premium. Keep export and mode gates. Never count scrubbing
  or a screen open as playback.
- Purchase success requires the active RevenueCat Premium entitlement, published
  before returning. Otherwise keep recovery available; no conversion or trial.
  Distinguish available prices from opening the paywall and charges from access.
- Preserve the MetricKit/Sentry boundary. No filenames or media in analytics.
  The historic 42 reports came from one phone on 1.3.4; no new crash diagnosis.

## Constraints

iOS 26.1+, existing SwiftData schema, no new dependencies, no new AI, products or
prices. No upload or publication. The 19 GolfDB/YouTube clips need evidence of
commercial redistribution rights or cleared replacements before review. Source
provenance and model licensing do not establish those rights. Flag the incorrect
launch checklist and keep the existing catalog unchanged pending evidence.

## 28/12/2026 amendment — match the camera angle

**Status:** accepted for items 1–3 of the video audit recommendation
(“давай сделай 1, 2, 3 / остальное уже сделано”). **Implementation:** [PR #21](https://github.com/tyfoan/ai-golf-swing-sync/pull/21), unreleased.

The first catalog entry could match a rear view with a face-on swing.
This supersedes only the catalog freeze and angle-blind default above:
keep 6–8 clear single-view references, group by face-on vs down the line,
and let the user pick the angle in one tap on import. Do not infer it with AI.
No changes to detection, impact timestamps, playback or distribution terms.

Implementation choices (not separately specified by the owner): three per view,
using the existing framing silhouettes after impact is known. Remember the angle
per recording for fast replays, with correction in History. Explicit pairs bypass
matching. See [data flow](../../architecture.md#video-import-and-comparison).
