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
	var directory = "user://board-feedback-" + str(Time.get_ticks_usec())
	DirAccess.make_dir_recursive_absolute(directory)
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	var state = State.new()
	state.save_path = directory + "/progress.json"
	game.state = state
	game.refresh_catalog()
	game.clear_board(false)
	game.reset_undo()
	await process_frame
	await process_frame
	game.clear_board(false)
	game.reset_undo()
	check(game.hint_strip.get_child(0) == game.undo_button and game.hint_strip.get_child(1).name == "HintBulb", "A small lightbulb must precede the three discovery names")
	check(game.undo_button.disabled, "Undo must initially be disabled")
	var first = game.add_token("water", Vector2(30, 30))
	var second = game.add_token("dirt", Vector2(140, 30))
	var before = game.capture_board()
	var water_tile = game.catalog_tiles.water
	game.attempt_combine(first, second)
	check(game.tokens.size() == 1 and game.tokens[0].get_meta("element") == "mud", "The ordinary combination must still produce Mud")
	check(game.tokens[0].get_theme_stylebox("normal").border_color == game.DISCOVERY_GOLD, "A newly discovered result must have a gold border")
	check(game.catalog_tiles.mud.get_theme_stylebox("normal").border_color == game.DISCOVERY_GOLD and game.catalog_tiles.water == water_tile, "Only the new collection entry must be added and highlighted")
	game.undo_button.pressed.emit()
	check(game.capture_board() == before and "mud" in state.unlocked and game.undo_button.disabled, "Undo must restore ingredients without losing discoveries and must be single-use")
	game.attempt_combine(game.tokens[0], game.tokens[1])
	check(not game.tokens[0].has_meta("highlight_border"), "Repeating the same recipe must not show a new-discovery or new-recipe border")
	game.clear_board(false)
	game.reset_undo()
	state.tools_unlocked = true
	state.content_path = directory + "/content.json"
	state.create_recipe("wind", "wind", ["mud"], true)
	first = game.add_token("wind", Vector2(30, 30))
	second = game.add_token("wind", Vector2(140, 30))
	game.attempt_combine(first, second)
	var bronze_result = game.tokens[0]
	check(bronze_result.get_theme_stylebox("normal").border_color == game.RECIPE_BRONZE, "A known result from a newly learned recipe must have a bronze border")
	game.finish_highlight(bronze_result, bronze_result.get_meta("highlight_id"))
	check(bronze_result.get_theme_stylebox("normal").get_border_width(SIDE_LEFT) == 0, "The temporary border must return to transparent")
	var tile = game.catalog_tiles.mud
	game.finish_highlight(tile, tile.get_meta("highlight_id"))
	check(tile.get_theme_stylebox("normal") is StyleBoxEmpty, "Collection backgrounds must return to their original transparent styles")
	game.undo_last_move()
	check(game.tokens.size() == 2 and game.tokens.all(func(token): return token.get_meta("element") == "wind"), "Undo must also restore same-item recipe ingredients")
	before = game.capture_board()
	game.clone_token(game.tokens[0])
	game.undo_last_move()
	check(game.capture_board() == before and not game.undo_available, "Undo must remove only the duplicated token")
	game.clear_board()
	check(game.tokens.is_empty() and game.undo_available, "Clearing the board must create an Undo entry")
	game.clear_board()
	game.undo_last_move()
	check(game.capture_board() == before, "Undo must restore the cleared board; clearing an empty board must not overwrite it")
	game.clear_board(false)
	game.reset_undo()
	first = game.add_token("wind", Vector2(30, 30))
	second = game.add_token("wind", Vector2(140, 30))
	var bystander = game.add_token("water", Vector2(30, 180))
	var origin = bystander.position
	game.attempt_combine(first, second)
	var last_success = game.undo_snapshot.duplicate(true)
	var press = InputEventMouseButton.new()
	press.position = bystander.graphic_rect().get_center()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	root.push_input(press, true)
	check(game.dragging == bystander, "The movement test must pick up the actual artwork")
	var move = InputEventMouseMotion.new()
	move.position = press.position + Vector2(160, 100)
	move.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(move, true)
	var release = press.duplicate()
	release.position = move.position
	release.pressed = false
	root.push_input(release, true)
	var moved_position = bystander.position
	check(moved_position != origin and game.undo_snapshot == last_success, "Dragging must preserve the last successful reaction")
	var unreactive = game.add_token("hourglass", Vector2(350, 30))
	game.attempt_combine(bystander, unreactive)
	check(game.undo_snapshot == last_success, "Failed reactions must not replace the successful Undo entry")
	var duplicate = game.add_token("water", Vector2(460, 180))
	game.undo_last_move()
	check(bystander in game.tokens and bystander.position == moved_position and unreactive in game.tokens and duplicate in game.tokens, "Undo must preserve later movements and unrelated added elements")
	check(game.tokens.filter(func(token): return token.get_meta("element") == "wind").size() == 2 and not game.tokens.any(func(token): return token.get_meta("element") == "mud"), "Undo must remove only the reaction results and restore its ingredients")
	game.clear_board(false)
	game.reset_undo()
	game.begin_collection_drag("water", game.library.get_global_rect().get_center())
	release.position = game.library.get_global_rect().get_center()
	root.push_input(release, true)
	check(game.tokens.is_empty() and not game.undo_available, "Cancelled Collection pickups must not create Undo entries")
	game.begin_collection_drag("water", game.library.get_global_rect().get_center())
	move.position = game.board.get_global_rect().get_center()
	root.push_input(move, true)
	release.position = move.position
	root.push_input(release, true)
	check(game.tokens.size() == 1 and not game.undo_available, "Adding from Collection must not create an Undo entry")
	var remove = InputEventMouseButton.new()
	remove.position = game.tokens[0].graphic_rect().get_center()
	remove.button_index = MOUSE_BUTTON_RIGHT
	remove.pressed = true
	root.push_input(remove, true)
	check(game.tokens.is_empty() and not game.undo_available, "Deleting elements must not create an Undo entry")
	# Dragging a reacting ingredient must restore it at the pre-drag position.
	first = game.add_token("water", Vector2(30, 30))
	second = game.add_token("dirt", Vector2(200, 30))
	before = game.capture_board()
	press.position = first.graphic_rect().get_center()
	root.push_input(press, true)
	move.position = second.graphic_rect().get_center()
	root.push_input(move, true)
	release.position = move.position
	root.push_input(release, true)
	check(game.undo_available and game.tokens.size() == 1, "A successful dragged combination must record Undo")
	game.undo_last_move()
	check(game.capture_board() == before, "Dragged reaction Undo must restore ingredients to their original positions")
	state.hints_enabled = false
	game.refresh_hints()
	check(game.hint_strip.visible and game.hint_strip.get_child_count() == 1 and game.undo_button.visible, "Undo must stay available when hints are disabled")
	state.hints_enabled = true
	game.refresh_hints()
	var learned = State.new()
	learned.save_path = directory + "/learned.json"
	learned.unlocked.append("steam")
	check(learned.combine("puddle", "fire").new_recipe, "The first use of a category recipe must count as newly learned")
	check(not learned.combine("pond", "fire").new_recipe, "Another member of the same category must not count as a different recipe")
	# Reusing nodes must preserve scroll position and the visible top element.
	state.unlocked = state.catalog.keys().filter(func(id): return id not in ["acid_rain", "ash", "basalt"])
	game.refresh_catalog()
	for frame in 5:
		await process_frame
	game.collection_scroll.scroll_vertical = 250
	await process_frame
	var anchor = game.collection_anchor()
	var existing = game.catalog_tiles.bedrock
	state.unlocked.append_array(["acid_rain", "ash", "basalt"])
	game.refresh_catalog()
	for frame in 5:
		await process_frame
	check(game.catalog_tiles.bedrock == existing, "Adding an alphabetically earlier discovery must retain existing tile instances")
	if not anchor.id.is_empty():
		var offset = game.catalog_tiles[anchor.id].global_position.y - game.collection_scroll.global_position.y
		check(absf(offset - anchor.offset) <= 1, "A new discovery must preserve the visible scroll anchor")
	game.current_filter = "bedrock"
	game.refresh_catalog()
	game.current_filter = ""
	game.refresh_catalog()
	check(game.catalog_tiles.bedrock == existing, "Searching must reuse cached tiles rather than recreate them")
	game.queue_free()
	await process_frame
	for filename in DirAccess.get_files_at(directory):
		DirAccess.remove_absolute(directory.path_join(filename))
	DirAccess.remove_absolute(directory)
	print("BOARD FEEDBACK TESTS: ", "PASS" if failures.is_empty() else "FAIL", " — gold/bronze borders, learned recipes, reaction, duplicate and clear Undo, lightbulb, tile reuse and stable scrolling")
	quit(0 if failures.is_empty() else 1)
