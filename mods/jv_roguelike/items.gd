extends RefCounted
## Curated, zero-dud Item & Active Ability Catalog (9 Actives + 11 Passives = 20 total).
## Every item is built around Just Volleyball's real verified runtime hooks.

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
	# --- 11 Always-Useful Passives ---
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
		"id": "clutch_gene",
		"name": "Clutch Gene",
		"tier": "Rare",
		"category": "Rally Chain",
		"tags": ["Spike", "Jump"],
		"desc": "While trailing in score, your team gains +22% strike power & 1.35x jump cap."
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
	# --- 9 Distinct, High-Impact Active Abilities [Q] ---
	{
		"id": "railgun",
		"name": "Railgun",
		"kind": "active",
		"tier": "Godly",
		"category": "Active [Q]",
		"cooldown": 12.0,
		"tags": ["Spike"],
		"desc": "Next strike fires at x1.40 velocity (capped at 40 m/s) with heavy hitstop & crush. (12s cd)"
	},
	{
		"id": "flash_step",
		"name": "Flash Step",
		"kind": "active",
		"tier": "Rare",
		"category": "Active [Q]",
		"cooldown": 8.0,
		"tags": ["Jump", "Defense"],
		"desc": "Dashes to the ball's predicted landing on your side with an upward hop. (8s cd)"
	},
	{
		"id": "tractor_pull",
		"name": "Tractor Pull",
		"kind": "active",
		"tier": "Secret",
		"category": "Active [Q]",
		"cooldown": 9.0,
		"tags": ["Defense"],
		"desc": "Arms next touch: redirects your hit strictly inbounds to a clean front-center set. (9s cd)"
	},
	{
		"id": "time_freeze_set",
		"name": "Time-Freeze Set",
		"kind": "active",
		"tier": "Legendary",
		"category": "Active [Q]",
		"cooldown": 11.0,
		"tags": ["Set"],
		"desc": "Arms next touch: slows time (0.45x) and floats the ball (0.25g) on contact for a hang-time set. (11s cd)"
	},
	{
		"id": "knuckle_chaos",
		"name": "Knuckle Chaos",
		"kind": "active",
		"tier": "Godly",
		"category": "Active [Q]",
		"cooldown": 13.0,
		"tags": ["Serve", "Spike"],
		"desc": "Next hit becomes a float-serve knuckleball with strong oscillating curve. (13s cd)"
	},
	{
		"id": "boom_jump",
		"name": "Boom Jump",
		"kind": "active",
		"tier": "Rare",
		"category": "Active [Q]",
		"cooldown": 6.5,
		"tags": ["Jump"],
		"desc": "Instant massive vertical launch (vy=12.5) + 1.65x jump cap + apex hang. (6.5s cd)"
	},
	{
		"id": "sky_walk",
		"name": "Air Step",
		"kind": "active",
		"tier": "Rare",
		"category": "Active [Q]",
		"cooldown": 5.0,
		"tags": ["Jump"],
		"desc": "Mid-air double-jump boost (vy=9.5) + forward burst to reach bad sets. (5s cd)"
	},
	{
		"id": "brick_wall",
		"name": "Iron Repulse",
		"kind": "active",
		"tier": "Legendary",
		"category": "Active [Q]",
		"cooldown": 14.0,
		"tags": ["Block"],
		"desc": "Next opponent shot gets slammed straight back down (x1.25 inverted Z, vy=-6.0). (14s cd)"
	},
	{
		"id": "turbo_tempo",
		"name": "Minus Tempo",
		"kind": "active",
		"tier": "Legendary",
		"category": "Active [Q]",
		"cooldown": 15.0,
		"tags": ["Set", "Squad"],
		"desc": "Slows time to 0.45x for everyone except the closest teammate hitter (moves normal speed, next spike x1.35). (15s cd)"
	}
]


static var _rng: RandomNumberGenerator = null


static func get_cooldown(ability_id: String) -> float:
	for item in ITEMS:
		if item.get("id", "") == ability_id:
			return float(item.get("cooldown", 10.0))
	return 10.0


static func _get_rng() -> RandomNumberGenerator:
	if _rng == null:
		_rng = RandomNumberGenerator.new()
		_rng.randomize()
	return _rng


static func _shuffle(arr: Array) -> void:
	var rng := _get_rng()
	for i in range(arr.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = arr[i]
		arr[i] = arr[j]
		arr[j] = tmp


static func roll_choices(count: int, owned_ids: Array) -> Array:
	var pool: Array = []
	for item in ITEMS:
		if not owned_ids.has(item["id"]):
			pool.append(item)
	if pool.size() < count:
		pool = ITEMS.duplicate()
	_shuffle(pool)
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
	_shuffle(pool)
	return pool.slice(0, mini(count, pool.size()))
