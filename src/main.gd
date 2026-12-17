extends Control

const State = preload("res://src/game_state.gd")
const ElementButton = preload("res://src/element_button.gd")
const ElementArt = preload("res://src/element_art.gd")
const Board = preload("res://src/board.gd")
const INK = Color("f1f1f5")
const MUTED = Color("b0b9cf")
const ACCENT = Color("bb9aea")
const ELEMENT_ICON_SIZE = Vector2(64, 64)
const TOKEN_SIZE = Vector2(90, 112)
const MAX_TOKENS = 64
const RECIPE_BATCH_SIZE = 16
const DISCOVERY_GOLD = Color("d7b45b")
const RECIPE_BRONZE = Color("b27947")
const BLACK_HOLE_RADIUS = 76.0
var black_hole_drag_victims: Array = []
const SUPPORT_URL = "https://igorpieper.github.io/#support"
const MORE_APPS_URL = "https://igorpieper.github.io"
const FEEDBACK_EMAIL = "mailbiznesowypike@gmail.com"

var state = State.new()
var textures: Dictionary = {}
var element_font := SystemFont.new()
var root: VBoxContainer
var outer_margin: MarginContainer
var content: BoxContainer
var workshop: VBoxContainer
var library: PanelContainer
var board: Control
var completed_grid: GridContainer
var main_collection_header: Button
var completed_collection_header: Button
var main_collection_collapsed := false
var completed_collection_collapsed := true
var grid: GridContainer
var collection_scroll: ScrollContainer
var catalog_tiles: Dictionary = {}
var empty_catalog_label: Label
var catalog_revision := 0
var catalog_streaming := false
var catalog_pending: Array = []
var catalog_resource_jobs: Dictionary = {}
var catalog_resource_fallback: Dictionary = {}
var catalog_stream_wanted: Array = []
var catalog_stream_completed: Dictionary = {}
var catalog_stream_anchor: Dictionary = {}
var last_catalog_filter := ""
var undo_button: Button
var undo_snapshot: Array = []
var undo_results: Array[Control] = []
var undo_available := false
var pending_drag_snapshot: Array = []
var pending_drag_action := false
var next_highlight := 0
var search: LineEdit
var progress_label: Label
var progress_bar: ProgressBar
var tokens: Array[Control] = []
var selected: Control
var dragging: Control
var drag_origin := Vector2.ZERO
var drag_offset := Vector2.ZERO
var moved := false
var next_id := 0
var old_board_size := Vector2.ZERO
var current_filter := ""
var trash: PanelContainer
var trash_icon: TextureRect
var trash_hovered := false
var settings_page: PanelContainer
var recipes_page: PanelContainer
var category_details_page: PanelContainer
var category_details_body: VBoxContainer
var category_details_grid: GridContainer
var categories_page: PanelContainer
var category_entries: VBoxContainer
var category_grids: Array[GridContainer] = []
var reset_page: PanelContainer
var reset_confirm_button: Button
var language_picker: OptionButton
var recipe_entries: VBoxContainer
var recipe_scroll: ScrollContainer
var recipe_search_timer: Timer
var recipe_rows: Array = []
var recipe_loaded_count := 0
var recipe_view_revision := 0
var recipe_batch_loading := false
var recipe_load_queued := false
var recipe_search: LineEdit
var recipe_search_results: CheckBox
var recipe_search_ingredients: CheckBox
var recipe_hide_used: CheckBox
var page_bodies: Array[VBoxContainer] = []
var page_margins: Array[MarginContainer] = []
var localized_nodes: Array = []
var current_screen := "game"
var feedback_key := ""
var feedback_arguments: Array = []
var settings_scroll: ScrollContainer
var code_apply_button: Button
var last_keyboard_height := -1
var content_editor
var achievement_ui
var challenge_ui
var challenge_editor
var cards_ui
var recipe_origin_card := ""
var challenges_button: Button
var app_settings
var achievements_button: Button
var content_export
var developer_page: PanelContainer
var developer_tiles: VBoxContainer
var hint_ids: Array = []
var hint_state_id := 0
var hint_content_hash := 0
var hint_previous_unlocked: Array = []
var hint_strip: HFlowContainer
var recipe_delete_page: PanelContainer
var recipe_delete_body: VBoxContainer
var recipe_delete_confirm: Button
var pending_recipe_deletion: Dictionary = {}
var recipe_feedback_key := ""
var sort_picker: OptionButton
var code_input: LineEdit
var code_feedback: Label
var tools_tiles: PanelContainer

func _ready() -> void:
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_title(str(ProjectSettings.get_setting("application/config/name")))
		var window_icon = load("res://assets/icon.svg").get_image()
		DisplayServer.set_icon(window_icon)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	state.load_custom_content()
	state.load_progress()
	build_theme()
	app_settings = preload("res://src/app_settings.gd").new(self)
	build_interface()
	app_settings.build()
	apply_preferences()
	resized.connect(adapt_layout)
	adapt_layout.call_deferred()
	refresh_catalog()
	spawn_starters.call_deferred()
	if OS.has_feature("mobile"):
		get_tree().auto_accept_quit = false

func build_theme() -> void:
	var interface_font = SystemFont.new()
	for font in [interface_font, element_font]:
		font.font_names = PackedStringArray(["Segoe UI", "Roboto", "Noto Sans", "sans-serif"])
		font.hinting = TextServer.HINTING_NORMAL
		font.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
	element_font.font_weight = 700
	var palette = Theme.new()
	palette.default_font_size = 16
	palette.default_font = interface_font
	palette.set_color("font_color", "Label", INK)
	palette.set_color("font_color", "Button", INK)
	palette.set_color("font_hover_color", "Button", ACCENT)
	palette.set_color("font_pressed_color", "Button", ACCENT)
	palette.set_constant("outline_size", "Label", 0)
	for control in ["Button", "LineEdit"]:
		palette.set_stylebox("normal", control, box(Color("191d29"), 8, Color("363b4d")))
		palette.set_stylebox("hover", control, box(Color("242837"), 8, Color("535067")))
		palette.set_stylebox("pressed", control, box(Color("3b2e50"), 8, Color("80639e")))
		palette.set_stylebox("focus", control, box(Color.TRANSPARENT, 8, ACCENT))
	palette.set_color("font_color", "LineEdit", INK)
	palette.set_color("font_placeholder_color", "LineEdit", MUTED)
	palette.set_color("caret_color", "LineEdit", ACCENT)
	palette.set_stylebox("panel", "AcceptDialog", box(Color("202432"), 20))
	palette.set_stylebox("panel", "PopupMenu", box(Color("202432"), 20))
	theme = palette

func box(color: Color, radius: int, border := Color.TRANSPARENT) -> StyleBoxFlat:
	var style = StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(radius)
	style.content_margin_left = 14
	style.content_margin_right = 14
	style.content_margin_top = 10
	style.content_margin_bottom = 10
	if border.a > 0:
		style.border_color = border
		style.set_border_width_all(1)
	return style

func label(text: String, font_size := 18, color := INK) -> Label:
	var node = Label.new()
	node.text = text
	node.add_theme_font_size_override("font_size", font_size)
	node.add_theme_color_override("font_color", color)
	return node

func element_label(text: String, font_size := 14, color := INK) -> Label:
	var node = label(text, font_size, color)
	node.add_theme_font_override("font", element_font)
	return node

func button(text: String, action: Callable) -> Button:
	var node = Button.new()
	node.text = text
	node.custom_minimum_size.y = 48
	node.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	node.pressed.connect(action)
	return node

