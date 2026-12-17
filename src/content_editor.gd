extends RefCounted
## Full-screen developer forms; the model validates and stores all changes.

const RecipeSlot = preload("res://src/recipe_slot.gd")
const MAX_OUTPUTS = 5

var game
var editor_page: PanelContainer
var exclusions_page: PanelContainer
var exclusions_body: VBoxContainer
var exclusion_grid: GridContainer
var exclusion_slot := "a"
var direct_exclusions := false
var exclusion_done_button: Button
var exclusion_feedback: Label
var picker_page: PanelContainer
var editor_body: VBoxContainer
var picker_body: VBoxContainer
var editor_scroll: ScrollContainer
var picker_scroll: ScrollContainer
var fields: Dictionary = {}
var form: Dictionary = {}
var kind := "item"
var feedback: Label
var save_button: Button
var another_button: Button
var file_dialog: FileDialog
var picker_output_index := -1
var recipe_slots: Array = []
var picker_key := ""
var picker_multi := false
var picker_categories := false
var picker_filter := ""
var picker_list: GridContainer
var picker_summary: Label
var picker_buttons: Dictionary = {}
var picker_tab := "items"
var picker_item_tab: Button
var picker_category_tab: Button
var picker_create_button: Button
var picker_search: LineEdit
var inline_context: Dictionary = {}
var editing_recipe: Dictionary = {}
var editing_category := ""
var editing_item := ""

func _init(owner) -> void:
	game = owner

func build() -> void:
	var editor = game.make_page("create_content", back_from_editor)
	editor_page = editor.page
	editor_page.name = "ContentEditorScreen"
	editor_body = editor.body
	editor_scroll = editor.scroll
	var picker = game.make_page("choose_content", return_to_form)
	picker_page = picker.page
	picker_page.name = "ContentPickerScreen"
	picker_body = picker.body
	picker_scroll = picker.scroll
	var exclusions = game.make_page("exclusions", close_exclusions)
	exclusions_page = exclusions.page
	exclusions_page.name = "RecipeExclusionsScreen"
	exclusions_body = exclusions.body
	file_dialog = FileDialog.new()
	file_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	file_dialog.access = FileDialog.ACCESS_FILESYSTEM
	file_dialog.use_native_dialog = true
	file_dialog.filters = PackedStringArray(["*.png,*.jpg,*.jpeg,*.webp;Images"])
	file_dialog.file_selected.connect(import_selected)
	game.add_child(file_dialog)

func clear_body(body: Control) -> void:
	for child in body.get_children():
		body.remove_child(child)
		child.queue_free()

func open(type: String) -> void:
	if not game.state.tools_unlocked:
		return
	kind = type
	direct_exclusions = false
	inline_context.clear()
	editing_recipe.clear()
	editing_category = ""
	editing_item = ""
	form = {"name_en": "", "name_pl": "", "icon": "" if type == "item" else "water", "members": [], "a": "", "b": "", "outputs": [], "excluded1": [], "excluded2": [], "replace": false, "saved": false, "required_challenge": ""}
	build_form()
	game.navigate("editor")

func edit_recipe(a: String, b: String) -> void:
	if not game.state.tools_unlocked:
		return
	var key = game.state.pair_key(a, b)
	var matching = game.state.recipes.filter(func(recipe): return game.state.pair_key(recipe.element1, recipe.element2) == key)
	if matching.is_empty():
		return
	open("recipe")
	var outputs = matching[0].result if matching[0].result is Array else [matching[0].result]
	editing_recipe = {"a": a, "b": b, "outputs": outputs.duplicate()}
	form.a = a
	form.b = b
	form.outputs = outputs.duplicate()
	form.required_challenge = matching[0].get("required_challenge", "")
	var same_order = matching[0].element1 == a
	form.excluded1 = matching[0].get("excluded1" if same_order else "excluded2", []).duplicate()
	form.excluded2 = matching[0].get("excluded2" if same_order else "excluded1", []).duplicate()
	build_form()

