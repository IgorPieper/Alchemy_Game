extends SceneTree
const State = preload("res://src/game_state.gd")
const ID = "world_regions"
const REWARD = "custom_planet_earth"
var failures: Array[String] = []
func check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
		push_error(message)
func _initialize() -> void:
	run.call_deferred()
func run() -> void:
	var directory = "user://auto-challenge-" + str(Time.get_ticks_usec())
	DirAccess.make_dir_recursive_absolute(directory)
	var state = State.new()
	state.load_custom_content()
	state.save_path = directory + "/progress.json"
	var definition = state.challenge_definition(ID)
	state.challenge_definitions = [definition]
	check(definition.critical and definition.regions.size() == 22 and definition.regions.all(func(id): return state.catalog.has(id)), "The critical challenge must retain all twenty-two specified regions")
	check(not state.toggle_challenge_ingredient(ID, "fire").ok, "The challenge must remain locked before Continent")
	state.unlocked.append("custom_continent")
	state.unlocked.append_array(definition.regions)
	check(not state.toggle_challenge_ingredient(ID, "custom_continent").ok, "Continent cannot be removed or selected as another ingredient")
	for item in ["fire", "water", "dirt"]:
		check(state.toggle_challenge_ingredient(ID, item).ok, "Three nonqualifying choices must be allowed")
	for index in 5:
		state.toggle_challenge_ingredient(ID, definition.regions[index])
	check(state.challenge_region_count(ID) == 5 and REWARD not in state.unlocked and state.challenge_selection(ID).count("") == 1, "Five regions and three misses must leave exactly one free slot")
	var resumed = State.new()
	resumed.load_custom_content()
	resumed.save_path = state.save_path
	resumed.load_progress()
	check(resumed.challenge_selection(ID) == state.challenge_selection(ID), "Selections must survive restarting")
	state.save_path = directory + "/missing/progress.json"
	check(not state.toggle_challenge_ingredient(ID, definition.regions[5]).ok and REWARD not in state.unlocked and ID not in state.completed_challenges and state.challenge_region_count(ID) == 5, "A failed automatic reward save must roll back both the sixth selection and completion")
	state.save_path = resumed.save_path
	state.toggle_challenge_ingredient(ID, "fire")
	check("fire" not in state.challenge_selection(ID) and state.challenge_region_count(ID) == 5, "Selected wrong items must be freely removable")
	state.challenge_progress.clear()
	state.unlocked = State.STARTERS.duplicate()
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	game.state = state
	var ui = game.challenge_ui
	game.challenges_button.pressed.emit()
	check(ui.entries.get_child(0).disabled and ui.entries.get_child(0).get_child(0).get_theme_stylebox("panel").border_color == ui.GOLD, "A locked critical challenge must retain its subtle gold outline")
	check(ui.entries.get_child(0).find_child("ChallengeIcon", true, false).texture == game.texture(REWARD), "Earth must always be the challenge icon")
	var later = definition.duplicate(true)
	later.id = "later_test"
	later.critical = false
	state.challenge_definitions.push_front(later)
	ui.refresh()
	check(ui.entries.get_child(0).get_meta("challenge_id") == ID, "Critical progression challenges must stay above later challenges")
	state.challenge_definitions.erase(later)
	state.unlocked.append("custom_continent")
	state.unlocked.append_array(definition.regions)
	game.refresh_catalog()
	check(ui.unlock_popup.visible and ui.unlock_current == ID and game.challenges_button.get_meta("unread_challenges"), "Discovering Continent must announce Discover our planet and mark the Challenges button red")
	game.challenges_button.pressed.emit()
	check(not game.challenges_button.get_meta("unread_challenges"), "Viewing the newly unlocked planet challenge must clear the red outline")
	ui.show_detail()
	check(ui.counter.text == "1 / 7" and ui.slots_grid.get_child_count() == 10 and ui.slots_grid.get_children().all(func(slot): return slot.disabled and slot.mouse_filter == Control.MOUSE_FILTER_IGNORE), "Ten display-only slots must start with the fixed Continent and counter one of seven")
	check(ui.detail_body.find_child("CompleteChallengeButton", true, false) == null, "The manual completion button must be absent")
	check(ui.reward_panel.get_parent() == ui.slots_grid.get_parent() and ui.reward_panel.get_child(0).get_child(1).texture == game.texture(REWARD), "Earth must be shown as the reward beside the ingredient slots")
	check(ui.picker_buttons["custom_continent"].disabled and ui.picker_buttons["custom_continent"].button_pressed, "Continent must be fixed in the selection list")
	check(ui.picker_buttons["custom_continent"].get_theme_stylebox("disabled").border_color == game.ACCENT, "The fixed Continent must remain visibly selected despite being disabled")
	var first_tile = ui.picker_buttons[definition.regions[0]]
	first_tile.pressed.emit()
	check(ui.counter.text == "2 / 7" and first_tile == ui.picker_buttons[definition.regions[0]] and first_tile.button_pressed, "Selecting from the embedded list must update the top slots without recreating the list")
	first_tile.pressed.emit()
	check(ui.counter.text == "1 / 7" and not first_tile.button_pressed, "Clicking a selected element again must remove it before completion")
	ui.picker_search.text = "fire"
	ui.picker_search.text_changed.emit("fire")
	check(ui.picker_buttons.has("fire"), "The embedded list must search unlocked items")
	ui.picker_search.clear()
	ui.populate_picker()
	for item in ["fire", "water", "dirt"]:
		ui.picker_buttons[item].pressed.emit()
	for index in 5:
		ui.picker_buttons[definition.regions[index]].pressed.emit()
	check(ui.counter.text == "6 / 7" and ID not in state.completed_challenges, "Five regions plus Continent count as six, with three misses permitted")
	for dimensions in [Vector2i(360, 800), Vector2i(480, 800), Vector2i(1280, 800)]:
		root.size = dimensions
		for frame in 5:
			await process_frame
		check(ui.reward_panel.get_global_rect().end.x <= game.size.x - 16 and ui.reward_panel.global_position.x >= ui.slots_grid.get_global_rect().end.x, "The reward must fit to the right of all ingredient slots on phones and desktop")
		for tile in ui.picker_buttons.values():
			check(tile.get_global_rect().end.x <= game.size.x - 16, "The embedded selection grid must fit narrow phones")
		for action in [game.challenges_button, game.achievements_button, game.library.find_child("SettingsButton", true, false)]:
			check(action.icon_alignment == HORIZONTAL_ALIGNMENT_CENTER and action.vertical_icon_alignment == VERTICAL_ALIGNMENT_CENTER, "All three header icons must be explicitly centered")
	ui.picker_buttons[definition.regions[5]].pressed.emit()
	check(ID in state.completed_challenges and REWARD in state.unlocked and ui.counter.text.begins_with("7 / 7") and ui.picker_buttons.values().all(func(tile): return tile.disabled) and not ui.picker_search.editable, "The sixth correct region must automatically award Earth and lock the whole selection list")
	check(state.challenge_selection(ID).count("") == 0 and not state.toggle_challenge_ingredient(ID, "fire").ok, "All ten top slots may be filled and a completed solution cannot be changed")
	var exported = directory + "/export.json"
	state.export_progress(exported)
	state.reset_progress()
	check(state.completed_challenges.is_empty() and state.challenge_progress.is_empty() and REWARD not in state.unlocked, "Reset must clear the automatic challenge reward")
	check(state.import_progress(state.read_progress_import(exported).data).ok and ID in state.completed_challenges and REWARD in state.unlocked, "Import must restore the completed and locked solution")
	var migrated = state.validate_progress_import({"version": 1, "unlocked": State.STARTERS + ["custom_continent"] + definition.regions.slice(0, 6), "challenge_progress": {ID: definition.regions.slice(0, 6)}})
	check(migrated.ok and ID in migrated.data.completed_challenges and REWARD in migrated.data.unlocked, "An older save with six selected regions must migrate to automatic completion")
	game.change_language("pl")
	check(ui.counter.text.begins_with("7 / 7"), "The count must retain its meaning after localization")
	game.queue_free()
	await process_frame
	for file in DirAccess.get_files_at(directory):
		DirAccess.remove_absolute(directory.path_join(file))
	DirAccess.remove_absolute(directory)
	print("CHALLENGE TESTS: ", "PASS" if failures.is_empty() else "FAIL", " — centered icons, critical priority, gold frame, ten display slots, embedded toggles, three misses, automatic seven-of-seven completion, reward, persistence and responsive layout")
	quit(0 if failures.is_empty() else 1)