func build_interface() -> void:
	var background = ColorRect.new()
	background.color = Color("151821")
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)
	var margin = MarginContainer.new()
	outer_margin = margin
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 20)
	add_child(margin)
	root = VBoxContainer.new()
	root.add_theme_constant_override("separation", 14)
	margin.add_child(root)
	content = BoxContainer.new()
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 18)
	root.add_child(content)
	workshop = VBoxContainer.new()
	workshop.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	workshop.size_flags_vertical = Control.SIZE_EXPAND_FILL
	workshop.add_theme_constant_override("separation", 10)
	content.add_child(workshop)
	hint_strip = HFlowContainer.new()
	hint_strip.name = "DiscoveryHints"
	hint_strip.alignment = FlowContainer.ALIGNMENT_END
	hint_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint_strip.add_theme_constant_override("h_separation", 12)
	workshop.add_child(hint_strip)
	board = Board.new()
	board.name = "Workbench"
	board.custom_minimum_size = Vector2(0, 200)
	board.size_flags_vertical = Control.SIZE_EXPAND_FILL
	board.clip_contents = false
	board.resized.connect(resize_board)
	workshop.add_child(board)
	trash = PanelContainer.new()
	trash.name = "Trash"
	trash.custom_minimum_size = Vector2(64, 56)
	trash.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	trash.gui_input.connect(trash_input)
	trash_icon = TextureRect.new()
	trash_icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	trash_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	trash_icon.texture = load("res://assets/trash.svg")
	trash_icon.custom_minimum_size = Vector2(28, 28)
	trash_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	trash_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	trash.add_child(trash_icon)
	board.add_child(trash)
	trash.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	trash.offset_left = -80
	trash.offset_top = -72
	trash.offset_right = -16
	trash.offset_bottom = -16
	trash.z_index = 5
	undo_button = button("", undo_last_move)
	undo_button.name = "UndoButton"
	undo_button.icon = load("res://assets/undo.svg")
	undo_button.expand_icon = true
	undo_button.add_theme_constant_override("icon_max_width", 18)
	undo_button.custom_minimum_size = Vector2(36, 36)
	undo_button.disabled = true
	for style_name in ["normal", "hover", "pressed", "disabled", "focus"]:
		var style = box(Color("242837") if style_name == "hover" else Color("191d29"), 8, Color("363b4d"))
		for side in ["left", "right", "top", "bottom"]:
			style.set("content_margin_" + side, 6)
		undo_button.add_theme_stylebox_override(style_name, style)
	hint_strip.add_child(undo_button)
	update_trash_style()
	library = PanelContainer.new()
	library.add_theme_stylebox_override("panel", box(Color("202432"), 16, Color("363b4d")))
	content.add_child(library)
	var shelf = VBoxContainer.new()
	shelf.add_theme_constant_override("separation", 12)
	library.add_child(shelf)
	var shelf_title = HBoxContainer.new()
	shelf.add_child(shelf_title)
	var collection_title = label("", 20)
	bind_text(collection_title, "collection")
	collection_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	shelf_title.add_child(collection_title)
	progress_label = label("", 14, ACCENT)
	shelf_title.add_child(progress_label)
	var settings_button = button("", show_settings)
	settings_button.name = "SettingsButton"
	settings_button.icon = load("res://assets/settings.svg")
	settings_button.expand_icon = true
	settings_button.add_theme_constant_override("icon_max_width", 22)
	settings_button.custom_minimum_size = Vector2(48, 48)
	bind_text(settings_button, "settings", "tooltip_text")
	achievements_button = button("", func(): achievement_ui.show_page())
	achievements_button.name = "AchievementsButton"
	achievements_button.icon = load("res://assets/trophy.svg")
	achievements_button.expand_icon = true
	achievements_button.add_theme_constant_override("icon_max_width", 22)
	achievements_button.custom_minimum_size = Vector2(48, 48)
	challenges_button = button("", func(): challenge_ui.show_page())
	challenges_button.name = "ChallengesButton"
	challenges_button.icon = load("res://assets/challenges.svg")
	challenges_button.expand_icon = true
	bind_text(challenges_button, "challenges", "tooltip_text")
	for action in [challenges_button, achievements_button, settings_button]:
		action.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		action.vertical_icon_alignment = VERTICAL_ALIGNMENT_CENTER
		action.alignment = HORIZONTAL_ALIGNMENT_CENTER
		action.custom_minimum_size = Vector2(44, 44)
		action.add_theme_constant_override("icon_max_width", 20)
		for style_name in ["normal", "hover", "pressed", "focus"]:
			var style = theme.get_stylebox(style_name, "Button").duplicate()
			style.content_margin_left = 6
			style.content_margin_right = 6
			action.add_theme_stylebox_override(style_name, style)
	shelf_title.add_child(challenges_button)
	shelf_title.add_child(achievements_button)
	shelf_title.add_child(settings_button)
	progress_bar = ProgressBar.new()
	progress_bar.custom_minimum_size.y = 5
	progress_bar.show_percentage = false
	progress_bar.add_theme_stylebox_override("background", box(Color("35394b"), 3))
	progress_bar.add_theme_stylebox_override("fill", box(ACCENT, 3))
	for style_name in ["background", "fill"]:
		var style = progress_bar.get_theme_stylebox(style_name)
		style.content_margin_top = 0
		style.content_margin_bottom = 0
	shelf.add_child(progress_bar)
	search = LineEdit.new()
	bind_text(search, "search", "placeholder_text")
	search.custom_minimum_size.y = 48
	search.text_changed.connect(func(value): current_filter = value; refresh_catalog())
	shelf.add_child(search)
	var sort_row = HBoxContainer.new()
	sort_row.add_theme_constant_override("separation", 10)
	var sort_title = label("", 16, MUTED)
	bind_text(sort_title, "sort")
	sort_row.add_child(sort_title)
	sort_picker = OptionButton.new()
	sort_picker.custom_minimum_size.y = 48
	sort_picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sort_picker.add_theme_font_size_override("font_size", 15)
	sort_picker.get_popup().add_theme_constant_override("v_separation", 24)
	for key in ["sort_az", "sort_za", "sort_new", "sort_old"]:
		sort_picker.add_item(t(key))
	sort_picker.select(state.sort_mode)
	sort_picker.item_selected.connect(func(index):
		state.set_sort_mode(index)
		refresh_catalog()
	)
	sort_row.add_child(sort_picker)
	shelf.add_child(sort_row)
	var scroll = ScrollContainer.new()
	collection_scroll = scroll
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	shelf.add_child(scroll)
	grid = GridContainer.new()
	grid.columns = 3
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	var collection_sections = VBoxContainer.new()
	collection_sections.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	collection_sections.add_theme_constant_override("separation", 8)
	scroll.add_child(collection_sections)
	main_collection_header = button("", func():
		main_collection_collapsed = not main_collection_collapsed
		refresh_catalog()
	)
	main_collection_header.custom_minimum_size.y = 36
	main_collection_header.alignment = HORIZONTAL_ALIGNMENT_LEFT
	collection_sections.add_child(main_collection_header)
	collection_sections.add_child(grid)
	completed_collection_header = button("", func():
		completed_collection_collapsed = not completed_collection_collapsed
		refresh_catalog()
	)
	completed_collection_header.custom_minimum_size.y = 36
	completed_collection_header.alignment = HORIZONTAL_ALIGNMENT_LEFT
	collection_sections.add_child(completed_collection_header)
	completed_grid = GridContainer.new()
	completed_grid.columns = 3
	completed_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	completed_grid.add_theme_constant_override("h_separation", 6)
	completed_grid.add_theme_constant_override("v_separation", 6)
	collection_sections.add_child(completed_grid)
	build_settings()
	achievement_ui = preload("res://src/achievement_ui.gd").new(self)
	achievement_ui.build()
	challenge_ui = preload("res://src/challenge_ui.gd").new(self)
	challenge_ui.build()
	challenge_editor = preload("res://src/challenge_editor.gd").new(self)
	challenge_editor.build()
	cards_ui = preload("res://src/cards_ui.gd").new(self)
	cards_ui.build()

func adapt_layout() -> void:
	if content == null:
		return
	var mobile = size.x < 760
	content.vertical = mobile
	if achievement_ui != null:
		achievement_ui.layout()
	if challenge_ui != null:
		challenge_ui.resize_grids()
		challenge_ui.layout_notification()
	if challenge_editor != null:
		challenge_editor.resize_grid()
	if cards_ui != null:
		cards_ui.resize_grid()
	library.custom_minimum_size = Vector2(0, 420 if main_collection_header.visible else 340) if mobile else Vector2(330, 0)
	library.size_flags_vertical = Control.SIZE_EXPAND_FILL if mobile else Control.SIZE_FILL
	library.size_flags_stretch_ratio = 0.85 if mobile else 1.0
	workshop.size_flags_stretch_ratio = 1.15 if mobile else 1.0
	grid.columns = 4 if mobile else 3
	completed_grid.columns = grid.columns
	if is_instance_valid(category_details_grid):
		category_details_grid.columns = 3 if mobile else 6
	if content_editor != null:
		content_editor.resize_picker_grid()
	if content_editor != null and is_instance_valid(content_editor.exclusion_grid):
		content_editor.exclusion_grid.columns = 3 if mobile else 6
	for category_grid in category_grids:
		category_grid.columns = 3 if mobile else 6
	for body in page_bodies:
		body.custom_minimum_size.x = minf(760, maxf(240, size.x - 64))
	if OS.has_feature("mobile"):
		var safe = DisplayServer.get_display_safe_area()
		var screen_size = Vector2(DisplayServer.screen_get_size())
		var scale_factor = size / screen_size.max(Vector2.ONE)
		outer_margin.add_theme_constant_override("margin_top", maxi(20, int(safe.position.y * scale_factor.y)))
		outer_margin.add_theme_constant_override("margin_bottom", maxi(20, int((screen_size.y - safe.end.y) * scale_factor.y)))
		outer_margin.add_theme_constant_override("margin_left", maxi(20, int(safe.position.x * scale_factor.x)))
		outer_margin.add_theme_constant_override("margin_right", maxi(20, int((screen_size.x - safe.end.x) * scale_factor.x)))
		for page_margin in page_margins:
			for side in ["left", "right", "top", "bottom"]:
				page_margin.add_theme_constant_override("margin_" + side, outer_margin.get_theme_constant("margin_" + side))
		for body in page_bodies:
			body.custom_minimum_size.x = minf(760, maxf(240, size.x - outer_margin.get_theme_constant("margin_left") - outer_margin.get_theme_constant("margin_right") - 24))
	last_keyboard_height = -1

func _process(_delta: float) -> void:
	advance_catalog_queue()
	absorb_nearby_elements()
	if achievement_ui != null:
		achievement_ui.tick(_delta)
	if challenge_ui != null:
		challenge_ui.tick(_delta)
	if not OS.has_feature("mobile") or not is_instance_valid(settings_scroll):
		return
	var keyboard_height = DisplayServer.virtual_keyboard_get_height() if current_screen in ["settings", "editor", "picker", "challenge", "challenge_editor", "challenge_members"] else 0
	if keyboard_height == last_keyboard_height:
		return
	last_keyboard_height = keyboard_height
	var physical_height = maxf(1, DisplayServer.window_get_size().y)
	var inset = int(keyboard_height * size.y / physical_height)
	var active_margin: MarginContainer = page_margins[0]
	var active_scroll = settings_scroll
	if current_screen == "editor":
		active_margin = content_editor.editor_page.get_meta("page_margin")
		active_scroll = content_editor.editor_scroll
	elif current_screen == "picker":
		active_margin = content_editor.picker_page.get_meta("page_margin")
		active_scroll = content_editor.picker_scroll
	elif current_screen == "challenge":
		active_margin = challenge_ui.detail_page.get_meta("page_margin")
		active_scroll = challenge_ui.detail_scroll
	elif current_screen == "challenge_editor":
		active_margin = challenge_editor.page.get_meta("page_margin")
		active_scroll = challenge_editor.scroll
	elif current_screen == "challenge_members":
		active_margin = challenge_editor.members_page.get_meta("page_margin")
		active_scroll = challenge_editor.members_scroll
	active_margin.add_theme_constant_override("margin_bottom", maxi(outer_margin.get_theme_constant("margin_bottom"), inset + 20))
	var focused = get_viewport().gui_get_focus_owner()
	if keyboard_height > 0 and focused != null:
		active_scroll.ensure_control_visible.call_deferred(code_apply_button if current_screen == "settings" else focused)

func texture(id: String) -> Texture2D:
	if not textures.has(id):
		var path: String = state.catalog[id].texture
		var resource_path = path if path.begins_with("res://") or path.begins_with("user://") else "res://" + path
		var prepared = ElementArt.load_prepared(resource_path, state.resolved_content_texture(resource_path))
		if prepared != null:
			textures[id] = prepared
			return prepared
		if path.begins_with("user://") or path.begins_with("res://data/custom_icons/"):
			var image = state.read_custom_image(path)
			textures[id] = ElementArt.from_image(image)
		else:
			textures[id] = ElementArt.fit(load(path if path.begins_with("res://") else "res://" + path))
	return textures[id]

