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
	var state = State.new()
	check(state.is_category("category:water"), "Water must be an explicit category")
	check(not state.is_category("water"), "Water item must remain distinct from the category")
	check(not state.is_category("category:unknown"), "Unknown categories must not match")
	var members = state.ingredient_members("category:water")
	check(members.size() == 9, "Water category must contain nine existing water elements")
	for member in members:
		check(state.catalog.has(member), "Category must reference an existing item")
		var expected = ["steam", "boiling_water"] if member == "water" else ["steam"]
		check(state.results(member, "fire") == expected, "Exact pairs must override the category, while other members use steam")
		check(state.results("fire", member) == expected, "Category matching must be commutative")
	check(state.results("dirt", "fire") == ["lava"], "Unrelated reactions must stay exact")
	check(state.results("heat", "water") == ["steam", "boiling_water"], "Boiling water must remain reachable through heat")
	check(state.results("category:water", "fire").is_empty(), "Virtual categories must not be playable elements")
	check(state.results("unknown", "fire").is_empty(), "Unknown items must not match categories")
	var rows = state.all_recipe_rows()
	var generalized = rows.filter(func(row): return row.a == "category:water" and row.b == "fire")
	check(generalized.size() == 1 and generalized[0].result == "steam", "Recipe browser must show one category rule")
	check(rows.any(func(row): return state.pair_key(row.a, row.b) == state.pair_key("water", "fire")), "Specific exceptions must remain visible alongside the category rule")
	# Generic matching supports categories on both sides, including two copies of one item.
	state.category_recipes.append({"element1": "category:water", "element2": "category:water", "result": "cloud"})
	check(state.results("pond", "puddle") == ["cloud"], "Both ingredients can be categories")
	check(state.results("water", "water") == ["cloud"], "The same category member can be used twice")
	state.category_recipes.pop_back()
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	await process_frame
	game.state.tools_unlocked = false
	game.show_categories()
	check(not game.categories_page.visible, "Category view must require developer access")
	game.state.tools_unlocked = true
	game.show_categories()
	check(game.categories_page.visible and game.current_screen == "categories", "Developer category view must open")
	var water_grid = game.category_grids.filter(func(items): return items.get_parent().get_child(0).get_child(0).get_meta("ingredient") == "category:water")[0]
	check(water_grid.get_child_count() == game.state.ingredient_members("category:water").size(), "Category browser must display every member")
	var tile = game.ingredient_tile("category:water")
	check(tile.get_meta("category") and tile.get_theme_stylebox("panel").bg_color == Color("3b2e50"), "Category ingredients must use purple backgrounds")
	check(tile.get_child(0).get_child(1).text == "Water", "Category tile must show its name")
	tile.free()
	# Change the preview language directly to avoid writing a real player's save.
	game.state.language = "pl"
	game.populate_categories()
	check(game.state.title("category:water") == "Woda", "Category names must translate")
	game.show_all_recipes()
	while game.recipe_loaded_count < game.recipe_rows.size():
		game.append_recipe_batch()
	var shown_tiles: Array = []
	for recipe_panel in game.recipe_entries.get_children():
		var flow = recipe_panel.get_child(0).get_child(1)
		for child in flow.get_children():
			if child.has_meta("category") and child.get_meta("category"):
				shown_tiles.append(child)
	var expected_tiles := 0
	for row in game.state.all_recipe_rows():
		expected_tiles += int(game.state.is_category(row.a)) + int(game.state.is_category(row.b))
	check(shown_tiles.size() == expected_tiles, "All recipes must represent category ingredients using the generalized rules")
	for dimensions in [Vector2i(480, 800), Vector2i(1280, 800)]:
		root.size = dimensions
		await process_frame
		await process_frame
		await process_frame
		check(game.recipes_page.size == game.size, "Recipe page must remain full-screen")
		check(game.recipe_entries.get_global_rect().end.x < game.size.x, "Recipe tiles must fit the viewport")
	game.show_categories()
	await process_frame
	check(game.categories_page.size == game.size, "Categories must use a full-screen page")
	game.go_back()
	check(game.current_screen == "developer", "Back from categories must return to the Developer panel")
	game.queue_free()
	await process_frame
	print("CATEGORY TESTS: ", "PASS" if failures.is_empty() else "FAIL", " — member matching, precedence, reachability, grouped recipes, purple tiles, gated category view")
	quit(0 if failures.is_empty() else 1)
