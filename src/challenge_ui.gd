extends RefCounted

const Slot = preload("res://src/recipe_slot.gd")
const GOLD = Color("8f7847")
var game
var page: PanelContainer
var entries: VBoxContainer
var detail_page: PanelContainer
var detail_scroll: ScrollContainer
var detail_body: VBoxContainer
var picker_search: LineEdit
var picker_grid: GridContainer
var slots_grid: GridContainer
var reward_panel: PanelContainer
var counter: Label
var feedback: Label
var picker_buttons: Dictionary = {}
var active_id := "world_regions"
var grayscale: ShaderMaterial
var button_styles: Dictionary = {}
var unlock_popup: PanelContainer
var unlock_icon: TextureRect
var unlock_name: Label
var unlock_heading: Label
var unlock_bar: ProgressBar
var unlock_queue: Array = []
var unlock_current := ""
var unlock_remaining := 0.0

func _init(owner) -> void:
	game = owner

func build() -> void:
	var screen = game.make_page("challenges", func(): game.navigate("game"))
	page = screen.page
	page.name = "ChallengesScreen"
	entries = screen.body
	var detail = game.make_page("world_regions", show_page)
	detail_page = detail.page
	detail_page.name = "WorldRegionsScreen"
	detail_body = detail.body
	detail_scroll = detail.scroll
	grayscale = ShaderMaterial.new()
	grayscale.shader = preload("res://assets/completed_icon.gdshader")
	build_unlock_popup()

func clear_body(body: Control) -> void:
	for child in body.get_children():
		body.remove_child(child)
		child.queue_free()

func show_page() -> void:
	mark_seen()
	refresh()
	game.navigate("challenges")

func reward_icon(definition: Dictionary) -> Texture2D:
	if game.state.catalog.has(definition.reward):
		return game.texture(definition.reward)
	var prepared = game.ElementArt.load_prepared(definition.icon, game.state.resolved_content_texture(definition.icon))
	return prepared if prepared != null else game.ElementArt.from_image(game.state.read_custom_image(definition.icon))

func challenge_icon(definition: Dictionary) -> Texture2D:
	for id in game.state.catalog:
		if game.state.catalog[id].texture == definition.icon:
			return game.texture(id)
	var prepared = game.ElementArt.load_prepared(definition.icon, game.state.resolved_content_texture(definition.icon))
	return prepared if prepared != null else game.ElementArt.from_image(game.state.read_custom_image(definition.icon))

func refresh() -> void:
	clear_body(entries)
	var definitions = game.state.challenge_definitions.duplicate()
	definitions.sort_custom(func(a, b):
		var a_done = a.id in game.state.completed_challenges
		var b_done = b.id in game.state.completed_challenges
		if a_done != b_done:
			return not a_done
		return (0 if a.id == "world_regions" else (1 if a.get("critical", false) else 2)) < (0 if b.id == "world_regions" else (1 if b.get("critical", false) else 2))
	)
	for definition in definitions:
		var unlocked = game.state.challenge_unlocked(definition.id)
		var completed = definition.id in game.state.completed_challenges
		var entry = game.button("", func():
			active_id = definition.id
			show_detail()
		)
		entry.name = "WorldRegionsChallenge"
		entry.set_meta("challenge_id", definition.id)
		entry.disabled = not unlocked
		game.transparent_button(entry)
		entry.add_theme_stylebox_override("disabled", StyleBoxEmpty.new())
		var panel = PanelContainer.new()
		var frame = game.box(Color("191d29"), 10, Color.BLACK if completed else border_color(definition))
		if completed:
			frame.set_border_width_all(4)
		panel.add_theme_stylebox_override("panel", frame)
		panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		entry.add_child(panel)
		var row = HBoxContainer.new()
		row.add_theme_constant_override("separation", 16)
		panel.add_child(row)
		var icon = TextureRect.new()
		icon.name = "ChallengeIcon"
		icon.texture = challenge_icon(definition)
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.custom_minimum_size = Vector2(72, 72)
		icon.material = grayscale if completed or not unlocked else null
		row.add_child(icon)
		var text = VBoxContainer.new()
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(text)
		var title = game.element_label(definition.name if game.state.language == "pl" else definition.name_en, 18, game.INK if unlocked else game.MUTED)
		title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		text.add_child(title)
		if not unlocked or definition.id in game.state.completed_challenges:
			var notice = game.label((game.t("challenge_unlock_item") % game.state.title(definition.prerequisite)) if not unlocked else game.t("challenge_completed"), 14, game.MUTED)
			notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			text.add_child(notice)
		for child in panel.find_children("*", "Control", true, false) + [panel]:
			child.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.minimum_size_changed.connect(func(): entry.custom_minimum_size = panel.get_combined_minimum_size())
		entry.custom_minimum_size = Vector2(0, 100)
		entries.add_child(entry)

