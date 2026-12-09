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
	var directory = "user://editor-test-" + str(Time.get_ticks_usec())
	DirAccess.make_dir_recursive_absolute(directory)
	var state = State.new()
	state.content_path = directory + "/content.json"
	state.save_path = directory + "/progress.json"
	check(not state.create_item("Ocean", "Morze", "water").ok, "Content creation must require developer access")
	state.enter_code("Igor Pieper")
	check(not state.create_item("", "Morze", "water").ok, "Both item names must be provided")
	check(not state.create_item("Ocean", "Morze", "missing.png").ok, "Missing images must be rejected")
	var item = state.create_item("Ocean", "Morze", "water")
	check(item.ok and state.catalog.size() == 54, "A custom item must enter the catalog immediately")
	var ocean: String = item.id
	check(ocean not in state.unlocked, "Creating a developer item must leave it undiscovered")
	var unopened = State.new()
	unopened.content_path = state.content_path
	unopened.save_path = state.save_path
	unopened.load_custom_content()
	unopened.load_progress()
	check(unopened.catalog.has(ocean) and ocean not in unopened.unlocked, "An uncrafted item must stay undiscovered after restart")
	var group = state.create_category("My waters", "Moje wody", ["water", "puddle", ocean, ocean], ocean)
	check(group.ok and state.ingredient_members(group.id).size() == 3, "Custom categories must accept custom items and deduplicate members")
	check(not state.create_category("Empty", "Pusta", [], "water").ok, "Empty categories must be rejected")
	check(state.create_recipe(group.id, "fire", ["steam", ocean]).ok, "Category rules must coexist with concrete exceptions without replacement")
	check(state.create_recipe(group.id, "fire", ["steam", ocean], true).ok, "Custom category recipes must be creatable")
	check(state.results("fire", "puddle") == ["steam", ocean], "Custom category recipes must take effect immediately in both orders")
	check(ocean not in state.unlocked, "Saving a recipe must not discover its output")
	check(ocean in state.combine("puddle", "fire").new and ocean in state.unlocked, "A new item must unlock only when crafted through its recipe")
	check(state.create_recipe("fire", ocean, ["glass"], true).ok, "Explicit replacement must support exact custom reactions")
	check(state.results(ocean, "fire") == ["glass"], "Newer exact custom rules must replace older category matches")
	check(state.create_recipe(group.id, "fire", ["mud"], true).ok, "A custom rule can be replaced")
	check(state.results(ocean, "fire") == ["glass"], "An exact recipe must still win when its category is saved later")
	check(not state.create_recipe("water", "fire", ["category:water"], true).ok, "Recipe outputs must be playable items")
	var image = Image.create(24, 24, false, Image.FORMAT_RGBA8)
	image.fill(Color(0.1, 0.4, 1.0, 0.5))
	var input_path = directory + "/input.png"
	image.save_png(input_path)
	var extensionless_path = directory + "/image-without-extension"
	var buffer_file = FileAccess.open(extensionless_path, FileAccess.WRITE)
	buffer_file.store_buffer(image.save_png_to_buffer())
	buffer_file.close()
	check(state.read_custom_image(extensionless_path).get_size() == Vector2i(24, 24), "Image recognition must not depend on filename extensions, as with Android document URIs")
	var illustrated = state.create_item("Blue gem", "Niebieski klejnot", input_path)
	check(illustrated.ok, "A custom PNG must be importable")
	var imported_path: String = state.catalog[illustrated.id].texture
	check(imported_path.begins_with("user://") and FileAccess.file_exists(imported_path), "Imported icons must be copied into permanent local storage")
	check(Image.load_from_file(imported_path).detect_alpha() != Image.ALPHA_NONE, "Image imports must preserve transparency")
	var restored = State.new()
	restored.content_path = state.content_path
	restored.save_path = state.save_path
	restored.load_custom_content()
	restored.load_progress()
	check(restored.catalog.size() == 55 and restored.is_category(group.id), "Items and categories must survive restarting")
	check(restored.results(ocean, "fire") == ["glass"] and ocean in restored.unlocked and illustrated.id not in restored.unlocked, "Restarting must preserve crafted discoveries and keep uncrafted items locked")
	var content_before = FileAccess.get_file_as_bytes(state.content_path)
	state.reset_progress()
	check(FileAccess.get_file_as_bytes(state.content_path) == content_before and state.catalog.size() == 55, "Resetting progress must preserve authored content")
	state.tools_unlocked = true
	var good_path = state.content_path
	state.content_path = directory + "/missing/content.json"
	check(not state.create_item("Cannot save", "Brak zapisu", "water").ok and state.custom_items.size() == 2, "Failed saves must roll back content creation")
	state.content_path = good_path
	var broken_path = directory + "/broken.json"
	var file = FileAccess.open(broken_path, FileAccess.WRITE)
	file.store_string("{broken")
	file.close()
	var broken = State.new()
	broken.content_path = broken_path
	broken.load_custom_content()
	broken.tools_unlocked = true
	check(broken.content_load_failed and broken.catalog.size() == 53, "Corrupt custom content must not crash or replace the built-in catalog")
	check(not broken.create_item("Blocked", "Blokada", "water").ok, "Unreadable custom files must not be overwritten by new creations")
	file = FileAccess.open(broken_path, FileAccess.WRITE)
	file.store_buffer(content_before)
	file.close()
	broken.load_custom_content()
	check(not broken.content_load_failed and broken.catalog.size() == 55, "A repaired content file must load normally")
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	game.state = state
	game.state.language = "en"
	game.refresh_catalog()
	await process_frame
	await process_frame
	var editor = game.content_editor
	editor.open("recipe")
	editor.form.a = "sand"
	editor.form.b = "glass"
	editor.form.outputs = ["hourglass"]
	editor.form.replace = true
	editor.build_form()
	editor.approve_replacement()
	editor.open_picker("outputs", true, false)
	check(editor.picker_create_button.visible and editor.picker_category_tab == null, "Recipe result picker must offer new items and exclude category tabs")
	editor.begin_inline_item()
	check(game.current_screen == "editor" and editor.kind == "item", "New items must be created within the recipe workflow")
	editor.fields.name_en.text = "UI lake"
	editor.fields.name_pl.text = "Jezioro UI"
	editor.import_selected(input_path)
	check(editor.fields.name_en.text == "UI lake", "Importing an image must preserve typed names")
	editor.submit()
	var lake = state.custom_items[-1].id
	check(state.catalog.has(lake) and editor.kind == "recipe", "Saving an inline item must return to the recipe")
	check(lake not in state.unlocked and not game.catalog_tiles.has(lake), "Inline creation must not reveal the new item in Collection")
	check(editor.form.a == "sand" and editor.form.b == "glass", "Inline creation must preserve the recipe ingredients and replacement choice")
	check(editor.form.outputs == ["hourglass", lake], "New result item must be added alongside previously selected results")
	editor.open_picker("a", false, true)
	editor.begin_inline_item()
	editor.fields.name_en.text = "Unsaved item"
	game.go_back()
	check(game.current_screen == "picker" and state.custom_items.size() == 3, "Cancelling inline creation must not create an item")
	game.go_back()
	check(editor.form.outputs == ["hourglass", lake] and editor.form.a == "sand", "Cancelling must preserve the original recipe")
	editor.open_picker("a", false, true)
	editor.begin_inline_item()
	editor.fields.name_en.text = "UI ingredient"
	editor.fields.name_pl.text = "Składnik UI"
	editor.import_selected(input_path)
	editor.submit()
	var created_ingredient = state.custom_items[-1].id
	check(editor.form.a == created_ingredient and editor.form.b == "glass", "Inline creation must support single ingredient slots too")
	editor.open("category")
	editor.fields.name_en.text = "UI waters"
	editor.fields.name_pl.text = "Wody UI"
	editor.open_picker("members", true, false)
	editor.choose(lake)
	editor.choose("water")
	game.go_back()
	editor.submit()
	var category = "category:" + state.custom_categories[-1].id
	check(state.ingredient_members(category).has(lake), "Category creation UI must include custom items")
	editor.open("recipe")
	editor.open_picker("a", false, true)
	check(not editor.picker_buttons.has(category), "Items tab must exclude categories")
	editor.set_picker_tab("categories")
	check(editor.picker_buttons.has(category) and not editor.picker_buttons.has("water"), "Categories tab must be separate from items")
	check(editor.picker_create_button.visible and editor.picker_create_button.text == game.t("create_new_category"), "Categories tab must offer inline category creation")
	editor.choose(category)
	editor.open_picker("b", false, true)
	editor.choose("fire")
	editor.open_picker("outputs", true, false)
	check(not editor.picker_buttons.has(category), "Output picker must exclude virtual categories")
	editor.choose(lake)
	game.go_back()
	editor.approve_replacement()
	editor.submit()
	check(state.results(lake, "fire") == [lake], "Saving a recipe through the UI must update gameplay immediately")
	check(game.texture(illustrated.id).get_size() == Vector2(24, 24), "Runtime textures must load custom imported PNG files")
	for dimensions in [Vector2i(480, 800), Vector2i(1280, 800)]:
		root.size = dimensions
		await process_frame
		await process_frame
		await process_frame
		check(editor.editor_page.size == game.size and editor.editor_body.get_global_rect().end.x < game.size.x, "Editor form must fit phone and desktop viewports")
	game.queue_free()
	await process_frame
	for icon_file in DirAccess.get_files_at(directory + "/custom_icons"):
		DirAccess.remove_absolute((directory + "/custom_icons").path_join(icon_file))
	DirAccess.remove_absolute(directory + "/custom_icons")
	DirAccess.remove_absolute(input_path)
	DirAccess.remove_absolute(extensionless_path)
	DirAccess.remove_absolute(state.save_path)
	DirAccess.remove_absolute(state.content_path)
	DirAccess.remove_absolute(broken_path)
	DirAccess.remove_absolute(directory)
	print("CONTENT EDITOR TESTS: ", "PASS" if failures.is_empty() else "FAIL", " — creation, validation, local persistence, image import, precedence, reset retention, complete UI workflow")
	quit(0 if failures.is_empty() else 1)
