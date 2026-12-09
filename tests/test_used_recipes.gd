extends SceneTree

const State = preload("res://src/game_state.gd")
var failures: Array[String] = []

func check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
		push_error(message)

func rows(game) -> Array:
	return game.recipe_entries.get_children().filter(func(panel): return panel.has_meta("recipe_key"))

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var directory = "user://used-recipes-" + str(Time.get_ticks_usec())
	DirAccess.make_dir_recursive_absolute(directory)
	var state = State.new()
	state.save_path = directory + "/progress.json"
	state.tools_unlocked = true
	state.base_recipes = [
		{"element1": "water", "element2": "fire", "result": ["steam", "energy"]},
		{"element1": "water", "element2": "dirt", "result": "mud"},
		{"element1": "puddle", "element2": "wind", "result": "steam"},
		{"element1": "dirt", "element2": "fire", "result": "ash"}
	]
	state.base_category_recipes = [{"element1": "category:water", "element2": "wind", "result": "cloud", "excluded1": ["pond"]}]
	state.rebuild_content()
	state.unlocked = state.catalog.keys()
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	game.state = state
	game.show_all_recipes()
	check(rows(game).size() == 6 and rows(game).all(func(row): return not row.get_meta("used") and row.get_theme_stylebox("panel").border_color == Color("363b4d")), "Unlocking results must not mark unused recipes; their original border must stay unchanged")
	state.combine("fire", "water")
	state.combine("puddle", "wind")
	game.populate_recipes()
	check(rows(game).filter(func(row): return row.get_meta("used")).size() == 3, "Both output rows and the exact override must be marked after use")
	var category_key = state.pair_key("category:water", "wind")
	check(rows(game).filter(func(row): return row.get_meta("recipe_key") == category_key).all(func(row): return not row.get_meta("used")), "Using an individual override must not mark the category rule as used")
	state.combine("pond", "wind")
	game.populate_recipes()
	check(rows(game).filter(func(row): return row.get_meta("recipe_key") == category_key).all(func(row): return not row.get_meta("used")), "Excluded members and failed reactions must not mark the category recipe")
	state.combine("wind", "water")
	game.populate_recipes()
	check(rows(game).filter(func(row): return row.get_meta("used")).size() == 4, "Using an included category member must mark its winning category recipe")
	check(rows(game).filter(func(row): return row.get_meta("used")).all(func(row): return row.get_theme_stylebox("panel").border_color == Color("52775f")), "Used recipes must have the subtle green outline")
	game.recipe_hide_used.button_pressed = true
	check(rows(game).size() == 2 and rows(game).all(func(row): return not row.get_meta("used")), "Hide used must keep only unused recipes")
	check(game.recipe_search_results.button_pressed and not game.recipe_search_ingredients.button_pressed, "Hiding recipes must not alter search scopes")
	game.recipe_search.text = "mud"
	game.populate_recipes()
	check(rows(game).size() == 1 and rows(game)[0].get_meta("result") == "mud", "Search must combine with the hide-used filter")
	game.recipe_search.text = "steam"
	game.populate_recipes()
	check(rows(game).is_empty() and game.recipe_entries.get_child_count() == 1, "A filtered empty list must keep the standard empty state")
	game.recipe_hide_used.button_pressed = false
	check(rows(game).size() == 2, "Disabling the filter must restore used recipes matching the query")
	var restored = State.new()
	restored.base_recipes = state.base_recipes.duplicate(true)
	restored.base_category_recipes = state.base_category_recipes.duplicate(true)
	restored.rebuild_content()
	restored.save_path = state.save_path
	restored.load_progress()
	game.state = restored
	game.recipe_search.text = ""
	game.populate_recipes()
	check(rows(game).filter(func(row): return row.get_meta("used")).size() == 4, "Saved reaction history must restore the used borders")
	for dimensions in [Vector2i(360, 800), Vector2i(1280, 800)]:
		root.size = dimensions
		for frame in 4:
			await process_frame
		check(absf(game.recipe_search_results.global_position.y - game.recipe_search.get_global_rect().end.y) <= 2, "Search scopes must sit immediately below their search field")
		check(game.recipe_hide_used.get_global_rect().end.x <= game.size.x - 16, "The hide-used checkbox must fit a narrow phone")
	game.change_language("pl")
	check(game.recipe_hide_used.text == "Ukryj wykonane receptury", "The new filter must follow the selected language")
	game.queue_free()
	await process_frame
	DirAccess.remove_absolute(state.save_path)
	DirAccess.remove_absolute(directory)
	print("USED RECIPE TESTS: ", "PASS" if failures.is_empty() else "FAIL", " — history, category overrides, exclusions, multiple outputs, green borders, filtering, search, persistence and responsive grouping")
	quit(0 if failures.is_empty() else 1)
