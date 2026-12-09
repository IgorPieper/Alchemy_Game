extends SceneTree

const State = preload("res://src/game_state.gd")
var failures: Array[String] = []

func check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
		push_error(message)

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var directory = "user://category-propagation-" + str(Time.get_ticks_usec())
	DirAccess.make_dir_recursive_absolute(directory)
	var state = State.new()
	state.content_path = directory + "/content.json"
	state.save_path = directory + "/progress.json"
	state.tools_unlocked = true
	state.base_recipes.clear()
	state.base_category_recipes.clear()
	state.rebuild_content()
	var waters = state.create_category("Test waters", "Wody", ["water", "puddle"], "water").id
	var hot = state.create_category("Test hot", "Gorące", ["fire", "heat"], "fire").id
	state.create_recipe(waters, hot, ["mud"])
	state.create_recipe(waters, "fire", ["steam"])
	state.create_recipe("wind", waters, ["cloud"])
	state.create_recipe(waters, "energy", ["dust"], false, ["puddle"])
	state.create_recipe("pond", "wind", ["rain"])
	state.create_recipe("pond", "fire", ["steam"])
	state.unlocked.append_array(["puddle", "pond", "wind", "energy", "heat"])
	state.combine("water", "wind")
	check(state.update_category(waters, "Test waters", "Wody", ["puddle", "pond"], "puddle").ok, "Category membership must update")
	check(state.results("pond", "energy") == ["dust"] and state.results("heat", "pond") == ["mud"], "New members must join every one- and two-category recipe")
	check(state.results("water", "wind").is_empty() and state.results("fire", "water").is_empty(), "Removed members must leave every category recipe")
	check(state.results("pond", "wind") == ["rain"] and state.results("puddle", "energy").is_empty(), "Exact exceptions and recipe-local exclusions must survive membership edits")
	check(state.results("pond", "fire") == ["steam"] and not state.recipes.any(func(rule): return state.pair_key(rule.element1, rule.element2) == state.pair_key("pond", "fire")), "Membership expansion must silently remove newly redundant exact recipes")
	check(not state.discoveries.any(func(entry): return entry.a == "water" and entry.b == "wind"), "Learned reaction records must refresh when membership removes a reaction")
	check("dust" in state.available_discoveries(50), "Hints must include reactions enabled by the new member")
	var before = JSON.stringify(state.content_document())
	var good_path = state.content_path
	state.content_path = directory + "/missing/content.json"
	check(not state.update_category(waters, "Test waters", "Wody", ["water"], "water").ok, "A failed category save must be reported")
	state.content_path = good_path
	check(JSON.stringify(state.content_document()) == before and state.results("pond", "energy") == ["dust"], "Failed saves must roll back membership, recipe normalization and runtime matching")
	var restored = State.new()
	restored.base_recipes.clear()
	restored.base_category_recipes.clear()
	restored.content_path = state.content_path
	restored.load_custom_content()
	check(restored.results("heat", "pond") == ["mud"] and restored.results("water", "wind").is_empty(), "All propagated changes must survive restart")
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	game.state = state
	game.show_all_recipes()
	var editor = game.content_editor
	editor.edit_category(waters)
	editor.open_picker("members", true, false)
	editor.choose("water")
	game.go_back()
	check(game.current_screen == "editor" and "water" in state.ingredient_members(waters), "Back from the member picker must save the existing category immediately")
	check(state.results("water", "energy") == ["dust"] and state.results("water", "wind") == ["cloud"], "The member picker must update every referencing recipe without separate saves")
	game.go_back()
	check(game.current_screen == "categories", "Back from the category form must return to the refreshed category list")
	game.show_all_recipes()
	game.recipe_search_results.button_pressed = false
	game.recipe_search_ingredients.button_pressed = true
	game.recipe_search_results.button_pressed = false
	game.recipe_search.text = "water"
	game.recipe_search.text_changed.emit("water")
	game.populate_recipes()
	check(game.recipe_entries.get_children().any(func(panel): return panel.get_meta("result", "") == "dust"), "Ingredient search must reflect the updated category")
	game.queue_free()
	await process_frame
	for file in DirAccess.get_files_at(directory):
		DirAccess.remove_absolute(directory.path_join(file))
	DirAccess.remove_absolute(directory)
	print("CATEGORY PROPAGATION TESTS: ", "PASS" if failures.is_empty() else "FAIL", " — all referencing recipes, exclusions, overrides, duplicate cleanup, hints, search, persistence, rollback and member-picker Back")
	quit(0 if failures.is_empty() else 1)