func apply_preferences() -> void:
	refresh_hints()
	achievements_button.visible = state.achievements_enabled
	if achievement_ui != null and (not state.achievements_enabled or not state.achievement_notifications_enabled):
		achievement_ui.clear()

func refresh_hints() -> void:
	for child in hint_strip.get_children():
		if child == undo_button:
			continue
		hint_strip.remove_child(child)
		child.queue_free()
	if not state.hints_enabled:
		hint_strip.show()
		return
	var signature = hash([state.recipes, state.categories])
	if hint_state_id != state.get_instance_id() or signature != hint_content_hash or hint_previous_unlocked.any(func(id): return id not in state.unlocked):
		hint_ids.clear()
	hint_state_id = state.get_instance_id()
	hint_content_hash = signature
	hint_previous_unlocked = state.unlocked.duplicate()
	var next = hint_ids.duplicate()
	next.resize(3)
	var needs_fill = next.any(func(id): return not id is String or not state.catalog.has(id) or id in state.unlocked)
	if needs_fill:
		var candidates = state.available_discoveries(3)
		for index in next.size():
			if next[index] is String and state.catalog.has(next[index]) and next[index] not in state.unlocked:
				continue
			next[index] = ""
			for candidate in candidates:
				if candidate not in next:
					next[index] = candidate
					break
	hint_ids = next.filter(func(id): return id is String and not id.is_empty())
	var ids = hint_ids
	if not ids.is_empty():
		var bulb = TextureRect.new()
		bulb.name = "HintBulb"
		bulb.texture = load("res://assets/bulb.svg")
		bulb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bulb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		bulb.custom_minimum_size = Vector2(18, 20)
		bulb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bulb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hint_strip.add_child(bulb)
	for id in ids:
		var hint = element_label(state.title(id), 13, MUTED)
		hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hint.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		hint_strip.add_child(hint)
	hint_strip.show()

func create_catalog_tile(id: String) -> Control:
	var item = ElementButton.new()
	item.set_meta("collection", true)
	item.set_meta("element", id)
	item.set_meta("texture_path", state.catalog[id].texture)
	item.custom_minimum_size = Vector2(0, 100)
	item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	transparent_button(item)
	var stack = VBoxContainer.new()
	stack.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stack.offset_top = 7
	stack.offset_bottom = -7
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	item.add_child(stack)
	var icon = TextureRect.new()
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	icon.texture = texture(id)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = ELEMENT_ICON_SIZE
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_child(icon)
	item.artwork = icon
	var caption = element_label(state.title(id), 14)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	caption.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_child(caption)
	stack.minimum_size_changed.connect(func(): item.custom_minimum_size.y = maxf(100, stack.get_minimum_size().y + 14))
	item.gui_input.connect(func(event):
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			begin_collection_drag(id, item.get_global_transform_with_canvas() * event.position)
			item.accept_event()
	)
	return item

func collection_anchor() -> Dictionary:
	var anchor = {"scroll": collection_scroll.scroll_vertical, "id": "", "offset": 0.0}
	if anchor.scroll <= 0:
		return anchor
	var top = collection_scroll.global_position.y
	for item in grid.get_children() + completed_grid.get_children():
		if item.is_visible_in_tree() and item.has_meta("element") and item.get_global_rect().end.y > top:
			anchor.id = item.get_meta("element")
			anchor.offset = item.global_position.y - top
			break
	return anchor

func restore_collection_scroll(anchor: Dictionary, revision: int) -> void:
	if revision != catalog_revision:
		return
	var position: int = anchor.scroll
	if not anchor.id.is_empty() and catalog_tiles.has(anchor.id) and catalog_tiles[anchor.id].is_visible_in_tree():
		position = roundi(collection_scroll.scroll_vertical + catalog_tiles[anchor.id].global_position.y - collection_scroll.global_position.y - anchor.offset)
	collection_scroll.scroll_vertical = position

func refresh_catalog() -> void:
	refresh_hints()
	if challenge_ui != null:
		challenge_ui.check_unlocks()
	var anchor = collection_anchor()
	if current_filter != last_catalog_filter:
		anchor = {"scroll": 0, "id": "", "offset": 0.0}
	last_catalog_filter = current_filter
	var wanted: Array = []
	for id in state.sorted_elements():
		if state.catalog.has(id) and (current_filter.is_empty() or state.title(id).to_lower().contains(current_filter.to_lower())):
			wanted.append(id)
	for id in catalog_tiles.keys():
		if id not in state.unlocked or not state.catalog.has(id):
			var removed = catalog_tiles[id]
			if removed.get_parent() != null:
				removed.get_parent().remove_child(removed)
			removed.queue_free()
			catalog_tiles.erase(id)
	for child in grid.get_children() + completed_grid.get_children():
		if child.has_meta("element") and child.get_meta("element") not in wanted:
			child.get_parent().remove_child(child)
	if not wanted.is_empty() and is_instance_valid(empty_catalog_label):
		grid.remove_child(empty_catalog_label)
		empty_catalog_label.queue_free()
		empty_catalog_label = null
	var completed = state.completed_elements()
	var grouped = not completed.is_empty()
	if size.x < 760:
		library.custom_minimum_size.y = 420 if grouped else 340
	main_collection_header.visible = grouped
	completed_collection_header.visible = grouped
	main_collection_header.text = ("▸ " if main_collection_collapsed else "▾ ") + t("collection_main")
	completed_collection_header.text = ("▸ " if completed_collection_collapsed else "▾ ") + t("collection_completed")
	grid.visible = not grouped or not main_collection_collapsed
	completed_grid.visible = grouped and not completed_collection_collapsed
	catalog_pending.clear()
	catalog_stream_wanted = wanted
	catalog_stream_completed = completed
	catalog_stream_anchor = anchor
	var main_index = 0
	var completed_index = 0
	for id in wanted:
		if not catalog_tiles.has(id):
			if catalog_streaming:
				catalog_pending.append(id)
				continue
			catalog_tiles[id] = create_catalog_tile(id)
		var item = catalog_tiles[id]
		var caption = item.get_child(0).get_child(1)
		if caption.text != state.title(id):
			caption.text = state.title(id)
		if item.get_meta("texture_path") != state.catalog[id].texture:
			textures.erase(id)
			item.artwork.texture = texture(id)
			item.alpha_mask = null
			item.set_meta("texture_path", state.catalog[id].texture)
		var target_grid = completed_grid if completed.has(id) else grid
		var index = completed_index if completed.has(id) else main_index
		if item.get_parent() != target_grid:
			if item.get_parent() != null:
				item.get_parent().remove_child(item)
			target_grid.add_child(item)
		if item.get_index() != index:
			target_grid.move_child(item, index)
		if completed.has(id):
			completed_index += 1
		else:
			main_index += 1
	if wanted.is_empty():
		if not is_instance_valid(empty_catalog_label):
			empty_catalog_label = label(t("no_results"), 16, MUTED)
			grid.add_child(empty_catalog_label)
		else:
			empty_catalog_label.text = t("no_results")
	catalog_revision += 1
	collection_scroll.scroll_vertical = anchor.scroll
	var revision = catalog_revision
	var settle = create_tween()
	settle.tween_interval(0.001)
	settle.tween_callback(func(): restore_collection_scroll(anchor, revision))
	progress_label.text = "%d / %d" % [state.unlocked.size(), state.catalog.size()]
	progress_bar.max_value = state.catalog.size()
	progress_bar.value = state.unlocked.size()

func _exit_tree() -> void:
	for item in catalog_tiles.values():
		if is_instance_valid(item) and item.get_parent() == null:
			item.free()

func begin_collection_drag(id: String, pointer: Vector2) -> void:
	black_hole_drag_victims.clear()
	var before = capture_board()
	var token = add_token(id, Vector2.ZERO)
	if token == null:
		return
	deselect()
	pending_drag_snapshot = before
	pending_drag_action = true
	dragging = token
	drag_offset = token.artwork.position + ELEMENT_ICON_SIZE / 2
	token.position = board.get_global_transform_with_canvas().affine_inverse() * pointer - drag_offset
	drag_origin = token.position
	moved = true
	token.z_index = 10
	trash_hovered = false
	update_trash_style()

func next_position() -> Vector2:
	var index = tokens.size()
	var columns = maxi(1, int(board.size.x / 104))
	return clamp_position(Vector2(18 + (index % columns) * 104, 20 + (int(index / columns) % maxi(1, int(board.size.y / 120))) * 120))

func reserved_board_rect() -> Rect2:
	return Rect2(trash.position, trash.size)

func clamp_position(pos: Vector2, extent := TOKEN_SIZE) -> Vector2:
	var result = pos.clamp(Vector2(4, 4), (board.size - extent - Vector2(4, 4)).max(Vector2(4, 4)))
	if is_instance_valid(trash) and Rect2(result, extent).intersects(reserved_board_rect().grow(8)):
		result.x = maxf(4, reserved_board_rect().position.x - extent.x - 12)
	return result

func add_token(id: String, pos: Vector2) -> Control:
	if tokens.size() >= MAX_TOKENS:
		return null
	var token = ElementButton.new()
	token.name = "Element" + str(next_id)
	next_id += 1
	token.set_meta("element", id)
	token.size = TOKEN_SIZE
	token.position = clamp_position(pos)
	token.mouse_default_cursor_shape = Control.CURSOR_DRAG
	token.focus_mode = Control.FOCUS_NONE
	style_token(token, false)
	board.add_child(token)
	var icon = TextureRect.new()
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	icon.texture = texture(id)
	icon.position = Vector2(13, 5)
	icon.size = ELEMENT_ICON_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	token.add_child(icon)
	token.artwork = icon
	var caption = element_label("", 14)
	caption.position = Vector2(3, 73)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	caption.max_lines_visible = -1
	caption.size = Vector2(84, 34)
	caption.text = state.title(id)
	caption.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	token.add_child(caption)
	caption.minimum_size_changed.connect(func(): token.size.y = maxf(TOKEN_SIZE.y, caption.position.y + caption.get_minimum_size().y + 5))
	token.gui_input.connect(func(event): token_input(event, token))
	tokens.append(token)
	return token

