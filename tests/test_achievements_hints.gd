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
	var directory = "user://achievement-test-" + str(Time.get_ticks_usec())
	DirAccess.make_dir_recursive_absolute(directory)
	var state = State.new()
	state.save_path = directory + "/progress.json"
	state.content_path = directory + "/content.json"
	var hints = state.available_discoveries()
	check(hints.size() == 3 and hints.all(func(id): return id not in state.unlocked), "Hints must contain three distinct undiscovered results")
	for hint in hints:
		check(state.unlocked.any(func(a): return state.unlocked.any(func(b): return hint in state.results(a, b))), "Every suggested element must be craftable now")
	state.unlocked.append(hints[0])
	check(hints[0] not in state.available_discoveries(), "Hints must refresh after an element is discovered")
	var before = state.unlocked.duplicate()
	var award = state.combine("obsidian", "obsidian")
	check(award.achievements == ["nether_portal"] and award.results.is_empty() and state.unlocked == before, "Obsidian + Obsidian must award only the achievement")
	check(state.combine("fire", "obsidian").achievements.is_empty(), "The alternative pair must not award an achievement twice")
	var restored = State.new()
	restored.save_path = state.save_path
	restored.load_progress()
	check(restored.achievements == ["nether_portal"], "Achievements must survive restarting")
	restored.reset_progress()
	check(restored.achievements.is_empty(), "Reset progress must also reset achievements")
	check(restored.combine("obsidian", "fire").achievements == ["nether_portal"] and restored.results("obsidian", "fire").is_empty(), "Obsidian + Fire must independently unlock the same achievement without a product")
	state.achievements.clear()
	state.tools_unlocked = true
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	game.state = state
	game.refresh_catalog()
	await process_frame
	await process_frame
	var ui = game.achievement_ui
	ui.show_page()
	var locked = ui.entries.get_child(0).get_child(0)
	check(locked.get_child_count() == 2 and locked.get_child(0) is TextureRect and locked.get_child(0).texture == game.texture("obsidian"), "Locked achievements must always show the Obsidian icon beside their name")
	game.go_back()
	check(game.current_screen == "game", "Achievements Back must return to gameplay")
	game.clear_board()
	var obsidian = game.add_token("obsidian", Vector2(30, 30))
	var original_count = game.tokens.size()
	var click = InputEventMouseButton.new()
	click.position = obsidian.graphic_rect().get_center()
	click.global_position = click.position
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.double_click = true
	root.push_input(click, true)
	check(game.tokens.size() == original_count + 1 and game.tokens[-1].get_meta("element") == "obsidian", "A real double-click on artwork must clone the element")
	check(game.selected == null and game.dragging == null, "Cloning must not leave a pending combination or drag")
	check(game.tokens[-1].position == obsidian.position + Vector2(96, 0), "An unobstructed duplicate must appear directly to the right of its source")
	var neighbor = game.clone_token(obsidian)
	check(neighbor.position.distance_to(obsidian.position) <= 160 and not neighbor.graphic_rect().intersects(obsidian.graphic_rect()) and not neighbor.graphic_rect().intersects(game.tokens[1].graphic_rect()), "An occupied right-hand position must choose another adjacent spot rather than the board grid")
	game.remove_token(neighbor)
	game.attempt_combine(game.tokens[0], game.tokens[1])
	check(ui.popup.visible and state.achievements == ["nether_portal"] and game.tokens.size() == 2, "Achievement-only reactions must show a gold popup and preserve the ordinary ingredient behavior")
	check(ui.popup_icon.texture == game.texture("obsidian"), "The Nether achievement must use the existing Obsidian icon")
	var remaining = ui.countdown.value
	ui.tick(1)
	check(ui.countdown.value < remaining and ui.popup.visible, "The popup bar must show its remaining lifetime")
	ui.refresh()
	check(ui.entries.get_child(0).get_child(0).get_child(0) is TextureRect, "Unlocked achievements must reveal their artwork")
	state.achievement_definitions.append({"id": "test_locked", "name": "Test", "name_en": "Test", "icon": "obsidian", "pairs": []})
	ui.refresh()
	check(ui.entries.get_children().any(func(panel): return panel.get_meta("achievement_id") == "test_locked" and panel.get_child(0).get_child(1).text == "Test") and ui.entries.get_child(-1).get_meta("achievement_id") == "nether_portal" and ui.entries.get_child(-1).get_theme_stylebox("panel").border_color == Color.BLACK, "Earned achievements must move below locked achievements and have a thick black border")
	check(ui.entries.get_child(0).get_theme_stylebox("panel").border_color != ui.GOLD, "Locked achievements must retain the neutral border")
	state.achievement_definitions.pop_back()
	ui.refresh()
	for dimensions in [Vector2i(360, 800), Vector2i(480, 800), Vector2i(1280, 800)]:
		root.size = dimensions
		for frame in 5:
			await process_frame
		check(ui.popup.size.y <= 160 and ui.popup.get_global_rect().end.y < game.size.y, "Achievement notifications must remain compact rather than cover the screen")
		check(ui.popup.get_global_rect().end.x <= game.size.x and ui.popup.position.x >= 0, "Achievement popups must fit narrow phones and desktop")
		check(game.library.get_global_rect().end.x <= game.size.x + 1, "The achievement button must fit next to Settings")
		var source_token = game.tokens[0]
		var previous_position = source_token.position
		source_token.position = Vector2(game.board.size.x - source_token.size.x - 4, 4)
		var edge_copy = game.clone_token(source_token)
		check(edge_copy.position.distance_to(source_token.position) <= 160 and Rect2(Vector2.ZERO, game.board.size).encloses(edge_copy.get_rect()), "Copies near the board edge must remain adjacent and inside the board")
		game.remove_token(edge_copy)
		source_token.position = previous_position
	ui.tick(5)
	check(not ui.popup.visible, "Achievement popups must disappear automatically")
	ui.notify(["nether_portal"])
	ui.popup.find_child("DismissAchievement", true, false).pressed.emit()
	check(not ui.popup.visible, "The popup close button must dismiss it immediately")
	var editor = game.content_editor
	editor.open("recipe")
	editor.form.a = "water"
	editor.form.b = "water"
	editor.form.outputs = ["cloud"]
	editor.build_form()
	editor.submit()
	check(editor.form.a.is_empty() and editor.form.b.is_empty() and editor.form.outputs.is_empty() and not editor.form.saved and editor.recipe_slots.size() == 3, "Creating a recipe must immediately clear and reactivate the form")
	editor.form.a = "fire"
	editor.form.b = "fire"
	editor.form.outputs = ["dust"]
	editor.build_form()
	editor.submit()
	check(state.results("water", "water") == ["cloud"] and state.results("fire", "fire") == ["dust"] and editor.form.outputs.is_empty(), "Multiple recipes must be creatable consecutively without reopening the editor")
	game.queue_free()
	await process_frame
	for file in DirAccess.get_files_at(directory):
		DirAccess.remove_absolute(directory.path_join(file))
	DirAccess.remove_absolute(directory)
	print("ACHIEVEMENTS AND HINTS TESTS: ", "PASS" if failures.is_empty() else "FAIL", " — craftable hints, double-click cloning, achievements, persistence, popup lifetime and repeat recipe creation")
	quit(0 if failures.is_empty() else 1)
