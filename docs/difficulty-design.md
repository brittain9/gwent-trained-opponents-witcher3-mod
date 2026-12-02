# Witcher 3 Gwent: Asymmetric Deck Progression & Difficulty Design

## 1. Why Witcher 3 Gwent Is Not a Symmetric Card Game

Unlike chess or standalone Gwent, The Witcher 3's in-game Gwent is an **asymmetric RPG progression minigame**:

- **The player's deck grows over 50-100 hours.** Most players start in White Orchard and Velen with the starter **Northern Realms** deck (weak 1-5 point bronze units, zero or one Spy, maybe one Decoy) and gradually win stronger Heroes, Spies, Tight Bonds, and Medics from merchants, innkeeps, and Gwent quests.
- **NPC decks are fixed by quest and location tier.** Early merchants play weak, unfocused decks; mid-game NPCs (Bloody Baron, Stjepan, Vimme Vivaldi) play cohesive faction archetypes; endgame and tournament opponents (Sasha, Dijkstra, Gremist, Ermion, Skellige Tournament) field strong, Spy- and Hero-heavy lists.
- **Deck strength dominates raw skill in lopsided matchups.** A starter deck faces an uphill climb against a late-game tournament deck, while a completed 22-card Spy deck heavily outguns early innkeeps.

---

## 2. How Vanilla Witcher 3 Implements Gwent Difficulty

Inspecting the decompiled `AIPlayerController.as` from Next-Gen `gwint_game.redswf` reveals an important detail:

> **Vanilla `AIPlayerController.as` has zero difficulty branches.**

Changing **Settings -> Gameplay -> Gwent Difficulty (`Easy` / `Normal` / `Hard`)** in the base game never changes the AI's decision logic; it only scales the **NPC's decklist** (fewer Heroes and Spies on Easy, standard decks on Normal, stronger decks on Hard).

---

## 3. Design Principles for `v1.1.0`

1. **Stay 100% non-invasive for mod compatibility:** Never edit vanilla NPC deck definitions or base `.ws` scripts. Vanilla's built-in Easy / Normal / Hard deck scaling stays intact, keeping zero Script Merger conflicts and full compatibility with card/deck mods.
2. **Never brick-wall a normal playthrough:** Dropping an unthrottled superhuman policy onto Easy or Normal would frustrate players progressing through early quests with a starter Northern Realms deck.
3. **Keep lower difficulties clean and believable:** Naive high-temperature randomness produces obvious throw moves (self-Scorch, opponent-only Clear Weather, passing Round 3 while losing with cards in hand). Easy and Normal therefore apply deterministic **blunder guards** and exact match-winning terminal passes before sampling.
4. **Sync seamlessly with Witcher 3's native difficulty slider:** Players can move between **Easy**, **Normal**, and **Hard** anytime mid-save.

---

## 4. Calibrated Tier Parameters & Measured Ladder (`v1.1.0`)

All three tiers run the exact same **724,872-parameter (`3L d=128 h=4`) Set-Transformer**, differentiated cleanly in Stage 5 action selection (`GwaiTransformer.as`) and post-pass certification (`GwaiTerminalTactics.as`):

| Gwent Difficulty | Stage 5 Selector | Blunder Guards | Post-Pass Closure | Held-Out vs. Built-In AI (`500g`) | Unseen Proc vs. Built-In AI (`500g`) | 50-Hard Campaign NPC (`196` deals) | Self-Scorch / Opp-Clear / Suicidal R3 Pass (per `100g`) |
| :--- | :--- | :--- | :--- | :---: | :---: | :---: | :---: |
| **Easy (`1`)** | `T = 7.2`, full legal pool | **ON** + `terminal_pass` | Off | **47.00%** (-20.9 Elo) | **39.20%** | **17.86%** | **0.00 / 0.00 / 0.00** |
| **Normal (`2`)** | `T = 5.2`, `max_logit_drop = 9.5` | **ON** + `terminal_pass` | Off | **72.70%** (+170.1 Elo) | **64.60%** | **27.30%** | **0.00 / 0.00 / 0.00** |
| **Hard (`3`)** | `T = 0.0` (greedy argmax) | Learned + `terminal_pass` | **ON (1-3-card exact solver)** | **86.70%** (+325.7 Elo) | **78.20%** | **40.31%** | **0.00 / 0.15 / 1.15*** |

*\*Hard's `1.15` R3 passes per 100 games are mathematically lost positions where the remaining card cannot catch up; exact legal missed-lethal-pass rate is `0.00` on all three tiers.*

### Head-to-Head Ladder Spacing (`500` paired seat-swapped games each)
- **Normal vs. Easy:** **`68.30%`** `[65.10%, 71.60%]` (**`+133.3 Elo`**)
- **Hard vs. Normal:** **`69.10%`** `[66.00%, 72.30%]` (**`+139.8 Elo`**)
- **Hard vs. Easy:** **`82.30%`** `[79.40%, 85.30%]` (**`+267.0 Elo`**)

---

## 5. Real-Playthrough Northern Realms Progression Matrix

To verify how a full Witcher 3 playthrough feels from White Orchard to Toussaint, we simulated **actual human win rates** across four progression stages for both a **Casual player proxy** (built-in AI decision level) and a **Skilled player proxy** (earlier strong neural baseline, ~+200 Elo above stock):

| Opponent AI | NR Starter vs. Early NPC (Casual / Skilled) | NR Mid vs. Mid NPC (Casual / Skilled) | NR Mid vs. Hard Campaign (Casual / Skilled) | Strong Late Deck vs. 50-Hard Campaign (Casual / Skilled) |
| :--- | :---: | :---: | :---: | :---: |
| **Built-In Vanilla AI** | 64.7% / 78.3% | 42.3% / 57.0% | 61.2% / 70.9% | 73.0% / 86.7% |
| **`v1.1.0` Easy** | **67.7% / 84.3%** | **55.0% / 65.3%** | **62.2% / 75.5%** | **81.6% / 92.9%** |
| **`v1.1.0` Normal** | **49.3% / 70.0%** | **37.0% / 53.3%** | **45.4% / 68.4%** | **70.9% / 86.0%** |
| **`v1.1.0` Hard** | **42.0% / 50.7%** | **24.3% / 36.0%** | **32.6% / 51.5%** | **48.0% / 78.8%** |

- **Easy:** Strictly more forgiving than the base game across every stage of a Northern Realms playthrough while eliminating self-Scorch and Round 3 throw blunders.
- **Normal:** The recommended default playthrough difficulty. Skilled players win **53%-86%** depending on deck progression while sloppy play gets punished enough to make card advantage and passing matter.
- **Hard:** Full unthrottled strength + exact 1-to-3-card Round 3 endgame solver for players who want a Grandmaster-level challenge.
