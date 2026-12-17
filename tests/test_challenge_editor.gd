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
	var directory = "user://challenge-editor-" + str(Time.get_ticks_usec())
	DirAccess.make_dir_recursive_absolute(directory)
	var state = State.new()
	state.content_path = directory + "/content.json"
	state.save_path = directory + "/progress.json"
	var icon = "res://assets/elements/water.png"
	check(not state.create_challenge("Example", "", ["water"], 1, "normal", "item", "Prize", "", icon).ok, "Challenge authoring must require developer access")
	state.tools_unlocked = true
	check(not state.create_challenge("Example", "", ["water"], 2, "normal", "item", "Prize", "", icon).ok, "The required count cannot exceed distinct qualifying items")
	check(not state.create_challenge("Example", "", ["water"], 1, "purple", "item", "Prize", "", icon).ok, "Only the requested five border colors are valid")
	check(not state.create_challenge("Example", "", ["water"], 1, "normal", "item", "Prize", "", "").ok, "A reward icon must be provided")
	var green = state.create_challenge("Green challenge", "Zielone wyzwanie", ["water", "fire"], 1, "green", "item", "Green reward", "", icon)
	check(green.ok and state.challenge_unlocked(green.id) and green.reward not in state.unlocked and state.producing_items().has(green.reward), "A custom item reward must be created but remain locked until its challenge is completed")
	check(state.toggle_challenge_ingredient(green.id, "water").ok and green.reward in state.unlocked, "The configured number of qualifying selections must grant a custom item reward")
	var blue = state.create_challenge("Blue challenge", "", ["fire"], 1, "blue", "achievement", "Blue award", "", icon, "Complete the fire task", "Ukończ zadanie ognia")
	check(blue.ok and state.achievement_definitions.any(func(entry): return entry.id == blue.reward and entry.description_en == "Complete the fire task"), "An achievement reward must preserve its icon, names and descriptions")
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	game.state = state
	game.challenge_ui.active_id = blue.id
	game.challenge_ui.show_detail()
	check(game.challenge_ui.counter.text == "0 / 1" and game.challenge_ui.slots_grid.get_child_count() == 4, "Custom challenges must not insert the world challenge's fixed Continent")
	game.challenge_ui.picker_buttons.fire.pressed.emit()
	check(blue.reward in state.achievements and game.achievement_ui.popup.visible and game.achievement_ui.current_id == blue.reward, "An achievement reward must be awarded once and use the standard gold notification")
	game.achievement_ui.show_page()
	var award_panel = game.achievement_ui.entries.get_children().filter(func(entry): return entry.get_meta("achievement_id") == blue.reward)[0]
	check(award_panel.get_child(0).get_child(0).texture != null and award_panel.get_child(0).get_child(1).get_child(1).text == "Complete the fire task", "Earned custom achievements must show the uploaded icon and description")
	var author = game.challenge_editor
	author.open()
	check(author.save_button.disabled and game.current_screen == "challenge_editor", "Create challenge must open a full-screen form requiring its fields")
	author.form.name_en = "Creator test"
	author.form.reward_en = "Creator trophy"
	author.form.description_en = "Made through the editor"
	author.import_image(icon)
	var type = author.body.find_child("ChallengeRewardType", true, false)
	type.select(1)
	type.item_selected.emit(1)
	check(author.form.reward_type == "achievement" and author.body.find_child("description_en", true, false) != null, "Choosing an achievement reward must expose description fields")
	author.open_members()
	for id in ["water", "fire"]:
		author.members_grid.get_children().filter(func(tile): return tile.get_meta("element") == id)[0].pressed.emit()
	game.go_back()
	check(author.form.members.size() == 2 and not author.save_button.disabled, "Returning from the visual member picker must keep selected qualifying items")
	var border = author.body.find_child("ChallengeBorder", true, false)
	check(border.item_count == 5, "The form must offer normal, gold, green, blue and red borders")
	border.select(1)
	border.item_selected.emit(1)
	author.submit()
	var created = state.challenge_definitions.filter(func(entry): return entry.name_en == "Creator test")[0]
	check(created.get("critical", false) and created.border == "gold" and created.reward_type == "achievement" and game.current_screen == "challenges", "Saving the editor must create a gold progression challenge and its achievement reward")
	check(state.achievement_definitions.any(func(entry): return entry.id == created.reward) and state.custom_challenges.size() == 3, "Challenge and reward definitions must be saved together")
	var gold = state.create_challenge("New golden task", "", ["fire"], 1, "gold", "item", "Gold prize", "", icon)
	state.achievements_enabled = false
	state.achievement_notifications_enabled = false
	game.refresh_catalog()
	check(game.challenge_ui.unlock_popup.visible and game.challenge_ui.unlock_current == gold.id and game.challenges_button.get_meta("unread_challenges") and game.challenges_button.get_theme_stylebox("normal").border_color == Color("df6474"), "A newly available gold challenge must show its own popup and a red button outline regardless of achievement preferences")
	check(gold.id in state.announced_challenges, "Gold challenge announcements must be persisted")
	game.challenge_ui.tick(6)
	check(not game.challenge_ui.unlock_popup.visible and game.challenges_button.get_meta("unread_challenges"), "The red outline must remain after the popup expires")
	game.challenge_ui.show_page()
	check(not game.challenges_button.get_meta("unread_challenges") and gold.id in state.seen_challenges, "Opening the challenge list must acknowledge the new gold challenge and clear the outline")
	game.refresh_catalog()
	check(not game.challenge_ui.unlock_popup.visible, "Seen gold challenges must not keep notifying")
	var restored = State.new()
	restored.content_path = state.content_path
	restored.save_path = state.save_path
	restored.load_custom_content()
	restored.load_progress()
	check(restored.custom_challenges.size() == 4 and restored.custom_achievements.size() == 2 and blue.reward in restored.achievements and gold.id in restored.seen_challenges, "New challenges, item rewards, achievement rewards and read status must survive restarting")
	check(restored.create_recipe("wind", "dirt", ["energy"], true, [], [], created.id).ok and restored.results("wind", "dirt").is_empty(), "Custom challenges must be available as recipe requirements")
	state.tools_unlocked = true
	var plan = state.preview_recipe_deletion("water", "fire")
	check(plan.ok and green.reward not in plan.items and gold.reward not in plan.items, "Deleting an unrelated recipe must not orphan challenge rewards")
	var original_path = state.content_path
	var old_count = state.challenge_definitions.size()
	var blocked = directory + "/blocked"
	DirAccess.make_dir_recursive_absolute(blocked)
	state.content_path = blocked
	check(not state.create_challenge("Rollback", "", ["water"], 1, "red", "item", "Rollback reward", "", icon).ok and state.challenge_definitions.size() == old_count and not state.catalog.has("custom_rollback_reward"), "Failed content writes must roll back both the challenge and its new reward")
	state.content_path = original_path
	for dimensions in [Vector2i(360, 800), Vector2i(1280, 800)]:
		root.size = dimensions
		author.open()
		author.open_members()
		for frame in 5:
			await process_frame
		for tile in author.members_grid.get_children():
			check(tile.get_global_rect().end.x <= game.size.x - 16, "The challenge member picker must fit narrow phones")
	game.queue_free()
	await process_frame
	for file in DirAccess.get_files_at(directory + "/custom_icons"):
		DirAccess.remove_absolute(directory + "/custom_icons/" + file)
	DirAccess.remove_absolute(directory + "/custom_icons")
	DirAccess.remove_absolute(blocked)
	for file in DirAccess.get_files_at(directory):
		DirAccess.remove_absolute(directory.path_join(file))
	DirAccess.remove_absolute(directory)
	print("CHALLENGE EDITOR TESTS: ", "PASS" if failures.is_empty() else "FAIL", " — reward creation, achievement icons/descriptions, five colors, visual authoring, shared persistence, recipe gates, gold notifications, red unread outline and rollback")
	quit(0 if failures.is_empty() else 1)