func edit_item(id: String) -> void:
	if not game.state.tools_unlocked or not game.state.catalog.has(id):
		return
	open("item")
	editing_item = id
	form.name_en = game.state.catalog[id].name_en
	form.name_pl = game.state.catalog[id].name
	form.icon = game.state.catalog[id].texture
	form.image_ready = true
	build_form()

func edit_category(id: String) -> void:
	if not game.state.tools_unlocked or not game.state.is_category(id):
		return
	open("category")
	editing_category = id
	var category = game.state.categories[id.trim_prefix("category:")]
	form.name_en = category.name_en
	form.name_pl = category.name
	form.icon = category.icon
	form.members = category.members.duplicate()
	build_form()

func capture_form() -> void:
	for key in fields:
		if is_instance_valid(fields[key]):
			form[key] = fields[key].text

func named_field(parent: VBoxContainer, key: String) -> void:
	parent.add_child(game.label(game.t(key), 15, game.MUTED))
	var input = LineEdit.new()
	input.custom_minimum_size.y = 48
	input.max_length = 80
	input.text = form[key]
	input.editable = not form.saved
	fields[key] = input
	input.text_changed.connect(func(value): form[key] = value; update_save_enabled())
	parent.add_child(input)

func choice_button(parent: VBoxContainer, title: String, key: String, multiple: bool, categories: bool) -> void:
	parent.add_child(game.label(game.t(title), 15, game.MUTED))
	var text = game.t("selected_count") % form[key].size() if multiple else (game.state.title(form[key]) if not form[key].is_empty() else game.t("choose_ingredient"))
	var category = not multiple and game.state.is_category(form[key])
	if category:
		text += " · " + game.t("category")
	var choice = game.button(text, func(): open_picker(key, multiple, categories))
	choice.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	choice.clip_text = true
	choice.disabled = form.saved
	if category:
		choice.add_theme_stylebox_override("normal", game.box(Color("3b2e50"), 8, Color("80639e")))
	parent.add_child(choice)
	if multiple and not form[key].is_empty():
		var preview = HFlowContainer.new()
		preview.add_theme_constant_override("h_separation", 6)
		parent.add_child(preview)
		for i in mini(6, form[key].size()):
			preview.add_child(game.ingredient_tile(form[key][i]))
		if form[key].size() > 6:
			preview.add_child(game.label("+" + str(form[key].size() - 6), 14, game.MUTED))

func equation_symbol(text: String) -> Label:
	var symbol = game.label(text, 20, game.MUTED)
	symbol.custom_minimum_size = Vector2(14, 108)
	symbol.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	symbol.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return symbol

