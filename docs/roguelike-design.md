# Just Volleyball — Roguelike Mod Design (v0.7 · 3v3 Tournament + PvP Draft)

Design only — no mod code yet. Inspired by **_Hangtime!_** (physics-driven rally escalation, explosive spikes, contextual timing windows) and **_The Binding of Isaac_** (build-defining item categories, multiplicative stacking, homing/control effects, defense-to-offense conversions, and companion scaling).

## 1. Core Run Loop (3v3 Tournament)

A run is a **5-round 3v3 bracket** (~15–20 minutes):

1. **Draft Your Captain** — Pick 1 of 4 starting archetypes (sets your skew + 1 signature passive).
2. **Round 1–4 (3v3 Sets)** — Escalating short sets (**First to 5** in Rounds 1–2, **First to 7** in Rounds 3–4, win by 2) against themed 3v3 squads (*Power Hitters*, *Stone Walls*, *Speedsters*) with rising AI tier and visible **Opponent Modifiers**.
3. **Win** → **Pick 1 of 3 Items** (drawn from *Ball Overhauls*, *Trajectory/Control*, *Rally Chain*, *Conversion*, or *Squad Scaling* pools). Optional **Devil Deal** floor reward: trade 1 Heart for a guaranteed S-tier/Cursed overhaul.
4. **Lose** → Lose **1 Heart** (start with **3 Hearts**). Retry the round or end the run.
5. **Round 5 (Boss Final)** — First to **11** vs Max AI squad with 2 stacked modifiers. Beat it to record the winning build to `user://roguelike_save.json`.

## 2. Isaac-Style Item Categories (Build-Defining, Not Just "+10%")

Instead of flat stat filler, items change **how the ball, court, and your 2 CPU teammates behave**:

