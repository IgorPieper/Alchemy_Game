extends SceneTree

var failures: Array[String] = []

func check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
		push_error(message)

func pointer(point: Vector2, pressed: bool) -> void:
	var event = InputEventMouseButton.new()
	event.position = point
	event.global_position = point
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	root.push_input(event, true)

func move(point: Vector2) -> void:
	var event = InputEventMouseMotion.new()
	event.position = point
	event.global_position = point
	event.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(event, true)

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	check(not ProjectSettings.get_setting("application/boot_splash/show_image"), "The Godot boot logo must be disabled")
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	for frame in 4:
		await process_frame
	game.clear_board()
	game.state.unlocked = ["water"]
	game.refresh_catalog()
	for dimensions in [Vector2i(1280, 800), Vector2i(480, 800)]:
		root.size = dimensions
		for frame in 5:
			await process_frame
		var entry = game.grid.get_child(0)
		var source = entry.artwork.get_global_rect().get_center()
		pointer(source, true)
		await process_frame
		check(game.tokens.size() == 1 and game.dragging == game.tokens[0], "Pressing Collection must immediately create a held element")
		var token = game.dragging
		check(token.graphic_rect().get_center().distance_to(source) < 1, "The new artwork must appear directly under the cursor")
		var destination = game.board.get_global_rect().get_center()
		move(destination)
		pointer(destination, false)
		await process_frame
		check(game.tokens.size() == 1 and game.dragging == null, "Dragging out of Collection must place the element on the board")
		var caption_point = token.get_global_transform_with_canvas() * Vector2(45, 90)
		pointer(caption_point, true)
		check(game.dragging == null, "A caption must never pick up the element")
		pointer(caption_point, false)
		check(not token._has_point(Vector2(0, 0)), "Transparent card padding must pass pointer events through")
		pointer(token.graphic_rect().get_center(), true)
		move(source)
		check(game.trash_hovered, "Collection must preview deletion while a held element is over it")
		pointer(source, false)
		await process_frame
		check(game.tokens.is_empty() and game.dragging == null, "Returning an element to Collection must delete it instead of restoring its board position")
		pointer(source, true)
		pointer(source, false)
		await process_frame
		check(game.tokens.is_empty(), "Releasing a new element inside Collection must discard it")
		var caption = entry.get_child(0).get_child(1)
		pointer(caption.get_global_rect().get_center(), true)
		check(game.dragging != null and not game.dragging.get_meta("collection", false), "Collection names must pick up a board element with its standard hitbox")
		check(not game.dragging._has_point(Vector2(45, 90)), "A held board element must already use the small artwork hitbox")
		pointer(caption.get_global_rect().get_center(), false)
		await process_frame
		check(game.tokens.is_empty(), "Releasing a caption pickup inside Collection must discard it")
		var corner = entry.get_global_transform_with_canvas() * Vector2(2, 2)
		pointer(corner, true)
		check(game.dragging != null, "Collection tile padding must also allow pickup")
		move(game.board.get_global_rect().get_center())
		pointer(game.board.get_global_rect().get_center(), false)
		check(game.tokens.size() == 1 and not game.tokens[0]._has_point(Vector2(2, 2)), "Placed elements must use the standard small hitbox")
		game.clear_board()
		await process_frame
	var first = game.add_token("water", Vector2(40, 30))
	var second = game.add_token("fire", Vector2(40, 100))
	check(game.find_drop_target(first) == null, "Overlapping labels or nearby cards must not count as touching artwork")
	first.position = game.trash.position - Vector2(13, 73)
	check(not game.token_over_trash(first), "A caption over the bin must not delete its artwork")
	game.state.catalog.water.name_en = "An exceptionally long water element name that needs several lines"
	game.state.language = "en"
	game.refresh_catalog()
	var long_token = game.add_token("water", Vector2(40, 30))
	for frame in 5:
		await process_frame
	var long_caption = long_token.get_child(1)
	check(long_caption.max_lines_visible == -1 and long_caption.get_line_count() > 2 and long_caption.text_overrun_behavior == TextServer.OVERRUN_NO_TRIMMING, "Board names must wrap in full rather than truncate after two lines")
	var collection_caption = game.grid.get_child(0).get_child(0).get_child(1)
	check(collection_caption.get_line_count() > 1 and collection_caption.text_overrun_behavior == TextServer.OVERRUN_NO_TRIMMING, "Collection names must wrap without ellipses")
	check(not game.root.get_children().any(func(child): return child is Label), "Gameplay must have no bottom message label")
	game.queue_free()
	await process_frame
	print("DIRECT DRAG TESTS: ", "PASS" if failures.is_empty() else "FAIL", " — instant pickup, Collection deletion, artwork hitboxes, wrapped names, no splash or footer")
	quit(0 if failures.is_empty() else 1)
