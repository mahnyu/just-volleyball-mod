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
	{
		"id": "quick_draw",
		"name": "Quick Draw",
		"tier": "Rare",
		"category": "Tempo",
		"tags": ["Set", "Spike"],
		"desc": "Your [Q] active ability recharges 25% faster."
	},
	{
		"id": "ace_hunter",
		"name": "Ace Hunter",
		"tier": "Rare",
		"category": "Serve",
		"tags": ["Serve", "Spike"],
		"desc": "Real serves gain +20% power and 1.25x drop gravity (never touches your toss)."
	},
	{
		"id": "paint_corner",
		"name": "Paint the Line",
		"tier": "Uncommon",
		"category": "Control",
		"tags": ["Spike", "Serve"],
		"desc": "Real attacks & serves gain sharp late tail-drop so shots dip inside the baseline."
	},
	{
		"id": "iron_hands",
		"name": "Iron Hands",
		"tier": "Common",
		"category": "Defense",
		"tags": ["Block", "Defense"],
		"desc": "1st-touch digs grant +12% bonus [Q] charge."
	},
	{
		"id": "adrenaline",
		"name": "Adrenaline",
		"tier": "Rare",
		"category": "Momentum",
		"tags": ["Jump", "Squad"],
		"desc": "Every point you score grants +12% [Q] charge & 3.5s unlimited team stamina."
	},
	{
		"id": "glass_cannon",
		"name": "Glass Cannon",
		"tier": "Legendary",
		"category": "Risk/Reward",
		"tags": ["Spike"],
		"desc": "Attacks hit +28% harder while you're tied or ahead (win fast, press the lead)."
	},
	{
		"id": "underdog",
		"name": "Underdog",
		"tier": "Legendary",
		"category": "Comeback",
		"tags": ["Defense", "Squad"],
		"desc": "While trailing by 2+ points: attacks hit +28% harder and [Q] recharges 30% faster."
	},
	{
		"id": "sky_hook",
		"name": "Sky Hook",
		"tier": "Uncommon",
		"category": "Aerial",
		"tags": ["Jump", "Set"],
		"desc": "Airborne attacks gain +16% power and extra hitstop."
	},
	{
		"id": "whiplash",
		"name": "Whiplash",
		"tier": "Legendary",
		"category": "Control",
		"tags": ["Spike", "Serve"],
		"desc": "Attacks & serves whip hard (±3.8 curve) opposite their horizontal direction."
	},
	{
		"id": "first_blood",
		"name": "First Blood",
		"tier": "Common",
		"category": "Clutch",
		"tags": ["Serve", "Spike"],
		"desc": "On 0-0 opening point or match point, your attacks & serves hit +25% harder."
	},
	{
		"id": "tempo_lock",
		"name": "Tempo Lock",
		"tier": "Secret",
		"category": "Synergy",
		"tags": ["Set", "Squad"],
		"desc": "Teammate spikes right after your touch hit +22% harder with hitstop."
	},
	{
		"id": "momentum_engine",
		"name": "Momentum Engine",
		"tier": "Godly",
		"category": "Streak",
		"tags": ["Jump", "Spike"],
		"desc": "Each consecutive point won stacks +10% attack power (up to +30%), resets on loss."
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
	},
	{
		"id": "quick_feint",
		"name": "Quick Feint",
		"kind": "active",
		"tier": "Common",
		"category": "Active [Q]",
		"cooldown": 5.5,
		"tags": ["Set", "Spike"],
		"desc": "Arms next attack: softens it into a dead-stop tip drop right over the block. (5.5s cd)"
	},
	{
		"id": "libero_roll",
		"name": "Libero Roll",
		"kind": "active",
		"tier": "Uncommon",
		"category": "Active [Q]",
		"cooldown": 7.0,
		"tags": ["Defense"],
		"desc": "Dive burst toward the ball's predicted landing on your side + full stamina refill. (7s cd)"
	},
	{
		"id": "sky_ace",
		"name": "Sky Ace",
		"kind": "active",
		"tier": "Rare",
		"category": "Active [Q]",
		"cooldown": 10.0,
		"tags": ["Serve"],
		"desc": "Arms next real serve hit: sharp curve + 1.35x dive drop (skips toss, capped at 1.25x). (10s cd)"
	},
	{
		"id": "phantom_cross",
		"name": "Phantom Cross",
		"kind": "active",
		"tier": "Secret",
		"category": "Active [Q]",
		"cooldown": 12.5,
		"tags": ["Spike", "Set"],
		"desc": "Arms next attack: snaps curve hard the opposite way after 0.25s + x1.25 power. (12.5s cd)"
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


static func tier_weight(tier: String, luck_bonus: float = 0.0) -> float:
	var luck := clampf(luck_bonus, 0.0, 1.0)
	match tier:
		"Common": return 1.00 * maxf(0.40, 1.0 - luck * 0.8)
		"Uncommon": return 0.90 * (1.0 + luck * 0.25)
		"Rare": return 0.65 * (1.0 + luck * 1.2)
		"Legendary": return 0.35 * (1.0 + luck * 2.0)
		"Secret": return 0.22 * (1.0 + luck * 2.2)
		"Godly": return 0.15 * (1.0 + luck * 2.5)
	return 0.5


static func roll_passives(count: int, owned_ids: Array, luck_bonus: float = 0.0) -> Array:
	var pool: Array = []
	for item in ITEMS:
		if item.get("kind", "passive") != "active" and not owned_ids.has(item["id"]):
			pool.append(item)
	if pool.size() < count:
		for item in ITEMS:
			if item.get("kind", "passive") != "active" and not pool.has(item):
				pool.append(item)
	# Weighted pick without replacement so luck_bonus genuinely lifts rarity odds for losers.
	var rng := _get_rng()
	var remaining := pool.duplicate()
	var picked: Array = []
	while picked.size() < count and not remaining.is_empty():
		var total_w := 0.0
		for it in remaining:
			total_w += tier_weight(str(it.get("tier", "Common")), luck_bonus)
		var r := rng.randf() * total_w
		var acc := 0.0
		var chosen_idx := remaining.size() - 1
		for i in range(remaining.size()):
			acc += tier_weight(str(remaining[i].get("tier", "Common")), luck_bonus)
			if r <= acc:
				chosen_idx = i
				break
		picked.append(remaining[chosen_idx])
		remaining.remove_at(chosen_idx)
	return picked


static func weighted_pick_one(pool: Array, luck_bonus: float = 0.0, rng: RandomNumberGenerator = null) -> Dictionary:
	if pool.is_empty():
		return {}
	var rgen := rng if rng != null else _get_rng()
	var total_w := 0.0
	for it in pool:
		total_w += tier_weight(str(it.get("tier", "Common")), luck_bonus)
	var r := rgen.randf() * total_w
	var acc := 0.0
	for i in range(pool.size()):
		acc += tier_weight(str(pool[i].get("tier", "Common")), luck_bonus)
		if r <= acc:
			return pool[i]
	return pool[pool.size() - 1]


## Roll a Pick-N draft guaranteed to contain 1 rarity-weighted active (excluding current_active_id when possible)
## and (count - 1) passives weighted by luck_bonus.
static func roll_draft_with_active(count: int, owned_ids: Array, current_active_id: String = "", luck_bonus: float = 0.0) -> Array:
	var picks: Array = roll_passives(maxi(0, count - 1), owned_ids, luck_bonus)
	var actives: Array = []
	for item in ITEMS:
		if item.get("kind", "passive") == "active" and str(item.get("id", "")) != current_active_id:
			actives.append(item)
	if actives.is_empty():
		for item in ITEMS:
			if item.get("kind", "passive") == "active":
				actives.append(item)
	if not actives.is_empty():
		picks.append(weighted_pick_one(actives, luck_bonus))
	_shuffle(picks)
	return picks