func spawn_starters() -> void:
	var origin = (board.size - Vector2(402, 112)) / 2
	var was_empty = tokens.is_empty()
	for index in State.STARTERS.size():
		var pos = origin + Vector2(index * 104, 0) if was_empty else next_position()
		add_token(State.STARTERS[index], pos)

func capture_board() -> Array:
	var snapshot: Array = []
	for token in tokens:
		snapshot.append({"id": token.get_meta("element"), "position": token.position})
	return snapshot

func commit_undo(ingredients: Array, outputs: Array[Control]) -> void:
	undo_snapshot = ingredients.duplicate(true)
	undo_results = outputs.duplicate()
	undo_available = true
	undo_button.disabled = false

func reset_undo() -> void:
	undo_snapshot.clear()
	undo_results.clear()
	undo_available = false
	pending_drag_snapshot.clear()
	pending_drag_action = false
	undo_button.disabled = true

func undo_last_move() -> void:
	if not undo_available or dragging != null or current_screen != "game":
		return
	var outputs = undo_results.filter(func(token): return is_instance_valid(token) and token in tokens)
	if tokens.size() - outputs.size() + undo_snapshot.size() > MAX_TOKENS:
		return
	deselect()
	for token in outputs:
		remove_token(token)
	for entry in undo_snapshot:
		if state.catalog.has(entry.id):
			var restored = add_token(entry.id, entry.position)
			if restored != null:
				restored.position = clamp_position(entry.position, restored.size)
				if entry.get("absorbed", false):
					restored.set_meta("absorption_undo", true)
	reset_undo()

func highlight_element(item: Control, color: Color) -> void:
	if item.get_meta("highlight_border", Color.TRANSPARENT) == DISCOVERY_GOLD and color == RECIPE_BRONZE:
		return
	next_highlight += 1
	var serial = next_highlight
	item.set_meta("highlight_border", color)
	item.set_meta("highlight_id", serial)
	style_token(item, item == dragging and trash_hovered)
	var timer = create_tween()
	timer.tween_interval(2.0)
	timer.tween_callback(func(): finish_highlight(item, serial))

func finish_highlight(item: Control, serial: int) -> void:
	if not is_instance_valid(item) or item.get_meta("highlight_id", -1) != serial:
		return
	item.remove_meta("highlight_border")
	item.remove_meta("highlight_id")
	style_token(item, item == dragging and trash_hovered)

func clone_token(token: Control) -> Control:
	deselect()
	var step_y = token.size.y + 8
	var offsets = [Vector2(96, 0), Vector2(-96, 0), Vector2(0, step_y), Vector2(0, -step_y), Vector2(96, step_y), Vector2(-96, step_y), Vector2(96, -step_y), Vector2(-96, -step_y)]
	var bounds = Rect2(Vector2(4, 4), (board.size - Vector2(8, 8)).max(Vector2.ZERO))
	var chosen = token.position
	var least_overlap := INF
	var transform = board.get_global_transform_with_canvas()
	for offset in offsets:
		var candidate = token.position + offset
		var area = Rect2(candidate, token.size)
		if not bounds.encloses(area) or area.intersects(reserved_board_rect().grow(8)):
			continue
		var graphic = token.graphic_rect()
		graphic.position += transform * candidate - transform * token.position
		var overlap := 0.0
		for other in tokens:
			overlap += graphic.intersection(other.graphic_rect()).get_area() if graphic.intersects(other.graphic_rect()) else 0.0
		if overlap < least_overlap:
			chosen = candidate
			least_overlap = overlap
		if is_zero_approx(overlap):
			break
	# If every neighboring position is occupied, keep the copy beside the source
	# with the smallest overlap instead of sending it to the board's grid origin.
	if least_overlap == INF:
		chosen = clamp_position(token.position + Vector2(16, 0), token.size)
	var copy = add_token(token.get_meta("element"), chosen)
	if copy != null:
		commit_undo([], [copy])
	return copy

func token_input(event: InputEvent, token: Control) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.double_click:
				clone_token(token)
				token.accept_event()
				return
			black_hole_drag_victims.clear()
			pending_drag_snapshot = capture_board()
			pending_drag_action = true
			dragging = token
			drag_origin = token.position
			drag_offset = event.position
			moved = false
			board.move_child(token, -1)
			token.z_index = 10
			update_trash_style()
			token.accept_event()
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			remove_token(token)
			token.accept_event()

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not OS.has_feature("mobile") and dragging == null and event.unicode >= 32 and event.unicode != 127 and not event.meta_pressed and (not event.ctrl_pressed or event.alt_pressed) and (not event.alt_pressed or event.ctrl_pressed):
		var focused = get_viewport().gui_get_focus_owner()
		if not (focused is LineEdit or focused is TextEdit):
			focus_active_search(current_screen)
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE and current_screen != "game":
		go_back()
		get_viewport().set_input_as_handled()
		return
	if current_screen != "game" or dragging == null:
		return
	if event is InputEventMouseMotion:
		var target = board.get_global_transform_with_canvas().affine_inverse() * event.position - drag_offset
		if target.distance_to(drag_origin) > 8:
			moved = true
		if moved:
			# Preview deletion on the held card while it overlaps the bin.
			dragging.position = target
			trash_hovered = token_over_trash(dragging) or library.get_global_rect().has_point(event.position)
			update_trash_style()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		black_hole_drag_victims.clear()
		var token = dragging
		var before = pending_drag_snapshot if pending_drag_action else capture_board()
		pending_drag_action = false
		get_viewport().set_input_as_handled()
		var dropped_in_trash = moved and (token_over_trash(token) or library.get_global_rect().has_point(event.position))
		dragging = null
		style_token(token, false)
		token.z_index = 0
		trash_hovered = false
		update_trash_style()
		if dropped_in_trash:
			remove_token(token)
			return
		token.position = clamp_position(token.position, token.size)
		if moved:
			var target = find_drop_target(token)
			if target != null:
				attempt_combine(token, target, before)
		else:
			select_token(token)

func find_drop_target(token: Control) -> Control:
	var nearest: Control
	var distance := INF
	for other in tokens:
		if other == token:
			continue
		var current = token.graphic_rect().get_center().distance_to(other.graphic_rect().get_center())
		if token.overlaps_artwork(other) and current < distance:
			distance = current
			nearest = other
	return nearest

func select_token(token: Control) -> void:
	if selected == token:
		deselect()
		return
	if selected != null:
		attempt_combine(selected, token)
		return
	selected = token
	style_token(token, false)

func deselect() -> void:
	if is_instance_valid(selected):
		var previous = selected
		selected = null
		style_token(previous, false)
	selected = null

func attempt_combine(first: Control, second: Control, before_state: Variant = null) -> void:
	var before: Array = capture_board() if before_state == null else before_state
	var a: String = first.get_meta("element")
	var b: String = second.get_meta("element")
	var result = state.combine(a, b)
	achievement_ui.notify(result.achievements)
	deselect()
	if result.results.is_empty():
		return
	var ingredients: Array = []
	for token in [first, second]:
		var index = tokens.find(token)
		var position_before: Vector2 = before[index].position if index < before.size() else token.position
		ingredients.append({"id": token.get_meta("element"), "position": position_before})
	var outputs: Array[Control] = []
	var pos = (first.position + second.position) / 2
	remove_token(first)
	remove_token(second)
	for id in result.results:
		var token = add_token(id, pos)
		pos += Vector2(96, 0)
		if token != null:
			outputs.append(token)
			if id in result.new:
				highlight_element(token, DISCOVERY_GOLD)
			elif result.new_recipe:
				highlight_element(token, RECIPE_BRONZE)
	if result.get("new_pair", true) or not result.new.is_empty():
		refresh_catalog()
	for id in result.results:
		if catalog_tiles.has(id):
			if id in result.new:
				highlight_element(catalog_tiles[id], DISCOVERY_GOLD)
			elif result.new_recipe:
				highlight_element(catalog_tiles[id], RECIPE_BRONZE)
	commit_undo(ingredients, outputs)

func remove_token(token: Control) -> void:
	if selected == token:
		deselect()
	if dragging == token:
		dragging = null
		trash_hovered = false
		update_trash_style()
	tokens.erase(token)
	board.remove_child(token)
	token.queue_free()

func clear_board(record_undo := true) -> void:
	if tokens.is_empty():
		return
	if record_undo:
		commit_undo(capture_board(), [])
	for token in tokens.duplicate():
		remove_token(token)

func resize_board() -> void:
	if old_board_size.x > 0 and old_board_size.y > 0:
		for token in tokens:
			var span = (old_board_size - TOKEN_SIZE).max(Vector2.ONE)
			token.position = clamp_position(token.position / span * (board.size - TOKEN_SIZE).max(Vector2.ONE))
	old_board_size = board.size
	spread_overlapping_tokens()

func spread_overlapping_tokens() -> void:
	var columns = maxi(1, int(board.size.x / 104))
	var rows = maxi(1, int(board.size.y / 120))
	if tokens.size() > columns * rows:
		return
	var overlapping := false
	for i in tokens.size():
		for j in range(i + 1, tokens.size()):
			if Rect2(tokens[i].position, TOKEN_SIZE).intersects(Rect2(tokens[j].position, TOKEN_SIZE)):
				overlapping = true
	if overlapping:
		var used_columns = mini(columns, tokens.size())
		var used_rows = ceili(float(tokens.size()) / columns)
		var origin = (board.size - Vector2(used_columns * 104 - 14, used_rows * 120 - 8)) / 2
		for i in tokens.size():
			tokens[i].position = clamp_position(origin + Vector2((i % columns) * 104, int(i / columns) * 120))

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if current_screen == "game":
			get_tree().quit()
		else:
			go_back()

func trash_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and event.pressed and event.double_tap:
		clear_board()
		trash.accept_event()
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed and event.double_click:
		clear_board()
		trash.accept_event()

func token_over_trash(token: Control) -> bool:
	return token.overlaps_rect(trash.get_global_rect())

