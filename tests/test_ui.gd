extends SceneTree

var failures: Array[String] = []

func check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
		push_error(message)

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var save_path = "user://test_ui_progress.json"
	var existed = FileAccess.file_exists(save_path)
	var original = FileAccess.get_file_as_bytes(save_path) if existed else PackedByteArray()
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	game.state.save_path = save_path
	await process_frame
	await process_frame
	game.state.unlocked = game.State.STARTERS.duplicate()
	game.state.discoveries.clear()
	check(game.tokens.size() == 4, "Four starters must spawn")
	for token in game.tokens:
		for style_name in ["normal", "hover", "pressed", "focus"]:
			check(token.get_theme_stylebox(style_name).bg_color.a == 0, "Board element backgrounds must be transparent")
	for style_name in ["normal", "hover", "pressed"]:
		check(game.grid.get_child(0).get_theme_stylebox(style_name) is StyleBoxEmpty, "Collection backgrounds must be transparent")
	game.select_token(game.tokens[0])
	check(game.tokens[0].get_theme_stylebox("normal").bg_color.a == 0, "Selecting an element must retain a transparent background")
	game.select_token(game.tokens[2])
	check(game.tokens.size() == 3, "Tap combination must consume ingredients and spawn mud")
	check("mud" in game.state.unlocked, "Tap combination must unlock mud")
	game.clear_board()
	check(game.tokens.is_empty(), "Clear board must work")
	game.spawn_starters()
	# Dispatch pointer events through Godot, including its GUI hit testing.
	var water = game.tokens[0]
	var dirt = game.tokens[2]
	var source = water.graphic_rect().get_center()
	var target = dirt.graphic_rect().get_center()
	var press = InputEventMouseButton.new()
	press.position = source
	press.global_position = source
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	root.push_input(press, true)
	await process_frame
	check(game.dragging == water, "Pointer press must pick up the card")
	var motion = InputEventMouseMotion.new()
	motion.position = target
	motion.global_position = target
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(motion, true)
	var release = InputEventMouseButton.new()
	release.position = target
	release.global_position = target
	release.button_index = MOUSE_BUTTON_LEFT
	release.pressed = false
	root.push_input(release, true)
	await process_frame
	check(game.dragging == null, "Pointer release must end dragging")
	check(game.tokens.size() == 3, "Pointer drag must combine water and dirt")
	game.clear_board()
	game.spawn_starters()
	await process_frame
	var deleted = game.tokens[0]
	game.select_token(deleted)
	var source_point = deleted.graphic_rect().get_center()
	var trash_point = game.trash.get_global_rect().get_center()
	var pickup = InputEventMouseButton.new()
	pickup.position = source_point
	pickup.button_index = MOUSE_BUTTON_LEFT
	pickup.pressed = true
	root.push_input(pickup, true)
	check(game.dragging == deleted, "Trash drag must pick up a card")
	var held_style = game.trash.get_theme_stylebox("panel").bg_color
	check(held_style == Color("191d29"), "Trash must remain neutral while holding a card")
	var drag_to_trash = InputEventMouseMotion.new()
	drag_to_trash.position = trash_point
	drag_to_trash.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(drag_to_trash, true)
	check(game.trash_hovered, "Trash must detect a held card over it")
	check(deleted.get_global_rect().has_point(trash_point), "Held card must reach trash inside board")
	check(game.board.get_global_rect().encloses(game.trash.get_global_rect()), "Trash must be inside the creation area")
	check(deleted.get_theme_stylebox("normal").bg_color == Color("57303e"), "The held card must turn red over trash")
	check(game.trash.get_theme_stylebox("panel").bg_color == held_style, "Trash must not turn red on hover")
	var drop = InputEventMouseButton.new()
	drop.position = trash_point
	drop.button_index = MOUSE_BUTTON_LEFT
	root.push_input(drop, true)
	check(game.tokens.size() == 3, "Dropping in trash must delete exactly one card")
	check(game.selected == null and game.dragging == null, "Deleted card must clear selection and drag state")
	check(not game.trash_hovered, "Trash highlight must reset after dropping")
	# Leaving the bin must remove the deletion preview and keep the card.
	var retained = game.tokens[0]
	pickup = pickup.duplicate()
	pickup.position = retained.graphic_rect().get_center()
	root.push_input(pickup, true)
	root.push_input(drag_to_trash, true)
	var away = drag_to_trash.duplicate()
	away.position = game.board.global_position + Vector2(60, 70)
	root.push_input(away, true)
	check(not game.trash_hovered, "Moving away must cancel deletion preview")
	check(retained.get_theme_stylebox("normal").bg_color != Color("57303e"), "Red card background must clear outside trash")
	var safe_drop = drop.duplicate()
	safe_drop.position = away.position
	root.push_input(safe_drop, true)
	check(game.tokens.size() == 3, "Dropping outside trash must keep the card")
	await process_frame
	var click = InputEventMouseButton.new()
	click.position = trash_point
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	root.push_input(click, true)
	check(game.tokens.size() == 3, "Single-clicking trash must keep the board")
	click = click.duplicate()
	click.pressed = false
	root.push_input(click, true)
	click = click.duplicate()
	click.pressed = true
	click.double_click = true
	root.push_input(click, true)
	check(game.tokens.is_empty(), "Double-clicking trash must clear all cards")
	check("mud" in game.state.unlocked, "Trash must preserve discoveries")
	click = click.duplicate()
	click.pressed = false
	root.push_input(click, true)
	game.spawn_starters()
	var double_tap = InputEventScreenTouch.new()
	double_tap.pressed = true
	double_tap.double_tap = true
	game.trash_input(double_tap)
	check(game.tokens.is_empty(), "Double-tapping trash must clear cards on touch devices")
	game.spawn_starters()
	game.current_filter = "water"
	game.refresh_catalog()
	check(game.grid.get_child_count() == 1, "Search must filter collection")
	game.current_filter = ""
	game.refresh_catalog()
	# Resize root directly in headless mode: inspect the same responsive layout.
	for viewport in [Vector2(480, 800), Vector2(480, 1040), Vector2(1280, 800), Vector2(900, 800)]:
		root.size = Vector2i(viewport)
		await process_frame
		await process_frame
		await process_frame
		check(game.content.vertical == (game.size.x < 760), "Responsive direction must follow viewport")
		check(game.trash.get_global_rect().end.y <= game.size.y + 1, "Trash must fit viewport " + str(viewport))
		check(game.library.get_global_rect().end.x <= game.size.x + 1, "Collection must fit viewport " + str(viewport))
		for token in game.tokens:
			check(Rect2(Vector2.ZERO, game.board.size).encloses(Rect2(token.position, token.size)), "Tokens must stay inside resized board")
			check(token.get_child(0).size == Vector2(64, 64), "Token art must fit the card")
	game.queue_free()
	await process_frame
	if existed:
		var file = FileAccess.open(save_path, FileAccess.WRITE)
		file.store_buffer(original)
		file.close()
	else:
		DirAccess.remove_absolute(save_path)
	print("UI TESTS: ", "PASS" if failures.is_empty() else "FAIL", " — tap combining, pointer drag, clear, search, responsive bounds, trash")
	quit(0 if failures.is_empty() else 1)