func recipe_slot(key: String, index := -1) -> Button:
	var id: String = form.outputs[index] if key == "outputs" and index < form.outputs.size() else (form[key] if key != "outputs" else "")
	var slot = RecipeSlot.new()
	slot.set_meta("slot_key", key)
	slot.set_meta("output_index", index)
	slot.empty = id.is_empty()
	slot.custom_minimum_size = Vector2(72, 108)
	slot.disabled = form.saved
	game.transparent_button(slot)
	if not id.is_empty() and game.state.is_category(id):
		slot.add_theme_stylebox_override("normal", game.box(Color("3b2e50"), 8, Color("80639e")))
	var stack = VBoxContainer.new()
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stack.offset_left = 4
	stack.offset_right = -4
	stack.offset_top = 4
	stack.offset_bottom = -4
	slot.add_child(stack)
	if id.is_empty():
		var plus = game.label("+", 42, game.ACCENT)
		plus.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		plus.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		plus.size_flags_vertical = Control.SIZE_EXPAND_FILL
		plus.mouse_filter = Control.MOUSE_FILTER_IGNORE
		stack.add_child(plus)
	else:
		var category = game.state.is_category(id)
		var icon = TextureRect.new()
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.custom_minimum_size = Vector2(64, 64)
		icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		icon.texture = game.texture(game.state.categories[id.trim_prefix("category:")].icon if category else id)
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		stack.add_child(icon)
		var caption = game.element_label(game.state.title(id), 14, game.ACCENT if category else game.INK)
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
		stack.add_child(caption)
		stack.minimum_size_changed.connect(func(): slot.custom_minimum_size.y = maxf(108, stack.get_minimum_size().y + 8))
		if category and key in ["a", "b"]:
			var exclude = Button.new()
			exclude.name = "ExcludeIngredientButton"
			exclude.icon = load("res://assets/filter.svg")
			exclude.expand_icon = true
			exclude.add_theme_constant_override("icon_max_width", 16)
			exclude.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			exclude.position = Vector2(48, 0)
			exclude.size = Vector2(24, 24)
			exclude.disabled = form.saved
			game.transparent_button(exclude)
			exclude.pressed.connect(func(): open_exclusions(key))
			slot.add_child(exclude)
		if key == "outputs" and form.outputs.size() > 1:
			var remove = Button.new()
			remove.name = "RemoveOutputButton"
			remove.text = "×"
			remove.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			remove.add_theme_font_size_override("font_size", 18)
			remove.position = Vector2(48, 0)
			remove.size = Vector2(24, 24)
			remove.disabled = form.saved
			for style_name in ["normal", "hover", "pressed", "disabled"]:
				var style = game.box(Color("9a3e50") if style_name == "hover" else Color("7e3040"), 2)
				style.content_margin_left = 0
				style.content_margin_right = 0
				style.content_margin_top = 0
				style.content_margin_bottom = 0
				remove.add_theme_stylebox_override(style_name, style)
			remove.pressed.connect(func(): remove_output(index))
			slot.add_child(remove)
	slot.pressed.connect(func(): open_recipe_slot(key, index))
	recipe_slots.append(slot)
	return slot

func remove_output(index: int) -> void:
	if form.saved or form.outputs.size() <= 1 or index < 0 or index >= form.outputs.size():
		return
	capture_form()
	form.outputs.remove_at(index)
	build_form()

func open_recipe_slot(key: String, index := -1) -> void:
	picker_output_index = index if key == "outputs" else -1
	open_picker(key, false, key != "outputs")

func assign_output(index: int, id: String) -> void:
	if id in form.outputs:
		return
	if index >= 0 and index < form.outputs.size():
		form.outputs[index] = id
	elif form.outputs.size() < MAX_OUTPUTS:
		form.outputs.append(id)

func draft_recipe() -> Dictionary:
	return game.state.make_recipe(form.a, form.b, form.outputs, form.get("excluded1", []), form.get("excluded2", []), form.get("required_challenge", ""))

func existing_conflicts() -> Array:
	if kind != "recipe" or form.a.is_empty() or form.b.is_empty():
		return []
	var own_key = game.state.pair_key(editing_recipe.a, editing_recipe.b) if not editing_recipe.is_empty() else ""
	return game.state.recipe_conflicts(draft_recipe(), own_key)

func open_recipe_exclusions(a: String, b: String, key: String) -> void:
	if not game.state.tools_unlocked or not game.state.recipes.any(func(rule): return game.state.pair_key(rule.element1, rule.element2) == game.state.pair_key(a, b)):
		return
	edit_recipe(a, b)
	if editing_recipe.is_empty() or not game.state.is_category(form[key]):
		return
	direct_exclusions = true
	open_exclusions(key)

