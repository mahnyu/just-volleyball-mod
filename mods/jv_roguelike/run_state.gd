extends RefCounted
## Tracks current run state, synergy tag counts, mid-run Style Transformations, and meta save.

const SAVE_PATH := "user://roguelike_save.json"
const ItemDB = preload("items.gd")

var mode := "tournament_3v3"
var current_style := "All-Rounder"
var hearts := 3
var max_hearts := 3
var round_num := 1
var owned_ids: Array = []
var owned_items: Array = []
var unlocked_styles: Array = ["All-Rounder"]
var active_ability_id := "railgun"
var active_ability_name := "Railgun"
var active_charge := 100.0
var pvp_you_rounds := 0
var pvp_opp_rounds := 0
var best_round := 1
var champion_wins := 0


func has_item(item_id: String) -> bool:
	return owned_ids.has(item_id)


func add_charge(amount: float) -> void:
	active_charge = minf(100.0, active_charge + amount)


func active_cooldown() -> float:
	return maxf(1.0, ItemDB.get_cooldown(active_ability_id))


func remaining_cooldown() -> float:
	return maxf(0.0, (1.0 - active_charge / 100.0) * active_cooldown())


func toggle_mode() -> String:
	mode = "pvp_rounds" if mode == "tournament_3v3" else "tournament_3v3"
	return mode


func target_points() -> int:
	if mode == "training":
		return 99
	if mode == "pvp_rounds":
		return 5
	if round_num <= 2:
		return 5
	return 7


func reset_run() -> void:
	current_style = "All-Rounder"
	hearts = max_hearts
	round_num = 1
	owned_ids.clear()
	owned_items.clear()
	active_charge = 100.0
	pvp_you_rounds = 0
	pvp_opp_rounds = 0


func add_item(item: Dictionary) -> Dictionary:
	var result := {}
	if item.get("kind", "passive") == "active":
		active_ability_id = item["id"]
		active_ability_name = item["name"]
		active_charge = 100.0
		result["equipped_active"] = active_ability_name
		return result
	owned_ids.append(item["id"])
	owned_items.append(item)
	var counts := tag_counts()
	for tag in item.get("tags", []):
		if int(counts.get(tag, 0)) >= 3 and ItemDB.TRANSFORMATIONS.has(tag):
			var target_style: String = ItemDB.TRANSFORMATIONS[tag]
			if current_style != target_style:
				current_style = target_style
				result["transformed"] = target_style
				if not unlocked_styles.has(target_style):
					unlocked_styles.append(target_style)
				break
	return result


func tag_counts() -> Dictionary:
	var counts := {}
	for item in owned_items:
		for tag in item.get("tags", []):
			counts[tag] = int(counts.get(tag, 0)) + 1
	return counts


func save_meta() -> void:
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({
			"unlocked_styles": unlocked_styles,
			"last_style": current_style,
			"last_round": round_num,
			"best_round": best_round,
			"champion_wins": champion_wins
		}, "\t"))
		f.close()


func load_meta() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if not f:
		return
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	if parsed is Dictionary:
		if parsed.has("unlocked_styles"):
			unlocked_styles = Array(parsed["unlocked_styles"])
		best_round = int(parsed.get("best_round", 1))
		champion_wins = int(parsed.get("champion_wins", 0))