func show_detail() -> void:
	if not game.state.challenge_unlocked(active_id):
		show_page()
		return
	detail_scroll.scroll_vertical = 0
	clear_body(detail_body)
	var definition = game.state.challenge_definition(active_id)
	detail_page.get_meta("title_label").text = definition.name if game.state.language == "pl" else definition.name_en
	var instruction = game.label(game.t(definition.get("instruction_key", "fill_world_regions" if active_id == "world_regions" else "select_challenge_items")), 18)
	instruction.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail_body.add_child(instruction)
	if definition.has("hint_key"):
		var hint = game.label(game.t(definition.hint_key), 14, game.MUTED)
		hint.name = "ChallengeRewardHint"
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		detail_body.add_child(hint)
	counter = game.element_label("", 16, game.ACCENT)
	detail_body.add_child(counter)
	var equation = HBoxContainer.new()
	equation.add_theme_constant_override("separation", 12)
	detail_body.add_child(equation)
	slots_grid = GridContainer.new()
	slots_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slots_grid.add_theme_constant_override("h_separation", 8)
	slots_grid.add_theme_constant_override("v_separation", 8)
	equation.add_child(slots_grid)
	reward_panel = PanelContainer.new()
	reward_panel.name = "ChallengeReward"
	reward_panel.custom_minimum_size.x = 96
	reward_panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var surface = game.box(Color("191d29"), 10, GOLD)
	for side in ["left", "right", "top", "bottom"]:
		surface.set("content_margin_" + side, 8)
	reward_panel.add_theme_stylebox_override("panel", surface)
	equation.add_child(reward_panel)
	var reward = VBoxContainer.new()
	reward_panel.add_child(reward)
	var title = game.label(game.t(definition.get("reward_label_key", "challenge_recipe_reward" if definition.get("reward_type", "item") == "recipes" else "challenge_reward")), 13, game.MUTED)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	reward.add_child(title)
	var image = TextureRect.new()
	image.texture = reward_icon(definition)
	image.custom_minimum_size = Vector2(64, 64)
	image.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	reward.add_child(image)
	var caption = game.element_label(game.state.challenge_reward_title(definition), 14)
	caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	reward.add_child(caption)
	feedback = game.label("", 14, game.ACCENT)
	feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	feedback.hide()
	detail_body.add_child(feedback)
	picker_search = LineEdit.new()
	picker_search.custom_minimum_size.y = 48
	picker_search.placeholder_text = game.t("search")
	picker_search.text_changed.connect(func(_value): populate_picker())
	detail_body.add_child(picker_search)
	picker_grid = GridContainer.new()
	picker_grid.add_theme_constant_override("h_separation", 8)
	picker_grid.add_theme_constant_override("v_separation", 8)
	detail_body.add_child(picker_grid)
	refresh_slots()
	populate_picker()
	game.navigate("challenge")
	detail_scroll.set_deferred("scroll_vertical", 0)

func refresh_slots() -> void:
	clear_body(slots_grid)
	var definition = game.state.challenge_definition(active_id)
	var selection = ([] if game.state.challenge_fixed_item(definition).is_empty() else [game.state.challenge_fixed_item(definition)]) + game.state.challenge_selection(active_id)
	for index in selection.size():
		var slot = Slot.new()
		slot.set_meta("challenge_slot", index)
		slot.set_meta("element", selection[index])
		slot.empty = selection[index].is_empty()
		slot.disabled = true
		slot.mouse_default_cursor_shape = Control.CURSOR_ARROW
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.custom_minimum_size = Vector2(88, 108)
		game.transparent_button(slot)
		slot.add_theme_stylebox_override("disabled", StyleBoxEmpty.new())
		if slot.empty:
			var plus = game.label("+", 36, game.MUTED)
			plus.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			plus.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			plus.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			plus.mouse_filter = Control.MOUSE_FILTER_IGNORE
			slot.add_child(plus)
		else:
			var art = game.ingredient_tile(selection[index], false, false)
			var style = art.get_theme_stylebox("panel").duplicate()
			style.content_margin_left = 4
			style.content_margin_right = 4
			art.add_theme_stylebox_override("panel", style)
			art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			for child in art.find_children("*", "Control", true, false) + [art]:
				child.mouse_filter = Control.MOUSE_FILTER_IGNORE
			slot.add_child(art)
			art.minimum_size_changed.connect(func(): slot.custom_minimum_size = art.get_combined_minimum_size().max(Vector2(88, 108)))
		slots_grid.add_child(slot)
	var fixed_count = 0 if game.state.challenge_fixed_item(definition).is_empty() else 1
	counter.text = "%d / %d" % [fixed_count + game.state.challenge_region_count(active_id), fixed_count + definition.required]
	if active_id in game.state.completed_challenges:
		counter.text += " · " + game.t("challenge_completed")
	resize_grids()

