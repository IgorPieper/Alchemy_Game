extends SceneTree
## Renders the real game at desktop and portrait dimensions without changing saves.

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	root.gui_embed_subwindows = true
	DisplayServer.window_set_title("IKE Ultimate Alchemy · podgląd układu")
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	game.state.unlocked = game.State.STARTERS.duplicate()
	game.state.discoveries.clear()
	game.state.sort_mode = 0
	if OS.get_cmdline_user_args().has("--polish-preview"):
		game.state.language = "pl"
		for entry in game.localized_nodes:
			entry.node.set(entry.property, game.t(entry.key))
		for index in 4:
			game.sort_picker.set_item_text(index, game.t(["sort_az", "sort_za", "sort_new", "sort_old"][index]))
		game.language_picker.select(1)
	game.refresh_catalog()
	var artwork_preview = OS.get_cmdline_user_args().has("--art-preview")
	if artwork_preview:
		await process_frame
		await process_frame
		for token in game.tokens.duplicate():
			game.remove_token(token)
		game.state.unlocked.append_array(["cloud", "hourglass"])
		var ids = ["water", "fire", "cloud", "hourglass"]
		var origin = (game.board.size - Vector2(402, 112)) / 2
		for i in ids.size():
			game.add_token(ids[i], origin + Vector2(i * 104, 0))
		game.refresh_catalog()
	DirAccess.make_dir_recursive_absolute("res://docs/previews")
	for dimensions in [Vector2i(1280, 800), Vector2i(480, 800)]:
		root.size = dimensions
		DisplayServer.window_set_size(dimensions)
		for frame in range(8):
			await process_frame
		if OS.get_cmdline_user_args().has("--achievement-preview"):
			game.achievement_ui.notify(["nether_portal"])
		if OS.get_cmdline_user_args().has("--achievements-preview"):
			game.achievement_ui.show_page()
		if OS.get_cmdline_user_args().has("--controls-preview"):
			game.navigate("controls")
		if OS.get_cmdline_user_args().has("--customization-preview"):
			game.app_settings.show_page()
		if OS.get_cmdline_user_args().has("--developer-preview"):
			game.state.tools_unlocked = true
			game.show_developer()
		if OS.get_cmdline_user_args().has("--challenges-preview"):
			game.challenge_ui.show_page()
		if OS.get_cmdline_user_args().has("--world-challenge-preview") or OS.get_cmdline_user_args().has("--challenge-picker-preview"):
			var definition = game.state.challenge_definition("world_regions")
			if "custom_continent" not in game.state.unlocked:
				game.state.unlocked.append("custom_continent")
			for id in definition.regions:
				if id not in game.state.unlocked:
					game.state.unlocked.append(id)
			game.state.challenge_progress["world_regions"] = definition.regions.slice(0, 3) + ["fire", "", "", "", "", ""]
			game.challenge_ui.show_detail()
			if OS.get_cmdline_user_args().has("--challenge-picker-preview"):
				game.challenge_ui.detail_scroll.ensure_control_visible(game.challenge_ui.picker_search)
		if OS.get_cmdline_user_args().has("--challenge-editor-preview"):
			game.state.tools_unlocked = true
			game.challenge_editor.open()
			game.challenge_editor.form.name_en = "Explore the waters"
			game.challenge_editor.form.name_pl = "Odkryj wody"
			game.challenge_editor.form.reward_type = "achievement"
			game.challenge_editor.form.reward_en = "Water explorer"
			game.challenge_editor.form.reward_pl = "Odkrywca wód"
			game.challenge_editor.form.description_en = "Discover different bodies of water."
			game.challenge_editor.form.description_pl = "Odkryj różne zbiorniki wodne."
			game.challenge_editor.form.icon = "res://assets/elements/water.png"
			game.challenge_editor.form.members = ["water", "puddle", "pond"]
			game.challenge_editor.form.required = 2
			game.challenge_editor.build_form()
		if OS.get_cmdline_user_args().has("--challenge-unlock-preview"):
			if "custom_continent" not in game.state.unlocked:
				game.state.unlocked.append("custom_continent")
			game.state.seen_challenges.clear()
			game.challenge_ui.unlock_queue = ["world_regions"]
			game.challenge_ui.show_next_unlock()
			game.challenge_ui.update_badge()
		if OS.get_cmdline_user_args().has("--cards-preview"):
			game.state.tools_unlocked = true
			game.cards_ui.open()
		if OS.get_cmdline_user_args().has("--card-details-preview") or OS.get_cmdline_user_args().has("--edit-card-preview"):
			game.state.tools_unlocked = true
			game.cards_ui.show_detail("custom_niebo")
			if OS.get_cmdline_user_args().has("--edit-card-preview"):
				game.content_editor.edit_item("custom_niebo")
		var settings_preview = OS.get_cmdline_user_args().has("--settings-preview") or OS.get_cmdline_user_args().has("--settings-links-preview")
		var category_recipe_preview = OS.get_cmdline_user_args().has("--category-recipe-preview")
		var editor_kind := ""
		for type in ["item", "category", "recipe"]:
			if OS.get_cmdline_user_args().has("--editor-" + type + "-preview"):
				editor_kind = type
		var picker_preview = OS.get_cmdline_user_args().has("--recipe-picker-preview")
		if picker_preview or OS.get_cmdline_user_args().has("--exclusions-preview"):
			editor_kind = "recipe"
		var categories_preview = OS.get_cmdline_user_args().has("--categories-preview")
		var deletion_preview = OS.get_cmdline_user_args().has("--delete-recipe-preview")
		var recipes_preview = OS.get_cmdline_user_args().has("--recipes-preview") or category_recipe_preview
		if settings_preview or recipes_preview or categories_preview or deletion_preview or not editor_kind.is_empty():
			game.state.tools_unlocked = true
			game.show_settings()
			if recipes_preview:
				game.show_all_recipes()
			if categories_preview:
				game.show_categories()
			if deletion_preview:
				game.show_all_recipes()
				game.request_recipe_deletion("glass", "sand")
			if not editor_kind.is_empty():
				game.content_editor.open(editor_kind)
				if editor_kind in ["item", "category"]:
					game.content_editor.fields.name_en.text = "Ocean" if editor_kind == "item" else "My waters"
					game.content_editor.fields.name_pl.text = "Morze" if editor_kind == "item" else "Moje wody"
				else:
					game.content_editor.form.a = "category:water"
					game.content_editor.form.b = "fire"
					game.content_editor.form.outputs = ["steam"]
					if OS.get_cmdline_user_args().has("--empty-recipe-preview"):
						game.content_editor.form.a = ""
						game.content_editor.form.b = ""
						game.content_editor.form.outputs = []
					if OS.get_cmdline_user_args().has("--five-results-preview"):
						game.content_editor.form.a = "water"
						game.content_editor.form.b = "water"
						game.content_editor.form.outputs = ["water", "fire", "dirt", "wind", "steam"]
					game.content_editor.build_form()
				if OS.get_cmdline_user_args().has("--exclusions-preview"):
					game.content_editor.form.excluded1 = ["water", "pond"]
					game.content_editor.open_exclusions("a")
				if picker_preview:
					game.content_editor.open_picker("a", false, true)
					if OS.get_cmdline_user_args().has("--items-tab"):
						game.content_editor.set_picker_tab("items")
			for frame in range(8):
				await process_frame
			if OS.get_cmdline_user_args().has("--settings-links-preview"):
				game.settings_scroll.ensure_control_visible(game.page_bodies[0].find_child("MoreAppsButton", true, false))
				for frame in 4:
					await process_frame
			if category_recipe_preview:
				for panel in game.recipe_entries.get_children():
					var flow = panel.get_child(0).get_child(1)
					if flow.get_children().any(func(child): return child.has_meta("category") and child.get_meta("category")):
						game.recipe_entries.get_parent().get_parent().get_parent().ensure_control_visible(panel)
						break
				for frame in range(4):
					await process_frame
		if OS.get_cmdline_user_args().has("--feedback-preview"):
			game.highlight_element(game.tokens[0], game.DISCOVERY_GOLD)
			game.highlight_element(game.tokens[1], game.RECIPE_BRONZE)
		await RenderingServer.frame_post_draw
		var filename = "desktop" if dimensions.x > 760 else "android-layout"
		for preview in ["challenges", "world-challenge", "challenge-picker", "challenge-editor", "challenge-unlock", "cards", "card-details", "edit-card"]:
			if OS.get_cmdline_user_args().has("--" + preview + "-preview"):
				filename = preview + "-" + filename
		if artwork_preview:
			filename = "art-" + filename
		if OS.get_cmdline_user_args().has("--feedback-preview"):
			filename = "feedback-" + filename
		if OS.get_cmdline_user_args().has("--controls-preview"):
			filename = "controls-" + filename
		if OS.get_cmdline_user_args().has("--customization-preview"):
			filename = "customization-" + filename
		if OS.get_cmdline_user_args().has("--developer-preview"):
			filename = "developer-" + filename
		if OS.get_cmdline_user_args().has("--achievement-preview"):
			filename = "achievement-" + filename
		if OS.get_cmdline_user_args().has("--achievements-preview"):
			filename = "achievements-" + filename
		if OS.get_cmdline_user_args().has("--empty-recipe-preview"):
			filename = "empty-" + filename
		if OS.get_cmdline_user_args().has("--five-results-preview"):
			filename = "five-results-" + filename
		if OS.get_cmdline_user_args().has("--exclusions-preview"):
			filename = "exclusions-" + filename
		if settings_preview:
			filename = "settings-" + filename
		if OS.get_cmdline_user_args().has("--settings-links-preview"):
			filename = "links-" + filename
		if recipes_preview:
			filename = "recipes-" + filename
		if category_recipe_preview:
			filename = "category-" + filename
		if categories_preview:
			filename = "categories-" + filename
		if deletion_preview:
			filename = "delete-recipe-" + filename
		if not editor_kind.is_empty():
			filename = "editor-" + editor_kind + "-" + filename
		if picker_preview:
			filename = ("items-" if OS.get_cmdline_user_args().has("--items-tab") else "categories-") + filename
		if OS.get_cmdline_user_args().has("--polish-preview"):
			filename = "pl-" + filename
		var error = root.get_texture().get_image().save_png("res://docs/previews/" + filename + ".png")
		print("Preview ", filename, ": ", error)
		game.navigate("game")
	quit()
