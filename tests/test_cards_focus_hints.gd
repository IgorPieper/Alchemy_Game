extends SceneTree
const State = preload("res://src/game_state.gd")
var failures: Array[String] = []
func check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
		push_error(message)
func _initialize() -> void:
	run.call_deferred()
func frames() -> void:
	for frame in 4:
		await process_frame
func type_letter(letter: String, keycode: int) -> void:
	var event = InputEventKey.new()
	event.pressed = true
	event.keycode = keycode
	event.unicode = letter.unicode_at(0)
	Input.parse_input_event(event)
	await process_frame
	event = event.duplicate()
	event.pressed = false
	Input.parse_input_event(event)
	await process_frame
func run() -> void:
	var directory = "user://cards-test-" + str(Time.get_ticks_usec())
	DirAccess.make_dir_recursive_absolute(directory)
	var state = State.new()
	state.content_path = directory + "/content.json"
	state.save_path = directory + "/progress.json"
	state.tools_unlocked = true
	state.base_recipes = [
		{"element1": "water", "element2": "fire", "result": ["steam", "energy"]},
		{"element1": "water", "element2": "dirt", "result": "mud"},
		{"element1": "wind", "element2": "wind", "result": "water"},
		{"element1": "puddle", "element2": "wind", "result": "fog"}]
	state.base_category_recipes = [{"element1": "category:water", "element2": "wind", "result": "cloud", "excluded1": ["pond"]}]
	state.rebuild_content()
	var original_texture: String = state.catalog.water.texture
	var original_name: String = state.base_catalog.water.name_en
	var original_hash = FileAccess.get_sha256("res://" + original_texture)
	check(state.update_item("water", "Aqua", "Nowa woda", original_texture).ok and state.catalog.water.name_en == "Aqua" and state.catalog.water.starter and state.base_catalog.water.name_en == original_name, "Editing a base card must preserve its ID, starter state and original definition")
	var unlocked = state.unlocked.duplicate()
	check(state.update_item("water", "Aqua", "", "res://assets/elements/fire.png").ok and state.catalog.water.name == "Aqua" and state.unlocked == unlocked, "A card may replace its graphic and fall back to its English name without changing progress")
	check(FileAccess.get_sha256("res://" + original_texture) == original_hash and state.results("water", "fire") == ["steam", "energy"], "Card editing must preserve original graphics and all existing recipes")
	var restored = State.new()
	restored.content_path = state.content_path
	restored.load_custom_content()
	check(restored.catalog.water.name_en == "Aqua" and restored.catalog.water.texture == state.catalog.water.texture, "Edited names and graphics must survive reloading author content")
	var old_path = state.content_path
	var old_override = state.custom_item_overrides.duplicate(true)
	DirAccess.make_dir_recursive_absolute(directory + "/blocked")
	state.content_path = directory + "/blocked"
	check(not state.update_item("water", "Should rollback", "", "res://assets/elements/wind.png").ok and state.custom_item_overrides == old_override and state.catalog.water.name_en == "Aqua", "Failed item saves must roll back names, graphics and overrides")
	state.content_path = old_path
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	game.state = state
	game.refresh_catalog()
	await frames()
	game.navigate("game")
	game.search.clear()
	await frames()
	root.gui_release_focus()
	await type_letter("w", KEY_W)
	check(game.search.text == "w" and root.gui_get_focus_owner() == game.search, "Typing on the board must focus element search and preserve the first character exactly once")
	var other = LineEdit.new()
	game.add_child(other)
	other.grab_focus()
	await type_letter("x", KEY_X)
	check(other.text == "x" and game.search.text == "w", "Autofocus must not steal typing from another text field")
	other.queue_free()
	game.cards_ui.open()
	await frames()
	check(game.current_screen == "cards" and root.gui_get_focus_owner() == game.cards_ui.search and game.cards_ui.ids.size() == state.catalog.size() and game.cards_ui.loaded == 36, "Show cards must focus its search and index all cards while rendering only the first batch")
	var cards = game.cards_ui
	cards.search.text = "Steam"
	cards.search.text_changed.emit("Steam")
	check(cards.grid.get_child_count() == 1 and cards.grid.get_child(0).get_meta("element") == "steam", "Card search must include locked elements")
	cards.grid.get_child(0).pressed.emit()
	check(cards.rows.created_by.size() == 1 and cards.rows.created_by[0].outputs.size() == 2, "A multi-output reaction must appear once on its product card")
	cards.show_detail("water")
	check(cards.rows.created_by.size() == 1 and cards.rows.used_in.size() == 3, "A card must separate all creation recipes from effective exact and category usages")
	cards.show_detail("puddle")
	check(cards.rows.used_in.size() == 1 and cards.rows.used_in[0].outputs == ["fog"], "Overridden category pairs must not be shown as active uses of the overridden item")
	cards.show_detail("pond")
	check(cards.rows.used_in.is_empty(), "Excluded category members must not appear as recipe ingredients on their cards")
	cards.show_detail("water")
	var recipe_panel = cards.containers.used_in.get_child(0)
	recipe_panel.find_child("EditRecipeButton", true, false).pressed.emit()
	check(game.current_screen == "editor" and game.recipe_origin_card == "water", "Recipe actions from a card must remember that card")
	game.go_back()
	check(game.current_screen == "card_details" and cards.active_id == "water", "Back from recipe editing must return to the originating card")
	cards.details_body.find_child("EditCardButton", true, false).pressed.emit()
	var editor = game.content_editor
	check(editor.editing_item == "water" and editor.form.image_ready and not editor.save_button.disabled and editor.editor_body.find_children("*", "Label", true, false).any(func(label): return label.text == game.t("card_delete_notice")), "Edit card must prefill both names and the image and show the requested deletion explanation")
	editor.fields.name_en.text = "Edited water"
	editor.fields.name_pl.text = "Edytowana woda"
	editor.submit()
	check(game.current_screen == "card_details" and cards.details_page.get_meta("title_label").text == "Edited water" and game.catalog_tiles.water.get_child(0).get_child(1).text == "Edited water", "Saving a card must refresh its detail page and existing collection tile")
	game.content_editor.open("recipe")
	game.content_editor.open_recipe_slot("a")
	await frames()
	check(root.gui_get_focus_owner() == editor.picker_search, "Recipe pickers must focus their search when opened")
	var hints = State.new()
	hints.save_path = directory + "/hints.json"
	hints.base_category_recipes.clear()
	hints.base_recipes = [
		{"element1": "fire", "element2": "dirt", "result": "energy"},
		{"element1": "water", "element2": "dirt", "result": "mud"},
		{"element1": "water", "element2": "fire", "result": "steam"},
		{"element1": "glass", "element2": "wind", "result": "acid_rain"}]
	hints.rebuild_content()
	game.state = hints
	game.refresh_catalog()
	check(game.hint_ids == ["energy", "mud", "steam"], "Prepare three craftable discovery hints")
	hints.unlocked.append("glass")
	game.refresh_catalog()
	check(game.hint_ids == ["energy", "mud", "steam"], "An unrelated discovery must not replace existing hints with newly available earlier names")
	hints.unlocked.append("mud")
	game.refresh_catalog()
	check(game.hint_ids == ["energy", "acid_rain", "steam"], "Discovering a hinted item must replace only that hint and retain the other positions")
	game.state = state
	for dimensions in [Vector2i(360, 800), Vector2i(1280, 800)]:
		root.size = dimensions
		cards.search.clear()
		cards.open()
		await frames()
		var scrollbar = cards.scroll.get_v_scroll_bar()
		check(cards.loaded == cards.ids.size() or scrollbar.max_value > scrollbar.page, "A wide viewport must load enough cards to allow reaching the rest by scrolling")
		for tile in cards.grid.get_children():
			check(tile.get_global_rect().end.x <= game.size.x - 16, "The card grid must fit narrow phones")
		cards.show_detail("water")
		await frames()
		check(cards.details_body.get_global_rect().end.x <= game.size.x - 16, "Card details and recipe actions must fit narrow phones")
	var shared = State.new()
	shared.load_custom_content()
	check(shared.catalog.custom_niebo.name == "Niebo" and shared.catalog.custom_niebo.name_en == "Sky", "The Sky card must have the correct Polish and English names")
	game.queue_free()
	await process_frame
	for file in DirAccess.get_files_at(directory + "/custom_icons"):
		DirAccess.remove_absolute(directory + "/custom_icons/" + file)
	DirAccess.remove_absolute(directory + "/custom_icons")
	DirAccess.remove_absolute(directory + "/blocked")
	for file in DirAccess.get_files_at(directory):
		DirAccess.remove_absolute(directory.path_join(file))
	DirAccess.remove_absolute(directory)
	print("CARDS, FOCUS AND HINT TESTS: ", "PASS" if failures.is_empty() else "FAIL", " — safe item overrides, graphics, persistence, rollback, first-key focus, text field protection, lazy cards, recipe sections, edit returns, stable hints and Sky names")
	quit(0 if failures.is_empty() else 1)
