# Gwent: Trained Opponents

**Make every game of Witcher 3 Gwent feel like playing a sharp, thoughtful human opponent.**

**Gwent: Trained Opponents** replaces the built-in Gwent AI across The Witcher 3 with a strictly fair neural network trained through over **5 million games of self-play**. Opponents protect card advantage, time Spies and Decoys carefully, know when to pass Round 1 or 2, use Weather and Scorch cleanly, and close out tight Round 3 endgames.

- **Strictly fair:** Never peeks at your hand or deck order. Reads only what a human player in its seat can see (own hand, own remaining deck, public board, graveyards, and public play history).
- **Calibrated Easy / Normal / Hard:** Uses Witcher 3's built-in **Gwent Difficulty** setting without changing any NPC decklists, spaced evenly by ~135 Elo per tier with zero self-Scorch or accidental Round 3 pass blunders on Easy and Normal.
- **Modpack & balance-mod friendly (`10.8 MB`):** Self-contained in `Mods/modW3GwentAI` with **zero vanilla `.ws` edits** (no Script Merger conflicts) and **zero `bin/config` edits**. Reads live card power, row, and effects directly from the game so rebalanced cards and custom cards using standard Witcher 3 effects work natively.
- **Safe mid-save:** Does not modify save files. Safe to add, remove, or toggle on/off anytime under **Settings -> Mods -> Gwent: Trained Opponents**.

---

## Install

### Steam Workshop / Mod.io (1-Click)
1. Subscribe to **Gwent: Trained Opponents** on [Steam Workshop](https://steamcommunity.com/sharedfiles/filedetails/?id=3845885872).
2. Launch **The Witcher 3: Wild Hunt (Next-Gen / Remastered)** and make sure mods are enabled under **Settings -> Gameplay**.
3. Load any save and play Gwent (enabled by default).

### Nexus Mods / Vortex / Manual (GitHub Releases)
1. Download `GwentTrainedOpponents-v1.1.0.zip` from [GitHub Releases](https://github.com/brittain9/gwent-trained-opponents-witcher3-mod/releases/tag/v1.1.0).
2. Install with Vortex / Witcher 3 Mod Manager, or extract `Mods/modW3GwentAI` directly into your Witcher 3 folder.

See [Installation & Controls](docs/install.md) for the full mod menu reference, troubleshooting, and removal steps.

> **Compatibility:** Requires **The Witcher 3: Wild Hunt (Next-Gen v4.04+)** (Classic 1.32 unsupported). Works on Windows, Linux/Proton, and Steam Deck. Only conflicts with UI mods that also replace `gwint_game.redswf`.

---

## Difficulty Settings & Measured Strength (`v1.1.0`)

Measured in paired, seat-swapped full matches (500 games per matchup, canceling coin-flip and draw luck) using the exact `725k`-parameter (`2.90 MB`) model embedded in the mod:

| Witcher 3 Difficulty | vs. Built-In AI (Balanced Decks) | Unseen 20-Deck Suite | 50 Hard Campaign NPCs | Blunders / 100g (Self-Scorch / Opp-Clear / Suicidal R3 Pass) | Playthrough Feel |
| :--- | :---: | :---: | :---: | :---: | :--- |
| **Easy** | **`47.0%`** (-21 Elo) | **`39.2%`** | **`17.9%`** | `0.00 / 0.00 / 0.00` | Enjoy Gwent and finish quests without getting stuck |
| **Normal** | **`72.7%`** (+170 Elo) | **`64.6%`** | **`27.3%`** | `0.00 / 0.00 / 0.00` | A real game during your playthrough, not a brick wall |
| **Hard** | **`86.7%`** (+326 Elo) | **`78.2%`** | **`40.3%`** (+15.3 pp vs. stock) | `0.00 / 0.15 / 1.15` | Grandmaster-level play + exact 1-to-3-card Round 3 solver |

- **Even ~135 Elo steps:** `Normal vs. Easy = 68.3% (+133 Elo)` and `Hard vs. Normal = 69.1% (+140 Elo)`.
- **Near-equilibrium proof:** Held a 41,237-game warm-started Best-Response RL Exploiter to **`46.0%` (-28 Elo)** and a 15x larger 10.7M-parameter 8-layer Grandmaster RL Exploiter (`20,637` games) to **`47.3%` (-19 Elo)**.
- **Modded-card resilience:** With 25% of card IDs masked as unknown custom cards (live stats preserved), Hard still scores **`85.4%`** on balanced decks and **`78.1%`** (-0.10 pp) on unseen decks vs. the built-in AI.

Full 95% confidence intervals, Northern Realms playthrough win-rate tables, and methodology are in [Benchmarks & Evaluation](docs/evaluation.md) and [Difficulty Design](docs/difficulty-design.md).

---

## How It Was Trained

Witcher 3's Gwent rules were rebuilt in a fast Rust simulator to run over **5 million self-play games** on a single RTX 3080 GPU. Expert iteration with imperfect-information Linear CFR+ endgame search pushed the 26.9M-parameter multi-model teacher further across **319,838 searched positions**, and knowledge distillation compressed that play into a compact **724,872-parameter (`2.90 MB`) 3-layer Set-Transformer** running directly inside Witcher 3's ActionScript 3 Gwent UI (`gwint_game.redswf`).

- Work is frame-sliced at `<= 10 ms` per frame so the UI stays smooth.
- On Hard, `GwaiTerminalTactics.as` adds an exact 1-to-3-card deterministic post-pass lethal closure solver (`< 2 ms`).
- Every build verifies compiled SWF output directly against PyTorch (**100/100 exact argmax agreement**, `0.0` slice-vs-sync drift, literal-only static initializers across all 9 `Gwai*` classes).

If you enjoy the mod, consider leaving a star on the repo!

---

[How it works](docs/how-it-works.md) · [Evaluation](docs/evaluation.md) · [Difficulty Design](docs/difficulty-design.md) · [Installation](docs/install.md) · [Build from source](docs/building.md) · [Changelog](CHANGELOG.md) · [License](LICENSE)
