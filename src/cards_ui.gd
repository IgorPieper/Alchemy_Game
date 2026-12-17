extends RefCounted
const BATCH = 36
var game
var page: PanelContainer
var body: VBoxContainer
var scroll: ScrollContainer
var search: LineEdit
var grid: GridContainer
var ids: Array = []
var loaded := 0
var catalog_loading := false
var catalog_revision := 0
var details_page: PanelContainer
var details_body: VBoxContainer
var details_scroll: ScrollContainer
var active_id := ""
var rows: Dictionary = {}
var containers: Dictionary = {}
var counts: Dictionary = {}
var revision := 0
var queued := false

func _init(owner) -> void:
	game = owner

func build() -> void:
	var screen = game.make_page("all_cards", game.show_developer)
	page = screen.page
	page.name = "CardsScreen"
	body = screen.body
	scroll = screen.scroll
	search = LineEdit.new()
	search.name = "CardsSearch"
	search.custom_minimum_size.y = 48
	game.bind_text(search, "search", "placeholder_text")
	search.text_changed.connect(func(_value): populate())
	body.add_child(search)
	grid = GridContainer.new()
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	body.add_child(grid)
	scroll.get_v_scroll_bar().value_changed.connect(func(_value):
		var bar = scroll.get_v_scroll_bar()
		if not catalog_loading and game.current_screen == "cards" and bar.max_value - bar.page - bar.value < 400:
			append_batch()
	)
	var details = game.make_page("card_details", open)
	details_page = details.page
	details_page.name = "CardDetailsScreen"
	details_body = details.body
	details_scroll = details.scroll
	details_scroll.get_v_scroll_bar().value_changed.connect(func(_value): request_more())
	resize_grid()

func clear_body(parent: Control) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()

func open() -> void:
	if not game.state.tools_unlocked:
		return
	game.recipe_origin_card = ""
	active_id = ""
	populate()
	game.navigate("cards")

func populate() -> void:
	catalog_revision += 1
	catalog_loading = true
	clear_body(grid)
	scroll.scroll_vertical = 0
	ids = game.state.catalog.keys()
	ids.sort_custom(func(a, b): return game.state.name_sort_key(a).naturalnocasecmp_to(game.state.name_sort_key(b)) < 0)
	var query = search.text.strip_edges().to_lower()
	if not query.is_empty():
		ids = ids.filter(func(id): return game.state.title(id).to_lower().contains(query))
	loaded = 0
	append_batch()
	if ids.is_empty():
		grid.add_child(game.label(game.t("no_results"), 16, game.MUTED))
	resize_grid()
	catalog_loading = false
	fill_viewport.call_deferred(catalog_revision)

func append_batch() -> void:
	var end = mini(loaded + BATCH, ids.size())
	while loaded < end:
		var id: String = ids[loaded]
		var tile = game.button("", func(): show_detail(id))
		tile.set_meta("element", id)
		tile.custom_minimum_size = Vector2(84, 108)
		game.transparent_button(tile)
		var art = game.ingredient_tile(id, false, false)
		art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		for child in art.find_children("*", "Control", true, false) + [art]:
			child.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tile.add_child(art)
		art.minimum_size_changed.connect(func(): tile.custom_minimum_size = art.get_combined_minimum_size().max(Vector2(84, 108)))
		tile.add_theme_stylebox_override("hover", game.box(Color.TRANSPARENT, 8, game.ACCENT))
		grid.add_child(tile)
		loaded += 1

