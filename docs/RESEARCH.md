# Dawnlight field notes · 14 December 2026

**Best immediate investment: make the first 60 seconds measurable.** A tester
should be able to find a setting, adjust it precisely, close the menu, and
restore their layout without instructions. Record that sequence before buying
traffic. The previous build displayed a menu but failed those interaction tests
for the user.

## Source study

Public upstream code and issue reports, read for patterns. Star counts are
GitHub API snapshots, not active installs, rankings of paid hubs or market share.
Only the existing Linoria foundation is bundled from these projects. No private
source dumps, reposted loaders or unverified archives were used.

| Project | Public evidence | Dawnlight decision |
|---|---|---|
| WindUI · 409 stars · MIT | [Slider](https://github.com/Footagesus/WindUI/blob/main/src/elements/Slider.lua#L252), [numeric entry](https://github.com/Footagesus/WindUI/blob/main/src/elements/Slider.lua#L373), [search](https://github.com/Footagesus/WindUI/blob/main/src/components/search/Init.lua#L382) | Drag against actual track width. Provide a numeric field with clamping and recovery from invalid text. |
| Infinite Yield · 358 · MIT | [Completion](https://github.com/EdgeIY/infiniteyield/blob/master/source#L4469) and [bounded history](https://github.com/EdgeIY/infiniteyield/blob/master/source#L5165) | Future: add a local list of recently visited sections; avoid retaining typed inputs or config contents. |
| Obsidian · 167 · MIT | [Search scoring](https://github.com/deividcomsono/Obsidian/blob/main/Library.lua#L799), [resize queue](https://github.com/deividcomsono/Obsidian/blob/main/Library.lua#L969), [group sizing report](https://github.com/deividcomsono/Obsidian/pull/197) | Search terms in any order, jump to existing sections and batch initial group sizing. Reflow wrapped labels when the width changes. |
| Fluent · 124 · MIT | [Window state](https://github.com/dawid-scripts/Fluent/blob/master/src/Components/Window.lua#L193) | Keep pre-maximize bounds and restore them in one click. |
| Linoria · 103 · MIT | [Source](https://github.com/violin-suzutsuki/LinoriaLib), [small-screen report](https://github.com/violin-suzutsuki/LinoriaLib/issues/74) | Retain the license, replace fixed-width interaction geometry, use a scrollable sidebar. Touch and phone layouts still need testing. |
| Rayfield · 80 · Apache-2.0 | [Drag](https://github.com/SiriusSoftwareLtd/Rayfield/blob/main/source.lua#L1236), [search](https://github.com/SiriusSoftwareLtd/Rayfield/blob/main/source.lua#L1495) | Give the header a dedicated search area. Keep the title drag zone distinct from text and window buttons. |

Public reports are particularly useful for finding defects absent from demos:
[WindUI #106](https://github.com/Footagesus/WindUI/issues/106) suggests a preview
only while editing a radius. A good next experiment is a scaled preview inside
the settings panel, never an overlay across the menu. [Obsidian #193](https://github.com/deividcomsono/Obsidian/issues/193)
describes conflicting input sources. Test pointer release outside the control,
focus loss during capture, and a second input while dragging. Neither issue is
proof of a defect in Dawnlight.

## Market evidence and prospects

| Channel | What was visible | Next step |
|---|---|---|
| [RBXScriptz](https://rbxscriptz.fun/) | Direct overlap: Rob Rush and Voxel Wars. Advertises a renewable free 12-hour key, €2 for one premium script or €4.99 for all premium scripts per 30 days. | Benchmark onboarding and support. Its [Discord](https://discord.gg/RBXZ) is a competitor's support channel, not a confirmed reseller intake. |
| [sho.hub](https://getshohub.com/pricing) | Pricing, redemption, setup, support and account pages are distinct. | Publish a versioned compatibility page with the latest test date, limitations and rollback instructions. |
| [BloxKeys](https://bloxkeys.com/) | The storefront catalog lists **Yabujin Rivals Script** alongside software licenses. This is the closest third-party distribution fit found. | Ask [public support](https://discord.gg/bloxkeys) for the supplier contact and whether it accepts new titles. No evidence it buys source code, guarantees volume or has approved Dawnlight. |
| [Rscripts](https://rscripts.net/upload) | [Terms](https://rscripts.net/terms) require verified creators for paywalled posts, the paid flag and a description of collected/logged data. | Check eligibility and list an accurate build only after testing. [Business placements](https://rscripts.net/contact): ads@rscripts.net requests company, placement, dates and budget; general ad offers are usually declined. |
| [BloxShop](https://bloxshop.org/) | In-game item inventory rather than software licenses. | Deprioritize. A similar name is weak evidence of buyer fit. |

No outreach, deal, revenue or profit was verified. No public source reviewed
established who leads the market by paying users. List prices and storefront
reviews cannot establish that. A distributor selling license keys is a different
prospect from a buyer of exclusive rights.

## Pilot

1. **Evidence:** capture an uncut demo at 1280×720 and 1920×1080 covering Insert,
   search, slider drag and numeric edit, resize, maximize/restore, and unload.
   Compare median and p95 frame time over 60 seconds each for baseline, idle,
   menu open, and features individually. Keep player count and settings fixed.
2. **Distribution:** post release notes and compatibility evidence on GitHub;
   use an owned community for opt-in testing and support. Post a short demo
   with a changelog link. Compare referrals by channel, not total views.
3. **Commercial test:** ask for a small nonexclusive pilot before negotiating
   inventory. Track paid activations, refunds, support minutes per activation
   and 30-day renewals. Calculate contribution per activation from actual
   receipts less tax, partner share, payment costs, refunds and support.
   Do not project profit until fixed maintenance costs are included.

**First inquiry:** “Who handles new software suppliers? We’re testing Dawnlight
Beta for Rob Rush. Do you review third-party titles for a nonexclusive pilot?
We can share a dated demo, compatibility matrix and support plan. What are
your review requirements, minimum volume, payout terms and refund rules?”
