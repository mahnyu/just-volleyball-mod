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


func add_item(item: Dictionary) -> Dictionary:
	owned_ids.append(item["id"])
	owned_items.append(item)
	var result := {}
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
			"last_round": round_num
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
	if parsed is Dictionary and parsed.has("unlocked_styles"):
		unlocked_styles = Array(parsed["unlocked_styles"])
