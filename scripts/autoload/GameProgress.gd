extends Node

const LEVEL_IDS: Array[String] = [
	"level_1",
	"level_2",
	"level_3",
	"level_4",
	"level_5"
]
const DEFAULT_SAVE_PATH := "user://tactical_aim_progress.cfg"

var save_path := DEFAULT_SAVE_PATH
var selected_level_id := "level_1"
var unlocked_levels: Dictionary = {}
var stars: Dictionary = {}
var best_scores: Dictionary = {}

func _ready() -> void:
	_reset_defaults()
	load_progress()

func is_level_unlocked(level_id: String) -> bool:
	if not LEVEL_IDS.has(level_id):
		return false
	return bool(unlocked_levels.get(level_id, false))

func select_level(level_id: String) -> bool:
	if not LEVEL_IDS.has(level_id):
		push_error("Cannot select unknown campaign level '%s'." % level_id)
		return false
	if not is_level_unlocked(level_id):
		return false
	selected_level_id = level_id
	return true

func get_level_record(level_id: String) -> Dictionary:
	return {
		"unlocked": is_level_unlocked(level_id),
		"stars": int(stars.get(level_id, 0)),
		"best_score": int(best_scores.get(level_id, 0))
	}

func record_level_result(level_id: String, score: int, star_count: int) -> Error:
	if not LEVEL_IDS.has(level_id):
		push_error("Cannot save result for unknown campaign level '%s'." % level_id)
		return ERR_INVALID_PARAMETER
	if score < 0 or star_count < 1 or star_count > 3:
		push_error("Campaign results require a non-negative score and one to three stars.")
		return ERR_INVALID_PARAMETER

	stars[level_id] = maxi(int(stars.get(level_id, 0)), star_count)
	best_scores[level_id] = maxi(int(best_scores.get(level_id, 0)), score)
	var level_index := LEVEL_IDS.find(level_id)
	if level_index >= 0 and level_index + 1 < LEVEL_IDS.size():
		unlocked_levels[LEVEL_IDS[level_index + 1]] = true
	return save_progress()

func save_progress() -> Error:
	var config := ConfigFile.new()
	for level_id in LEVEL_IDS:
		config.set_value("progress", level_id, bool(unlocked_levels.get(level_id, false)))
		config.set_value("stars", level_id, int(stars.get(level_id, 0)))
		config.set_value("scores", level_id, int(best_scores.get(level_id, 0)))
	var error := config.save(save_path)
	if error != OK:
		push_error("Could not save campaign progress to '%s' (error %d)." % [save_path, error])
	return error

func load_progress() -> void:
	if not FileAccess.file_exists(save_path):
		return

	var config := ConfigFile.new()
	var error := config.load(save_path)
	if error != OK:
		push_error("Could not load campaign progress from '%s' (error %d)." % [save_path, error])
		return

	for level_id in LEVEL_IDS:
		if config.has_section_key("progress", level_id):
			var unlocked_value: Variant = config.get_value("progress", level_id)
			if typeof(unlocked_value) == TYPE_BOOL:
				unlocked_levels[level_id] = unlocked_value
			else:
				push_warning("Ignoring invalid unlock state for '%s'." % level_id)
		if config.has_section_key("stars", level_id):
			var stars_value: Variant = config.get_value("stars", level_id)
			if typeof(stars_value) == TYPE_INT and stars_value >= 0 and stars_value <= 3:
				stars[level_id] = stars_value
			else:
				push_warning("Ignoring invalid star record for '%s'." % level_id)
		if config.has_section_key("scores", level_id):
			var score_value: Variant = config.get_value("scores", level_id)
			if typeof(score_value) == TYPE_INT and score_value >= 0:
				best_scores[level_id] = score_value
			else:
				push_warning("Ignoring invalid score record for '%s'." % level_id)

	unlocked_levels["level_1"] = true

func _reset_defaults() -> void:
	for level_id in LEVEL_IDS:
		unlocked_levels[level_id] = level_id == "level_1"
		stars[level_id] = 0
		best_scores[level_id] = 0
