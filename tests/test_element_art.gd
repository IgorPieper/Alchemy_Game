extends SceneTree

const Art = preload("res://src/element_art.gd")
var failures: Array[String] = []

func check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
		push_error(message)

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var image = Image.create(1024, 512, false, Image.FORMAT_RGBA8)
	image.fill(Color.TRANSPARENT)
	image.fill_rect(Rect2i(400, 180, 240, 120), Color.WHITE)
	image.set_pixel(0, 0, Color(1, 1, 1, 0.01))
	image.set_pixel(1023, 511, Color(1, 1, 1, 0.01))
	var bytes = image.get_data()
	var fitted = Art.from_image(image)
	check(fitted is AtlasTexture and fitted.region.size.x < 275 and fitted.region.size.x > 240, "Transparent padding and faint stray pixels must not determine icon size")
	check(fitted.region.encloses(Rect2(400, 180, 240, 120)), "Fitting must preserve all visible artwork and a safe edge")
	check(fitted.atlas.get_image().has_mipmaps(), "Imported custom images must support smooth minification")
	var original_level = image.duplicate()
	original_level.clear_mipmaps()
	check(original_level.get_data() == bytes, "Fitting must preserve original pixels without resampling the artwork")
	var prepared = Art.load_prepared("res://assets/elements/water.png")
	check(prepared != null and prepared.has_meta("hit_mask") and prepared.atlas.get_width() <= 512 and prepared.atlas.get_height() <= 512, "Startup must load prepared artwork and hit masks instead of analyzing full source images")
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	check(game.element_font is SystemFont and game.element_font.font_weight == 700, "Captions must use a real bold font weight rather than synthetic outline expansion")
	game.state.unlocked = game.state.catalog.keys()
	game.refresh_catalog()
	for frame in 5:
		await process_frame
	check(game.texture_filter == CanvasItem.TEXTURE_FILTER_LINEAR, "Text controls must use linear filtering independently of image mipmaps")
	for id in game.state.catalog:
		var texture = game.texture(id)
		check(texture is AtlasTexture, "All element views must share fitted artwork: " + id)
		check(texture.atlas.get_image().has_mipmaps(), "All active elements must have mipmaps: " + id)
		check(maxf(texture.atlas.get_width(), texture.atlas.get_height()) >= 480, "Active source artwork must retain high resolution: " + id)
	for dimensions in [Vector2i(480, 800), Vector2i(1280, 800)]:
		root.size = dimensions
		for frame in 5:
			await process_frame
		for item in game.grid.get_children():
			var icon = item.get_child(0).get_child(0)
			check(icon.texture_filter == CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS, "Images must retain dedicated mipmap filtering")
			check(icon.size == game.ELEMENT_ICON_SIZE, "Wide artwork must stay inside the same square icon slot as tall artwork")
		var tile = game.ingredient_tile("cloud")
		game.add_child(tile)
		await process_frame
		check(tile.get_child(0).get_child(0).size == game.ELEMENT_ICON_SIZE, "Recipe icons must match collection and board icons")
		tile.queue_free()
	game.queue_free()
	await process_frame
	print("ELEMENT ART TESTS: ", "PASS" if failures.is_empty() else "FAIL", " — visible bounds, source pixels, resolution, mipmaps, equal phone and desktop slots")
	quit(0 if failures.is_empty() else 1)
