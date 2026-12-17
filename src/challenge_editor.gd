extends RefCounted
const Slot = preload("res://src/recipe_slot.gd")
var game
var page: PanelContainer
var scroll: ScrollContainer
var members_scroll: ScrollContainer
var body: VBoxContainer
var members_page: PanelContainer
var members_body: VBoxContainer
var members_grid: GridContainer
var members_search: LineEdit
var members_summary: Label
var file_dialog: FileDialog
var save_button: Button
var feedback: Label
var form: Dictionary = {}

func _init(owner) -> void:
	game = owner

func build() -> void:
	var screen = game.make_page("create_challenge", func(): game.show_developer())
	page = screen.page
	scroll = screen.scroll
	page.name = "ChallengeEditorScreen"
	body = screen.body
	var members = game.make_page("members", return_to_form)
	members_page = members.page
	members_scroll = members.scroll
	members_page.name = "ChallengeMembersScreen"
	members_body = members.body
	file_dialog = FileDialog.new()
	file_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	file_dialog.access = FileDialog.ACCESS_FILESYSTEM
	file_dialog.use_native_dialog = true
	file_dialog.filters = PackedStringArray(["*.png,*.jpg,*.jpeg,*.webp;Images"])
	file_dialog.file_selected.connect(import_image)
	game.add_child(file_dialog)

func clear_body(parent: Control) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()

func open() -> void:
	if not game.state.tools_unlocked:
		return
	form = {"name_en": "", "name_pl": "", "reward_type": "item", "reward_en": "", "reward_pl": "", "icon": "", "description_en": "", "description_pl": "", "members": [], "required": 1, "border": "normal"}
	build_form()
	game.navigate("challenge_editor")

func field(parent: VBoxContainer, key: String, label_key: String, multiline := false) -> void:
	parent.add_child(game.label(game.t(label_key), 14, game.MUTED))
	if multiline:
		var input = TextEdit.new()
		input.name = key
		input.custom_minimum_size.y = 80
		input.add_theme_stylebox_override("normal", game.box(Color("191d29"), 8, Color("363b4d")))
		input.add_theme_stylebox_override("focus", game.box(Color.TRANSPARENT, 8, game.ACCENT))
		input.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
		input.text = form[key]
		input.text_changed.connect(func(): form[key] = input.text; update_save())
		parent.add_child(input)
	else:
		var input = LineEdit.new()
		input.name = key
		input.max_length = 80
		input.custom_minimum_size.y = 48
		input.text = form[key]
		input.text_changed.connect(func(value): form[key] = value; update_save())
		parent.add_child(input)

func build_form() -> void:
	clear_body(body)
	var details = game.settings_section(body, "challenge_details")
	field(details, "name_en", "name_en")
	field(details, "name_pl", "name_pl")
	details.add_child(game.label(game.t("challenge_border"), 14, game.MUTED))
	var border = OptionButton.new()
	border.name = "ChallengeBorder"
	border.custom_minimum_size.y = 48
	for color in ["normal", "gold", "green", "blue", "red"]:
		border.add_item(game.t("border_" + color))
		border.set_item_metadata(border.item_count - 1, color)
		if form.border == color:
			border.select(border.item_count - 1)
	border.item_selected.connect(func(index): form.border = border.get_item_metadata(index))
	details.add_child(border)
	var reward = game.settings_section(body, "challenge_reward")
	var type = OptionButton.new()
	type.name = "ChallengeRewardType"
	type.custom_minimum_size.y = 48
	type.add_item(game.t("new_reward_item"))
	type.add_item(game.t("new_reward_achievement"))
	type.select(0 if form.reward_type == "item" else 1)
	type.item_selected.connect(func(index): form.reward_type = "item" if index == 0 else "achievement"; build_form())
	reward.add_child(type)
	field(reward, "reward_en", "name_en")
	field(reward, "reward_pl", "name_pl")
	var icon = Slot.new()
	icon.name = "ChallengeRewardIcon"
	icon.empty = form.icon.is_empty()
	icon.custom_minimum_size = Vector2(112, 112)
	icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	game.transparent_button(icon)
	if icon.empty:
		var plus = game.label("+", 42, game.ACCENT)
		plus.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		plus.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		plus.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		plus.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.add_child(plus)
	else:
		var art = TextureRect.new()
		art.texture = game.ElementArt.from_image(game.state.read_custom_image(form.icon))
		art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.add_child(art)
	icon.pressed.connect(func(): file_dialog.title = game.t("import_icon"); file_dialog.popup_centered_ratio(0.9))
	reward.add_child(icon)
	if form.reward_type == "achievement":
		field(reward, "description_en", "description_en", true)
		field(reward, "description_pl", "description_pl", true)
	var rules = game.settings_section(body, "challenge_rules")
	var choose = game.button(game.t("select_counting_items"), open_members)
	choose.name = "ChallengeCountingItems"
	rules.add_child(choose)
	rules.add_child(game.label(game.t("selected_count") % form.members.size(), 14, game.MUTED))
	rules.add_child(game.label(game.t("challenge_required_count"), 14, game.MUTED))
	var count = SpinBox.new()
	count.name = "ChallengeRequiredCount"
	count.custom_minimum_size.y = 48
	count.min_value = 1
	count.max_value = maxi(1, form.members.size())
	form.required = mini(form.required, int(count.max_value))
	count.value = form.required
	count.value_changed.connect(func(value): form.required = int(value); update_save())
	rules.add_child(count)
	feedback = game.label("", 14, game.ACCENT)
	feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	feedback.hide()
	body.add_child(feedback)
	save_button = game.button(game.t("create_challenge"), submit)
	save_button.name = "SaveChallengeButton"
	body.add_child(save_button)
	update_save()