func populate_picker() -> void:
	clear_body(picker_grid)
	picker_buttons.clear()
	var ids: Array = []
	for id in game.state.unlocked:
		if game.state.catalog.has(id) and id not in ids:
			ids.append(id)
	ids.sort_custom(func(a, b): return game.state.name_sort_key(a).naturalnocasecmp_to(game.state.name_sort_key(b)) < 0)
	var query = picker_search.text.strip_edges().to_lower()
	for id in ids:
		if not query.is_empty() and not game.state.title(id).to_lower().contains(query):
			continue
		var tile = game.button("", func(): toggle_item(id))
		tile.set_meta("element", id)
		tile.toggle_mode = true
		game.transparent_button(tile)
		tile.add_theme_stylebox_override("disabled", StyleBoxEmpty.new())
		tile.custom_minimum_size = Vector2(84, 108)
		var art = game.ingredient_tile(id, false, false)
		art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		for child in art.find_children("*", "Control", true, false) + [art]:
			child.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tile.add_child(art)
		art.minimum_size_changed.connect(func(): tile.custom_minimum_size = art.get_combined_minimum_size().max(Vector2(84, 108)))
		tile.add_theme_stylebox_override("hover", game.box(Color.TRANSPARENT, 8, game.ACCENT))
		tile.add_theme_stylebox_override("pressed", game.box(Color("3b2e50"), 8, game.ACCENT))
		picker_grid.add_child(tile)
		picker_buttons[id] = tile
	if picker_grid.get_child_count() == 0:
		picker_grid.add_child(game.label(game.t("no_results"), 16, game.MUTED))
	sync_picker()
	resize_grids()

func sync_picker() -> void:
	var selected = game.state.challenge_selection(active_id)
	var definition = game.state.challenge_definition(active_id)
	var completed = active_id in game.state.completed_challenges
	picker_search.editable = not completed
	var full = "" not in selected
	for id in picker_buttons:
		var tile = picker_buttons[id]
		var fixed = id == game.state.challenge_fixed_item(definition)
		tile.set_pressed_no_signal(fixed or id in selected)
		tile.add_theme_stylebox_override("disabled", game.box(Color("3b2e50"), 8, game.ACCENT) if tile.button_pressed else StyleBoxEmpty.new())
		tile.disabled = completed or fixed or (full and id not in selected)
		tile.get_child(0).modulate.a = 0.45 if tile.disabled and not tile.button_pressed else 1.0

func toggle_item(id: String) -> void:
	var result = game.state.toggle_challenge_ingredient(active_id, id)
	if not result.ok:
		feedback.text = game.t(result.error)
		feedback.show()
		sync_picker()
		return
	refresh_slots()
	sync_picker()
	if active_id in game.state.completed_challenges:
		game.refresh_catalog()
		game.achievement_ui.notify(result.get("achievements", []))
		populate_picker()
		for item in result.new:
			if game.catalog_tiles.has(item):
				game.highlight_element(game.catalog_tiles[item], game.DISCOVERY_GOLD)

func resize_grids() -> void:
	var available = minf(760, maxf(240, game.size.x - 64))
	if is_instance_valid(slots_grid):
		slots_grid.columns = mini(5, maxi(1, int((available - 108 + 8) / 96)))
	if is_instance_valid(picker_grid):
		picker_grid.columns = maxi(1, int((available + 8) / 96))

func localize() -> void:
	if game.current_screen == "challenges":
		refresh()
	elif game.current_screen == "challenge":
		show_detail()

func border_color(definition: Dictionary) -> Color:
	if definition.get("critical", false):
		return GOLD
	return {"normal": Color("363b4d"), "gold": GOLD, "green": Color("52775f"), "blue": Color("4d719a"), "red": Color("a45562")}.get(definition.get("border", "normal"), Color("363b4d"))

