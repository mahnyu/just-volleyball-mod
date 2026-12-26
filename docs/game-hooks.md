# Just Volleyball — Live Runtime Hook Map (Godot 4.7.1)

Captured via `JVRLMod` `F8` runtime dump in `res://game/main/main.tscn` (3v3 local match).

## `/root/Main` (`res://game/main/main.gd`)
- `player` (`CharacterBody3D`, local player)
- `ball` (`Node3D`, match ball)

## `/root/Main/Ball` (`res://game/ball/ball.gd`)
- **Signals:** `struck`, `bounced`, `net_hit`, `wall_hit`, `antenna_hit`
- **Physics / shot properties:**
  - `vel` (`Vector3`) — direct velocity
  - `curve` (`float`) — lateral/curve spin
  - `float_serve` (`bool`), `float_seed` (`int`) — knuckleball wobble
  - `tip_drop` (`bool`) — steep drop / hook tip
  - `dive_g` (`float`) — gravity multiplier (default `1.0`)
  - `hitstop_left` (`float`), `spike_lock` (`float`)
- **Rally state:**
  - `cross_seq` (`int`) — net crossings in current rally
  - `strike_seq` (`int`) — strike counter
  - `combo_tier` (`int`), `dig_weight` (`float`)
  - `last_hit_power` (`float`), `last_hit_kind` (`int`), `last_hit_momentum` (`float`)
  - `strike_source`, `hit_by`
  - `predicted_landing` (`Vector3`), `predicted_landing_valid` (`bool`)

## Players (`/root/Main/Player` & `/root/Main/@CharacterBody3D*`, `res://game/player/player.gd`)
- **Identity:** `team_side` (`1` / `-1`), `is_bot` (`bool`), `is_captain` (`bool`), `serving` (`bool`)
- **Stats / stamina / movement:** `stamina` (`float`), `stamina_locked`, `stamina_unlimited`, `sprinting`, `dive_cooldown`, `jump_charge_cap`
- **Touch & legality:** `team_touches`, `contact_state`, `touch_barred`, `touch_barred_self`, `contact_enabled`
- **Last hit feedback:** `last_touch_power`, `last_touch_charge`, `last_perfect`, `aim_point`, `block_lane`

## `/root/Main/UiLayer/Hud` (`res://game/ui/hud.gd`)
- `you_score` (`Label`), `opp_score` (`Label`), `banner_label` (`Label`)
- `touch_label`, `action_label`, `serve_label`, `power_bar`

## `/root/Net` (`res://game/net/net.gd`)
- `team_size`, `cpu_difficulty`, `rule_points`, `rule_sets`, `rule_rate`, `rule_sweat`, `rule_collide`, `rule_serve`
