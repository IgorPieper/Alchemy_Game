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
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	game.state = game.State.new()
	game.state.unlocked = ["mud"]
	game.refresh_catalog()
	for frame in 4:
		await process_frame
	game.clear_board()
	for dimensions in [Vector2i(1280, 800), Vector2i(360, 800)]:
		root.size = dimensions
		for frame in 5:
			await process_frame
		for color in [game.DISCOVERY_GOLD, game.RECIPE_BRONZE]:
			var entry = game.catalog_tiles.mud
			game.highlight_element(entry, color)
			await process_frame
			var source = entry.get_child(0).get_child(1).get_global_rect().get_center() if color == game.RECIPE_BRONZE else entry.graphic_rect().get_center()
			pointer(source, true)
			check(game.dragging != null, "Highlighted Collection icons must be draggable through interior transparent areas")
			var destination = game.board.global_position + Vector2(70, 80)
			move(destination)
			pointer(destination, false)
			check(game.tokens.size() == 1, "A highlighted Collection item must be placed on the board")
			var token = game.tokens[0]
			game.highlight_element(token, color)
			await process_frame
			var origin = token.position
			pointer(token.graphic_rect().get_center(), true)
			check(game.dragging == token, "Gold and bronze result borders must never prevent pickup")
			destination = token.graphic_rect().get_center() + Vector2(110, 30)
			move(destination)
			check(token.position != origin and game.dragging == token, "Highlighted results must follow the pointer immediately")
			game.finish_highlight(token, token.get_meta("highlight_id"))
			check(game.dragging == token, "Border expiry during a drag must preserve the held item")
			pointer(destination, false)
			check(game.dragging == null and token in game.tokens, "Releasing a highlighted result must place it normally")
			pointer(token.get_global_transform_with_canvas() * Vector2(45, 90), true)
			check(game.dragging == null, "Captions must remain outside the pickup hitbox")
			pointer(token.get_global_transform_with_canvas() * Vector2(45, 90), false)
			check(not token._has_point(Vector2.ZERO), "Card padding and border must remain outside the pickup hitbox")
			game.clear_board()
	# Picking up an interior hole must not make it opaque for reactions or trash.
	var token = game.add_token("mud", Vector2(30, 30))
	var sample = Image.create(64, 64, false, Image.FORMAT_RGBA8)
	sample.fill(Color.WHITE)
	sample.fill_rect(Rect2i(28, 28, 8, 8), Color.TRANSPARENT)
	token.artwork.texture = ImageTexture.create_from_image(sample)
	token.alpha_mask = null
	var center = token.graphic_rect().get_center()
	check(token._has_point(token.get_global_transform_with_canvas().affine_inverse() * center), "The complete fitted icon bounds must be grabbable")
	check(not token.hits_global(center), "Reaction collision must preserve the artwork alpha mask")
	game.queue_free()
	await process_frame
	print("HIGHLIGHT DRAG TESTS: ", "PASS" if failures.is_empty() else "FAIL", " — gold and bronze pickup, Collection dragging, border expiry, narrow phones and separate collision masks")
	quit(0 if failures.is_empty() else 1)
