# Trend Research — which new game to build (Dec 2026)

Owner: research agent (`researcher-web`). Question: which new trending web/portal game should replace NEON VOID SURVIVOR?
Constraint set: Godot 4.3, 1280x720 landscape, single-thread web, zip < 15 MB, procedural art + synthesized audio, English, PEGI 12, mobile + desktop, 5-10 min session, one-click play, hook in 30 s, first reward < 45 s, meta upgrades, daily seed, Play Again in 1 click, Playgama Bridge v2 + CrazyGames SDK (ads only between runs).

## 1. What the data says (late 2026)

| Signal | Data point | Source |
|---|---|---|
| Portal scale | Poki: 670M players, 12.3B plays in 2026; CrazyGames: 60M MAU, 3B gameplays | [poki.com year in review](https://poki.com/blog/2026-on-poki-year-in-review), [gamespress](https://www.gamespress.com/CrazyGames-unveils-major-rebrand-with-DixonBaxi-as-the-web-game-rush-a) |
| What tops charts | Poki US #4 Slice Master (single-tap), #5 Drive Mad (physics, "failing is fun, quick restarts"); CrazyGames US: hypercasual #1 for 79% of the year | [poki.com](https://poki.com/blog/2026-on-poki-year-in-review), [gamespress](https://www.gamespress.com/Browser-game-platform-CrazyGames-releases-extensive-analysis-of-US-bro) |
| 8-second decision | Playgama: 5.5M Playables plays in 7 days; viewers decide in ~8 s whether to tap Play | [playgama.com](https://playgama.com/blog/main/5-5m-plays-in-7-days-five-playgama-games-that-took-off-on-youtube-playables) |
| The wave to ride | Roblox ragdoll games: 1 title / 7K CCU (12 Oct) → 12 titles / 119K CCU (2 Nov); analyst: portals have "almost nothing yet in ragdoll", web demand expected "by winter" | [dtf.ru](https://dtf.ru/gamedev/5390738-inkrementalnye-igry-v-steam-odna-ogromnaya-veshch) |
| First ragdoll wedges | Ragdoll Bonk (Poki, 22 Oct 2026) 4.3★ / 14,408 votes; Crash Lab Sandbox (Poki, 21 Dec) Trending #43 on day one; Ragdoll Realm (CrazyGames, 7 Dec) opened 9.2; Ragdoll Archers #5 all-time CrazyGames (2.77M votes) | [poki.com](https://poki.com/en/g/ragdoll-bonk), [game-analytics](https://game-analytics.ru/poki/games/ragdoll-bonk), [poki.com](https://poki.com/en/g/crash-lab-sandbox), [crazygames.com](https://www.crazygames.com/game/ragdoll-realm), [statkraken](https://www.statkraken.com/platform/crazygames) |
| Physics clips travel | Gaming highlight clips average 17.26× an account's normal views; "throw it" physics clips top weekly Roblox TikTok views | [blossai.com](https://blossai.com/blog/are-gaming-clips-dead), [wieldr.app](https://wieldr.app/trending/roblox) |
| Also hot (alternatives) | "Find the needle" hit 3 portals in a month (Poki 84.5K votes, +1.2K/day); "one giant thing you clean" incremental boom (Moon Sweepers 2,714 reviews / 10 days); Mystery Dumpling unbox 9M downloads Aug 2026 | [dtf.ru](https://dtf.ru/gamedev/5390738-inkrementalnye-igry-v-steam-odna-ogromnaya-veshch), [poki.com](https://poki.com/en/g/find-the-needle-in-haystack), [appmagic](https://appmagic.rocks/blog/tiktok-trends-mobile-games) |
| Daily seeded runs retain | Krillion (one shared seeded puzzle per day) 32.8M monthly visits | [trendis.money](https://trendis.money/hotgames) |
| Tech sanity | Single-thread Godot 4.3 web export is the compatible default; stock web build ≈ 8.7 MB zipped | [oryn.dev](https://oryn.dev/blog/godot-web-export), [popcar](https://popcar.bearblog.dev/how-to-minify-godots-build-size) |

## 2. Five concepts the research agent scored

| # | Concept | One-line pitch | Trend evidence | Scope risk |
|---|---|---|---|---|
| 1 | **Ragdoll Ricochet** (pick) | Flick a floppy stuntman across 8 seeded hazard rooms; he bounces, breaks and pays out. | Ragdoll wave 7K→119K CCU in 21 days; web supply still open; wedge titles already charting | Medium |
| 2 | Deep Clean Colossus | Clean a 60 m robot buried in mud in 6 minutes; tools unlock as % drops. | "One huge thing you dismantle" is the only selling incremental formula in 2026 | Low |
| 3 | Pile Rush | Yank 6 lost items out of a live junk pile before time dies. | "Needle in haystack" fastest new Poki release of the wave; **most saturated** | Low |
| 4 | Squish & Ship | Scrub a mystery blob, then keep or ship it (push your luck). | Mystery Dumpling 9M downloads; ASMR unboxing boom | Medium |
| 5 | One Tap Orbit | One tap flings a blade out and back through targets. | Slice Master #4, Drive Mad #5 US on Poki | Low |

## 3. Decision: build RAGDOLL RICOCHET

Why this one:
1. **Open lane.** Ragdoll is the current wave from Roblox (the usual leading indicator, web portals follow in 1-2 months). Portals are still thin. The window is about 2-3 months, which matches one solo build.
2. **Short-form native.** Physics failure is free, funny content. Slapstick, non-gory => PEGI 12.
3. **Not a clone.** Existing web ragdoll games are sandboxes or wave brawlers. Nobody wraps "flick a ragdoll" in a seeded, drafted, goal-directed roguelite run with a daily challenge.
4. **Fits every hard rule.** One input (drag and release), readable in one screenshot, first coin within ~3 s, first card draft after room 1 (~30-40 s), meta shop ("Stunt School"), daily seed, one-tap Play Again, all-procedural art and audio => zipped build near the engine floor (~9-11 MB).
5. **Escape hatch.** If ragdoll feel cannot be tuned in 3 weeks, pivot to **Deep Clean Colossus** (Concept 2). Same portal fit, no ragdoll physics risk.

## 4. What could not be verified
- Portal per-game numbers are votes/ratings/play counters, not DAU. No portal publishes per-genre DAU or revenue.
- "Ragdoll demand on web by winter" is an analyst prediction plus a handful of new titles, not a measured trend yet.
- Short-form multipliers are genre-level, not per browser game.
- Landscape share of mobile play on Poki/CrazyGames was not measured. Use the centre 4:3 safe area for critical HUD and actions.