func open_exclusions(key: String) -> void:
	capture_form()
	if kind != "recipe" or not game.state.is_category(form[key]):
		return
	exclusion_slot = key
	clear_body(exclusions_body)
	var category = game.element_label(game.state.title(form[key]), 18, game.ACCENT)
	exclusions_body.add_child(category)
	exclusion_grid = GridContainer.new()
	exclusion_grid.columns = 3 if game.size.x < 760 else 6
	exclusion_grid.add_theme_constant_override("h_separation", 8)
	exclusion_grid.add_theme_constant_override("v_separation", 8)
	exclusions_body.add_child(exclusion_grid)
	var field = "excluded1" if key == "a" else "excluded2"
	var members = game.state.ingredient_members(form[key])
	members.sort_custom(func(a, b): return game.state.name_sort_key(a).naturalnocasecmp_to(game.state.name_sort_key(b)) < 0)
	for id in members:
		var tile = Button.new()
		tile.set_meta("member", id)
		tile.toggle_mode = true
		tile.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		tile.custom_minimum_size = Vector2(80, 108)
		var art = game.ingredient_tile(id)
		art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		for child in art.find_children("*", "Control", true, false):
			child.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tile.add_child(art)
		var fit_tile = func(): tile.custom_minimum_size = art.get_combined_minimum_size().max(Vector2(84, 108))
		art.minimum_size_changed.connect(fit_tile)
		fit_tile.call()
		tile.set_pressed_no_signal(id in form[field])
		style_excluded_member(tile, art, id in form[field])
		tile.toggled.connect(func(excluded):
			if excluded and id not in form[field]:
				form[field].append(id)
			elif not excluded:
				form[field].erase(id)
			style_excluded_member(tile, art, excluded)
			update_exclusion_save()
		)
		exclusion_grid.add_child(tile)
	exclusion_feedback = game.label("", 14, Color("f0a3b4"))
	exclusion_feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	exclusion_feedback.hide()
	exclusions_body.add_child(exclusion_feedback)
	exclusion_done_button = game.button(game.t("save_content" if direct_exclusions else "done"), accept_exclusions)
	exclusions_body.add_child(exclusion_done_button)
	update_exclusion_save()
	game.navigate("recipe_exclusions")

func style_excluded_member(tile: Button, art: Control, excluded: bool) -> void:
	var style = game.box(Color("57303e") if excluded else Color.TRANSPARENT, 8, Color("d17c91") if excluded else Color("363b4d"))
	for name in ["normal", "hover", "pressed"]:
		tile.add_theme_stylebox_override(name, style)
	art.modulate.a = 0.4 if excluded else 1.0

func update_exclusion_save() -> void:
	if is_instance_valid(exclusion_done_button):
		exclusion_done_button.disabled = direct_exclusions and (game.state.recipe_members(draft_recipe(), 1).is_empty() or game.state.recipe_members(draft_recipe(), 2).is_empty())

func accept_exclusions() -> void:
	if not direct_exclusions:
		close_exclusions()
		return
	if exclusion_done_button.disabled:
		return
	var result = game.state.update_recipe(editing_recipe.a, editing_recipe.b, form.a, form.b, form.outputs, false, editing_recipe.outputs, form.excluded1, form.excluded2, form.get("required_challenge", ""))
	if not result.ok:
		exclusion_feedback.text = game.t(result.error)
		exclusion_feedback.show()
		return
	direct_exclusions = false
	game.refresh_catalog()
	game.return_to_recipe_browser()

func close_exclusions() -> void:
	if direct_exclusions:
		accept_exclusions()
		return
	build_form()
	game.navigate("editor")

func conflict_signature() -> String:
	return JSON.stringify([draft_recipe(), existing_conflicts()]).sha256_text()

func conflicts_approved() -> bool:
	return existing_conflicts().is_empty() or (form.replace and form.get("replacement_signature", "") == conflict_signature())

func approve_replacement() -> void:
	capture_form()
	form.replace = true
	form.replacement_signature = conflict_signature()
	build_form()