func style_token(token: Control, deleting: bool) -> void:
	var highlight: Color = token.get_meta("highlight_border", Color.TRANSPARENT)
	if token.get_meta("collection", false) and not deleting and highlight.a == 0:
		transparent_button(token)
		return
	var color = Color("57303e") if deleting else Color.TRANSPARENT
	var border = Color("d17c91") if deleting else (highlight if highlight.a > 0 else (ACCENT if token == selected else Color.TRANSPARENT))
	var style = box(color, 16, border)
	if highlight.a > 0 and not deleting:
		style.set_border_width_all(2)
	for style_name in ["normal", "hover", "pressed", "focus"]:
		token.add_theme_stylebox_override(style_name, style)

func update_trash_style() -> void:
	if not is_instance_valid(trash):
		return
	trash.add_theme_stylebox_override("panel", box(Color("191d29"), 12, Color("363b4d")))
	trash_icon.modulate = MUTED
	if is_instance_valid(dragging):
		style_token(dragging, trash_hovered)

func t(key: String) -> String:
	return state.ui_text(key)

func bind_text(node: Node, key: String, property := "text") -> void:
	localized_nodes.append({"node": node, "key": key, "property": property})
	node.set(property, t(key))

func transparent_button(node: Button) -> void:
	for style_name in ["normal", "hover", "pressed", "disabled"]:
		node.add_theme_stylebox_override(style_name, StyleBoxEmpty.new())
	node.add_theme_stylebox_override("focus", box(Color.TRANSPARENT, 12, ACCENT))

func make_page(title_key: String, back_action: Callable) -> Dictionary:
	var page = PanelContainer.new()
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var background = box(Color("202432"), 0)
	background.content_margin_left = 0
	background.content_margin_right = 0
	background.content_margin_top = 0
	background.content_margin_bottom = 0
	page.add_theme_stylebox_override("panel", background)
	page.z_index = 50
	page.hide()
	add_child(page)
	var margin = MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 20)
	page.add_child(margin)
	page.set_meta("page_margin", margin)
	page_margins.append(margin)
	var layout = VBoxContainer.new()
	layout.add_theme_constant_override("separation", 16)
	margin.add_child(layout)
	var header = HBoxContainer.new()
	header.add_theme_constant_override("separation", 18)
	layout.add_child(header)
	var back = button("", back_action)
	bind_text(back, "back")
	back.custom_minimum_size = Vector2(80, 46)
	header.add_child(back)
	var title_label = label("", 22)
	bind_text(title_label, title_key)
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	page.set_meta("title_label", title_label)
	header.add_child(title_label)
	layout.add_child(HSeparator.new())
	var scroll = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	layout.add_child(scroll)
	var alignment = MarginContainer.new()
	alignment.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(alignment)
	var body = VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	body.add_theme_constant_override("separation", 16)
	body.custom_minimum_size.x = minf(760, maxf(240, size.x - 64))
	alignment.add_child(body)
	page_bodies.append(body)
	return {"page": page, "body": body, "scroll": scroll}

func settings_divider() -> HSeparator:
	var divider = HSeparator.new()
	var style = StyleBoxLine.new()
	style.color = Color("3c4258")
	style.thickness = 1
	divider.add_theme_stylebox_override("separator", style)
	return divider

func settings_section(parent: VBoxContainer, title_key: String, description_key := "", icon_path := "") -> VBoxContainer:
	var panel = PanelContainer.new()
	panel.set_meta("section_key", title_key)
	var decorated = not icon_path.is_empty()
	var surface = box(Color("202432") if decorated else Color("191d29"), 16 if decorated else 10, Color("3c4258"))
	for side in ["left", "right", "top", "bottom"]:
		surface.set("content_margin_" + side, 20 if decorated else 16)
	panel.add_theme_stylebox_override("panel", surface)
	parent.add_child(panel)
	var section = VBoxContainer.new()
	section.add_theme_constant_override("separation", 14 if decorated else 12)
	panel.add_child(section)
	var header = HBoxContainer.new()
	header.add_theme_constant_override("separation", 14)
	section.add_child(header)
	if decorated:
		var badge = PanelContainer.new()
		badge.custom_minimum_size = Vector2(40, 40)
		var badge_style = box(Color("292d3e"), 10)
		for side in ["left", "right", "top", "bottom"]:
			badge_style.set("content_margin_" + side, 10)
		badge.add_theme_stylebox_override("panel", badge_style)
		var icon = TextureRect.new()
		icon.texture = load(icon_path)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.custom_minimum_size = Vector2(20, 20)
		badge.add_child(icon)
		header.add_child(badge)
	var heading = element_label("", 16) if decorated else label("", 18)
	bind_text(heading, title_key)
	heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header.add_child(heading)
	if decorated:
		section.add_child(settings_divider())
	if not description_key.is_empty():
		var description = label("", 13, MUTED)
		bind_text(description, description_key)
		description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		section.add_child(description)
	return section

func copy_feedback_email() -> void:
	if DisplayServer.has_feature(DisplayServer.FEATURE_CLIPBOARD):
		DisplayServer.clipboard_set(FEEDBACK_EMAIL)

func build_settings() -> void:
	var settings = make_page("settings", func(): navigate("game"))
	settings_page = settings.page
	settings_page.name = "SettingsScreen"
	var settings_background = box(Color("151821"), 0)
	for side in ["left", "right", "top", "bottom"]:
		settings_background.set("content_margin_" + side, 0)
	settings_page.add_theme_stylebox_override("panel", settings_background)
	settings_scroll = settings.scroll
	var body: VBoxContainer = settings.body
	var language_section = settings_section(body, "language", "language_help", "res://assets/settings_language.svg")
	language_picker = OptionButton.new()
	language_picker.custom_minimum_size.y = 48
	language_picker.add_item("English")
	language_picker.add_item("Polski")
	language_picker.get_popup().add_theme_constant_override("v_separation", 24)
	language_picker.select(0 if state.language == "en" else 1)
	language_picker.item_selected.connect(func(index): change_language("en" if index == 0 else "pl"))
	language_section.add_child(language_picker)
	var controls = button("", func(): navigate("controls"))
	controls.name = "ControlsButton"
	bind_text(controls, "controls")
	var controls_section = settings_section(body, "controls", "controls_help", "res://assets/settings_controls.svg")
	controls_section.add_child(controls)
	var customize = button("", func(): app_settings.show_page())
	customize.name = "CustomizationButton"
	bind_text(customize, "customization")
	var customization_section = settings_section(body, "customization", "customization_help", "res://assets/settings.svg")
	customization_section.add_child(customize)
	var information = settings_section(body, "information", "", "res://assets/settings_contact.svg")
	for entry in [["SupportDevelopmentButton", "support_development", func(): OS.shell_open(SUPPORT_URL), "support_help"], ["FeedbackButton", "feedback", copy_feedback_email, "feedback_help"], ["MoreAppsButton", "more_apps", func(): OS.shell_open(MORE_APPS_URL), "more_apps_help"]]:
		var link = button("", entry[2])
		link.name = entry[0]
		bind_text(link, entry[1])
		var description = label("", 13, MUTED)
		bind_text(description, entry[3])
		description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		information.add_child(description)
		information.add_child(link)
		information.add_child(settings_divider())
	for key in ["version_info", "copyright_info", "legal_info", "third_party_info"]:
		var detail = label("", 13, MUTED)
		bind_text(detail, key)
		detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		information.add_child(detail)
	var developer_section = settings_section(body, "developer_panel", "developer_panel_help", "res://assets/settings_apps.svg")
	tools_tiles = developer_section.get_parent()
	tools_tiles.visible = state.tools_unlocked
	var developer_button = button("", show_developer)
	developer_button.name = "DeveloperPanelButton"
	bind_text(developer_button, "developer_panel")
	developer_section.add_child(developer_button)
	var progress_section = settings_section(body, "progress", "progress_help", "res://assets/settings_progress.svg")
	app_settings.add_transfer_buttons(progress_section)
	var delete_button = button("", confirm_delete_progress)
	bind_text(delete_button, "delete_progress")
	delete_button.add_theme_color_override("font_color", Color("f0a3b4"))
	progress_section.add_child(delete_button)
	var access_section = VBoxContainer.new()
	access_section.set_meta("section_key", "access_code")
	access_section.add_theme_constant_override("separation", 14)
	body.add_child(access_section)
	access_section.add_child(settings_divider())
	var access_heading = element_label("", 14)
	bind_text(access_heading, "access_code")
	access_section.add_child(access_heading)
	var access_row = HBoxContainer.new()
	access_row.add_theme_constant_override("separation", 12)
	access_section.add_child(access_row)
	code_input = LineEdit.new()
	code_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	code_input.custom_minimum_size.y = 48
	code_input.text_submitted.connect(func(_value): submit_code())
	access_row.add_child(code_input)
	code_apply_button = button("", submit_code)
	bind_text(code_apply_button, "use_code")
	access_row.add_child(code_apply_button)
	code_feedback = label("", 14, MUTED)
	code_feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	code_feedback.hide()
	access_section.add_child(code_feedback)
	var developer = make_page("developer_panel", func(): navigate("settings"))
	developer_page = developer.page
	developer_page.name = "DeveloperScreen"
	developer_tiles = developer.body
	for entry in [["unlock_all", unlock_everything], ["show_cards", func(): cards_ui.open()], ["show_categories", show_categories], ["create_recipe", func(): content_editor.open("recipe")], ["create_challenge", func(): challenge_editor.open()]]:
		var tile = button("", entry[1])
		bind_text(tile, entry[0])
		tile.custom_minimum_size.y = 52
		tile.add_theme_color_override("font_color", ACCENT)
		tile.add_theme_stylebox_override("normal", box(Color("202432"), 8, Color("51445f")))
		developer_tiles.add_child(tile)
	content_export = preload("res://src/content_export.gd").new(self)
	content_export.build(developer_tiles)
	var recipes = make_page("all_recipes", show_developer)
	recipes_page = recipes.page
	recipes_page.name = "RecipesScreen"
	recipe_scroll = recipes.scroll
	recipe_scroll.get_v_scroll_bar().value_changed.connect(request_more_recipes)
	recipe_search_timer = Timer.new()
	recipe_search_timer.one_shot = true
	recipe_search_timer.wait_time = 0.12
	recipe_search_timer.timeout.connect(populate_recipes)
	add_child(recipe_search_timer)
	var search_controls = VBoxContainer.new()
	search_controls.name = "RecipeSearchControls"
	search_controls.add_theme_constant_override("separation", 0)
	recipes.body.add_child(search_controls)
	recipe_search = LineEdit.new()
	recipe_search.name = "RecipeSearch"
	bind_text(recipe_search, "search_recipes", "placeholder_text")
	recipe_search.custom_minimum_size.y = 48
	recipe_search.text_changed.connect(func(_value): recipe_search_timer.start())
	search_controls.add_child(recipe_search)
	var recipe_filters = HFlowContainer.new()
	recipe_filters.add_theme_constant_override("h_separation", 16)
	search_controls.add_child(recipe_filters)
	recipe_search_results = CheckBox.new()
	recipe_search_results.name = "SearchResults"
	bind_text(recipe_search_results, "search_results")
	recipe_search_results.button_pressed = true
	recipe_search_ingredients = CheckBox.new()
	recipe_search_ingredients.name = "SearchIngredients"
	bind_text(recipe_search_ingredients, "search_ingredients")
	recipe_hide_used = CheckBox.new()
	recipe_hide_used.name = "HideUsedRecipes"
	bind_text(recipe_hide_used, "hide_used_recipes")
	for checkbox in [recipe_search_results, recipe_search_ingredients, recipe_hide_used]:
		checkbox.custom_minimum_size.y = 44
		checkbox.add_theme_constant_override("h_separation", 8)
		checkbox.add_theme_color_override("font_disabled_color", INK)
		for style_name in ["normal", "hover", "pressed", "disabled"]:
			checkbox.add_theme_stylebox_override(style_name, StyleBoxEmpty.new())
		for icon_name in ["checked", "checked_disabled", "unchecked", "unchecked_disabled"]:
			checkbox.add_theme_icon_override(icon_name, load("res://assets/check_on.svg" if icon_name.begins_with("checked") else "res://assets/check_off.svg"))
		checkbox.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		if checkbox == recipe_hide_used:
			checkbox.toggled.connect(func(_enabled): populate_recipes())
			recipes.body.add_child(checkbox)
		else:
			checkbox.toggled.connect(func(_enabled): update_recipe_search_filters(checkbox))
			recipe_filters.add_child(checkbox)
	recipe_search_results.disabled = true
	recipe_entries = VBoxContainer.new()
	recipe_entries.add_theme_constant_override("separation", 12)
	recipes.body.add_child(recipe_entries)
	var groups = make_page("categories", show_developer)
	categories_page = groups.page
	categories_page.name = "CategoriesScreen"
	category_entries = groups.body
	var category_details = make_page("category", return_to_recipe_browser)
	category_details_page = category_details.page
	category_details_page.name = "CategoryDetailsScreen"
	category_details_body = category_details.body
	var reset = make_page("delete_title", func(): navigate("settings"))
	reset_page = reset.page
	reset_page.name = "ResetProgressScreen"
	var explanation = label("", 18, MUTED)
	bind_text(explanation, "delete_help")
	explanation.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	reset.body.add_child(explanation)
	reset_confirm_button = button("", reset_game)
	bind_text(reset_confirm_button, "delete_progress")
	reset_confirm_button.custom_minimum_size.y = 60
	reset_confirm_button.add_theme_stylebox_override("normal", box(Color("57303e"), 12, Color("d17c91")))
	reset.body.add_child(reset_confirm_button)
	var cancel_button = button("", func(): navigate("settings"))
	bind_text(cancel_button, "cancel")
	cancel_button.custom_minimum_size.y = 56
	reset.body.add_child(cancel_button)
	var delete_recipe_screen = make_page("delete_recipe_title", cancel_recipe_deletion)
	recipe_delete_page = delete_recipe_screen.page
	recipe_delete_page.name = "DeleteRecipeScreen"
	recipe_delete_body = delete_recipe_screen.body
	content_editor = preload("res://src/content_editor.gd").new(self)
	content_editor.build()

