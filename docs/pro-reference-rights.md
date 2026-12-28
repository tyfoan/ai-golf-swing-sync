# Pro reference videos — submission hold · 28/12/2026

**Commercial redistribution not established.** This is an inventory, not a
license or a determination that no license exists. Do not submit while unresolved.

The local exported **1.3.6 (1)** IPA from `a87957f3` (SHA-256
`5aead16ac8cb76b2ab6d025a56bc84ed91e09a84dac7aee0be892568d9ad9bc3`)
matches the 28/12 upload record. All 19 MP4s in that version match
[`Resources/ProSwings`](../golf-sync-swing/Resources/ProSwings) byte for byte.
[Catalog](../golf-sync-swing/Models/ProSwingCatalog.swift) and [changelog](changelog.md)
identify the reference set and GolfDB/YouTube origin. Dataset annotations, a
model license, attribution and the availability of a video on YouTube do not
establish permission to redistribute that footage in a commercial app.

| MP4 basename(s) in that binary | Evidence in this repository |
|---|---|
| tiger-woods-driver, tiger-woods-wedge, rory-mcilroy-driver, rickie-fowler-driver | Not found |
| bryson-dechambeau-driver, tony-finau-iron, bubba-watson-iron, adam-scott-driver | Not found |
| brooke-henderson-iron, charley-hull-driver, dustin-johnson-fairway, hyo-joo-kim-driver | Not found |
| inbee-park-driver, justin-rose-driver, lexi-thompson-driver, lydia-ko-driver | Not found |
| michelle-wie-driver, minjee-lee-driver, phil-mickelson-wedge | Not found |

The unreleased target retains **six** of the above: charley-hull-driver,
minjee-lee-driver and tiger-woods-driver (face-on); rory-mcilroy-driver,
bryson-dechambeau-driver and bubba-watson-iron (down the line).
The other 13 MP4s are preserved on disk but excluded from the app target.
This change does not revise the rights inventory for the uploaded binary.

The IPA also contains ten other movies from `DemoVideos` (demo1–4 and swing1–6).
Inventory those separately; a Debug-only entry point does not exclude resources.

Before App Review:

- [ ] Match each retained asset to a rights-holder grant covering the intended
  commercial distribution, territories and user exports, or replace it with
  owned/cleared footage. Keep private contracts outside Git.
- [ ] For replacements, update timing, FPS and stable asset identifiers; handle
  previously seeded copies. Verify a fresh install and an upgrade.
- [ ] Recheck the exact next IPA, including demo files, and reconcile Apple's
  Content Rights declaration. The older launch checklist was not evidence.
