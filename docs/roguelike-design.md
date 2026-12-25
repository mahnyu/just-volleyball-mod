# Just Volleyball — Roguelike Mod Design (v0.1 Draft)

Design only — no mod code yet. Every mechanic below is scoped to what a Godot `override.cfg` autoload + runtime scene-tree hook can control without decrypting `volleyball.pck`.

## 1. Core Run Loop

A single run is a **5-match tournament ladder** (about 15–20 minutes):

1. **Start Run** — Choose a starting **Archetype** (one passive stat skew + one starter perk).
2. **Play Set** — Short set (**First to 7**, win by 2) against an enemy team with a rising AI tier and a visible **Enemy Trait**.
3. **Win** → **Draft Screen** (overlay via `CanvasLayer`): pick **1 of 3 Perks**, or take a **Risk** (cursed perk / harder next trait for Rare odds).
4. **Lose** → Lose **1 Heart** (start with **3 Hearts**). Retry the same floor or forfeit the run.
5. **Floor 5 (Boss Set)** — First to 11 against Max AI + 2 stacked Enemy Traits. Winning completes the run and records the build to `user://roguelike_save.json`.

## 2. Starting Archetypes

| Archetype | Stat Skew | Starter Perk | Playstyle |
|---|---|---|---|
| **Ace** | +10% Spike, -5% Speed | *Heavy Arm* — First spike each rally gets +15% power | Big finishers |
| **Libero** | +15% Speed, -5% Jump | *Second Wind* — Faster recovery / easier digs | Outlast rallies |
| **Setter** | +10% Jump, +5% Set Accuracy | *Tempo Call* — Bonus power on quick/2nd-touch attacks | Team synergy |
| **Glass Cannon** | +20% Spike, -1 Heart | *All-In* — Start with 1 bonus Rare perk | High-risk speedrun |

## 3. Ladder Scaling (Floors 1–5)

| Floor | Set Target | Enemy AI Tier | Enemy Trait Count | Draft Rarity Odds |
|---|---|---|---|---|
| 1 | First to 7 | Easy / Rookie | 0 | 80% Common / 20% Uncommon |
| 2 | First to 7 | Normal | 1 | 60% / 35% / 5% Rare |
| 3 | First to 7 | Hard | 1 (Elite) | 45% / 40% / 15% |
| 4 | First to 7 | Very Hard | 1–2 | 30% / 45% / 25% |
| 5 (Boss) | First to 11 | Max | 2 (Boss pair) | Run completion / Trophy |

*(Floor scores can be tuned after we verify whether match score limits are directly editable in the live scene tree.)*

## 4. Perk Pool (Initial 16)

### Offense (*Cannon*)
- **Heavy Arm** (Common): +12% spike power.
- **Topspin** (Common): +10% serve power.
- **Low Ceiling** (Uncommon): Spikes travel faster with steeper drop angle (if velocity hook is exposed).
- **Ace Hunter** (Uncommon): Scoring on a serve gives +20% power for the next rally.
- **Overdrive** (Rare): Every 3rd point won grants a temporary +35% spike power burst.

### Defense (*Wall*)
- **Spring Shoes** (Common): +10% jump height.
- **Quick Feet** (Common): +12% movement speed.
- **Iron Forearms** (Uncommon): Larger / more forgiving dig timing or reduced knockback.
- **Brick Wall** (Uncommon): Successful blocks bounce back harder toward the opponent's court.
- **Safety Net** (Rare): Once per set, ignore the first point the opponent would win on match point.

### Economy & Tempo (*Floor General*)
- **Momentum** (Common): +4% all team stats per consecutive point scored (resets on opponent point).
- **Team Spirit** (Uncommon): +6% stats to all CPU teammates on your side.
- **Scouting Report** (Uncommon): Shows the enemy's next trait/AI modifier earlier and grants +1 draft reroll per floor.
- **Clutch Gene** (Rare): +20% jump and spike when trailing in score.

### Cursed / Risk-Reward
- **No Mistakes** (Cursed / Rare): +35% spike & jump, but every unforced error (out/net) gives the opponent +1 bonus point.
- **Heavy Ball** (Cursed / Uncommon): Gravity/ball speed increased by 20% for *both* sides; win the floor to gain an extra perk pick.

## 5. Enemy Traits (Modifiers)

- **Tall Frontline**: Enemy +12% block/jump height.
- **Rocket Servers**: Enemy +20% serve speed.
- **Scrappy Digs**: Enemy AI reaction/defense tier bumped up by 1.
- **Sprint Squad**: Enemy +15% move speed.
- **Double Touch? No Mercy**: Enemy starts every set up 1–0.
- **Sudden Death** (Boss option): First to 5, no win-by-2.

## 6. Meta-Progression (Keep It Light)

Saved in `user://roguelike_save.json`:
- Highest floor reached, fastest win, win streak.
- Unlock new archetypes or perks by hitting simple milestones (e.g., beat Floor 3 once, win a set 7–0, win with *Glass Cannon*).

## 7. V1 Prototype Scope vs Later

- **V1 (Prove the hooks):**
  1. `override.cfg` autoload + runtime scene inspector (confirm node paths for players, bots, score, set end, and stats).
  2. Flat 3-floor run, 3 Hearts, 6 Common/Uncommon stat perks (jump, speed, spike, serve, teammate buff, clutch).
  3. Basic `CanvasLayer` draft card screen between sets + JSON save.
- **V2 (Full roguelike feel):**
  - Archetypes, Boss floor, Enemy Traits, Cursed perks, rerolls, unlocks, audio/visual juice.

## 8. Open Questions Before Coding

1. **Game mode:** 6v6 solo (with CPU teammates, like VolleyTactics) or 2v2/3v3?
2. **Draft style:** Simple stat perks first (fastest to verify), or include ball-physics/cursed modifiers from day one?
3. **Set length:** Short sets (First to 7) or standard matches?