func update_save() -> void:
	if is_instance_valid(save_button):
		save_button.disabled = not game.state.valid_content_name(form.name_en) or not game.state.valid_content_name(form.reward_en) or form.icon.is_empty() or form.members.size() < form.required or form.description_en.length() > 2000 or form.description_pl.length() > 2000

func import_image(path: String) -> void:
	var image = game.state.read_custom_image(path)
	if image == null or image.is_empty():
		feedback.text = game.t("editor_image_error")
		feedback.show()
		return
	form.icon = path
	build_form()

func open_members() -> void:
	clear_body(members_body)
	members_search = LineEdit.new()
	members_search.custom_minimum_size.y = 48
	members_search.placeholder_text = game.t("search")
	members_search.text_changed.connect(func(_value): populate_members())
	members_body.add_child(members_search)
	members_summary = game.label("", 14, game.MUTED)
	members_body.add_child(members_summary)
	members_grid = GridContainer.new()
	members_grid.add_theme_constant_override("h_separation", 8)
	members_grid.add_theme_constant_override("v_separation", 8)
	members_body.add_child(members_grid)
	populate_members()
	game.navigate("challenge_members")

func populate_members() -> void:
	clear_body(members_grid)
	var ids = game.state.catalog.keys()
	ids.sort_custom(func(a, b): return game.state.name_sort_key(a).naturalnocasecmp_to(game.state.name_sort_key(b)) < 0)
	var query = members_search.text.strip_edges().to_lower()
	for id in ids:
		if not query.is_empty() and not game.state.title(id).to_lower().contains(query):
			continue
		var tile = game.button("", func():
			if id in form.members:
				form.members.erase(id)
			else:
				form.members.append(id)
			members_summary.text = game.t("selected_count") % form.members.size()
		)
		tile.set_meta("element", id)
		tile.toggle_mode = true
		tile.custom_minimum_size = Vector2(84, 108)
		game.transparent_button(tile)
		tile.add_theme_stylebox_override("pressed", game.box(Color("3b2e50"), 8, game.ACCENT))
		var art = game.ingredient_tile(id, false, false)
		art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		for child in art.find_children("*", "Control", true, false) + [art]:
			child.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tile.add_child(art)
		art.minimum_size_changed.connect(func(): tile.custom_minimum_size = art.get_combined_minimum_size().max(Vector2(84, 108)))
		tile.set_pressed_no_signal(id in form.members)
		members_grid.add_child(tile)
	members_summary.text = game.t("selected_count") % form.members.size()
	resize_grid()

func return_to_form() -> void:
	build_form()
	game.navigate("challenge_editor")

func resize_grid() -> void:
	if is_instance_valid(members_grid):
		members_grid.columns = maxi(1, int((minf(760, maxf(240, game.size.x - 64)) + 8) / 96))

func submit() -> void:
	update_save()
	if save_button.disabled:
		return
	var result = game.state.create_challenge(form.name_en, form.name_pl, form.members, form.required, form.border, form.reward_type, form.reward_en, form.reward_pl, form.icon, form.description_en, form.description_pl)
	if not result.ok:
		feedback.text = game.t(result.error)
		feedback.show()
		return
	game.refresh_catalog()
	game.challenge_ui.show_page()

func localize() -> void:
	if game.current_screen == "challenge_editor":
		build_form()
	elif game.current_screen == "challenge_members":
		populate_members()