func build_unlock_popup() -> void:
	for style in ["normal", "hover", "pressed", "focus"]:
		button_styles[style] = game.challenges_button.get_theme_stylebox(style).duplicate()
	unlock_popup = PanelContainer.new()
	unlock_popup.name = "ChallengeUnlockPopup"
	unlock_popup.z_index = 101
	unlock_popup.add_theme_stylebox_override("panel", game.box(Color("342e20"), 14, GOLD))
	var layout = VBoxContainer.new()
	unlock_popup.add_child(layout)
	var row = HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	layout.add_child(row)
	unlock_icon = TextureRect.new()
	unlock_icon.custom_minimum_size = Vector2(48, 48)
	unlock_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	unlock_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	unlock_icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	row.add_child(unlock_icon)
	var text = VBoxContainer.new()
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(text)
	unlock_heading = game.label(game.t("challenge_unlocked"), 13, Color("d7b45b"))
	unlock_heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.add_child(unlock_heading)
	unlock_name = game.element_label("", 16)
	unlock_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.add_child(unlock_name)
	var close = game.button("×", dismiss_unlock)
	close.custom_minimum_size = Vector2(32, 32)
	close.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_child(close)
	unlock_bar = ProgressBar.new()
	unlock_bar.custom_minimum_size.y = 3
	unlock_bar.show_percentage = false
	unlock_bar.max_value = 5
	unlock_bar.step = 0.01
	for entry in [["background", Color("483c21")], ["fill", Color("d7b45b")]]:
		var style = StyleBoxFlat.new()
		style.bg_color = entry[1]
		unlock_bar.add_theme_stylebox_override(entry[0], style)
	layout.add_child(unlock_bar)
	game.add_child(unlock_popup)
	unlock_popup.hide()

func check_unlocks() -> void:
	var fresh: Array = []
	for definition in game.state.challenge_definitions:
		if definition.get("critical", false) and game.state.challenge_unlocked(definition.id) and definition.id not in game.state.completed_challenges and definition.id not in game.state.announced_challenges and definition.id not in game.state.seen_challenges:
			fresh.append(definition.id)
	if not fresh.is_empty():
		var previous = game.state.announced_challenges.duplicate()
		game.state.announced_challenges.append_array(fresh)
		if game.state.save_progress():
			unlock_queue.append_array(fresh)
			if not unlock_popup.visible:
				show_next_unlock()
		else:
			game.state.announced_challenges = previous
	update_badge()

func update_badge() -> void:
	var unread = game.state.challenge_definitions.any(func(definition): return definition.get("critical", false) and game.state.challenge_unlocked(definition.id) and definition.id not in game.state.completed_challenges and definition.id not in game.state.seen_challenges)
	for name in button_styles:
		var style = button_styles[name].duplicate()
		if unread:
			style.border_color = Color("df6474")
			style.set_border_width_all(2)
		game.challenges_button.add_theme_stylebox_override(name, style)
	game.challenges_button.set_meta("unread_challenges", unread)

func mark_seen() -> void:
	var previous_seen = game.state.seen_challenges.duplicate()
	var previous_announced = game.state.announced_challenges.duplicate()
	for definition in game.state.challenge_definitions:
		if definition.get("critical", false) and game.state.challenge_unlocked(definition.id):
			if definition.id not in game.state.seen_challenges:
				game.state.seen_challenges.append(definition.id)
			if definition.id not in game.state.announced_challenges:
				game.state.announced_challenges.append(definition.id)
	if game.state.seen_challenges != previous_seen or game.state.announced_challenges != previous_announced:
		if not game.state.save_progress():
			game.state.seen_challenges = previous_seen
			game.state.announced_challenges = previous_announced
	clear_notification()
	update_badge()

func show_next_unlock() -> void:
	while not unlock_queue.is_empty():
		unlock_current = unlock_queue.pop_front()
		var definition = game.state.challenge_definition(unlock_current)
		if definition.is_empty() or unlock_current in game.state.seen_challenges:
			continue
		unlock_name.text = definition.name if game.state.language == "pl" else definition.name_en
		unlock_heading.text = game.t("challenge_unlocked")
		unlock_icon.texture = reward_icon(definition)
		unlock_remaining = 5
		unlock_bar.value = unlock_remaining
		unlock_popup.show()
		layout_notification()
		return

func dismiss_unlock() -> void:
	unlock_popup.hide()
	unlock_remaining = 0
	show_next_unlock()

func clear_notification() -> void:
	unlock_queue.clear()
	unlock_popup.hide()
	unlock_current = ""
	unlock_remaining = 0

func layout_notification() -> void:
	if unlock_popup == null:
		return
	var width = minf(420, game.size.x - 32)
	unlock_popup.custom_minimum_size.x = width
	unlock_popup.size = Vector2(width, 0)
	var top = 16.0
	if game.achievement_ui.popup.visible:
		top += game.achievement_ui.popup.size.y + 12
	unlock_popup.position = Vector2(game.size.x - width - 16, top)

func tick(delta: float) -> void:
	if not unlock_popup.visible:
		return
	unlock_remaining = maxf(0, unlock_remaining - delta)
	unlock_bar.value = unlock_remaining
	layout_notification()
	if unlock_remaining <= 0:
		dismiss_unlock()
