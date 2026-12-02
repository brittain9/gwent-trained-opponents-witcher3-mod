# Changelog

## 1.1.0 (2026-12-02)

Major strength, difficulty calibration, and mod-compatibility update.

### Highlights
- **Upgraded 3-Layer Native AS3 Transformer (`724,872` params, `2.90 MB` weights, `10.80 MB` total):** Distilled from a 26.9M 3-model ensemble trained over 5M+ self-play games and `319,838` Linear CFR+ endgame search positions (~20x `v1.0.0`). Reaches **`86.7%` (+326 Elo)** vs. the built-in AI on balanced decks, **`67.5%`** (+2.6 pp over `v1.0.0`) on unseen procedural decks vs. V1, **`40.3%` (+15.3 pp over stock, +2.0 pp over `v1.0.0`)** across all 50 Hard campaign NPCs, and beats the 26.9M pure ensemble **`51.9%` (+13.2 Elo)** head-to-head.
- **Exact 1-to-3-Card Post-Pass Lethal Closure Solver (Hard):** `GwaiTerminalTactics.as` deterministically finds multi-card Weather, Clear, Horn, Tight Bond, Morale, and Scorch combos to close out won endgames in `< 2 ms`.
- **Calibrated Easy / Normal / Hard (~135 Elo steps, zero clown blunders):** Left vanilla NPC deck scaling untouched and calibrated three distinct tiers (`Easy: 47.0%`, `Normal: 72.7%`, `Hard: 86.7%` vs. stock) with deterministic blunder guards on Easy and Normal (0.00 self-Scorch, 0.00 opponent-only Clear Weather, 0.00 suicidal Round 3 pass per 100 games). Renamed UI label from "Medium" to "Normal".
- **Live Rebalanced & Custom Modded Card Support:** `GwaiTransformer.as` and `GwaiCapture.as` read live card power, row, types, effects, and summons directly from the game and were trained with card-ID dropout (`0.03`). Holds **`85.4%`** (held-out) and **`78.1%`** (unseen, -0.10 pp) vs. stock even with 25% of card IDs masked as unknown custom cards, falling back cleanly to the built-in AI only on alien custom-scripted effects.
- **Parity Bug Fix & Mod Menu Polish:** Fixed a `RoundEnd` `opp_passed` public-history mismatch in `GwaiPlayTrace.as` and `GwaiTransformer.as` (**100/100 compiled-SWF exact argmax parity**, `0.0` slice-vs-sync drift), deduplicated Mod Menu registration in `gwai_settings.ws`, and kept smooth `10 ms/frame` slicing under the hood.
- **Exploiter Defense Audit:** Held a 41,237-game warm-started Best-Response RL Exploiter to **`46.0%`** (-28 Elo) and a 15x larger 10.7M 8-layer Grandmaster RL Exploiter (`20,637` games) to **`47.3%`** (-19 Elo).

## 1.0.0 (2026-11-25)

First public release of **Gwent: Trained Opponents**.

### Highlights
- **Native ActionScript 3 Neural Engine (`GwaiTransformer.as`):** Compact neural network (`318,280` parameters, `1.27 MB` weights, `9.13 MB` total mod bundle) running 100% locally inside `gwint_game.redswf`.
- **Smooth Frame-Sliced Execution:** Initial weight decoding and per-turn inference yield back to Witcher 3's render loop every `<= 10 ms`, keeping animations, weather effects, and cursor movement smooth (~1.5 to 3s per turn, zero UI freezing).
- **Distilled from a Large Self-Play + Search Teacher:** Trained across 4.5M+ simulated games and distilled ~50x for Scaleform. Reaches **`87.3%` (+335 Elo)** vs. the vanilla opponent on balanced competitive decks, **`77.0%`** on unseen generated decks, **`49.5%` (-3.5 Elo)** against the ~50x larger pure teacher, and **`38.3%` (+13.3 pp over vanilla)** across all 50 Hard campaign NPC decks.
- **Universal Story & Practice Coverage:** Works automatically across every Story and Practice opponent, plus a built-in Practice menu for 39+ Story, DLC, and Tournament NPC decks using your save's real collection.
- **Strictly Fair Play:** Uses only own hand, own remaining deck multiset, public board/graveyards/weather/leaders, publicly decoyed cards, and the last 28 public turn events plus exact immediate public action deltas.
- **Calibrated Difficulty Ladder:** Synced with **Gameplay -> Gwent Difficulty** (**Hard** `T=0.0`, **Normal** `T=2.6`, **Easy** `T=4.2`, all with exact match-winning terminal pass), plus a 1-click toggle back to the vanilla opponent anytime.
- **Self-Contained Mod Layout & Safe Fallback:** Lives cleanly inside `Mods/modW3GwentAI` (no `bin/config` edits) and falls back cleanly per turn to the vanilla opponent if another mod adds custom cards outside the 228-card catalog.
- **Compiled Verification:** Automated build checks verify exact embedded float32 weight SHA-256, literal-only AVM2 static initializers across all 9 `Gwai*` classes, **60/60 exact argmax parity** between PyTorch and compiled `GwaiTransformer.as`, and **`0.0`** frame-slice vs. sync drift.
