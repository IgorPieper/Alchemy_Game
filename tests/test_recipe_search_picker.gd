extends SceneTree

const State = preload("res://src/game_state.gd")
var failures: Array[String] = []

func check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
		push_error(message)

func _initialize() -> void:
	run.call_deferred()

func shown_results(game) -> Array:
	return game.recipe_entries.get_children().filter(func(panel): return panel.has_meta("result")).map(func(panel): return panel.get_meta("result"))

func search(game, query: String) -> void:
	game.recipe_search.text = query
	game.recipe_search.text_changed.emit(query)
	game.populate_recipes()

func run() -> void:
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	var state = State.new()
	state.tools_unlocked = true
	state.base_recipes = [
		{"element1": "water", "element2": "fire", "result": "steam"},
		{"element1": "water", "element2": "dirt", "result": "mud"},
		{"element1": "sand", "element2": "fire", "result": "glass"},
		{"element1": "dirt", "element2": "dirt", "result": "water"}
	]
	state.base_category_recipes = [{"element1": "category:water", "element2": "wind", "result": "cloud", "excluded1": ["pond"]}]
	state.rebuild_content()
	game.state = state
	game.show_all_recipes()
	check(game.recipe_search_results.button_pressed and not game.recipe_search_ingredients.button_pressed, "Search must default to results only")
	check(shown_results(game).size() == 5, "An empty query must show every recipe")
	search(game, " WaTeR ")
	check(shown_results(game) == ["water"], "Default search must find results regardless of case or surrounding whitespace")
	game.recipe_search_ingredients.button_pressed = true
	check(shown_results(game).size() == 4 and "glass" not in shown_results(game), "Both checkboxes must search results OR ingredients")
	game.recipe_search_results.button_pressed = false
	check(shown_results(game).size() == 3 and "water" not in shown_results(game), "Ingredient-only search must exclude matching results without matching inputs")
	check(game.recipe_search_ingredients.disabled, "The last selected search scope must be disabled")
	game.recipe_search_ingredients.button_pressed = false
	check(game.recipe_search_ingredients.button_pressed, "Even programmatic toggles must not leave neither search scope selected")
	search(game, "puddle")
	check(shown_results(game) == ["cloud"], "Ingredient search must find included members of category ingredients")
	search(game, "pond")
	check(shown_results(game).is_empty(), "Excluded category members must not be searchable as actual ingredients")
	game.recipe_search_results.button_pressed = true
	game.recipe_search_ingredients.button_pressed = false
	search(game, "glass")
	var header = game.recipe_entries.get_child(0).get_child(0).get_child(0)
	header.get_node("EditRecipeButton").pressed.emit()
	check(game.content_editor.form.a == "sand" and game.content_editor.form.b == "fire", "Filtered recipe actions must still target the correct recipe")
	game.go_back()
	check(game.current_screen == "recipes" and shown_results(game) == ["glass"], "Returning from editing must preserve search")
	search(game, "")
	game.content_editor.open("recipe")
	var editor = game.content_editor
	editor.open_recipe_slot("a")
	check(editor.picker_list is GridContainer and editor.picker_list.columns > 1, "Ingredient selection must use several tiles in each row")
	var water = editor.picker_buttons.water
	var stack = water.get_child(0).get_child(0)
	check(stack.get_child(0) is TextureRect and stack.get_child(0).custom_minimum_size == Vector2(64, 64) and stack.get_child(1).text == "Water", "Picker tiles must have collection-size icons and captions below")
	water.pressed.emit()
	check(editor.form.a == "water" and game.current_screen == "editor", "Clicking an item tile must fill its ingredient slot")
	editor.open_recipe_slot("b")
	editor.set_picker_tab("categories")
	var category = editor.picker_buttons["category:water"]
	check(category.get_child(0).get_child(0).get_child_count() == 2, "Category picker tiles must contain only an icon and category name")
	category.pressed.emit()
	check(editor.form.b == "category:water", "Category tiles must fill ingredient slots")
	for dimensions in [Vector2i(360, 800), Vector2i(480, 800), Vector2i(1280, 800)]:
		root.size = dimensions
		editor.open_recipe_slot("a")
		for frame in 5:
			await process_frame
		check(editor.picker_list.columns >= 3, "Phone and desktop pickers must retain multiple columns")
		var tiles = editor.picker_list.get_children()
		check(tiles[0].position.y == tiles[1].position.y and tiles[1].position.x > tiles[0].position.x, "Picker tiles must lay out horizontally")
		for tile in tiles:
			check(tile.get_global_rect().end.x <= game.size.x - 16, "Picker tiles must fit narrow phones")
		game.show_all_recipes()
		for frame in 3:
			await process_frame
		check(game.recipe_search.get_global_rect().end.x <= game.size.x - 16 and game.recipe_search_ingredients.get_global_rect().end.x <= game.size.x - 16, "Search and scope checkboxes must fit narrow phones")
	game.state.language = "pl"
	search(game, "woda")
	check(shown_results(game) == ["water"], "Search must use localized result names")
	game.queue_free()
	await process_frame
	print("RECIPE SEARCH AND PICKER TESTS: ", "PASS" if failures.is_empty() else "FAIL", " — visual tile selection, category labels, three valid scopes, localized search, category members and responsive layouts")
	quit(0 if failures.is_empty() else 1)