func navigate(screen: String) -> void:
	if screen == "developer" and not state.tools_unlocked:
		screen = "settings"
	if screen == "achievements" and not state.achievements_enabled:
		screen = "game"
	current_screen = screen
	if challenge_ui != null:
		challenge_ui.page.visible = screen == "challenges"
		challenge_ui.detail_page.visible = screen == "challenge"
	if challenge_editor != null:
		challenge_editor.page.visible = screen == "challenge_editor"
		challenge_editor.members_page.visible = screen == "challenge_members"
	if cards_ui != null:
		cards_ui.page.visible = screen == "cards"
		cards_ui.details_page.visible = screen == "card_details"
	outer_margin.visible = screen == "game"
	settings_page.visible = screen == "settings"
	recipes_page.visible = screen == "recipes"
	categories_page.visible = screen == "categories"
	category_details_page.visible = screen == "category_details"
	reset_page.visible = screen == "reset"
	developer_page.visible = screen == "developer"
	if app_settings != null and app_settings.page != null:
		app_settings.page.visible = screen == "customization"
		app_settings.controls_page.visible = screen == "controls"
		app_settings.confirm_page.visible = screen == "import_confirm"
	recipe_delete_page.visible = screen == "recipe_delete"
	if achievement_ui != null:
		achievement_ui.page.visible = screen == "achievements"
	if content_editor != null:
		content_editor.editor_page.visible = screen == "editor"
		content_editor.picker_page.visible = screen == "picker"
		content_editor.exclusions_page.visible = screen == "recipe_exclusions"
	last_keyboard_height = -1
	for page_margin in page_margins:
		page_margin.add_theme_constant_override("margin_bottom", outer_margin.get_theme_constant("margin_bottom"))
	get_viewport().gui_release_focus()
	if screen != "challenge":
		focus_active_search.call_deferred(screen)
	if OS.has_feature("mobile"):
		DisplayServer.virtual_keyboard_hide()

func go_back() -> void:
	if current_screen == "cards":
		show_developer()
		return
	if current_screen == "card_details":
		cards_ui.open()
		return
	if current_screen == "challenge_members":
		challenge_editor.return_to_form()
		return
	if current_screen == "challenge_editor":
		show_developer()
		return
	if current_screen == "challenge":
		challenge_ui.show_page()
		return
	if current_screen == "challenges":
		navigate("game")
		return
	if current_screen == "category_details":
		return_to_recipe_browser()
		return
	if current_screen == "recipe_exclusions":
		content_editor.close_exclusions()
		return
	if current_screen == "import_confirm":
		app_settings.cancel_import()
		return
	if current_screen in ["customization", "developer", "controls"]:
		navigate("settings")
		return
	if current_screen in ["recipes", "categories"]:
		show_developer()
		return
	if current_screen == "achievements":
		navigate("game")
		return
	if current_screen == "recipe_delete":
		cancel_recipe_deletion()
		return
	if current_screen == "picker":
		content_editor.return_to_form()
		return
	if current_screen == "editor":
		content_editor.back_from_editor()
		return
	navigate("game" if current_screen == "settings" else "settings")

func show_developer() -> void:
	if state.tools_unlocked:
		navigate("developer")

func show_settings() -> void:
	tools_tiles.visible = state.tools_unlocked
	navigate("settings")

func change_language(locale: String) -> void:
	state.set_language(locale)
	for entry in localized_nodes:
		if is_instance_valid(entry.node):
			entry.node.set(entry.property, t(entry.key))
	var keys = ["sort_az", "sort_za", "sort_new", "sort_old"]
	for index in keys.size():
		sort_picker.set_item_text(index, t(keys[index]))
	language_picker.select(0 if state.language == "en" else 1)
	for token in tokens:
		var id: String = token.get_meta("element")
		token.get_child(1).text = state.title(id)
	refresh_catalog()
	achievement_ui.refresh()
	app_settings.localize()
	challenge_ui.localize()
	challenge_editor.localize()
	cards_ui.localize()
	if not feedback_key.is_empty():
		code_feedback.text = t(feedback_key) % feedback_arguments if not feedback_arguments.is_empty() else t(feedback_key)
	if current_screen == "recipes":
		populate_recipes()
	elif current_screen == "categories":
		populate_categories()
	elif current_screen in ["editor", "picker"]:
		content_editor.localize()
	elif current_screen == "recipe_delete":
		populate_recipe_deletion()

func show_feedback(key: String, success := true, arguments: Array = []) -> void:
	feedback_key = key
	feedback_arguments = arguments
	code_feedback.text = t(key) % arguments if not arguments.is_empty() else t(key)
	code_feedback.add_theme_color_override("font_color", ACCENT if success else Color("f0a3b4"))
	code_feedback.show()

func submit_code() -> void:
	if state.enter_code(code_input.text):
		tools_tiles.show()
		show_feedback("accepted")
		code_input.clear()
		code_input.release_focus()
		if OS.has_feature("mobile"):
			DisplayServer.virtual_keyboard_hide()
		settings_scroll.ensure_control_visible.call_deferred(tools_tiles)
	else:
		show_feedback("invalid", false)

func confirm_delete_progress() -> void:
	navigate("reset")

func reset_game() -> void:
	state.reset_progress()
	achievement_ui.clear()
	challenge_ui.clear_notification()
	clear_board(false)
	reset_undo()
	spawn_starters()
	search.clear()
	current_filter = ""
	refresh_catalog()
	tools_tiles.hide()
	code_input.clear()
	feedback_key = ""
	code_feedback.hide()
	navigate("game")

func unlock_everything() -> void:
	if not state.tools_unlocked:
		return
	var awards = state.unlock_all()
	catalog_streaming = true
	refresh_catalog()
	achievement_ui.notify(awards)
	show_feedback("all_unlocked", true, [state.unlocked.size()])
	if not state.storage_ok:
		show_feedback("unlock_save_error", false)

func show_all_recipes() -> void:
	recipe_origin_card = ""
	if not state.tools_unlocked:
		return
	populate_recipes()
	navigate("recipes")