func build_recipe_conflicts(parent: VBoxContainer) -> void:
	var conflicts = existing_conflicts()
	if conflicts.is_empty() or conflicts_approved():
		return
	form.replace = false
	var panel = VBoxContainer.new()
	panel.name = "RecipeConflict"
	panel.add_theme_constant_override("separation", 10)
	parent.add_child(panel)
	var heading = game.label(game.t("recipe_exists"), 15, game.ACCENT)
	heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	panel.add_child(heading)
	for rule in conflicts:
		var equation = HFlowContainer.new()
		equation.add_theme_constant_override("h_separation", 4)
		panel.add_child(equation)
		equation.add_child(game.ingredient_tile(rule.element1))
		equation.add_child(equation_symbol("+"))
		equation.add_child(game.ingredient_tile(rule.element2))
		equation.add_child(equation_symbol("="))
		var outputs = rule.result if rule.result is Array else [rule.result]
		for id in outputs:
			equation.add_child(game.ingredient_tile(id))
		var edit = game.button(game.t("edit"), func(): edit_recipe(rule.element1, rule.element2))
		edit.name = "EditExistingRecipe"
		panel.add_child(edit)
	var replace = game.button(game.t("replace_recipe"), approve_replacement)
	replace.name = "ReplaceExistingRecipe"
	panel.add_child(replace)

func build_form() -> void:
	clear_body(editor_body)
	fields.clear()
	recipe_slots.clear()
	var section = game.settings_section(editor_body, "edit_card" if not editing_item.is_empty() else ("edit_category" if not editing_category.is_empty() else ("edit_recipe" if kind == "recipe" and not editing_recipe.is_empty() else "create_" + kind)))
	if kind in ["item", "category"]:
		named_field(section, "name_en")
		named_field(section, "name_pl")
		section.add_child(game.label(game.t("icon"), 15, game.MUTED))
		if kind == "item":
			section.add_child(item_image_slot())
		else:
			var preview = TextureRect.new()
			preview.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			preview.custom_minimum_size = Vector2(64, 64)
			preview.texture = game.texture(form.icon)
			section.add_child(preview)
			section.add_child(game.button(game.t("choose_icon"), func(): open_picker("icon", false, false)))
	if kind == "category":
		choice_button(section, "members", "members", true, false)
	if kind == "recipe":
		var equation = HFlowContainer.new()
		equation.name = "RecipeEquation"
		equation.add_theme_constant_override("h_separation", 4)
		equation.add_theme_constant_override("v_separation", 12)
		section.add_child(equation)
		equation.add_child(recipe_slot("a"))
		equation.add_child(equation_symbol("+"))
		equation.add_child(recipe_slot("b"))
		equation.add_child(equation_symbol("="))
		for index in mini(MAX_OUTPUTS, form.outputs.size() + 1):
			equation.add_child(recipe_slot("outputs", index))
		section.add_child(game.label(game.t("recipe_requirement"), 15, game.MUTED))
		var requirement = OptionButton.new()
		requirement.name = "RecipeChallengeRequirement"
		requirement.custom_minimum_size.y = 48
		requirement.add_item(game.t("no_requirement"))
		requirement.set_item_metadata(0, "")
		for definition in game.state.challenge_definitions:
			requirement.add_item(definition.name if game.state.language == "pl" else definition.name_en)
			var index = requirement.item_count - 1
			requirement.set_item_metadata(index, definition.id)
			if form.get("required_challenge", "") == definition.id:
				requirement.select(index)
		requirement.item_selected.connect(func(index):
			form.required_challenge = requirement.get_item_metadata(index)
			form.replace = false
			form.erase("replacement_signature")
			update_save_enabled()
		)
		section.add_child(requirement)
		build_recipe_conflicts(section)
	if not editing_item.is_empty():
		var notice = game.label(game.t("card_delete_notice"), 14, game.MUTED)
		notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		section.add_child(notice)
	feedback = game.label("", 14, game.MUTED)
	feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	feedback.hide()
	editor_body.add_child(feedback)
	save_button = game.button(game.t("save_content"), submit)
	save_button.custom_minimum_size.y = 52
	update_save_enabled()
	editor_body.add_child(save_button)
	another_button = game.button(game.t("create_another"), func(): open(kind))
	another_button.visible = form.saved
	editor_body.add_child(another_button)

