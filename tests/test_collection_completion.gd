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
	var directory = "user://collection-completion-" + str(Time.get_ticks_usec())
	DirAccess.make_dir_recursive_absolute(directory)
	var state = State.new()
	state.save_path = directory + "/progress.json"
	check(state.completed_elements().is_empty(), "A fresh game must not have completed starter elements")
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	game.state = state
	game.refresh_catalog()
	check(not game.main_collection_header.visible and not game.completed_collection_header.visible, "Both headings must stay hidden before the first completed element")
	var entries: Dictionary = {}
	for id in ["water", "fire", "wind", "dirt", "mud", "steam", "glass"]:
		entries[id] = state.catalog[id]
	state.base_catalog = entries
	state.base_categories = {"test_water": {"id": "test_water", "name": "Wodne", "name_en": "Waters", "icon": "water", "members": ["water", "mud"]}}
	state.base_category_recipes = [{"element1": "category:test_water", "element2": "wind", "result": "glass"}]
	state.base_recipes = [{"element1": "water", "element2": "fire", "result": "steam"}, {"element1": "mud", "element2": "wind", "result": "dirt"}, {"element1": "mud", "element2": "fire", "result": "steam"}]
	state.rebuild_content()
	state.unlocked = entries.keys()
	state.discoveries.clear()
	check(not state.completed_elements().has("water"), "Unlocking every result alone must not complete ingredients")
	game.refresh_catalog()
	var water_tile = game.catalog_tiles.water
	check(game.completed_grid.get_child_count() == 3, "Unlocked terminal elements have no remaining combinations")
	check(game.completed_collection_header.visible and not game.completed_grid.visible, "The Completed section must start collapsed when first unlocked")
	game.completed_collection_header.pressed.emit()
	check(game.completed_grid.visible, "The initially collapsed Completed section must expand on click")
	state.combine("water", "fire")
	check(not state.completed_elements().has("water"), "Every concrete category combination must also be used")
	state.combine("wind", "water")
	check(state.completed_elements().has("water") and not state.completed_elements().has("mud"), "Completing one category member must not complete another")
	game.refresh_catalog()
	check(game.catalog_tiles.water == water_tile and water_tile.get_parent() == game.completed_grid, "Completion must move the cached tile without recreating it")
	game.completed_collection_header.pressed.emit()
	check(not game.completed_grid.visible and game.grid.visible, "Completed section must collapse independently")
	game.main_collection_header.pressed.emit()
	check(not game.grid.visible, "Main section must also collapse")
	game.main_collection_header.pressed.emit()
	game.completed_collection_header.pressed.emit()
	state.combine("mud", "fire")
	check(not state.completed_elements().has("mud"), "An individual override still has to be used")
	state.combine("mud", "wind")
	check(state.completed_elements().has("mud"), "Using the override must complete the remaining concrete pair")
	state.base_categories.test_water.members.append("dirt")
	state.rebuild_content()
	check(not state.completed_elements().has("dirt") and not state.completed_elements().has("wind"), "New category members must add completion requirements immediately")
	state.combine("dirt", "wind")
	check(state.completed_elements().has("wind"), "All expanded category pairs must count independently")
	state.base_recipes.append({"element1": "water", "element2": "water", "result": "dirt"})
	state.rebuild_content()
	check(not state.completed_elements().has("water"), "A newly added pair must return its ingredients to Main")
	state.combine("water", "water")
	var restored = State.new()
	restored.base_catalog = state.base_catalog.duplicate(true)
	restored.base_categories = state.base_categories.duplicate(true)
	restored.base_category_recipes = state.base_category_recipes.duplicate(true)
	restored.base_recipes = state.base_recipes.duplicate(true)
	restored.rebuild_content()
	restored.save_path = state.save_path
	restored.load_progress()
	check(restored.completed_elements() == state.completed_elements(), "Completion must be reconstructed from saved progression")
	game.current_filter = "water"
	game.refresh_catalog()
	check(game.completed_grid.get_child_count() == 1 and game.completed_grid.get_child(0) == water_tile, "Search must also find completed elements and reuse their tiles")
	game.current_filter = ""
	game.change_language("pl")
	check(game.main_collection_header.text.ends_with("Główne") and game.completed_collection_header.text.ends_with("Ukończone"), "Section headings must follow the selected language")
	game.show_settings()
	for button_name in ["SupportDevelopmentButton", "FeedbackButton", "MoreAppsButton"]:
		var link = game.page_bodies[0].find_child(button_name, true, false)
		check(link.get_parent().get_child(link.get_index() - 1) is Label, "Information descriptions must precede their buttons")
	for dimensions in [Vector2i(360, 800), Vector2i(1280, 800)]:
		root.size = dimensions
		for frame in 4:
			await process_frame
		check(game.completed_grid.columns == game.grid.columns, "Both collection sections must use the responsive column count")
	game.queue_free()
	await process_frame
	DirAccess.remove_absolute(state.save_path)
	DirAccess.remove_absolute(directory)
	print("COLLECTION COMPLETION TESTS: ", "PASS" if failures.is_empty() else "FAIL", " — concrete pairs, categories, overrides, changes, save/load, cached tiles, search, folding and responsive layout")
	quit(0 if failures.is_empty() else 1)
