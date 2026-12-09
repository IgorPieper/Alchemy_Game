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
	var directory = "user://exclusions-test-" + str(Time.get_ticks_usec())
	DirAccess.make_dir_recursive_absolute(directory)
	var state = State.new()
	state.content_path = directory + "/content.json"
	state.save_path = directory + "/progress.json"
	state.tools_unlocked = true
	# Isolate the examples from shipped combinations without touching project content.
	state.base_recipes.clear()
	state.base_category_recipes.clear()
	state.rebuild_content()
	var hot = state.create_category("Hot", "Gorące", ["fire", "heat"], "fire").id
	var waters = state.create_category("Waters", "Wody", ["water", "puddle", "pond"], "water").id
	check(state.create_recipe("heat", "pond", ["hot_springs"]).ok, "Concrete exception must save")
	check(state.create_recipe("heat", "water", ["steam"]).ok, "Concrete duplicate must save before the general rule")
	check(state.create_recipe(hot, waters, ["steam"]).ok, "Category expansion must not conflict with exact rules")
	check(state.results("pond", "heat") == ["hot_springs"], "Different-result exception must survive")
	check(state.results("water", "heat") == ["steam"] and state.results("heat", "water") == ["steam"], "General rule must preserve duplicate outcomes in both orders")
	check(not state.recipes.any(func(rule): return state.pair_key(rule.element1, rule.element2) == state.pair_key("heat", "water")), "Redundant concrete recipe must be removed silently")
	check(state.recipes.any(func(rule): return state.pair_key(rule.element1, rule.element2) == state.pair_key("heat", "pond")), "Different-result exact recipe must remain editable")
	check(state.create_recipe("water", "fire", ["steam", "boiling_water"]).ok, "A new exact exception needs no replacement of the category")
	check(state.results("water", "fire") == ["steam", "boiling_water"], "Multiple-result exception must override the category")
	var members_before = state.ingredient_members(waters)
	check(state.update_recipe(hot, waters, hot, waters, ["steam"], false, ["steam"], ["heat"], ["puddle"]).ok, "Editing must support exclusions on both category slots")
	check(state.results("fire", "puddle").is_empty() and state.results("heat", "water").is_empty(), "Excluded members must not react via this rule")
	check(state.results("heat", "pond") == ["hot_springs"] and state.results("fire", "water") == ["steam", "boiling_water"], "Exclusions must preserve independent exact exceptions")
	check(state.results("pond", "fire") == ["steam"], "Included members must work in reverse")
	check(state.ingredient_members(waters) == members_before, "Exclusions must never change category membership")
	check(state.create_recipe(waters, "energy", ["cloud"]).ok and state.results("puddle", "energy") == ["cloud"], "Other recipes must include locally excluded members")
	check(not state.create_recipe(waters, "wind", ["cloud"], false, members_before).ok, "An entirely excluded ingredient must be rejected")
	var restored = State.new()
	restored.base_recipes.clear()
	restored.base_category_recipes.clear()
	restored.content_path = state.content_path
	restored.load_custom_content()
	check(restored.results("heat", "water").is_empty() and restored.results("fire", "pond") == ["steam"], "Exclusions must persist after restart")
	check(restored.results("heat", "pond") == ["hot_springs"], "Exceptions must persist after normalization")
	check(state.create_recipe("puddle", "wind", ["cloud"]).ok, "Prepare rollback with a redundant exact rule")
	check(state.create_recipe(waters, "dirt", ["mud", "clay"]).ok, "Prepare multiple-output general rule")
	check(state.create_recipe("puddle", "dirt", ["clay", "mud"]).ok, "Output order must not create duplicates")
	check(not state.recipes.any(func(rule): return state.pair_key(rule.element1, rule.element2) == state.pair_key("puddle", "dirt")), "Equal output sets must deduplicate in either output order")
	var before = JSON.stringify(state.content_document())
	var good_path = state.content_path
	state.content_path = directory + "/missing/content.json"
	check(not state.create_recipe(waters, "wind", ["cloud"]).ok, "Failed saves must be reported")
	state.content_path = good_path
	check(JSON.stringify(state.content_document()) == before and state.results("puddle", "wind") == ["cloud"], "Failed saves must restore recipes and tombstones atomically")
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	game.state = state
	game.refresh_catalog()
	await process_frame
	var editor = game.content_editor
	editor.edit_recipe(waters, hot)
	check(editor.form.excluded1 == ["puddle"] and editor.form.excluded2 == ["heat"], "Editing reversed ingredients must reverse exclusion slots")
	check(editor.recipe_slots[0].has_node("ExcludeIngredientButton"), "Category slots must provide an exclusion filter")
	editor.recipe_slots[0].get_node("ExcludeIngredientButton").pressed.emit()
	check(game.current_screen == "recipe_exclusions" and editor.exclusion_grid.get_child_count() == 3, "Filter must open a full-screen category member list")
	var puddle = editor.exclusion_grid.get_children().filter(func(tile): return tile.get_meta("member") == "puddle")[0]
	check(puddle.button_pressed, "Excluded members must be preselected")
	puddle.button_pressed = false
	game.go_back()
	check(game.current_screen == "editor" and editor.form.excluded1.is_empty(), "Back must preserve the recipe-local selection")
	check(state.results("puddle", "fire").is_empty(), "Draft changes must not change saved recipes")
	editor.submit()
	check(state.results("puddle", "fire") == ["steam"], "Saving the editor must apply the new exclusions")
	editor.edit_recipe(waters, hot)
	editor.open_recipe_slot("a")
	editor.choose("water")
	check(editor.form.excluded1.is_empty(), "Replacing an ingredient must clear its exclusions")
	game.show_all_recipes()
	var category_tile = game.ingredient_tile(waters, true)
	game.add_child(category_tile)
	var icon = category_tile.get_child(0).get_child(0)
	var click = InputEventMouseButton.new()
	click.pressed = true
	click.button_index = MOUSE_BUTTON_LEFT
	icon.gui_input.emit(click)
	check(game.current_screen == "category_details" and game.category_details_grid.get_child_count() == 3, "Category icon must open every global member")
	game.go_back()
	check(game.current_screen == "recipes", "Category details must return to All recipes")
	# The category filter on a displayed recipe saves directly without the editor.
	game.show_all_recipes()
	var recipe_panel = game.recipe_entries.get_children().filter(func(panel): return panel.get_meta("recipe_key", "") == state.pair_key(waters, hot))[0]
	var filter = recipe_panel.find_children("ExcludeRecipeCategoryButton", "Button", true, false).filter(func(button): return button.get_parent().get_parent().get_parent().get_meta("ingredient") == waters)[0]
	filter.pressed.emit()
	check(game.current_screen == "recipe_exclusions" and editor.direct_exclusions and not editor.editor_page.visible, "A recipe category filter must open exclusions directly")
	var excluded_puddle = editor.exclusion_grid.get_children().filter(func(button): return button.get_meta("member") == "puddle")[0]
	excluded_puddle.button_pressed = true
	game.go_back()
	check(game.current_screen == "recipes" and state.results("puddle", "fire").is_empty(), "Back from direct exclusions must save recipe-local exclusions")
	check(state.ingredient_members(waters).has("puddle") and state.results("puddle", "energy") == ["cloud"], "Direct exclusions must preserve category membership and other reactions")
	editor.open_recipe_exclusions(waters, hot, "a")
	var source_path = state.content_path
	state.content_path = directory + "/missing/content.json"
	var water_member = editor.exclusion_grid.get_children().filter(func(button): return button.get_meta("member") == "water")[0]
	water_member.button_pressed = true
	game.go_back()
	check(game.current_screen == "recipe_exclusions" and editor.exclusion_feedback.visible, "Failed saves via Back must keep the selection open and report failure")
	state.content_path = source_path
	water_member.button_pressed = false
	for member in editor.exclusion_grid.get_children():
		member.button_pressed = true
	check(editor.exclusion_done_button.disabled, "Direct exclusions must not save an empty ingredient")
	for member in editor.exclusion_grid.get_children():
		member.button_pressed = false
	editor.exclusion_done_button.pressed.emit()
	check(game.current_screen == "recipes" and state.results("puddle", "fire") == ["steam"], "The direct Save button must restore included members")
	for dimensions in [Vector2i(360, 800), Vector2i(1280, 800)]:
		root.size = dimensions
		editor.edit_recipe(waters, hot)
		editor.open_exclusions("b")
		for frame in 4:
			await process_frame
		check(editor.exclusions_page.size == game.size, "Exclusions must fill the screen")
		for tile in editor.exclusion_grid.get_children():
			check(tile.get_global_rect().end.x <= game.size.x - 16, "Exclusion tiles must fit narrow phones")
	category_tile.queue_free()
	game.queue_free()
	await process_frame
	for file in DirAccess.get_files_at(directory):
		DirAccess.remove_absolute(directory.path_join(file))
	DirAccess.remove_absolute(directory)
	print("RECIPE EXCLUSIONS TESTS: ", "PASS" if failures.is_empty() else "FAIL", " — exact exceptions, silent deduplication, two-slot exclusions, persistence, rollback, category icons and phone layout")
	quit(0 if failures.is_empty() else 1)