func update_save_enabled() -> void:
	if not is_instance_valid(save_button):
		return
	var blocked: bool = form.saved
	if kind == "item":
		blocked = blocked or not game.state.valid_content_name(form.name_en) or not form.get("image_ready", false) or (not form.name_pl.strip_edges().is_empty() and not game.state.valid_content_name(form.name_pl))
	elif kind == "recipe":
		blocked = blocked or form.a.is_empty() or form.b.is_empty() or form.outputs.is_empty() or game.state.recipe_members(draft_recipe(), 1).is_empty() or game.state.recipe_members(draft_recipe(), 2).is_empty() or not conflicts_approved()
	save_button.disabled = blocked

func item_image_slot() -> Button:
	var slot = RecipeSlot.new()
	slot.name = "ItemImageSlot"
	slot.empty = not form.get("image_ready", false)
	slot.custom_minimum_size = Vector2(112, 112)
	slot.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	slot.disabled = form.saved
	game.transparent_button(slot)
	if slot.empty:
		var plus = game.label("+", 48, game.ACCENT)
		plus.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		plus.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		plus.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		plus.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.add_child(plus)
	else:
		var preview = TextureRect.new()
		preview.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		preview.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		preview.texture = game.ElementArt.from_image(game.state.read_custom_image(form.icon))
		preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.add_child(preview)
	slot.pressed.connect(choose_image)
	return slot

func choose_image() -> void:
	capture_form()
	file_dialog.title = game.t("import_icon")
	file_dialog.filters = PackedStringArray(["*.png,*.jpg,*.jpeg,*.webp;" + game.t("image_files") + ";image/png,image/jpeg,image/webp"])
	file_dialog.popup_centered_ratio(0.9)

func import_selected(path: String) -> void:
	var image = game.state.read_custom_image(path)
	if image == null or image.is_empty():
		feedback.text = game.t("editor_image_error")
		feedback.show()
		return
	capture_form()
	form.icon = path
	form.image_ready = true
	build_form()

func open_picker(key: String, multiple: bool, include_categories: bool) -> void:
	if kind == "item" and key == "icon":
		return
	capture_form()
	picker_key = key
	if key != "outputs" or multiple:
		picker_output_index = -1
	picker_multi = multiple
	picker_categories = include_categories
	picker_tab = "categories" if include_categories and not multiple and game.state.is_category(form[key]) else "items"
	picker_filter = ""
	clear_body(picker_body)
	picker_item_tab = null
	picker_category_tab = null
	if include_categories:
		var tabs = HBoxContainer.new()
		tabs.add_theme_constant_override("separation", 8)
		picker_item_tab = game.button(game.t("items"), func(): set_picker_tab("items"))
		picker_category_tab = game.button(game.t("categories"), func(): set_picker_tab("categories"))
		for tab in [picker_item_tab, picker_category_tab]:
			tab.toggle_mode = true
			tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			tabs.add_child(tab)
		picker_body.add_child(tabs)
	picker_search = LineEdit.new()
	picker_search.placeholder_text = game.t("search")
	picker_search.custom_minimum_size.y = 48
	picker_search.text_changed.connect(func(value): picker_filter = value; populate_picker())
	picker_body.add_child(picker_search)
	picker_create_button = game.button(game.t("create_new_item"), func():
		if picker_tab == "categories":
			begin_inline_category()
		else:
			begin_inline_item()
	)
	picker_body.add_child(picker_create_button)
	picker_summary = game.label("", 14, game.MUTED)
	picker_summary.visible = multiple
	picker_body.add_child(picker_summary)
	picker_list = GridContainer.new()
	resize_picker_grid()
	picker_list.add_theme_constant_override("h_separation", 8)
	picker_list.add_theme_constant_override("v_separation", 12)
	picker_body.add_child(picker_list)
	populate_picker()
	game.navigate("picker")

func resize_picker_grid() -> void:
	if is_instance_valid(picker_list):
		picker_list.columns = maxi(1, int((minf(760, maxf(240, game.size.x - 64)) + 8) / 96))

