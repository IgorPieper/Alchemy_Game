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
	var directory = "user://item-form-test-" + str(Time.get_ticks_usec())
	DirAccess.make_dir_recursive_absolute(directory)
	var image = Image.create(64, 64, false, Image.FORMAT_RGBA8)
	image.fill(Color.TRANSPARENT)
	image.fill_rect(Rect2i(12, 12, 40, 40), Color.WHITE)
	var path = directory + "/image.png"
	image.save_png(path)
	var state = State.new()
	state.content_path = directory + "/content.json"
	state.save_path = directory + "/progress.json"
	state.tools_unlocked = true
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	game.state = state
	await process_frame
	await process_frame
	check(game.trash.tooltip_text.is_empty(), "Trash must have no double-click instruction tooltip")
	var editor = game.content_editor
	editor.open("recipe")
	check(editor.recipe_slots.all(func(slot): return slot.mouse_default_cursor_shape == Control.CURSOR_POINTING_HAND), "All recipe plus tiles must use the hand cursor")
	editor.open_recipe_slot("outputs", 0)
	editor.begin_inline_item()
	var slot = editor.editor_body.find_child("ItemImageSlot", true, false)
	check(slot != null and slot.empty and slot.custom_minimum_size == Vector2(112, 112) and editor.form.icon.is_empty(), "New items must start with an empty dashed square rather than Water")
	check(slot.mouse_default_cursor_shape == Control.CURSOR_POINTING_HAND and slot.pressed.get_connections().size() == 1, "The image tile itself must open image selection")
	check(editor.save_button.disabled, "An empty item must not be savable")
	editor.fields.name_en.text = "English only"
	check(editor.save_button.disabled, "English alone must not enable Save without artwork")
	editor.open_picker("icon", false, false)
	check(game.current_screen == "editor", "New items must not open the existing-icon picker")
	editor.import_selected(path)
	check(not editor.save_button.disabled and editor.fields.name_en.text == "English only", "Importing artwork must preserve the English name and immediately enable Save")
	slot = editor.editor_body.find_child("ItemImageSlot", true, false)
	check(not slot.empty and slot.get_child(0) is TextureRect, "Chosen artwork must replace the plus while remaining clickable")
	var buttons = editor.editor_body.find_children("*", "Button", true, false)
	check(not buttons.any(func(button): return button.text in [game.t("choose_icon"), game.t("import_icon")]), "New item forms must have no separate existing-icon or add-image buttons")
	editor.fields.name_en.text = "   "
	editor.fields.name_en.text_changed.emit(editor.fields.name_en.text)
	editor.fields.name_pl.text = "Polska nazwa"
	check(editor.save_button.disabled, "Artwork and Polish alone must not substitute for the required English name")
	editor.fields.name_en.text = "English only"
	editor.fields.name_en.text_changed.emit(editor.fields.name_en.text)
	editor.fields.name_pl.text = "   "
	check(not editor.save_button.disabled, "Polish must remain optional")
	editor.submit()
	var id = state.custom_items[-1].id
	check(editor.kind == "recipe" and editor.form.outputs == [id], "Saving an illustrated item must return to the requested recipe slot")
	state.language = "pl"
	check(state.title(id) == "English only" and state.catalog[id].name == "English only", "An omitted Polish name must fall back to English")
	var restored = State.new()
	restored.content_path = state.content_path
	restored.load_custom_content()
	restored.language = "pl"
	check(restored.title(id) == "English only", "The Polish fallback and imported image must survive restarting")
	editor.open_recipe_slot("a")
	editor.set_picker_tab("categories")
	editor.begin_inline_category()
	editor.open_picker("icon", false, false)
	check(game.current_screen == "picker" and editor.picker_buttons.has("water"), "Categories must retain the existing-icon picker")
	game.queue_free()
	await process_frame
	for file in DirAccess.get_files_at(directory + "/custom_icons"):
		DirAccess.remove_absolute((directory + "/custom_icons").path_join(file))
	DirAccess.remove_absolute(directory + "/custom_icons")
	for file in DirAccess.get_files_at(directory):
		DirAccess.remove_absolute(directory.path_join(file))
	DirAccess.remove_absolute(directory)
	print("ITEM FORM TESTS: ", "PASS" if failures.is_empty() else "FAIL", " — image tiles, hand cursors, required English and artwork, optional Polish, category icons")
	quit(0 if failures.is_empty() else 1)