### A. Ball Overhauls (*Tear Replacements*)
Transform how your hits travel and feel:
- **Meteor Spike** *(V1)*: Spikes gain extra downward velocity + steep drop angle (harder to dig, tight net clearance).
- **Knuckleball** *(V2)*: Serves and free balls apply subtle mid-air lateral wobble that disrupts opponent receive positioning.
- **Moonshot** *(V2)*: High-arc sets hang longer in the air, giving your whole 3v3 team extra approach time and +15% jump window on the swing.
- **Rubber Ball** *(V2)*: Ball bounces sharply off blocks and the floor; successful blocks keep more horizontal speed toward the open court.
- **Hook Tip** *(V2 · #Set / #Spike)*: Fast, sharp drop shot right over the net to beat early/committed blockers.
- **Pipe** *(V2 · #Jump / #Spike)*: Surprise leaping spike from the back row with bonus velocity when swinging behind the attack line.
- **Brimstone Serve** *(Devil Deal / V2)*: Charged jump serves fire a flat, blistering line drive with huge speed multiplier — costs a wider out-of-bounds risk if mistimed.

### B. Homing & Control (*Spoon Bender / Tractor Beam*)
Make chaotic rallies controllable and reward precision:
- **Magnet Hands** *(V1)*: Expanded receive/dig forgiveness window and cleaner pop-up height toward the setter zone.
- **Guided Set** *(V1)*: Teammate sets track closer to your jump apex so you can chain fast tempos.
- **Sniper Line** *(V2)*: Spikes curve slightly toward the farthest open corner away from the nearest defender (homing-style aim assist).
- **Bullet Time** *(V2)*: Brief slight slow-mo (`Engine.time_scale` dip) right as the ball enters your spike/block hit window.

### C. Rally Chain & Multipliers (*Cricket's Head / Momentum*)
Reward keeping rallies alive like *Hangtime!*:
- **Hot Hand** *(V1)*: Each consecutive clean touch by your 3v3 side multiplies the next spike's power (`×1.08` → `×1.16` → `×1.25`).
- **Rally Fever** *(V1)*: After 6+ net crossings in a single rally, your whole team enters *Fever* (+20% jump & speed until the point ends).
- **Ace Snowball** *(V1)*: Scoring an ace/kill adds +1 stack of Power (`×1.05`, capped) for the rest of the set.
- **First Blood** *(V1)*: First spike of every rally gets a `×1.25` multiplier.

### D. Defensive-to-Offensive Conversions (*Pyromaniac / Lusty Blood*)
Turn danger and saves into weapons:
- **Counter-Punch** *(V1)*: Every successful dive/dig charges the *next* attack on your side with +30% spike power.
- **Mirror Wall** *(V2)*: Clean blocks reflect 110% of the incoming spike speed straight back down.
- **Second Wind** *(V1)*: Dropping a point grants your team +15% jump & move speed on the *next* rally (stacks once).
- **Block Hang-Time** *(V1 · #Block)*: Blocks hang noticeably longer at jump apex, making net timing far more forgiving against hard spikes.
- **Safety Net** *(V1)*: Once per set, negate an opponent's set/match point and replay the rally.

### E. Squad / Companion Scaling (*BFFs! / Hive Mind*)
Built specifically for **3v3** with 2 CPU teammates:
- **BFFs!** *(V1)*: Both CPU teammates get +20% jump, speed, and spike power (bigger impact than buffing just yourself).
- **Libero Link** *(V1)*: Whenever a teammate gets the first touch (pass), your jump height boosts +18% for that rally.
- **Triple Threat** *(V1)*: Your team's AI teammates play one difficulty tier smarter and read opponent tips faster.
- **One-Two Punch** *(V1 · #Set / #Squad)*: Clean 2-touch / quick-tempo attacks get a `×1.25` power burst and faster recovery.
- **Pack Tactics** *(V2)*: Two blockers jump together with wider effective coverage when the opponent swings from the front row.

### F. Cursed / Devil Deal (*Glass Cannon / High-Risk*)
- **No Mercy** *(Cursed)*: `×1.40` team spike power, but unforced errors (out/net) give the opponent **+1 bonus point**.
- **Heavy Gravity** *(Cursed)*: +25% ball gravity for *both* sides; win the round to gain **2 item picks** instead of 1.
- **Limit Break** *(Late-Run / ROUNDS Comeback)*: Pushes one chosen core stat past its normal cap — over-leveling risk applies (e.g., max-power Serves/Spikes can overshoot out-of-bounds unless timed carefully).
- **Tiny Heart** *(Devil Deal)*: Trade 1 max Heart immediately for a guaranteed Rare/Overhaul item + `×1.20` base jump.

## 3. Example Synergies (Why It Feels Like Isaac)

| Combo | Effect |
|---|---|
| **Moonshot + First Blood + Meteor Spike** | Floaty, unmissable sets → huge apex swing → blistering steep finisher |
| **Counter-Punch + Magnet Hands + Rally Fever** | Unkillable 3v3 defense that charges monstrous counter-spikes in long rallies |
| **BFFs! + Triple Threat + Libero Link** | Your 2 CPU teammates become monsters who tee you up with buffed jumps every rally |
| **Brimstone Serve + Sniper Line** | Blistering jump serves that bend away from the receiving libero |
| **Heavy Gravity + Rubber Ball** | Chaotic hyper-fast pinball rallies where blocks turn into instant kills |

## 4. Ladder Scaling (3v3 Bracket)

| Round | Opponent | Set Target | Enemy Modifiers |
|---|---|---|---|
| 1 | Rookies | First to 5 | None |
| 2 | Club Squad *(Speedsters / Walls)* | First to 5 | 1 random modifier (e.g., *Tall Frontline*, *Rocket Servers*) |
| 3 | Varsity *(Power Hitters)* | First to 7 | 1 Elite modifier (e.g., *Scrappy Digs*, *Sprint Squad*) |
| 4 | Semifinals | First to 7 | 1–2 modifiers + optional *Devil Deal* / *Limit Break* |
| 5 (Boss) | Champions | First to 11 | 2 Boss modifiers (e.g., *Tall Frontline* + *Rocket Servers*) |

## 5. PvP Mode (*ROUNDS*-Style Draft)

A second mode built on the **exact same item engine**:

- **Format:** Local 3v3 (or 1v1 / 2v2 if supported by the game's local mode) — **First to 5 rounds** (short sets, e.g., First to 5 or 7 points per round).
- **Catch-up Draft (*ROUNDS* loop):** After every round, the **losing side** picks **1 of 5 cards** (stacked permanently for the rest of the match). The winner gets nothing — so matches naturally escalate and stay close.
- **Trade-off Cards (*ROUNDS* flavor):** Mix clean upgrades with spicy dual-edged cards, reusing our Cursed/Overhaul pool:
  - *Brimstone Serve*: Huge serve speed, tighter out-of-bounds margin.
  - *Heavy Gravity*: Faster, heavier ball for **both** teams.
  - *Glass Cannon*: `×1.35` spike power, smaller dig/receive forgiveness.
  - *Moonshot*: Huge set hang-time & jump window, slower horizontal set speed.
  - *Mirror Wall*: Harder block reflections, slightly slower ground recovery.
- **Draft Reset:** First team to 5 round wins takes the match; option to **Rematch** (clean slate) or **Overtime Draft** (keep cards, first to 3).

## 6. Charged Active Abilities (*Volleyball Legends*-Inspired)

In addition to passive Isaac/Hangtime! items, every player gets **1 Active Ability slot** (triggered on a dedicated key, e.g., `Q` / `LB`). It **charges via court actions** (touches, digs, sets, blocks, points) and creates huge highlight moments in both 3v3 Tournament and *ROUNDS* PvP:

| Tier | Ability | Effect |
|---|---|---|
| Common | **Sprint Burst** | Short high-speed dash to chase down wide/tip balls (*Super Sprint* style) |
| Common | **Slide Save** | Extended dive range & recovery speed for desperate digs (*Rolling Thunder* style) |
| Common | **Team Hype** | Small charge boost + temporary speed/timing buff for your 2 CPU teammates |
| Rare | **Boom Jump** | Massive vertical jump boost for hitting over blocks or reaching high balls |
| Rare | **Sky Stall** | High looping stall ball that buys your whole squad time to reset (*Moonball* style) |
| Legendary | **Zero-G Set** | Suspends the set briefly with extra hang-time for fast minus-tempo swings |
| Legendary | **Steel Wall** | Reinforced block that slams incoming spikes straight down onto the opponent's floor |
| Godly | **Curve Spike** | Bends your spike sharply horizontally/vertically mid-flight around blockers |
| Godly | **Air Feint** | Mid-air angle/momentum shift to dodge a static block wall (*Redirection Jump* style) |
| Godly | **Overdrive** | Short burst boosting all physical stats (spike, jump, serve, block) |
| Secret | **Block Breaker** | High-velocity spike that punches straight through opponent blocks |
| Secret | **Magnetic Pull** | Gently pulls an awkward ball into your optimal receive/contact zone |
| Secret | **4th Touch** | Grants 1 legal extra team touch to rescue a blown rally |

**Design note:** In V1, we'll build the **charge meter + active trigger** framework using 3 easy-to-hook actives (*Sprint Burst*, *Boom Jump*, *Overdrive*), then add trajectory/rule-bending ones (*Curve Spike*, *Zero-G Set*, *Block Breaker*, *4th Touch*) once live ball & touch-count hooks are confirmed.

## 7. Styles System (*Volleyball Legends*–Inspired Loadouts & Evolutions)

Instead of gacha spins, **Styles** are your baseline **8-stat template** (**Block, Bump, Dive, Jump, Serve, Set, Speed, Spike**) — earned/unlocked through runs and draftable as **Evolutions**:

| Tier | Style Concept | Stat Focus (Peak / Weak) | Signature Passive / Evo Twist |
|---|---|---|---|
| Starter (Common) | **All-Rounder** | Balanced across all 8 stats | Flexible starter; can evolve into any specialized style mid-run |
| Common / Rare | **Rookie Ace** | High Spike/Jump, low Set/Bump | +5% power on clean approach swings |
| Common / Rare | **Guardian** | High Bump/Dive/Speed, low Spike | Faster dive recovery + cleaner first passes |
| Legendary | **Iron Pillar** | High Block/Jump, low Speed | Wider effective block zone; +10% block knockback |
| Legendary | **Conductor** | High Set/Speed, low Block | Teammates approach slightly faster on your sets |
| Godly | **Sky King** | Extreme Jump/Spike, mid Defense | Higher hit ceiling; unlocks *Timeskip* air-control passive |
| Godly | **Server Specialist** | Extreme Serve/Spike, low Dive | Bigger jump-serve velocity window & flatter arc |
| Secret / Evo | **Timeskip Ace** | All-high offense/jump skew | Evolved form unlocked mid-run (Round 3+) or via Boss win; amplifies *Active Ability* charge rate |
| Secret / Evo | **Phantom Setter** | All-high Set/Speed/Jump | Evolved setter that grants bonus power on minus-tempo quick attacks |

### Mid-Run Style Transformations (*Isaac* Guppy-Style Sets)
Every passive item and active ability carries **1–2 Synergy Tags** (`#Spike`, `#Jump`, `#Block`, `#Set`, `#Defense`, `#Serve`, `#Squad`). Collecting **3 items/abilities with the same tag** in a run automatically triggers a **Style Transformation** mid-run — granting that Style's stat skew, passive, and a banner callout (even if you started as *All-Rounder*!):

| Required Tag (×3) | Unlocked Style (Mid-Run) | Bonus Transformation Effect |
|---|---|---|
| `#Jump` + `#Spike` (3 total) | **Sky King** | Higher hit ceiling + air-control passive |
| `#Block` (×3) | **Iron Pillar** | Wider effective block zone + slam knockback |
| `#Set` (×3) | **Conductor** | Faster teammate approaches + cleaner apex sets |
| `#Defense` (×3) | **Guardian** | Faster dive recovery + larger receive window |
| `#Serve` (×3) | **Server Specialist** | Flatter jump-serve arc + bigger velocity window |
| `#Squad` (×3) | **Triple Threat** *(3v3 Evo)* | Both CPU teammates mirror your Style's peak stat boost |
| *Evolved Style + 3 matching tags* | **Timeskip Ace** / **Phantom Setter** | Secret/Evo transformation: amplified *Active Ability* charge rate & power |

### How Styles Fit Both Modes
- **3v3 Tournament:** Pick a starter **Style** at Run Start (or start *All-Rounder* and chase a mid-run Transformation). Your 2 CPU teammates also get complementary styles. After **Round 3** (or by hitting 3 matching tags), you can **Transform / Evolve**.
- **PvP (*ROUNDS*):** Both teams start equal (e.g., *All-Rounder* or matched starter Styles); stacking 3 synergistic cards between rounds triggers the **Transformation** live as a comeback/power spike!
- **Meta-Progression:** Unlock higher-tier starter Styles in `user://roguelike_save.json` by triggering their Transformation in a run (no Yen gacha needed).

## 8. V1 Implementation Scope (Hook-First)

1. Build the `override.cfg` autoload + **runtime scene inspector** (confirm live node paths in Godot 4.7.1 for 3v3 players, bots, ball, velocity, score, and set-end).
2. Implement **shared item engine** + **V1 subset** first (no custom shaders needed):
   - **Tournament mode:** 3-round 3v3 ladder, 3 Hearts, `CanvasLayer` draft overlay.
   - **PvP (*ROUNDS*) mode:** Loser-picks-1-of-5 between short rounds (same card pool & overlay).
   - 8 V1-tagged items across the Isaac categories (*Meteor Spike*, *Magnet Hands*, *Hot Hand*, *Rally Fever*, *Counter-Punch*, *Second Wind*, *BFFs!*, *Libero Link*).
3. Add **V2 physics/curve items** (*Knuckleball*, *Sniper Line*, *Brimstone Serve*, *Bullet Time*, *Mirror Wall*) once we verify the ball velocity/physics hooks in the live tree.
