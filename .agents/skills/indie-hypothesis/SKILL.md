---
name: indie-hypothesis
description: Use when planning or changing Golf AI iOS product flows, onboarding, activation, paywalls, exports or analytics, or revisiting an experiment here («запомни гипотезу», «покрой ивентами», «что проверяли», «сработало?»).
---

# Golf AI · indie-hypothesis

**One hypothesis, one primary outcome, one decision. Deadlines never override the gates.**

**Scope:** require one Git root for skill and target, origin `github.com/tyfoan/ai-golf-swing-sync` (normalize SSH/HTTPS and .git), and iOS bundle `com.tyfoan.golf-sync-swing`. If uncertain or asked to apply elsewhere, answer **Out of scope** and stop. No copying, Android, sibling scans, global installs or shared memory. Skip cosmetic changes, maintenance and reliability fixes unrelated to measurement.

## Start with the journal

Read `funnels/hypotheses.md`, relevant reports and code first. Flag due checks every visit. Reuse matching IDs. Link changed bets under new date-slugs. Never fabricate history.

| Request | Action |
|---|---|
| Question or status | Read only; surface due checks and blockers. |
| «Запомни» | Journal only. |
| Product implementation | Journal before coding; cover the flow in that PR. |
| Record a result | Append dated evidence and decision to the same ID. |

Each entry in **`funnels/hypotheses.md`** needs:

1. Observation/source vs assumption: change → audience → expected behavior and why.
2. Baseline or unknown; exposed cohort, distinct unit, numerator/eligible denominator, exclusions, window, minimum sample, deadline, threshold and guardrail. Mark proposals explicitly. Freeze criteria before data.
3. Map exposure → key action → confirmed outcome; include failure/cancel. For each: event, trigger, properties, call site, deduplication, existing/missing/blocked.
4. Status, revision/PR, version/build, verification, next check. Keep results aggregate: n/N, period, source, guardrail, keep/change/stop or insufficient data. Before/after alone isn't causal.

## Implementation and review

- Trace production calls. Reuse existing events; implement gaps via the wrapper, once per confirmed transition. Taps, enums or failed writes ≠ success. Verify success, retry, duplicate, failure, cancellation and opt-out without sending real data.
- Respect consent. Only allowlisted bounded properties. No personal data, user or object IDs, free text, media, paths, filenames or raw errors. No new SDK, Sentry workaround or production probes. Block collection without approval.
- Use `funnel-sync` here only. Preserve live `funnels/registry.yaml` steps; use `pending_definition` until released and verified. If absent, check this repo's branches first. Never guess a project.
- Use `funnel-report` for this app only after verifying build, ingestion and cohort. Verify paid starts separately from restores, trial and access. Missing Amplitude? Mark unverified; preserve prior status.

## Local rules

Use `AnalyticsEvent` → `Analytics.shared.track`. **Example (PR #21):** `onboarding_started` → `own_comparison_played` on a supporting release. Require advancing personal comparison playback; opens, imports, seeks, demos or `first_pro_comparison_played` alone are not the metric. No swing, frame or video data. Target ≥10/30 new users over 60 days. Opens or fewer than 30 eligible users → **insufficient evidence**, no success claim.

**Verdict: insufficient data** if release, ingestion, cohort filters or minimum sample are missing. Local runs verify wiring only. Unknown is not zero.

Return `funnels/hypotheses.md` ID, signal coverage, verdict and next check. No releases, dashboard edits or remote experiments.