func populate_picker() -> void:
	clear_body(picker_list)
	picker_buttons.clear()
	var ids = game.state.category_ids() if picker_categories and picker_tab == "categories" else game.state.catalog.keys()
	if is_instance_valid(picker_item_tab):
		picker_item_tab.set_pressed_no_signal(picker_tab == "items")
		picker_category_tab.set_pressed_no_signal(picker_tab == "categories")
	picker_create_button.visible = kind == "recipe" and not form.saved and picker_key in ["a", "b", "outputs"] and (picker_tab == "items" or (picker_categories and picker_key in ["a", "b"]))
	picker_create_button.text = game.t("create_new_category" if picker_tab == "categories" else "create_new_item")
	ids.sort_custom(func(a, b): return game.state.name_sort_key(a).naturalnocasecmp_to(game.state.name_sort_key(b)) < 0)
	for id in ids:
		if not picker_filter.is_empty() and not game.state.title(id).to_lower().contains(picker_filter.to_lower()):
			continue
		var row = game.button("", func(): choose(id))
		game.transparent_button(row)
		row.custom_minimum_size = Vector2(84, 108)
		row.toggle_mode = picker_multi
		var art = game.ingredient_tile(id, false, false)
		art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		for child in art.find_children("*", "Control", true, false):
			child.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(art)
		var fit_tile = func(): row.custom_minimum_size = art.get_combined_minimum_size().max(Vector2(84, 108))
		art.minimum_size_changed.connect(fit_tile)
		fit_tile.call()
		row.add_theme_stylebox_override("hover", game.box(Color.TRANSPARENT, 8, game.ACCENT))
		row.add_theme_stylebox_override("pressed", game.box(Color("3b2e50"), 8, game.ACCENT))
		if picker_key == "outputs" and not picker_multi and id in form.outputs:
			row.disabled = picker_output_index >= form.outputs.size() or form.outputs.find(id) != picker_output_index
			art.modulate.a = 0.4 if row.disabled else 1.0
		if picker_multi:
			row.set_pressed_no_signal(id in form[picker_key])
		picker_buttons[id] = row
		picker_list.add_child(row)
	if picker_list.get_child_count() == 0:
		picker_list.add_child(game.label(game.t("no_results"), 16, game.MUTED))
	if picker_multi:
		picker_summary.text = game.t("selected_count") % form[picker_key].size()

func choose(id: String) -> void:
	if picker_multi:
		if id in form[picker_key]:
			form[picker_key].erase(id)
		else:
			if picker_key == "outputs" and form.outputs.size() >= MAX_OUTPUTS:
				return
			form[picker_key].append(id)
		if picker_buttons.has(id):
			picker_buttons[id].set_pressed_no_signal(id in form[picker_key])
		picker_summary.text = game.t("selected_count") % form[picker_key].size()
	else:
		if picker_key == "outputs":
			assign_output(picker_output_index, id)
		else:
			if picker_key in ["a", "b"] and form[picker_key] != id:
				form.replace = false
				form.erase("replacement_signature")
				form["excluded1" if picker_key == "a" else "excluded2"] = []
			form[picker_key] = id
		return_to_form()

func return_to_form() -> void:
	capture_form()
	build_form()
	game.navigate("editor")
	if kind == "category" and not editing_category.is_empty():
		var result = game.state.update_category(editing_category, form.name_en, form.name_pl, form.members, form.icon)
		if result.ok:
			game.refresh_catalog()
			game.populate_categories()
			game.populate_recipes()
		else:
			feedback.text = game.t(result.error)
			feedback.show()

func set_picker_tab(tab: String) -> void:
	if tab == "categories" and not picker_categories:
		return
	picker_tab = tab
	populate_picker()

func begin_inline_item() -> void:
	begin_inline_content("item")

func begin_inline_category() -> void:
	if not picker_categories or picker_key not in ["a", "b"]:
		return
	begin_inline_content("category")

