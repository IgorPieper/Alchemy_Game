extends RefCounted

var game
var dialog: FileDialog
var feedback: Label

func _init(owner) -> void:
	game = owner

func build(body: VBoxContainer) -> void:
	var action = game.button("", choose)
	action.name = "ExportContentButton"
	game.bind_text(action, "export_content")
	action.custom_minimum_size.y = 52
	action.add_theme_color_override("font_color", game.ACCENT)
	action.add_theme_stylebox_override("normal", game.box(Color("202432"), 8, Color("51445f")))
	body.add_child(action)
	feedback = game.label("", 14, game.MUTED)
	feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	feedback.hide()
	body.add_child(feedback)
	dialog = FileDialog.new()
	dialog.use_native_dialog = true
	dialog.access = FileDialog.ACCESS_FILESYSTEM
	dialog.file_mode = FileDialog.FILE_MODE_SAVE_FILE
	dialog.filters = PackedStringArray(["*.txt;TXT", "*.csv;CSV"])
	dialog.file_selected.connect(export_to)
	game.add_child(dialog)

func choose() -> void:
	if not game.state.tools_unlocked:
		return
	dialog.title = game.t("export_content")
	dialog.current_file = "alchemy-content.txt"
	dialog.popup_centered_ratio(0.9)

func export_to(path: String) -> void:
	if path.get_extension().is_empty():
		path += ".csv" if dialog.current_filter == 1 else ".txt"
	var success = save(game.state, path)
	feedback.text = game.t("content_export_done" if success else "export_failed")
	feedback.add_theme_color_override("font_color", game.ACCENT if success else Color("f0a3b4"))
	feedback.show()

static func ingredient_name(state, id: String) -> String:
	return ("[" + state.ui_text("categories") + "] " if state.is_category(id) else "") + state.title(id)

static func joined_names(state, ids: Array) -> String:
	return " + ".join(ids.map(func(id): return ingredient_name(state, id)))

static func records(state) -> Array:
	var rows: Array = [["type", "id", "name_pl", "name_en", "ingredient_1", "ingredient_2", "results", "excluded_1", "excluded_2", "required_challenge", "members"]]
	var ids = state.catalog.keys()
	ids.sort_custom(func(a, b): return state.name_sort_key(a).naturalnocasecmp_to(state.name_sort_key(b)) < 0)
	for id in ids:
		var item = state.catalog[id]
		rows.append(["item", id, item.name, item.name_en, "", "", "", "", "", "", ""])
	for id in state.category_ids():
		var category = state.categories[id.trim_prefix("category:")]
		rows.append(["category", id, category.name, category.name_en, "", "", "", "", "", "", joined_names(state, category.members)])
	var rules = state.recipes.duplicate()
	rules.sort_custom(func(a, b): return (ingredient_name(state, a.element1) + ingredient_name(state, a.element2)).naturalnocasecmp_to(ingredient_name(state, b.element1) + ingredient_name(state, b.element2)) < 0)
	for rule in rules:
		var outputs = rule.result if rule.result is Array else [rule.result]
		var challenge = state.challenge_definition(rule.get("required_challenge", ""))
		var requirement = "" if challenge.is_empty() else (challenge.name if state.language == "pl" else challenge.name_en)
		rows.append(["recipe", state.pair_key(rule.element1, rule.element2), "", "", ingredient_name(state, rule.element1), ingredient_name(state, rule.element2), joined_names(state, outputs), joined_names(state, rule.get("excluded1", [])), joined_names(state, rule.get("excluded2", [])), requirement, ""])
	return rows

static func save(state, path: String) -> bool:
	if not state.tools_unlocked or path.get_extension().to_lower() not in ["txt", "csv"]:
		return false
	var file = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	var rows = records(state)
	if path.get_extension().to_lower() == "csv":
		file.store_buffer(PackedByteArray([239, 187, 191]))
		for row in rows:
			file.store_csv_line(PackedStringArray(row))
	else:
		file.store_line(state.ui_text("all_cards"))
		for row in rows.slice(1):
			if row[0] == "item":
				file.store_line(row[2] + " / " + row[3])
		file.store_line("\n" + state.ui_text("categories"))
		for row in rows.slice(1):
			if row[0] == "category":
				file.store_line(row[2] + " / " + row[3] + ": " + row[10])
		file.store_line("\n" + state.ui_text("all_recipes"))
		for row in rows.slice(1):
			if row[0] != "recipe":
				continue
			var line = row[4] + " + " + row[5] + " = " + row[6]
			for extra in [["excluded_1", row[7]], ["excluded_2", row[8]], ["required_challenge", row[9]]]:
				if not extra[1].is_empty():
					line += " [" + extra[0] + ": " + extra[1] + "]"
			file.store_line(line)
	file.flush()
	var success = file.get_error() == OK
	file.close()
	return success
