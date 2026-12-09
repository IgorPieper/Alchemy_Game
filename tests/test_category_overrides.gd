extends SceneTree

const State = preload("res://src/game_state.gd")
const APPROVED = [
	["dirt", "puddle", "mud"], ["dirt", "pond", "mud"], ["black_soil", "water", "mud"],
	["heat", "puddle", "steam"], ["heat", "rain", "steam"],
	["heat", "pond", "hot_springs"], ["heat", "water_garden", "hot_springs"],
	["cloud", "cloud", "rain"], ["cloud", "spark", "storm"], ["storm", "wind", "tornado"],
	["gale", "sand", "sandstorm"], ["smoke", "cloud", "smog"], ["smoke", "dust", "smog"],
	["wind", "rock", "sand"], ["wind", "sandstone", "sand"], ["energy", "stone", "gravel"],
	["gravel", "pressure", "stone"], ["pressure", "stone", "bedrock"], ["pressure", "rock", "bedrock"],
	["heat", "sand", "glass"], ["fire", "quartz", "glass"], ["heat", "clay", "brick"],
	["fire", "mud_brick", "brick"], ["brick", "sandstone", "custom_sandstone_bricks"],
	["stone_brick", "sandstone", "custom_sandstone_bricks"], ["pressure", "hot_springs", "geyser"],
	["magma", "rain", "obsidian"], ["magma", "puddle", "obsidian"], ["ash", "dirt", "black_soil"],
	["flint", "energy", "spark"], ["tornado", "rock", "energy"], ["steam", "wind", "cloud"]
]
var failures: Array[String] = []

func check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
		push_error(message)

func _init() -> void:
	var live = State.new()
	live.load_custom_content()
	for recipe in APPROVED:
		if live.pair_key(recipe[0], recipe[1]) in live.removed_pairs:
			check(live.results(recipe[0], recipe[1]).is_empty(), "Developer deletions must remain authoritative")
			continue
		check(live.results(recipe[0], recipe[1]) == [recipe[2]], "Approved recipe must be active: " + " + ".join(recipe))
		check(live.results(recipe[1], recipe[0]) == [recipe[2]], "Approved recipes must work in reverse")
	for id in ["custom_hot", "custom_soils", "custom_stones", "custom_bricks"]:
		check(live.categories.has(id), "Approved content must include category " + id)
	check(live.results("water", "fire") == ["steam"] and live.results("heat", "water") == ["steam", "boiling_water"], "Existing heating outcomes must remain unchanged")
	check(live.results("sandstone", "pressure") == ["quartz"] and live.results("gravel", "pressure") == ["stone"], "Specific pressure exceptions must override the Stones rule")
	check(live.results("obsidian", "fire").is_empty() and live.results("obsidian", "obsidian").is_empty(), "Nether achievement pairs must remain free of ordinary products")
	var directory = "user://category-overrides-" + str(Time.get_ticks_usec())
	DirAccess.make_dir_recursive_absolute(directory)
	var state = State.new()
	state.content_path = directory + "/content.json"
	state.save_path = directory + "/progress.json"
	state.tools_unlocked = true
	state.create_recipe("water", "fire", ["boiling_water"], true)
	var waters = state.create_category("Test waters", "Wody testowe", ["water", "puddle", "pond", "sand"], "water").id
	state.create_recipe(waters, "fire", ["steam"], true)
	check(state.results("water", "fire") == ["boiling_water"] and state.results("fire", "water") == ["boiling_water"], "The user's explicit Water + Fire exception must beat a newer category recipe")
	check(state.results("puddle", "fire") == ["steam"] and state.results("pond", "fire") == ["steam"], "Other category members must keep using the general recipe")
	check(state.results("sand", "fire") == ["glass"], "Built-in concrete recipes must also beat newer custom categories")
	var hot = state.create_category("Test hot", "Gorące testowe", ["fire", "heat"], "fire").id
	state.create_recipe(waters, hot, ["smoke"], true)
	check(state.results("puddle", "fire") == ["steam"] and state.results("puddle", "heat") == ["smoke"], "One-category rules must beat broader two-category rules independently of save order")
	var rows = state.all_recipe_rows()
	check(rows.any(func(row): return state.pair_key(row.a, row.b) == state.pair_key("water", "fire") and row.result == "boiling_water"), "The recipe browser must show the exact exception")
	check(rows.any(func(row): return state.pair_key(row.a, row.b) == state.pair_key(waters, "fire") and row.result == "steam"), "The recipe browser must also retain the general rule")
	var restored = State.new()
	restored.content_path = state.content_path
	restored.load_custom_content()
	check(restored.results("water", "fire") == ["boiling_water"] and restored.results("puddle", "fire") == ["steam"], "Specificity must survive saving and loading")
	state.delete_recipe(state.preview_recipe_deletion(waters, "fire"))
	check(state.results("water", "fire") == ["boiling_water"], "Deleting a general recipe must not delete its concrete exception")
	for file in DirAccess.get_files_at(directory):
		DirAccess.remove_absolute(directory.path_join(file))
	DirAccess.remove_absolute(directory)
	print("CATEGORY OVERRIDE TESTS: ", "PASS" if failures.is_empty() else "FAIL", " — all 32 approved pairs, category expansion, exact exceptions, save order, persistence and deletion")
	quit(0 if failures.is_empty() else 1)
