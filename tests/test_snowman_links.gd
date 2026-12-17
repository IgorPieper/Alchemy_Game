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
	var directory = "user://snowman-achievement-" + str(Time.get_ticks_usec())
	DirAccess.make_dir_recursive_absolute(directory)
	var state = State.new()
	state.load_custom_content()
	state.save_path = directory + "/progress.json"
	state.content_path = directory + "/content.json"
	state.tools_unlocked = true
	for hot in state.ingredient_members("category:custom_hot"):
		for reversed_order in [false, true]:
			state.achievements.clear()
			var expected = state.results("custom_snowman", hot)
			var result = state.combine(hot, "custom_snowman") if reversed_order else state.combine("custom_snowman", hot)
			check(result.achievements == ["melt_snowman"] and result.results == expected, "Every Hot member must award the achievement in both orders without changing recipe results")
			check(state.combine("custom_snowman", hot).achievements.is_empty(), "The achievement must only be earned once")
	state.achievements.clear()
	check(state.combine("custom_snowman", "wind").achievements.is_empty(), "Unrelated ingredients must not award the achievement")
	var hot_members = state.ingredient_members("category:custom_hot")
	hot_members.append("energy")
	check(state.update_category("category:custom_hot", "Hot", "Gorące", hot_members, "fire").ok, "Prepare a newly added Hot member in isolated content")
	check(state.combine("energy", "custom_snowman").achievements == ["melt_snowman"], "New Hot category members must work automatically")
	var restored = State.new()
	restored.content_path = state.content_path
	restored.save_path = state.save_path
	restored.load_custom_content()
	restored.load_progress()
	check("melt_snowman" in restored.achievements, "The new achievement must survive restarting")
	state.achievements.clear()
	state.achievements_enabled = false
	check(state.combine("fire", "custom_snowman").achievements.is_empty(), "Disabling achievements must also disable this award")
	state.achievements_enabled = true
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	game.state = state
	game.change_language("pl")
	await process_frame
	await process_frame
	var ui = game.achievement_ui
	ui.show_page()
	var snowman_panel = ui.entries.get_children().filter(func(panel): return panel.get_meta("achievement_id") == "melt_snowman")[0]
	check(snowman_panel.get_child(0).get_child(0).texture == game.texture("custom_snowman"), "The locked achievement must always show the Snowman icon")
	check(snowman_panel.get_child(0).get_child(1).get_child(0).text == "Stop bałwana", "Achievement name must be localized")
	game.go_back()
	game.clear_board(false)
	var snowman = game.add_token("custom_snowman", Vector2(30, 30))
	var fire = game.add_token("fire", Vector2(140, 30))
	game.attempt_combine(snowman, fire)
	check(ui.popup.visible and ui.current_id == "melt_snowman" and ui.popup_icon.texture == game.texture("custom_snowman"), "Unlocking must show the gold popup with the Snowman cover")
	ui.refresh()
	check(ui.entries.get_child(-1).get_meta("achievement_id") == "melt_snowman" and ui.entries.get_child(-1).get_theme_stylebox("panel").border_color == Color.BLACK, "Earned Snowman achievement must have a thick black border and move to the bottom")
	game.show_settings()
	var body = game.page_bodies[0]
	check(body.find_child("SupportDevelopmentButton", true, false).text == "Wesprzyj rozwój" and body.find_child("FeedbackButton", true, false).text == "Feedback" and body.find_child("MoreAppsButton", true, false).text == "Pozostałe projekty", "Settings must expose the three requested buttons")
	check(game.SUPPORT_URL == "https://igorpieper.github.io/#support" and game.MORE_APPS_URL == "https://igorpieper.github.io" and game.FEEDBACK_EMAIL == "mailbiznesowypike@gmail.com", "Settings actions must use the exact requested destinations")
	if DisplayServer.has_feature(DisplayServer.FEATURE_CLIPBOARD):
		var previous = DisplayServer.clipboard_get()
		body.find_child("FeedbackButton", true, false).pressed.emit()
		check(DisplayServer.clipboard_get() == game.FEEDBACK_EMAIL, "Feedback must copy the email address")
		DisplayServer.clipboard_set(previous)
	for dimensions in [Vector2i(360, 800), Vector2i(1280, 800)]:
		root.size = dimensions
		for frame in 4:
			await process_frame
		for button_name in ["SupportDevelopmentButton", "FeedbackButton", "MoreAppsButton"]:
			check(body.find_child(button_name, true, false).get_global_rect().end.x <= game.size.x - 16, "Settings buttons must fit narrow phones")
	game.queue_free()
	await process_frame
	for file in DirAccess.get_files_at(directory):
		DirAccess.remove_absolute(directory.path_join(file))
	DirAccess.remove_absolute(directory)
	print("SNOWMAN ACHIEVEMENT AND LINKS TESTS: ", "PASS" if failures.is_empty() else "FAIL", " — category matching, both orders, future members, persistence, preferences, icon, popup, sorting and responsive settings")
	quit(0 if failures.is_empty() else 1)
