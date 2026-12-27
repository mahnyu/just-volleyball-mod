extends RefCounted
## High-impact Item & Active Ability Catalog (rebuilt around Just Volleyball's real hooks).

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
	# --- 6 Unmistakable Passives ---
	{
		"id": "slam_dunk",
		"name": "Slam Dunk",
		"tier": "Common",
		"category": "Ball Overhaul",
		"tags": ["Spike"],
		"desc": "Downward spikes crush steep (tip_drop + 2.0x gravity + -5.0 vel.y)."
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
		"desc": "2nd+ touch attacks blast at x1.45 velocity with heavy hitstop."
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
		"desc": "Both CPU teammates blast at x1.40 power with unlimited stamina & +35% jump cap."
	},
	{
		"id": "block_hang_time",
		"name": "Block Hang-Time",
		"tier": "Common",
		"category": "Defense",
		"tags": ["Block"],
		"desc": "Blocks hang noticeably longer at jump apex near the net."
	},
	# --- 6 Rule-Breaking Active Abilities [Q] ---
	{
		"id": "railgun",
		"name": "Railgun",
		"kind": "active",
		"tier": "Godly",
		"category": "Active [Q]",
		"tags": ["Spike"],
		"desc": "Next strike fires at x1.75 velocity with heavy hitstop & downward crush."
	},
	{
		"id": "flash_step",
		"name": "Flash Step",
		"kind": "active",
		"tier": "Rare",
		"category": "Active [Q]",
		"tags": ["Jump", "Defense"],
		"desc": "Instantly dashes you to the ball's predicted landing spot with a hop."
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