func begin_inline_content(type: String) -> void:
	if kind != "recipe" or form.saved or picker_key not in ["a", "b", "outputs"] or not game.state.tools_unlocked:
		return
	capture_form()
	inline_context = {"form": form.duplicate(true), "key": picker_key, "multi": picker_multi, "categories": picker_categories, "tab": picker_tab, "filter": picker_filter, "editing_recipe": editing_recipe.duplicate(true), "output_index": picker_output_index}
	editing_recipe.clear()
	kind = type
	form = {"name_en": "", "name_pl": "", "icon": "" if type == "item" else "water", "members": [], "a": "", "b": "", "outputs": [], "excluded1": [], "excluded2": [], "replace": false, "saved": false, "required_challenge": ""}
	build_form()
	game.navigate("editor")

func restore_recipe(new_item := "") -> void:
	var context = inline_context.duplicate(true)
	inline_context.clear()
	kind = "recipe"
	editing_recipe = context.editing_recipe
	form = context.form
	picker_output_index = context.output_index
	if not new_item.is_empty():
		if context.multi:
			if new_item not in form[context.key]:
				form[context.key].append(new_item)
		elif context.key == "outputs":
			assign_output(context.output_index, new_item)
		else:
			form.replace = false
			form.erase("replacement_signature")
			form["excluded1" if context.key == "a" else "excluded2"] = []
			form[context.key] = new_item
	build_form()
	game.navigate("editor")
	if new_item.is_empty():
		open_picker(context.key, context.multi, context.categories)
		picker_tab = context.tab
		picker_search.text = context.filter
		populate_picker()

func back_from_editor() -> void:
	if not inline_context.is_empty():
		restore_recipe()
	elif kind == "category" and not editing_category.is_empty():
		submit()
	elif not editing_item.is_empty():
		game.cards_ui.show_detail(editing_item)
	elif not editing_recipe.is_empty():
		game.return_to_recipe_browser()
	else:
		game.navigate("developer")

func submit() -> void:
	if form.saved:
		return
	capture_form()
	update_save_enabled()
	if kind == "item" and save_button.disabled:
		return
	if kind == "recipe" and not conflicts_approved():
		build_form()
		return
	var result: Dictionary
	match kind:
		"item":
			result = game.state.create_item(form.name_en, form.name_pl, form.icon) if editing_item.is_empty() else game.state.update_item(editing_item, form.name_en, form.name_pl, form.icon)
		"category":
			if editing_category.is_empty():
				result = game.state.create_category(form.name_en, form.name_pl, form.members, form.icon)
			else:
				result = game.state.update_category(editing_category, form.name_en, form.name_pl, form.members, form.icon)
		"recipe":
			if editing_recipe.is_empty():
				result = game.state.create_recipe(form.a, form.b, form.outputs, form.replace, form.excluded1, form.excluded2, form.get("required_challenge", ""))
			else:
				result = game.state.update_recipe(editing_recipe.a, editing_recipe.b, form.a, form.b, form.outputs, form.replace, editing_recipe.outputs, form.excluded1, form.excluded2, form.get("required_challenge", ""))
	if result.ok:
		if kind == "item" and not editing_item.is_empty():
			var id = editing_item
			editing_item = ""
			game.refresh_item_visuals(id)
			game.cards_ui.show_detail(id)
			return
		game.refresh_catalog()
		if kind in ["item", "category"] and not inline_context.is_empty():
			restore_recipe(result.id)
			return
		if kind == "category" and not editing_category.is_empty():
			game.populate_recipes()
			editing_category = ""
			game.show_categories()
			return
		if kind == "recipe" and not editing_recipe.is_empty():
			editing_recipe.clear()
			game.recipe_feedback_key = "recipe_edited"
			game.return_to_recipe_browser()
			return
		if kind == "recipe":
			open("recipe")
			return
		form.saved = true
		build_form()
		feedback.text = game.t("editor_saved")
		feedback.add_theme_color_override("font_color", game.ACCENT)
		save_button.disabled = true
		another_button.show()
	else:
		feedback.text = game.t(result.error)
		feedback.add_theme_color_override("font_color", Color("f0a3b4"))
	feedback.show()

func localize() -> void:
	if form.is_empty():
		return
	capture_form()
	if game.current_screen == "editor":
		build_form()
	elif game.current_screen == "picker":
		populate_picker()
