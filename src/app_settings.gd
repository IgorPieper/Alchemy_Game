extends RefCounted

var game
var controls_page: PanelContainer
var page: PanelContainer
var confirm_page: PanelContainer
var toggles: Dictionary = {}
var feedback: Label
var preference_feedback: Label
var export_dialog: FileDialog
var import_dialog: FileDialog
var pending_import: Dictionary = {}
var report_key := ""
var report_success := true

func _init(owner) -> void:
	game = owner

func add_transfer_buttons(section: VBoxContainer) -> void:
	for entry in [["export_progress", choose_export], ["import_progress", choose_import]]:
		var button = game.button("", entry[1])
		button.name = "ExportProgressButton" if entry[0] == "export_progress" else "ImportProgressButton"
		game.bind_text(button, entry[0])
		section.add_child(button)
	feedback = game.label("", 14, game.MUTED)
	feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	feedback.hide()
	section.add_child(feedback)

func build() -> void:
	var screen = game.make_page("customization", func(): game.navigate("settings"))
	page = screen.page
	page.name = "CustomizationScreen"
	var background = game.box(Color("151821"), 0)
	for side in ["left", "right", "top", "bottom"]:
		background.set("content_margin_" + side, 0)
	page.add_theme_stylebox_override("panel", background)
	var gameplay = game.settings_section(screen.body, "gameplay_settings", "", "res://assets/settings.svg")
	var notifications = game.settings_section(screen.body, "notification_settings", "", "res://assets/settings_notifications.svg")
	for entry in [["hints_enabled", "hints", "hints_help", gameplay], ["achievements_enabled", "achievements", "achievements_help", gameplay], ["achievement_notifications_enabled", "achievement_notifications", "achievement_notifications_help", notifications]]:
		var section: VBoxContainer = entry[3]
		if section == gameplay and toggles.has("hints_enabled"):
			section.add_child(game.settings_divider())
		var row = HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		var text = VBoxContainer.new()
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		text.add_theme_constant_override("separation", 6)
		var caption = game.label("", 16)
		game.bind_text(caption, entry[1])
		caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		text.add_child(caption)
		var description = game.label("", 13, game.MUTED)
		game.bind_text(description, entry[2])
		description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		text.add_child(description)
		row.add_child(text)
		var toggle = CheckButton.new()
		toggle.name = entry[0]
		toggle.custom_minimum_size = Vector2(48, 48)
		toggle.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		toggle.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		game.transparent_button(toggle)
		for icon_name in ["checked", "checked_disabled", "unchecked", "unchecked_disabled"]:
			toggle.add_theme_icon_override(icon_name, load("res://assets/switch_on.svg" if icon_name.begins_with("checked") else "res://assets/switch_off.svg"))
		row.add_child(toggle)
		toggle.toggled.connect(func(enabled): change_preference(entry[0], enabled))
		toggles[entry[0]] = toggle
		section.add_child(row)
	preference_feedback = game.label("", 14, Color("f0a3b4"))
	preference_feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	preference_feedback.hide()
	screen.body.add_child(preference_feedback)
	var controls = game.make_page("controls", func(): game.navigate("settings"))
	controls_page = controls.page
	controls_page.name = "ControlsScreen"
	for entry in [["duplicate_control", "duplicate_control_help"], ["clear_control", "clear_control_help"]]:
		var card = game.settings_section(controls.body, entry[0])
		var description = game.label("", 16, game.MUTED)
		game.bind_text(description, entry[1])
		description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		card.add_child(description)
	var confirmation = game.make_page("import_progress", cancel_import)
	confirm_page = confirmation.page
	confirm_page.name = "ImportProgressConfirmation"
	var warning = game.label("", 18, game.MUTED)
	game.bind_text(warning, "import_confirm")
	warning.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	confirmation.body.add_child(warning)
	var confirm = game.button("", apply_import)
	confirm.name = "ConfirmImportButton"
	game.bind_text(confirm, "import_progress")
	confirmation.body.add_child(confirm)
	var cancel = game.button("", cancel_import)
	game.bind_text(cancel, "cancel")
	confirmation.body.add_child(cancel)
	export_dialog = FileDialog.new()
	export_dialog.use_native_dialog = true
	export_dialog.access = FileDialog.ACCESS_FILESYSTEM
	export_dialog.file_mode = FileDialog.FILE_MODE_SAVE_FILE
	export_dialog.filters = PackedStringArray(["*.json;JSON"])
	export_dialog.file_selected.connect(export_to)
	game.add_child(export_dialog)
	import_dialog = FileDialog.new()
	import_dialog.use_native_dialog = true
	import_dialog.access = FileDialog.ACCESS_FILESYSTEM
	import_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	import_dialog.filters = PackedStringArray(["*.json;JSON"])
	import_dialog.file_selected.connect(receive_import)
	game.add_child(import_dialog)
	sync()

func sync() -> void:
	for key in toggles:
		toggles[key].set_pressed_no_signal(game.state.get(key))
	toggles.achievement_notifications_enabled.disabled = not game.state.achievements_enabled
	toggles.achievement_notifications_enabled.self_modulate.a = 0.45 if toggles.achievement_notifications_enabled.disabled else 1.0

func show_page() -> void:
	sync()
	preference_feedback.hide()
	game.navigate("customization")

func change_preference(key: String, enabled: bool) -> void:
	if not game.state.set_preference(key, enabled):
		preference_feedback.text = game.t("preferences_failed")
		preference_feedback.show()
	else:
		preference_feedback.hide()
	game.apply_preferences()
	sync()

func choose_export() -> void:
	export_dialog.title = game.t("export_progress")
	export_dialog.current_file = "alchemy-progress.json"
	export_dialog.popup_centered_ratio(0.9)

func choose_import() -> void:
	import_dialog.title = game.t("import_progress")
	import_dialog.popup_centered_ratio(0.9)

func report(key: String, success: bool) -> void:
	report_key = key
	report_success = success
	feedback.text = game.t(key)
	feedback.add_theme_color_override("font_color", game.ACCENT if success else Color("f0a3b4"))
	feedback.show()

func export_to(path: String) -> void:
	var success = game.state.export_progress(path)
	report("export_done" if success else "export_failed", success)

func receive_import(path: String) -> void:
	var checked = game.state.read_progress_import(path)
	if not checked.ok:
		pending_import.clear()
		report(checked.error, false)
		return
	pending_import = checked.data
	if game.state.has_progress():
		game.navigate("import_confirm")
	else:
		apply_import()

func apply_import() -> void:
	if pending_import.is_empty():
		return
	var result = game.state.import_progress(pending_import)
	pending_import.clear()
	game.navigate("settings")
	if not result.ok:
		report(result.error, false)
		return
	game.achievement_ui.clear()
	game.challenge_ui.clear_notification()
	game.clear_board(false)
	game.reset_undo()
	game.spawn_starters()
	game.refresh_catalog()
	game.apply_preferences()
	report("import_done", true)

func cancel_import() -> void:
	pending_import.clear()
	game.navigate("settings")

func localize() -> void:
	if not report_key.is_empty():
		report(report_key, report_success)
	if preference_feedback.visible:
		preference_feedback.text = game.t("preferences_failed")