func show_detail(id: String) -> void:
	if not game.state.tools_unlocked or not game.state.catalog.has(id):
		open()
		return
	active_id = id
	revision += 1
	queued = false
	clear_body(details_body)
	details_scroll.scroll_vertical = 0
	details_page.get_meta("title_label").text = game.state.title(id)
	var header = HBoxContainer.new()
	header.add_theme_constant_override("separation", 16)
	details_body.add_child(header)
	header.add_child(game.ingredient_tile(id, false, false))
	var edit = game.button(game.t("edit"), func(): game.content_editor.edit_item(id))
	edit.name = "EditCardButton"
	edit.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header.add_child(edit)
	rows = {"created_by": [], "used_in": []}
	containers.clear()
	counts = {"created_by": 0, "used_in": 0}
	var used: Dictionary = {}
	for entry in game.state.discoveries:
		used[game.state.winning_recipe_key(entry.a, entry.b)] = true
	for rule in game.state.recipes:
		var output: Array = rule.result if rule.result is Array else [rule.result]
		var creates = id in output
		var consumes = uses_item(rule, id)
		if not creates and not consumes:
			continue
		var row = {"result": id if creates else output[0], "a": rule.element1, "b": rule.element2, "outputs": output.duplicate(), "excluded1": rule.get("excluded1", []).duplicate(), "excluded2": rule.get("excluded2", []).duplicate(), "required_challenge": rule.get("required_challenge", ""), "used": used.has(game.state.pair_key(rule.element1, rule.element2))}
		if creates:
			rows.created_by.append(row)
		if consumes:
			rows.used_in.append(row)
	for key in ["created_by", "used_in"]:
		rows[key].sort_custom(func(a, b):
			var order = game.state.name_sort_key(a.result).naturalnocasecmp_to(game.state.name_sort_key(b.result))
			return order < 0 if order != 0 else game.state.pair_key(a.a, a.b) < game.state.pair_key(b.a, b.b)
		)
		var title = game.element_label(game.t(key), 18, game.ACCENT)
		details_body.add_child(title)
		var entries = VBoxContainer.new()
		entries.add_theme_constant_override("separation", 12)
		details_body.add_child(entries)
		containers[key] = entries
		append_recipes(key)
		if rows[key].is_empty():
			entries.add_child(game.label(game.t("no_recipes"), 14, game.MUTED))
	game.navigate("card_details")

func uses_item(rule: Dictionary, id: String) -> bool:
	var key = game.state.pair_key(rule.element1, rule.element2)
	for slot in [1, 2]:
		if id not in game.state.recipe_members(rule, slot):
			continue
		for other in game.state.recipe_members(rule, 2 if slot == 1 else 1):
			if game.state.winning_recipe_key(id, other) == key:
				return true
	return false

func append_recipes(key: String) -> void:
	var end = mini(counts[key] + game.RECIPE_BATCH_SIZE, rows[key].size())
	while counts[key] < end:
		containers[key].add_child(game.create_recipe_panel(rows[key][counts[key]]))
		counts[key] += 1

func request_more() -> void:
	if queued or game.current_screen != "card_details":
		return
	queued = true
	load_more.call_deferred(revision)

func load_more(expected: int) -> void:
	if expected != revision:
		return
	queued = false
	if game.current_screen != "card_details":
		return
	for key in containers:
		if counts[key] < rows[key].size() and containers[key].get_global_rect().end.y < details_scroll.get_global_rect().end.y + 500:
			append_recipes(key)

func resize_grid() -> void:
	if game.current_screen == "cards":
		fill_viewport.call_deferred(catalog_revision)
	grid.columns = maxi(1, int((minf(760, maxf(240, game.size.x - 64)) + 8) / 96))

func localize() -> void:
	if game.current_screen == "cards":
		populate()
	elif game.current_screen == "card_details":
		show_detail(active_id)

func fill_viewport(expected: int) -> void:
	var tree = game.get_tree()
	await tree.process_frame
	await tree.process_frame
	if not is_instance_valid(game) or not is_instance_valid(scroll) or game.current_screen != "cards" or expected != catalog_revision or catalog_loading or loaded >= ids.size():
		return
	var bar = scroll.get_v_scroll_bar()
	if bar.max_value <= bar.page + 1:
		append_batch()
		fill_viewport.call_deferred(expected)
