extends RefCounted

const GOLD = Color("d7b45b")
const DURATION = 5.0
var game
var grayscale: ShaderMaterial
var page: PanelContainer
var entries: VBoxContainer
var popup: PanelContainer
var popup_name: Label
var popup_icon: TextureRect
var countdown: ProgressBar
var current_id := ""
var remaining := 0.0
var pending: Array = []

func _init(owner) -> void:
	game = owner

func achievement_name(entry: Dictionary) -> String:
	return entry.name if game.state.language == "pl" else entry.name_en

func achievement_icon(entry: Dictionary) -> Texture2D:
	if game.state.catalog.has(entry.icon):
		return game.texture(entry.icon)
	if entry.icon.begins_with("res://assets/") and entry.icon.get_extension() == "svg" and ResourceLoader.exists(entry.icon):
		return load(entry.icon)
	if entry.icon.begins_with("res://") or entry.icon.begins_with("user://") or entry.icon.is_absolute_path():
		var prepared = game.ElementArt.load_prepared(entry.icon, game.state.resolved_content_texture(entry.icon))
		return prepared if prepared != null else game.ElementArt.from_image(game.state.read_custom_image(entry.icon))
	var path: String = game.state.base_catalog.get(entry.icon, {}).get("texture", "")
	return game.ElementArt.load_prepared("res://" + path) if not path.is_empty() else null

func build() -> void:
	grayscale = ShaderMaterial.new()
	grayscale.shader = preload("res://assets/completed_icon.gdshader")
	var screen = game.make_page("achievements", func(): game.navigate("game"))
	page = screen.page
	page.name = "AchievementsScreen"
	entries = screen.body
	popup = PanelContainer.new()
	popup.name = "AchievementPopup"
	popup.z_index = 100
	popup.clip_contents = true
	var style = game.box(Color("342e20"), 14, Color("9d7c32"))
	for side in ["left", "right", "top", "bottom"]:
		style.set("content_margin_" + side, 0)
	popup.add_theme_stylebox_override("panel", style)
	game.add_child(popup)
	var body = VBoxContainer.new()
	body.add_theme_constant_override("separation", 0)
	popup.add_child(body)
	var margin = MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 14)
	body.add_child(margin)
	var row = HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	margin.add_child(row)
	popup_icon = TextureRect.new()
	popup_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	popup_icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	popup_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	popup_icon.custom_minimum_size = Vector2(48, 48)
	row.add_child(popup_icon)
	var text = VBoxContainer.new()
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(text)
	var heading = game.label("", 13, GOLD)
	game.bind_text(heading, "achievement_unlocked")
	heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.add_child(heading)
	popup_name = game.element_label("", 16)
	popup_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.add_child(popup_name)
	var close = game.button("×", dismiss)
	close.name = "DismissAchievement"
	close.custom_minimum_size = Vector2(32, 32)
	close.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_child(close)
	countdown = ProgressBar.new()
	countdown.custom_minimum_size.y = 4
	countdown.show_percentage = false
	countdown.mouse_filter = Control.MOUSE_FILTER_IGNORE
	countdown.max_value = DURATION
	countdown.step = 0.01
	for pair in [["background", Color("483c21")], ["fill", GOLD]]:
		var bar_style = StyleBoxFlat.new()
		bar_style.bg_color = pair[1]
		countdown.add_theme_stylebox_override(pair[0], bar_style)
	body.add_child(countdown)
	popup.minimum_size_changed.connect(func(): layout.call_deferred())
	popup.hide()
	layout()

func layout() -> void:
	if popup == null:
		return
	var width = minf(420, game.size.x - 32)
	popup.custom_minimum_size.x = width
	popup.size = Vector2(width, 0)
	popup.position = Vector2(game.size.x - width - 16, 16)

func refresh() -> void:
	if popup.visible:
		for entry in game.state.achievement_definitions:
			if entry.id == current_id:
				popup_name.text = achievement_name(entry)
	for child in entries.get_children():
		entries.remove_child(child)
		child.queue_free()
	var ordered = game.state.achievement_definitions.filter(func(entry): return entry.id not in game.state.achievements)
	for id in game.state.achievements:
		ordered.append_array(game.state.achievement_definitions.filter(func(entry): return entry.id == id))
	for achievement in ordered:
		var earned = achievement.id in game.state.achievements
		var panel = PanelContainer.new()
		panel.set_meta("achievement_id", achievement.id)
		var frame = game.box(Color("191d29"), 10, Color.BLACK if earned else Color("363b4d"))
		if earned:
			frame.set_border_width_all(4)
		panel.add_theme_stylebox_override("panel", frame)
		entries.add_child(panel)
		var row = HBoxContainer.new()
		row.add_theme_constant_override("separation", 16)
		panel.add_child(row)
		var icon = TextureRect.new()
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.custom_minimum_size = Vector2(64, 64)
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		icon.texture = achievement_icon(achievement)
		icon.material = grayscale if earned else null
		row.add_child(icon)
		var title = game.element_label(achievement_name(achievement), 18)
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var description: String = game.state.achievement_requirement(achievement)
		if not description.is_empty():
			var text = VBoxContainer.new()
			text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(text)
			text.add_child(title)
			var details = game.label(description, 14, game.MUTED)
			details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			text.add_child(details)
		else:
			row.add_child(title)

func show_page() -> void:
	if not game.state.achievements_enabled:
		return
	refresh()
	game.navigate("achievements")

func notify(ids: Array) -> void:
	if not game.state.achievements_enabled or not game.state.achievement_notifications_enabled:
		return
	pending.append_array(ids)
	if not popup.visible and not pending.is_empty():
		show_next()

func show_next() -> void:
	var id = pending.pop_front()
	current_id = id
	var entry = game.state.achievement_definitions.filter(func(value): return value.id == id)[0]
	popup_name.text = achievement_name(entry)
	popup_icon.texture = achievement_icon(entry)
	remaining = DURATION
	countdown.value = remaining
	layout()
	popup.show()

func dismiss() -> void:
	popup.hide()
	remaining = 0
	if not pending.is_empty():
		show_next()

func tick(delta: float) -> void:
	if not popup.visible:
		return
	remaining = maxf(0, remaining - delta)
	countdown.value = remaining
	if remaining <= 0:
		dismiss()

func clear() -> void:
	pending.clear()
	remaining = 0
	popup.hide()
