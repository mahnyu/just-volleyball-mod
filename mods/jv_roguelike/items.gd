extends RefCounted
## High-impact Item & Active Ability Catalog (12 Actives + 14 Passives = 26 total).
## Built around Just Volleyball's real verified runtime hooks.

const TRANSFORMATIONS := {
	"Block": "Iron Pillar",
	"Set": "Conductor",
	"Defense": "Guardian",
	"Serve": "Server Specialist",
	"Squad": "Triple Threat",
	"Spike": "Sky King",
	"Jump": "Sky King"
}

const ITEMS := [
	# --- 14 Balanced, Game-Warping Passives ---
	{
		"id": "slam_dunk",
		"name": "Slam Dunk",
		"tier": "Common",
		"category": "Ball Overhaul",
		"tags": ["Spike"],
		"desc": "Downward spikes crush steeper (tip_drop + 1.45x gravity + -2.5 vel.y)."
	},
	{
		"id": "magnet_hands",
		"name": "Magnet Hands",
		"tier": "Common",
		"category": "Control",
		"tags": ["Defense"],
		"desc": "While bumping/setting on the ground, pulls falling balls within 5m toward your hands."
	},
	{
		"id": "double_impact",
		"name": "Double Impact",
		"tier": "Uncommon",
		"category": "Ball Overhaul",
		"tags": ["Spike", "Set"],
		"desc": "2nd+ touch downward attacks blast at x1.25 velocity with heavy hitstop."
	},
	{
		"id": "ghost_touch",
		"name": "Ghost Touch",
		"tier": "Uncommon",
		"category": "Conversion",
		"tags": ["Defense"],
		"desc": "Once per rally, auto-clears touch_barred for an illegal 4th-touch save."
	},
	{
		"id": "rally_fever",
		"name": "Rally Fever",
		"tier": "Uncommon",
		"category": "Rally Chain",
		"tags": ["Jump", "Squad"],
		"desc": "At 4+ net crossings: whole team gets unlimited stamina, max jump & +20% ball pace."
	},
	{
		"id": "bffs",
		"name": "BFFs!",
		"tier": "Uncommon",
		"category": "Squad",
		"tags": ["Squad"],
		"desc": "Both CPU teammates blast attacks at x1.40 power (passes/sets untouched) + unlimited stamina."
	},
	{
		"id": "block_hang_time",
		"name": "Block Hang-Time",
		"tier": "Common",
		"category": "Defense",
		"tags": ["Block"],
		"desc": "Blocks hang noticeably longer at jump apex near the net."
	},
	{
		"id": "rubber_floor",
		"name": "Super Bounce",
		"tier": "Common",
		"category": "Ball Overhaul",
		"tags": ["Block", "Defense"],
		"desc": "Defensive/block hits keep extra horizontal speed (x1.22 XZ) for fast counters."
	},
	{
		"id": "clutch_gene",
		"name": "Clutch Gene",
		"tier": "Rare",
		"category": "Rally Chain",
		"tags": ["Spike", "Jump"],
		"desc": "While trailing in score, your team gains +22% strike power & 1.35x jump cap."
	},
	{
		"id": "ace_snowball",
		"name": "Ace Hunter",
		"tier": "Uncommon",
		"category": "Rally Chain",
		"tags": ["Serve"],
		"desc": "Scoring points while serving stacks +12% power (up to 3 stacks, resets on point lost)."
	},
	{
		"id": "second_wind",
		"name": "Second Wind",
		"tier": "Common",
		"category": "Conversion",
		"tags": ["Defense", "Squad"],
		"desc": "Losing a point grants unlimited stamina & +15% power on the next rally."
	},
	{
		"id": "heavy_ball",
		"name": "Heavy Ball",
		"tier": "Rare",
		"category": "Ball Overhaul",
		"tags": ["Spike", "Block"],
		"desc": "1.30x ball gravity for both sides — faster, heavier rallies & sharper kills."
	},
	{
		"id": "curve_master",
		"name": "Spin Doctor",
		"tier": "Uncommon",
		"category": "Control",
		"tags": ["Serve", "Spike"],
		"desc": "Serves & attacks bend cleanly (±2.6 curve) away from static defenders."
	},
	{
		"id": "counter_punch",
		"name": "Counter-Punch",
		"tier": "Uncommon",
		"category": "Conversion",
		"tags": ["Defense", "Spike"],
		"desc": "A 1st-touch dig charges your team's next attack for x1.30 power + hitstop."
	},
	# --- 12 Rule-Breaking Active Abilities [Q] ---
	{
		"id": "railgun",
		"name": "Railgun",
		"kind": "active",
		"tier": "Godly",
		"category": "Active [Q]",
		"tags": ["Spike"],
		"desc": "Next strike fires at x1.40 velocity (capped at 40 m/s) with heavy hitstop & crush."
	},
	{
		"id": "flash_step",
		"name": "Flash Step",
		"kind": "active",
		"tier": "Rare",
		"category": "Active [Q]",
		"tags": ["Jump", "Defense"],
		"desc": "Dashes to the ball's predicted landing on your side with an upward hop."
	},
	{
		"id": "tractor_pull",
		"name": "Tractor Pull",
		"kind": "active",
		"tier": "Secret",
		"category": "Active [Q]",
		"tags": ["Defense"],
		"desc": "Pulls the ball right into your hands as a clean high pop-up."
	},
	{
		"id": "time_freeze_set",
		"name": "Time-Freeze Set",
		"kind": "active",
		"tier": "Legendary",
		"category": "Active [Q]",
		"tags": ["Set"],
		"desc": "Dips time_scale (0.45x) & sets ball gravity to 0.25x so it hangs right above you."
	},
	{
		"id": "knuckle_chaos",
		"name": "Knuckle Chaos",
		"kind": "active",
		"tier": "Godly",
		"category": "Active [Q]",
		"tags": ["Serve", "Spike"],
		"desc": "Next hit becomes a float-serve knuckleball with strong oscillating curve."
	},
	{
		"id": "boom_jump",
		"name": "Boom Jump",
		"kind": "active",
		"tier": "Rare",
		"category": "Active [Q]",
		"tags": ["Jump"],
		"desc": "Instant massive vertical launch (vy=12.5) + 1.65x jump cap + apex hang."
	},
	{
		"id": "mirror_serve",
		"name": "Mirror Serve",
		"kind": "active",
		"tier": "Rare",
		"category": "Active [Q]",
		"tags": ["Serve"],
		"desc": "Arms a fast, late-bending serve line drive (x1.32 vel + tip_drop + ±3.8 curve)."
	},
	{
		"id": "black_hole",
		"name": "Gravity Well",
		"kind": "active",
		"tier": "Secret",
		"category": "Active [Q]",
		"tags": ["Block", "Defense"],
		"desc": "Stalls the ball in mid-air (0.15x speed, 0.08x gravity) for ~1.1s to scramble reads."
	},
	{
		"id": "sky_walk",
		"name": "Air Step",
		"kind": "active",
		"tier": "Rare",
		"category": "Active [Q]",
		"tags": ["Jump"],
		"desc": "Mid-air double-jump boost (vy=9.5) + forward burst to reach bad sets."
	},
	{
		"id": "brick_wall",
		"name": "Iron Repulse",
		"kind": "active",
		"tier": "Legendary",
		"category": "Active [Q]",
		"tags": ["Block"],
		"desc": "Next opponent shot gets slammed straight back down (x1.25 inverted Z, vy=-6.0)."
	},
	{
		"id": "blink_save",
		"name": "Emergency Dive",
		"kind": "active",
		"tier": "Common",
		"category": "Active [Q]",
		"tags": ["Defense"],
		"desc": "Lunges 40% closer to the ball's XZ and resets dive_cooldown to 0."
	},
	{
		"id": "turbo_tempo",
		"name": "Minus Tempo",
		"kind": "active",
		"tier": "Legendary",
		"category": "Active [Q]",
		"tags": ["Set", "Squad"],
		"desc": "Next set fires razor-fast & low (x1.35 XZ, 1.4x gravity) to beat blockers."
	}
]


static func roll_choices(count: int, owned_ids: Array) -> Array:
	var pool: Array = []
	for item in ITEMS:
		if not owned_ids.has(item["id"]):
			pool.append(item)
	if pool.size() < count:
		pool = ITEMS.duplicate()
	pool.shuffle()
	return pool.slice(0, mini(count, pool.size()))


static func roll_passives(count: int, owned_ids: Array) -> Array:
	var pool: Array = []
	for item in ITEMS:
		if item.get("kind", "passive") != "active" and not owned_ids.has(item["id"]):
			pool.append(item)
	if pool.size() < count:
		for item in ITEMS:
			if item.get("kind", "passive") != "active" and not pool.has(item):
				pool.append(item)
	pool.shuffle()
	return pool.slice(0, mini(count, pool.size()))
