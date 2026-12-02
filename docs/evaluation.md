# Benchmarks & Evaluation (`v1.1.0`)

All benchmarks below measure **full best-of-three Gwent matches** in a rules-verified Rust simulator of The Witcher 3 Gwent engine, using **fixed, held-out, seat-swapped physical deals** (each deal is played twice with seats and decks swapped, canceling both first-player and draw variance). A draw counts as `0.5` wins. Confidence intervals are 95% paired bootstrap intervals.

None of the held-out evaluation decks or unseen procedural decks were used during training or distillation.

---

## 1. Deployed v1.1.0 Native Mod (`725k` Model, `3L d=128 h=4`)

Measurements for the exact **`v11-3l-128`** (`724,872` actor parameters, `2.90 MB` float32) weights shipped in `v1.1.0` *(before adding the in-game 2- and 3-card `GwaiTerminalTactics` post-pass lethal closure solver)*:

### Balanced Held-Out 5-Faction & Unseen 20-Deck Procedural Suites (`500` paired games each)

| Matchup | `v1.0.0` (`318k`) | **`v1.1.0` Hard (`725k`)** | 95% CI | Elo Delta |
| :--- | :---: | :---: | :---: | :---: |
| **Hard vs. Built-In AI (`held_out`)** | `86.20%` | **`86.70%`** | `[83.8, 89.4]` | **`+325.7`** |
| **Hard vs. V1 Prototype (`held_out`)** | `63.10%` | **`64.60%`** | `[61.2, 68.0]` | **`+104.5`** |
| **Hard vs. Built-In AI (`unseen procedural`)** | `78.10%` | **`78.20%`** | `[75.1, 81.4]` | **`+221.9`** |
| **Hard vs. V1 Prototype (`unseen procedural`)** | `64.90%` | **`67.50%`** | `[64.2, 70.8]` | **`+127.0`** |
| **Hard vs. 26.9M V2.7 Pure Teacher (`held_out`)** | `50.10%` | **`51.90%`** | - | **`+13.2`** |
| **Hard vs. `v1.0.0` (`held_out` / `procedural`)** | `50.0% / 50.0%` | **`51.20% / 50.20%`** | - | Sweeps both |

### All 50 Hard Campaign NPC Rosters (`196` matched deals, exact vanilla NPC decks)

| Controller in NPC Seat | Match Score (95% CI) | Delta vs. Built-In AI |
| :--- | :---: | :---: |
| **Built-In Vanilla AI** | `25.00%` | baseline |
| **Earlier Prototype MLP (`1.98M`)** | `29.34%` | `+4.34 pp` |
| **`v1.0.0` Native Model (`318k`, Hard)** | `38.27%` `[31.9, 44.9]` | `+13.27 pp` |
| **`v1.1.0` Native Model (`725k`, Hard)** | **`40.31%`** `[33.7, 46.9]` | **`+15.31 pp`** |

### Modded-Card Resilience (25% Card IDs Masked to Unknown `vid=0`, Live Stats Intact)

| Suite | `v1.0.0` (`318k`) | **`v1.1.0` (`725k`, card-ID dropout)** | Drop vs. Full Known IDs |
| :--- | :---: | :---: | :---: |
| **`held_out` vs. Built-In AI** | `82.00%` (`-4.20 pp`) | **`85.40%`** (`+306.8 Elo`) | `-1.30 pp` |
| **`unseen procedural` vs. Built-In AI** | - | **`78.10%`** (`+220.9 Elo`) | **`-0.10 pp`** |

---

## 2. Calibrated Difficulty Ladder (`500` paired games per tier)

| Witcher 3 Difficulty | Held-Out vs. Built-In AI | Unseen Proc vs. Built-In AI | 50-Hard Campaign | Blunders / 100g (Self-Scorch / Opp-Clear / Suicidal R3 Pass) |
| :--- | :---: | :---: | :---: | :---: |
| **Easy** (`T=7.2`, blunder guard ON) | **`47.00%`** `[43.2, 50.6]` (-20.9 Elo) | **`39.20%`** | **`17.86%`** | **`0.00 / 0.00 / 0.00`** |
| **Normal** (`T=5.2, d=9.5`, blunder guard ON) | **`72.70%`** `[69.5, 76.0]` (+170.1 Elo) | **`64.60%`** | **`27.30%`** | **`0.00 / 0.00 / 0.00`** |
| **Hard** (`T=0.0`, exact 1-3-card closure ON) | **`86.70%`** `[83.8, 89.4]` (+325.7 Elo) | **`78.20%`** | **`40.31%`** | **`0.00 / 0.15 / 1.15`** |

**Direct Head-to-Head Ladder (`500` paired games each):**
- **Normal vs. Easy:** **`68.30%`** `[65.1, 71.6]` (**`+133.3 Elo`**)
- **Hard vs. Normal:** **`69.10%`** `[66.0, 72.3]` (**`+139.8 Elo`**)
- **Hard vs. Easy:** **`82.30%`** `[79.4, 85.3]` (**`+267.0 Elo`**)

See [Difficulty Design](difficulty-design.md) for the full Northern Realms Early/Mid/Late playthrough human win-rate matrix.

---

## 3. Near-Equilibrium Exploitability Audit

Two independent Best-Response RL Exploiters were trained directly against the frozen `v1.1.0` `725k` AS3 Champion on held-out decks:

| Exploiter | Targeted Training Games | Exploiter Score vs. `v1.1.0` (`400g`) | 95% CI | Exploitability |
| :--- | :---: | :---: | :---: | :---: |
| **Same-Size (`3L-128`) Warm-Started RL Exploiter** | `41,237` | **`46.00%`** (-27.9 Elo) | `[42.5, 49.3]` | **`-4.00 pp`** |
| **15x Larger `10.74M` 8-Layer Grandmaster RL Exploiter** | `20,637` | **`47.25%`** (-19.1 Elo) | `[44.4, 50.1]` | **`-2.75 pp`** |

---

## 4. Compiled-SWF Verification (`v1.1.0`)
- **PyTorch vs. Re-Exported Compiled SWF (`GwaiTransformer.as`):** **100 / 100 exact argmax agreement**, `0.0` frame-slice vs. sync drift.
- **Static Initializer Audit:** All 9 compiled `Gwai*` classes verified literal-only AVM2 static initializers.
- **Functional & Mod-Compat Tests on Re-Exported SWF:** Custom unknown `template_id=99999` native play, alien custom effect fallback, rebalanced card live-stat shift, 0% blunder-guard leak, 2- and 3-card exact post-pass lethal closure, and deduplicated Mod Menu assembly all passed.
