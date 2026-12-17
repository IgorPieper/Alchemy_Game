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
	var directory = "user://recipe-requirements-" + str(Time.get_ticks_usec())
	DirAccess.make_dir_recursive_absolute(directory)
	var state = State.new()
	state.load_custom_content()
	state.content_path = directory + "/content.json"
	state.save_path = directory + "/progress.json"
	state.tools_unlocked = true
	state.base_recipes.clear()
	state.base_category_recipes.clear()
	state.custom_recipes.clear()
	state.removed_recipe_keys.clear()
	state.removed_pairs.clear()
	state.rebuild_content()
	check(state.create_recipe("water", "fire", ["steam"], false, [], [], "world_regions").ok, "An exact recipe may require the existing challenge")
	check(state.results("water", "fire").is_empty() and state.results("fire", "water").is_empty() and state.recipe_outputs("water", "fire") == ["steam"], "A locked recipe must remain defined but produce nothing in either order")
	check(state.all_recipe_rows().size() == 1 and state.all_recipe_rows()[0].required_challenge == "world_regions" and state.available_discoveries(10).is_empty(), "Locked recipes must remain editable in the browser and must not appear in craftable hints")
	check(not state.create_recipe("fire", "fire", ["energy"], false, [], [], "missing").ok, "Unknown challenge requirements must be rejected")
	check(state.create_recipe("category:water", "wind", ["cloud"], false, ["pond"], [], "world_regions").ok, "A category recipe may also require the challenge")
	check(state.create_recipe("puddle", "wind", ["fog"]).ok and state.results("puddle", "wind") == ["fog"] and state.results("water", "wind").is_empty(), "An ungated exact exception must retain priority over a gated category rule")
	check(state.create_recipe("water", "wind", ["cloud"]).ok and state.results("water", "wind") == ["cloud"], "A same-result ungated exception must not be deduplicated into a gated rule")
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	game.state = state
	var editor = game.content_editor
	editor.edit_recipe("water", "fire")
	var option = editor.editor_body.find_child("RecipeChallengeRequirement", true, false)
	check(option.item_count == state.challenge_definitions.size() + 1 and option.get_item_metadata(option.selected) == "world_regions" and editor.form.required_challenge == "world_regions", "The editor must offer None and the one challenge and restore the saved requirement")
	option.select(0)
	option.item_selected.emit(0)
	editor.submit()
	check(state.results("water", "fire") == ["steam"], "Editing a recipe may remove its optional requirement")
	editor.edit_recipe("water", "fire")
	option = editor.editor_body.find_child("RecipeChallengeRequirement", true, false)
	option.select(1)
	option.item_selected.emit(1)
	editor.submit()
	check(state.results("water", "fire").is_empty(), "Editing must persist the selected challenge requirement")
	editor.open_recipe_exclusions("category:water", "wind", "a")
	editor.accept_exclusions()
	check(state.matching_recipe("pond", "wind").is_empty() and state.recipes.any(func(rule): return rule.get("required_challenge", "") == "world_regions" and rule.element1 == "category:water"), "Saving direct category exclusions must preserve the recipe requirement")
	var definition = state.challenge_definition("world_regions")
	state.unlocked.append("custom_continent")
	state.unlocked.append_array(definition.regions)
	for item in definition.regions.slice(0, 6):
		state.toggle_challenge_ingredient("world_regions", item)
	check(state.results("fire", "water") == ["steam"] and state.results("rain", "wind") == ["cloud"], "Automatically completing the challenge must immediately enable exact and category recipes")
	state.combine("water", "fire")
	var restored = State.new()
	restored.base_recipes.clear()
	restored.base_category_recipes.clear()
	restored.rebuild_content()
	restored.content_path = state.content_path
	restored.save_path = state.save_path
	restored.load_custom_content()
	restored.load_progress()
	check(restored.results("water", "fire") == ["steam"] and restored.discoveries.any(func(entry): return entry.a == "water" and entry.b == "fire"), "Content and progress reloads must retain both requirement completion and gated discovery history")
	restored.completed_challenges.clear()
	check(restored.results("water", "fire").is_empty() and restored.all_recipe_rows().any(func(row): return row.required_challenge == "world_regions"), "Resetting completion must relock execution without deleting the recipe")
	game.queue_free()
	await process_frame
	for file in DirAccess.get_files_at(directory):
		DirAccess.remove_absolute(directory.path_join(file))
	DirAccess.remove_absolute(directory)
	print("RECIPE REQUIREMENT TESTS: ", "PASS" if failures.is_empty() else "FAIL", " — optional editor field, exact/category gates, overrides, safe deduplication, hints, exclusions, automatic unlock and persistence")
	quit(0 if failures.is_empty() else 1)
