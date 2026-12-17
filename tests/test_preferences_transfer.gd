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
	var directory = "user://preferences-transfer-" + str(Time.get_ticks_usec())
	DirAccess.make_dir_recursive_absolute(directory)
	var source = State.new()
	source.save_path = directory + "/source.json"
	check(not source.has_progress(), "An untouched save must not require import confirmation")
	source.combine("water", "dirt")
	source.combine("obsidian", "fire")
	check(source.has_progress(), "Discoveries or achievements must count as existing progress")
	var archive = directory + "/export.json"
	check(source.export_progress(archive), "Progress must export to JSON")
	check(not source.export_progress(source.save_path), "Export must not overwrite the internal save file")
	var decoded = source.read_progress_import(archive)
	check(decoded.ok and "mud" in decoded.data.unlocked and decoded.data.achievements == ["nether_portal"], "Exports must retain discoveries and achievements")
	var target = State.new()
	target.save_path = directory + "/target.json"
	target.unlocked.append("sand")
	target.language = "pl"
	target.sort_mode = 2
	target.tools_unlocked = true
	check(target.set_preference("hints_enabled", false), "Hint preference must save")
	check(target.set_preference("achievement_notifications_enabled", false), "Notification preference must save")
	check(target.import_progress(decoded.data).ok and "mud" in target.unlocked and "sand" not in target.unlocked, "Import must replace progress rather than merge it")
	check(target.language == "pl" and target.sort_mode == 2 and target.tools_unlocked and not target.hints_enabled and not target.achievement_notifications_enabled, "Import must preserve local preferences and developer access")
	var original = FileAccess.get_file_as_bytes(target.save_path)
	check(not target.import_progress({"version": 2, "unlocked": []}).ok and FileAccess.get_file_as_bytes(target.save_path) == original, "Invalid versions must not overwrite progress")
	check(not target.validate_progress_import({"version": 1, "unlocked": [null]}).ok, "Malformed item lists must be rejected")
	check(not target.validate_progress_import({"version": 1, "unlocked": [], "discoveries": [3]}).ok, "Malformed history must be rejected")
	var good_path = target.save_path
	target.save_path = directory + "/missing/progress.json"
	check(not target.import_progress({"version": 1, "unlocked": []}).ok and "mud" in target.unlocked, "Failed saves must roll back imported progress")
	check(not target.set_preference("hints_enabled", true) and not target.hints_enabled, "Failed preference saves must restore the prior value")
	target.save_path = good_path
	var restored = State.new()
	restored.save_path = good_path
	restored.load_progress()
	check(not restored.hints_enabled and not restored.achievement_notifications_enabled and restored.achievements == ["nether_portal"], "Preferences and imported progress must survive restarting")
	check(restored.set_preference("achievements_enabled", false), "The complete achievement system must be switchable")
	restored.reset_progress()
	check(not restored.achievements_enabled and not restored.hints_enabled, "Reset must preserve customization")
	check(restored.combine("obsidian", "fire").achievements.is_empty(), "Disabled achievements must not be earned")
	restored.set_preference("achievements_enabled", true)
	check(restored.combine("obsidian", "fire").achievements == ["nether_portal"], "Re-enabled achievements must be earnable")
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	var player = State.new()
	player.save_path = directory + "/ui.json"
	game.state = player
	game.refresh_catalog()
	game.apply_preferences()
	await process_frame
	await process_frame
	game.show_settings()
	var settings_body = game.page_bodies[0]
	var section_keys = settings_body.get_children().map(func(section): return section.get_meta("section_key"))
	check(section_keys == ["language", "controls", "customization", "information", "developer_panel", "progress", "access_code"], "Settings must keep Controls above Customization and only Access below Progress")
	var information = settings_body.get_child(3)
	check(information.is_ancestor_of(settings_body.find_child("SupportDevelopmentButton", true, false)) and information.is_ancestor_of(settings_body.find_child("FeedbackButton", true, false)) and information.is_ancestor_of(settings_body.find_child("MoreAppsButton", true, false)), "All three links must share the Information card")
	var access = settings_body.get_child(-1)
	check(access is VBoxContainer and access.get_child(0) is HSeparator and game.code_input.get_parent() == game.code_apply_button.get_parent() and game.code_input.placeholder_text.is_empty(), "Access must be a final unboxed row without a description")
	check(settings_body.get_child(4) == game.tools_tiles and not game.tools_tiles.visible, "The locked Developer panel must remain separate before Progress")
	var ui = game.app_settings
	settings_body.find_child("ControlsButton", true, false).pressed.emit()
	check(game.current_screen == "controls" and ui.controls_page.visible, "The Controls button must open its own page")
	var control_body = game.page_bodies.filter(func(body): return ui.controls_page.is_ancestor_of(body))[0]
	check(control_body.get_child_count() == 2, "Controls must have two separate instruction cards")
	game.go_back()
	check(game.current_screen == "settings", "Back from Controls must return to Settings")
	ui.show_page()
	ui.toggles.hints_enabled.button_pressed = false
	check(not player.hints_enabled and game.hint_strip.get_child_count() == 1 and game.hint_strip.get_child(0) == game.undo_button, "Turning off hints must hide them immediately")
	player.achievements.clear()
	ui.toggles.achievement_notifications_enabled.button_pressed = false
	var award = player.combine("obsidian", "fire")
	game.achievement_ui.notify(award.achievements)
	check(award.achievements == ["nether_portal"] and not game.achievement_ui.popup.visible, "Disabling notifications must still allow achievements without popups")
	ui.toggles.achievements_enabled.button_pressed = false
	check(not game.achievements_button.visible and ui.toggles.achievement_notifications_enabled.disabled and player.achievements == ["nether_portal"], "Disabling achievements must hide the button and preserve previously earned progress")
	game.achievement_ui.show_page()
	check(game.current_screen == "customization", "Disabled achievement pages must not open")
	for dimensions in [Vector2i(360, 800), Vector2i(480, 800), Vector2i(1280, 800)]:
		root.size = dimensions
		for frame in 5:
			await process_frame
		check(ui.page.size == game.size and ui.page.get_global_rect().end.x <= game.size.x, "Customization must be a full-screen responsive page")
		for toggle in ui.toggles.values():
			check(toggle.get_global_rect().end.x < game.size.x, "Long toggle labels must wrap without horizontal overflow")
	game.go_back()
	game.code_input.text = "Igor Pieper"
	game.submit_code()
	check(game.tools_tiles.visible and game.tools_tiles.get_child_count() == 1, "Access code must reveal one Developer panel tile")
	game.tools_tiles.find_child("DeveloperPanelButton", true, false).pressed.emit()
	check(game.current_screen == "developer" and game.developer_page.visible and game.developer_tiles.get_children().filter(func(node): return node is Button).size() == 6, "Developer tools must live on their own full-screen page")
	game.go_back()
	check(game.current_screen == "settings", "Back from Developer panel must return to Settings")
	var before_import = player.unlocked.duplicate()
	ui.receive_import(archive)
	check(game.current_screen == "import_confirm" and player.unlocked == before_import, "Existing achievements must require confirmation before imported data changes anything")
	game.go_back()
	check(ui.pending_import.is_empty() and player.unlocked == before_import, "Cancelling import must preserve progress")
	ui.receive_import(archive)
	ui.apply_import()
	check("mud" in player.unlocked and game.current_screen == "settings", "Confirmed import must replace progress and refresh the game")
	player.reset_progress()
	ui.receive_import(archive)
	check("mud" in player.unlocked and game.current_screen == "settings" and ui.pending_import.is_empty(), "A clean save must import immediately without confirmation")
	var invalid = directory + "/invalid.json"
	var file = FileAccess.open(invalid, FileAccess.WRITE)
	file.store_string("{broken")
	file.close()
	before_import = player.unlocked.duplicate()
	ui.receive_import(invalid)
	check(player.unlocked == before_import and ui.pending_import.is_empty(), "Unreadable imports must leave current progress intact")
	game.queue_free()
	await process_frame
	for filename in DirAccess.get_files_at(directory):
		DirAccess.remove_absolute(directory.path_join(filename))
	DirAccess.remove_absolute(directory)
	print("PREFERENCES AND TRANSFER TESTS: ", "PASS" if failures.is_empty() else "FAIL", " — preferences, achievement disabling, responsive pages, Developer panel, export/import, confirmation, rollback and clean saves")
	quit(0 if failures.is_empty() else 1)