func ingredient_tile(id: String, browse_category := false, show_category_label := true) -> PanelContainer:
	var category = state.is_category(id)
	var tile = PanelContainer.new()
	tile.custom_minimum_size = Vector2(84, 92)
	tile.set_meta("ingredient", id)
	tile.set_meta("category", category)
	var surface = box(Color("3b2e50") if category else Color.TRANSPARENT, 8, Color("80639e") if category else Color.TRANSPARENT)
	surface.content_margin_left = 6
	surface.content_margin_right = 6
	surface.content_margin_top = 6
	surface.content_margin_bottom = 6
	tile.add_theme_stylebox_override("panel", surface)
	var stack = VBoxContainer.new()
	stack.add_theme_constant_override("separation", 4)
	tile.add_child(stack)
	var icon = TextureRect.new()
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var icon_id: String = state.categories[id.trim_prefix("category:")].icon if category else id
	icon.texture = texture(icon_id)
	icon.custom_minimum_size = ELEMENT_ICON_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	if category and browse_category:
		icon.mouse_filter = Control.MOUSE_FILTER_STOP
		icon.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		icon.gui_input.connect(func(event):
			if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
				show_category_contents(id)
				icon.accept_event()
		)
	stack.add_child(icon)
	var caption = element_label(state.title(id), 14, ACCENT if category else INK)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	caption.custom_minimum_size.x = 72
	stack.add_child(caption)
	if category and show_category_label:
		var kind = label(t("category"), 11, MUTED)
		kind.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		stack.add_child(kind)
	return tile

func recipe_symbol(text: String) -> Label:
	var symbol = label(text, 18, MUTED)
	symbol.custom_minimum_size.y = 92
	symbol.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return symbol

func update_recipe_search_filters(changed: CheckBox) -> void:
	if not recipe_search_results.button_pressed and not recipe_search_ingredients.button_pressed:
		changed.set_pressed_no_signal(true)
	recipe_search_results.disabled = not recipe_search_ingredients.button_pressed
	recipe_search_ingredients.disabled = not recipe_search_results.button_pressed
	populate_recipes()

func recipe_matches_search(recipe: Dictionary) -> bool:
	var query = recipe_search.text.strip_edges().to_lower()
	if query.is_empty():
		return true
	if recipe_search_results.button_pressed and state.title(recipe.result).to_lower().contains(query):
		return true
	if recipe_search_ingredients.button_pressed:
		var rule = state.make_recipe(recipe.a, recipe.b, recipe.outputs, recipe.excluded1, recipe.excluded2)
		var ids = [recipe.a, recipe.b] + state.recipe_members(rule, 1) + state.recipe_members(rule, 2)
		return ids.any(func(id): return state.title(id).to_lower().contains(query))
	return false

func recipe_ingredient_tile(recipe: Dictionary, slot: String) -> PanelContainer:
	var tile = ingredient_tile(recipe[slot], true)
	if state.is_category(recipe[slot]):
		var exclude = button("", func(): exclusions_from_browser(recipe.a, recipe.b, slot))
		exclude.name = "ExcludeRecipeCategoryButton"
		exclude.icon = load("res://assets/filter.svg")
		exclude.expand_icon = true
		exclude.add_theme_constant_override("icon_max_width", 18)
		exclude.custom_minimum_size = Vector2(28, 28)
		exclude.size = Vector2(28, 28)
		exclude.position = Vector2(42, -4)
		for style_name in ["normal", "hover", "pressed"]:
			var surface = box(Color("3b2e50") if style_name == "hover" else Color("191d29"), 4, ACCENT)
			for side in ["left", "right", "top", "bottom"]:
				surface.set("content_margin_" + side, 4)
			exclude.add_theme_stylebox_override(style_name, surface)
		tile.get_child(0).get_child(0).add_child(exclude)
	return tile

func populate_recipes() -> void:
	recipe_search_timer.stop()
	recipe_view_revision += 1
	recipe_load_queued = false
	recipe_batch_loading = true
	var previous = recipe_entries
	var parent = previous.get_parent()
	var index = previous.get_index()
	parent.remove_child(previous)
	previous.queue_free()
	recipe_entries = VBoxContainer.new()
	recipe_entries.add_theme_constant_override("separation", 12)
	parent.add_child(recipe_entries)
	parent.move_child(recipe_entries, index)
	recipe_scroll.scroll_vertical = 0
	if not recipe_feedback_key.is_empty():
		var message = label(t(recipe_feedback_key), 14, ACCENT)
		message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		message.set_meta("recipe_feedback", true)
		recipe_entries.add_child(message)
	var used_keys: Dictionary = {}
	for entry in state.discoveries:
		var key = state.winning_recipe_key(entry.a, entry.b)
		if not key.is_empty():
			used_keys[key] = true
	recipe_rows = []
	for recipe in state.all_recipe_rows():
		recipe.used = used_keys.has(state.pair_key(recipe.a, recipe.b))
		if (recipe_hide_used.button_pressed and recipe.used) or not recipe_matches_search(recipe):
			continue
		recipe_rows.append(recipe)
	recipe_loaded_count = 0
	append_recipe_batch()
	if recipe_rows.is_empty() and recipe_entries.get_child_count() == 0:
		recipe_entries.add_child(label(t("no_results"), 16, MUTED))
	recipe_batch_loading = false

func append_recipe_batch() -> void:
	recipe_batch_loading = true
	var end = mini(recipe_loaded_count + RECIPE_BATCH_SIZE, recipe_rows.size())
	while recipe_loaded_count < end:
		recipe_entries.add_child(create_recipe_panel(recipe_rows[recipe_loaded_count]))
		recipe_loaded_count += 1
	recipe_batch_loading = false

func request_more_recipes(_value := 0.0) -> void:
	if current_screen != "recipes" or recipe_batch_loading or recipe_load_queued or recipe_loaded_count >= recipe_rows.size() or not recipe_search_timer.is_stopped():
		return
	var scrollbar = recipe_scroll.get_v_scroll_bar()
	if scrollbar.max_value - scrollbar.page - scrollbar.value > 500:
		return
	recipe_load_queued = true
	load_more_recipes.call_deferred(recipe_view_revision)

func load_more_recipes(revision: int) -> void:
	if revision != recipe_view_revision:
		return
	recipe_load_queued = false
	if current_screen == "recipes" and recipe_search_timer.is_stopped():
		append_recipe_batch()

func create_recipe_panel(recipe: Dictionary) -> PanelContainer:
	var panel = PanelContainer.new()
	panel.set_meta("result", recipe.result)
	panel.set_meta("recipe_key", state.pair_key(recipe.a, recipe.b))
	panel.set_meta("used", recipe.used)
	panel.add_theme_stylebox_override("panel", box(Color("191d29"), 10, Color("52775f") if recipe.used else Color("363b4d")))
	var layout = VBoxContainer.new()
	layout.add_theme_constant_override("separation", 8)
	panel.add_child(layout)
	var heading = label(state.title(recipe.result), 16, ACCENT)
	heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var header = HBoxContainer.new()
	header.add_child(heading)
	header.add_theme_constant_override("separation", 8)
	var edit_button = button(t("edit"), func(): edit_recipe_from_browser(recipe.a, recipe.b))
	edit_button.name = "EditRecipeButton"
	edit_button.add_theme_font_size_override("font_size", 14)
	header.add_child(edit_button)
	var delete_button = button(t("delete_recipe"), func(): request_recipe_deletion(recipe.a, recipe.b))
	delete_button.name = "DeleteRecipeButton"
	delete_button.add_theme_font_size_override("font_size", 14)
	delete_button.add_theme_color_override("font_color", Color("f0a3b4"))
	header.add_child(delete_button)
	layout.add_child(header)
	var ingredients = HFlowContainer.new()
	ingredients.add_theme_constant_override("h_separation", 6)
	ingredients.add_theme_constant_override("v_separation", 4)
	layout.add_child(ingredients)
	ingredients.add_child(recipe_ingredient_tile(recipe, "a"))
	ingredients.add_child(recipe_symbol("+"))
	ingredients.add_child(recipe_ingredient_tile(recipe, "b"))
	ingredients.add_child(recipe_symbol("→"))
	for i in recipe.outputs.size():
		if i > 0:
			ingredients.add_child(recipe_symbol("+"))
		ingredients.add_child(ingredient_tile(recipe.outputs[i]))
	return panel

func request_recipe_deletion(a: String, b: String) -> void:
	if current_screen == "card_details":
		recipe_origin_card = cards_ui.active_id
	pending_recipe_deletion = state.preview_recipe_deletion(a, b)
	populate_recipe_deletion()
	navigate("recipe_delete")

func deletion_item_list(title_key: String, ids: Array) -> void:
	recipe_delete_body.add_child(label(t(title_key) % ids.size(), 18, ACCENT))
	var flow = HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 10)
	flow.add_theme_constant_override("v_separation", 8)
	recipe_delete_body.add_child(flow)
	for id in ids:
		flow.add_child(ingredient_tile(id))

func populate_recipe_deletion() -> void:
	for child in recipe_delete_body.get_children():
		recipe_delete_body.remove_child(child)
		child.queue_free()
	if not pending_recipe_deletion.get("ok", false):
		var error = label(t(pending_recipe_deletion.get("error", "delete_recipe_changed")), 16, Color("f0a3b4"))
		error.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		recipe_delete_body.add_child(error)
		return
	var equation = HFlowContainer.new()
	equation.add_theme_constant_override("h_separation", 6)
	equation.add_child(ingredient_tile(pending_recipe_deletion.a))
	equation.add_child(recipe_symbol("+"))
	equation.add_child(ingredient_tile(pending_recipe_deletion.b))
	equation.add_child(recipe_symbol("→"))
	for i in pending_recipe_deletion.outputs.size():
		if i > 0:
			equation.add_child(recipe_symbol("+"))
		equation.add_child(ingredient_tile(pending_recipe_deletion.outputs[i]))
	recipe_delete_body.add_child(equation)
	for id in pending_recipe_deletion.items:
		var notice = label(t("delete_item_notice") % state.title(id), 16, MUTED)
		notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		notice.set_meta("deletion_notice", true)
		recipe_delete_body.add_child(notice)
	for id in pending_recipe_deletion.categories:
		var notice = label(t("delete_category_notice") % state.title(id), 16, MUTED)
		notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		recipe_delete_body.add_child(notice)
	recipe_delete_confirm = button(t("delete_recipe_confirm"), confirm_recipe_deletion)
	recipe_delete_confirm.add_theme_stylebox_override("normal", box(Color("57303e"), 8, Color("d17c91")))
	recipe_delete_body.add_child(recipe_delete_confirm)
	recipe_delete_body.add_child(button(t("cancel"), cancel_recipe_deletion))

