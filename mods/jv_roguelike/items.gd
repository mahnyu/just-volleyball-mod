extends RefCounted
## V1 Item & Synergy Catalog (mirrors docs/roguelike-design.md v0.7)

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
	{
		"id": "meteor_spike",
		"name": "Meteor Spike",
		"tier": "Common",
		"category": "Ball Overhaul",
		"tags": ["Spike"],
		"desc": "Spikes gain extra downward velocity and steeper drop angle."
	},
	{
		"id": "magnet_hands",
		"name": "Magnet Hands",
		"tier": "Common",
		"category": "Control",
		"tags": ["Defense"],
		"desc": "Larger receive/dig forgiveness window and cleaner pop-up height."
	},
	{
		"id": "hot_hand",
		"name": "Hot Hand",
		"tier": "Common",
		"category": "Rally Chain",
		"tags": ["Spike"],
		"desc": "Each consecutive clean touch multiplies next spike power (x1.08 -> x1.25)."
	},
	{
		"id": "rally_fever",
		"name": "Rally Fever",
		"tier": "Uncommon",
		"category": "Rally Chain",
		"tags": ["Jump", "Squad"],
		"desc": "After 6+ net crossings in a rally, whole team gains +20% jump & speed."
	},
	{
		"id": "counter_punch",
		"name": "Counter-Punch",
		"tier": "Uncommon",
		"category": "Conversion",
		"tags": ["Defense", "Spike"],
		"desc": "Each successful dive/dig charges the next attack with +30% spike power."
	},
	{
		"id": "block_hang_time",
		"name": "Block Hang-Time",
		"tier": "Common",
		"category": "Defense",
		"tags": ["Block"],
		"desc": "Blocks hang longer at jump apex for forgiving timing."
	},
	{
		"id": "one_two_punch",
		"name": "One-Two Punch",
		"tier": "Uncommon",
		"category": "Squad",
		"tags": ["Set", "Squad"],
		"desc": "Clean 2-touch / quick-tempo attacks gain x1.25 power and faster recovery."
	},
	{
		"id": "bffs",
		"name": "BFFs!",
		"tier": "Uncommon",
		"category": "Squad",
		"tags": ["Squad"],
		"desc": "Both CPU teammates get +20% jump, speed, and spike power."
	},
	{
		"id": "libero_link",
		"name": "Libero Link",
		"tier": "Common",
		"category": "Squad",
		"tags": ["Defense", "Jump"],
		"desc": "Whenever a teammate passes first touch, your jump boosts +18%."
	},
	{
		"id": "guided_set",
		"name": "Guided Set",
		"tier": "Common",
		"category": "Control",
		"tags": ["Set"],
		"desc": "Teammate sets track closer to your jump apex."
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
