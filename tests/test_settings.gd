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
	var path = "user://test_settings_progress.json"
	var existed = FileAccess.file_exists(path)
	var original = FileAccess.get_file_as_bytes(path) if existed else PackedByteArray()
	var state = State.new()
	state.save_path = path
	state.unlocked.append_array(["mud", "glass", "sand"])
	var chronological = state.unlocked.duplicate()
	state.set_sort_mode(3)
	check(state.sorted_elements() == chronological, "Oldest first must follow discovery order")
	state.set_sort_mode(2)
	chronological.reverse()
	check(state.sorted_elements() == chronological, "Newest first must reverse discovery order")
	state.set_sort_mode(0)
	var alphabetical = state.sorted_elements()
	for i in range(1, alphabetical.size()):
		check(state.title(alphabetical[i - 1]).naturalnocasecmp_to(state.title(alphabetical[i])) <= 0, "Alphabetical sorting must include starters")
	state.set_sort_mode(1)
	alphabetical.reverse()
	check(state.sorted_elements() == alphabetical, "Reverse alphabetical must sort every item")
	check(not state.enter_code("incorrect"), "Wrong code must not enable tools")
	state.unlock_all()
	check(state.unlocked.size() == 7, "Unlock-all must be gated by the code")
	check(state.enter_code("Igor Pieper"), "Exact access code must enable tools")
	state.unlock_all()
	check(state.unlocked.size() == 53, "Unlock-all must add all 53 elements")
	state.unlock_all()
	check(state.unlocked.size() == 53, "Unlock-all must not create duplicates")
	var restored = State.new()
	restored.save_path = path
	restored.load_progress()
	check(restored.tools_unlocked and restored.sort_mode == 1, "Access and sorting must survive restart")
	check(restored.unlocked == state.unlocked, "Unlock-all progression must survive restart")
	check(state.language == "en", "English must remain the initial language")
	check(state.ui_strings.en.keys() == state.ui_strings.pl.keys(), "Both interface languages must cover the same strings")
	state.set_language("pl")
	check(state.title("water") == "Woda" and state.ui_text("collection") == "Kolekcja", "Polish must translate UI and element names")
	var localized = State.new()
	localized.save_path = path
	localized.load_progress()
	check(localized.language == "pl", "Language choice must survive restarting")
	var rows = state.all_recipe_rows()
	var expected := 0
	for recipe in state.recipes:
		expected += recipe.result.size() if recipe.result is Array else 1
	check(rows.size() == expected, "Recipe view must include every output, including multiple-result reactions")
	for i in range(1, rows.size()):
		check(state.name_sort_key(rows[i - 1].result).naturalnocasecmp_to(state.name_sort_key(rows[i].result)) <= 0, "Recipes must sort alphabetically by localized result")
	for recipe in state.recipes:
		for result in state.results(recipe.element1, recipe.element2):
			check(rows.any(func(row): return row.result == result and state.pair_key(row.a, row.b) == state.pair_key(recipe.element1, recipe.element2)), "Recipe view must not omit a recipe")
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	game.state.save_path = path
	game.state.tools_unlocked = false
	game.tools_tiles.hide()
	await process_frame
	await process_frame
	game.show_settings()
	check(game.settings_page.visible, "Settings must open")
	check(game.settings_page is PanelContainer and not game.settings_page is Window, "Settings must be an in-game screen rather than a window")
	check(not game.outer_margin.visible, "Gameplay must be hidden behind the settings screen")
	check(game.library.is_ancestor_of(game.sort_picker), "Sort control must live in Collection")
	check(not game.settings_page.is_ancestor_of(game.sort_picker), "Sorting must not be in Settings")
	game.language_picker.item_selected.emit(1)
	check(game.state.language == "pl" and game.search.placeholder_text == "Szukaj elementów…", "Language dropdown must translate Collection immediately")
	check(game.tokens[0].get_child(1).text == "Woda", "Existing board labels must change language")
	for viewport in [Vector2i(480, 800), Vector2i(480, 1040), Vector2i(1280, 800)]:
		root.size = viewport
		await process_frame
		await process_frame
		await process_frame
		check(game.settings_page.size == game.size and game.settings_page.global_position == Vector2.ZERO, "Settings must cover the full viewport")
		check(game.page_bodies[0].get_global_rect().end.x < game.size.x, "Settings content must fit without horizontal clipping")
	check(not game.tools_tiles.visible, "Extra tiles must start hidden")
	game.code_input.text = "wrong"
	game.submit_code()
	check(not game.tools_tiles.visible, "Wrong code must keep extra tiles hidden")
	game.code_input.text = "Igor Pieper"
	game.submit_code()
	check(game.tools_tiles.visible and game.tools_tiles.get_child_count() == 1 and game.developer_tiles.get_children().filter(func(node): return node is Button).size() == 6, "Code must reveal one Developer panel tile, with tools on its own page")
	game.unlock_everything()
	while not game.catalog_pending.is_empty():
		await process_frame
	check(game.grid.get_child_count() + game.completed_grid.get_child_count() == game.state.catalog.size(), "Unlock-all must refresh the visible collection")
	game.sort_picker.item_selected.emit(2)
	check(game.state.sort_mode == 2, "Settings dropdown must apply sorting")
	var completed = game.state.completed_elements()
	var first_caption = game.grid.get_child(0).get_child(0).get_child(1).text
	check(first_caption == game.state.title(game.state.sorted_elements().filter(func(id): return not completed.has(id))[0]), "Collection must reflect the selected order")
	game.show_all_recipes()
	check(game.recipes_page.visible, "Recipes tile must open recipe view")
	await process_frame
	check(game.recipes_page.size == game.size, "Recipes must use the full screen too")
	check(game.recipe_rows.size() == game.state.all_recipe_rows().size() and game.recipe_loaded_count == mini(game.RECIPE_BATCH_SIZE, game.recipe_rows.size()), "The localized browser must index every recipe while rendering only its first batch")
	game.go_back()
	game.confirm_delete_progress()
	check(game.reset_page.visible and game.state.unlocked.size() == game.state.catalog.size(), "Delete button must wait for confirmation")
	game.go_back()
	check(game.state.unlocked.size() == game.state.catalog.size(), "Cancelling reset must preserve progress")
	game.confirm_delete_progress()
	game.reset_confirm_button.pressed.emit()
	check(game.state.unlocked.size() == 4 and game.tokens.size() == 4, "Confirmed reset must restore four starters")
	check(not game.state.tools_unlocked and not game.tools_tiles.visible, "Reset must revoke extra tiles")
	var reset_state = State.new()
	reset_state.save_path = path
	reset_state.load_progress()
	check(reset_state.unlocked.size() == 4 and not reset_state.tools_unlocked, "Reset must be saved")
	check(reset_state.language == "pl", "Deleting progress must preserve the language preference")
	game.queue_free()
	await process_frame
	if existed:
		var file = FileAccess.open(path, FileAccess.WRITE)
		file.store_buffer(original)
		file.close()
	else:
		DirAccess.remove_absolute(path)
	print("SETTINGS TESTS: ", "PASS" if failures.is_empty() else "FAIL", " — all sorting modes, persistence, gated tiles, complete recipes, confirmed reset")
	quit(0 if failures.is_empty() else 1)