func cancel_recipe_deletion() -> void:
	pending_recipe_deletion.clear()
	return_to_recipe_browser()

func confirm_recipe_deletion() -> void:
	if not pending_recipe_deletion.get("ok", false):
		return
	var result = state.delete_recipe(pending_recipe_deletion)
	if not result.ok:
		pending_recipe_deletion = result
		populate_recipe_deletion()
		return
	pending_recipe_deletion.clear()
	reset_undo()
	for token in tokens.duplicate():
		if not state.catalog.has(token.get_meta("element")):
			remove_token(token)
	for id in textures.keys():
		if not state.catalog.has(id):
			textures.erase(id)
	refresh_catalog()
	recipe_feedback_key = "delete_recipe_success" if state.storage_ok else "delete_recipe_progress_warning"
	return_to_recipe_browser()

func show_category_contents(id: String) -> void:
	if current_screen == "card_details":
		recipe_origin_card = cards_ui.active_id
	if not state.tools_unlocked or not state.is_category(id):
		return
	for child in category_details_body.get_children():
		category_details_body.remove_child(child)
		child.queue_free()
	category_details_page.get_meta("title_label").text = state.title(id)
	category_details_grid = GridContainer.new()
	category_details_grid.columns = 3 if size.x < 760 else 6
	category_details_grid.add_theme_constant_override("h_separation", 8)
	category_details_grid.add_theme_constant_override("v_separation", 8)
	category_details_body.add_child(category_details_grid)
	var members = state.ingredient_members(id)
	members.sort_custom(func(a, b): return state.name_sort_key(a).naturalnocasecmp_to(state.name_sort_key(b)) < 0)
	for member in members:
		category_details_grid.add_child(ingredient_tile(member))
	navigate("category_details")

func show_categories() -> void:
	if not state.tools_unlocked:
		return
	populate_categories()
	navigate("categories")

func populate_categories() -> void:
	category_grids.clear()
	for child in category_entries.get_children():
		category_entries.remove_child(child)
		child.queue_free()
	for id in state.category_ids():
		var panel = PanelContainer.new()
		panel.add_theme_stylebox_override("panel", box(Color("191d29"), 10, Color("363b4d")))
		category_entries.add_child(panel)
		var body = VBoxContainer.new()
		body.add_theme_constant_override("separation", 14)
		panel.add_child(body)
		var header = HBoxContainer.new()
		header.add_theme_constant_override("separation", 8)
		header.add_child(ingredient_tile(id))
		var members = state.ingredient_members(id)
		members.sort_custom(func(a, b): return state.name_sort_key(a).naturalnocasecmp_to(state.name_sort_key(b)) < 0)
		var count = label(t("category_members") % members.size(), 14, MUTED)
		count.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		count.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		count.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		header.add_child(count)
		var edit = button(t("edit"), func(): content_editor.edit_category(id))
		edit.name = "EditCategoryButton"
		edit.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		header.add_child(edit)
		body.add_child(header)
		var items = GridContainer.new()
		items.columns = 3 if size.x < 760 else 6
		items.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		items.add_theme_constant_override("h_separation", 6)
		items.add_theme_constant_override("v_separation", 8)
		category_grids.append(items)
		body.add_child(items)
		for member in members:
			var member_tile = ingredient_tile(member)
			member_tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			items.add_child(member_tile)


func active_search() -> LineEdit:
	match current_screen:
		"game": return search
		"recipes": return recipe_search
		"cards": return cards_ui.search
		"picker": return content_editor.picker_search
		"challenge": return challenge_ui.picker_search
		"challenge_members": return challenge_editor.members_search
	return null

func focus_active_search(screen: String) -> void:
	if OS.has_feature("mobile") or current_screen != screen:
		return
	var target = active_search()
	if is_instance_valid(target) and target.is_visible_in_tree() and target.editable:
		target.grab_focus()

func edit_recipe_from_browser(a: String, b: String) -> void:
	recipe_origin_card = cards_ui.active_id if current_screen == "card_details" else ""
	content_editor.edit_recipe(a, b)

func exclusions_from_browser(a: String, b: String, slot: String) -> void:
	recipe_origin_card = cards_ui.active_id if current_screen == "card_details" else ""
	content_editor.open_recipe_exclusions(a, b, slot)

func return_to_recipe_browser() -> void:
	if not recipe_origin_card.is_empty():
		var id = recipe_origin_card
		recipe_origin_card = ""
		if state.catalog.has(id):
			cards_ui.show_detail(id)
		else:
			cards_ui.open()
	else:
		populate_recipes()
		navigate("recipes")

func refresh_item_visuals(id: String) -> void:
	textures.erase(id)
	for token in tokens:
		if token.get_meta("element") == id:
			token.artwork.texture = texture(id)
			token.alpha_mask = null
			token.get_child(1).text = state.title(id)
	refresh_catalog()

func token_art_center(token: Control) -> Vector2:
	return token.position + token.artwork.position + token.artwork.size / 2

func absorb_nearby_elements() -> void:
	if current_screen != "game" or "solar_system" not in state.completed_challenges:
		return
	var holes = tokens.filter(func(token): return token.get_meta("element") == "custom_black_hole" and board.get_global_rect().has_point(token.artwork.get_global_rect().get_center()) and not library.get_global_rect().has_point(token.artwork.get_global_rect().get_center()) and not token_over_trash(token))
	if holes.is_empty():
		return
	for token in tokens:
		if token.has_meta("absorption_undo") and not holes.any(func(hole): return token != hole and token_art_center(token).distance_to(token_art_center(hole)) <= BLACK_HOLE_RADIUS):
			token.remove_meta("absorption_undo")
	var absorbed: Array = []
	for hole in holes:
		if hole not in tokens or hole.has_meta("absorption_undo"):
			continue
		for token in tokens.duplicate():
			if token == hole or token.has_meta("absorption_undo") or token_art_center(token).distance_to(token_art_center(hole)) > BLACK_HOLE_RADIUS:
				continue
			var center = token.artwork.get_global_rect().get_center()
			if not board.get_global_rect().has_point(center) or library.get_global_rect().has_point(center) or not state.black_hole_can_absorb(token.get_meta("element")):
				continue
			absorbed.append({"id": token.get_meta("element"), "position": token.position, "absorbed": true})
			animate_absorption(token, hole)
			remove_token(token)
	if not absorbed.is_empty():
		if dragging != null:
			black_hole_drag_victims.append_array(absorbed)
			commit_undo(black_hole_drag_victims, [])
		else:
			commit_undo(absorbed, [])

func animate_absorption(token: Control, hole: Control) -> void:
	var image = TextureRect.new()
	image.texture = token.artwork.texture
	image.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	image.position = token.position + token.artwork.position
	image.size = token.artwork.size
	image.pivot_offset = image.size / 2
	board.add_child(image)
	var animation = create_tween().set_parallel(true)
	animation.tween_property(image, "position", token_art_center(hole) - image.size / 2, 0.16)
	animation.tween_property(image, "scale", Vector2.ZERO, 0.16)
	animation.tween_property(image, "modulate:a", 0.0, 0.16)
	animation.chain().tween_callback(image.queue_free)

func advance_catalog_queue() -> void:
	if catalog_pending.is_empty() and catalog_resource_jobs.is_empty():
		return
	var deadline = Time.get_ticks_usec() + 3000
	for id in catalog_resource_jobs.keys():
		var job = catalog_resource_jobs[id]
		var status = ResourceLoader.load_threaded_get_status(job.resource)
		if status == ResourceLoader.THREAD_LOAD_LOADED:
			var loaded = ResourceLoader.load_threaded_get(job.resource)
			if state.catalog.has(id) and state.catalog[id].texture == job.path:
				textures[id] = loaded
			catalog_resource_jobs.erase(id)
		elif status == ResourceLoader.THREAD_LOAD_FAILED or status == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			catalog_resource_fallback[id] = true
			catalog_resource_jobs.erase(id)
	if catalog_pending.is_empty():
		return
	for id in catalog_pending.slice(0, 8):
		if Time.get_ticks_usec() >= deadline or catalog_resource_jobs.size() >= 8:
			break
		if textures.has(id) or catalog_resource_jobs.has(id) or catalog_resource_fallback.has(id) or not state.catalog.has(id):
			continue
		var path: String = state.catalog[id].texture
		var resource_path = path if path.begins_with("res://") or path.begins_with("user://") else "res://" + path
		var resource = ElementArt.prepared_resource(resource_path, state.resolved_content_texture(resource_path))
		if resource.is_empty() or ResourceLoader.load_threaded_request(resource, "Texture2D") != OK:
			catalog_resource_fallback[id] = true
		else:
			catalog_resource_jobs[id] = {"resource": resource, "path": path}
	var count = 0
	while not catalog_pending.is_empty() and count < 4 and Time.get_ticks_usec() < deadline:
		var id = catalog_pending[0]
		if not textures.has(id) and catalog_resource_jobs.has(id):
			break
		catalog_pending.pop_front()
		if not state.catalog.has(id) or id not in state.unlocked or catalog_tiles.has(id):
			continue
		catalog_tiles[id] = create_catalog_tile(id)
		count += 1
	var main_index = 0
	var completed_index = 0
	for id in catalog_stream_wanted:
		if not catalog_tiles.has(id):
			continue
		var item = catalog_tiles[id]
		var completed = catalog_stream_completed.has(id)
		var target_grid = completed_grid if completed else grid
		var index = completed_index if completed else main_index
		if item.get_parent() != target_grid:
			if item.get_parent() != null:
				item.get_parent().remove_child(item)
			target_grid.add_child(item)
		if item.get_index() != index:
			target_grid.move_child(item, index)
		if completed:
			completed_index += 1
		else:
			main_index += 1
	if catalog_pending.is_empty():
		var anchor = catalog_stream_anchor.duplicate()
		var revision = catalog_revision
		if collection_scroll.scroll_vertical == anchor.scroll:
			restore_collection_scroll.call_deferred(anchor, revision)
