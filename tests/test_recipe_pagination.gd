extends SceneTree

const State = preload("res://src/game_state.gd")
var failures: Array[String] = []

func check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
		push_error(message)

func _initialize() -> void:
	run.call_deferred()

func settle() -> void:
	for frame in 5:
		await process_frame

func run() -> void:
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	var state = State.new()
	state.tools_unlocked = true
	game.state = state
	var started = Time.get_ticks_usec()
	game.show_all_recipes()
	print("PAGED BROWSER OPEN: ", (Time.get_ticks_usec() - started) / 1000.0, " ms")
	check(game.recipe_rows.size() > 32 and game.recipe_loaded_count == 16 and game.recipe_entries.get_child_count() == 16, "Opening must index every recipe but render only sixteen")
	await settle()
	check(game.recipe_loaded_count == 16, "Idle frames must not eagerly render the rest of the list")
	var first = game.recipe_entries.get_child(0)
	var scrollbar = game.recipe_scroll.get_v_scroll_bar()
	game.recipe_scroll.scroll_vertical = int(scrollbar.max_value)
	var position = game.recipe_scroll.scroll_vertical
	await settle()
	check(game.recipe_loaded_count == 32 and game.recipe_entries.get_child(0) == first, "Scrolling near the bottom must append sixteen and preserve existing cards")
	check(absi(game.recipe_scroll.scroll_vertical - position) <= 1, "Appending must preserve the scrolling position")
	game.recipe_scroll.scroll_vertical = 0
	await settle()
	check(game.recipe_loaded_count == 32, "Scrolling upwards must not load another batch")
	# Queue a load, then immediately change the filters before that callback runs.
	game.recipe_scroll.scroll_vertical = int(scrollbar.max_value)
	var stale_revision = game.recipe_view_revision
	var first_row = game.recipe_rows[0]
	var rule = state.make_recipe(first_row.a, first_row.b, first_row.outputs, first_row.excluded1, first_row.excluded2)
	for pair in state.recipe_pairs(rule).values():
		if state.winning_recipe_key(pair[0], pair[1]) == state.pair_key(first_row.a, first_row.b):
			state.discoveries.append({"a": pair[0], "b": pair[1], "results": state.results(pair[0], pair[1])})
			break
	game.recipe_hide_used.button_pressed = true
	game.load_more_recipes(stale_revision)
	await settle()
	check(game.recipe_loaded_count == 16 and game.recipe_scroll.scroll_vertical == 0 and game.recipe_rows.all(func(row): return not row.used), "Changing filters must reset to the first matching batch and reject stale pending loads")
	game.recipe_hide_used.button_pressed = false
	var target = game.recipe_rows[-1].result
	var revision = game.recipe_view_revision
	for query in ["unlikely query", "second query", state.title(target)]:
		game.recipe_search.text = query
		game.recipe_search.text_changed.emit(query)
	check(game.recipe_view_revision == revision, "Rapid typing must not rebuild a list for each keystroke")
	await create_timer(0.18).timeout
	await settle()
	check(game.recipe_view_revision == revision + 1 and game.recipe_rows.any(func(row): return row.result == target), "Debounced search must find recipes outside previously rendered batches using only the latest query")
	check(game.recipe_loaded_count <= 16 and game.recipe_rows.all(func(row): return state.title(row.result).to_lower().contains(state.title(target).to_lower())), "Search results must start with one batch of matching rows")
	game.recipe_search.text = "water"
	game.recipe_search.text_changed.emit("water")
	game.recipe_search_ingredients.button_pressed = true
	var filtered_revision = game.recipe_view_revision
	await create_timer(0.18).timeout
	check(game.recipe_view_revision == filtered_revision, "Checkbox changes must apply the current query immediately and cancel a pending typing refresh")
	game.recipe_search.text = ""
	game.recipe_hide_used.button_pressed = true
	game.recipe_hide_used.button_pressed = false
	await settle()
	while game.recipe_loaded_count < game.recipe_rows.size():
		game.recipe_scroll.scroll_vertical = int(scrollbar.max_value)
		await settle()
	check(game.recipe_entries.get_child_count() == game.recipe_rows.size(), "Scrolling must eventually reach every recipe")
	for index in game.recipe_rows.size():
		var panel = game.recipe_entries.get_child(index)
		var row = game.recipe_rows[index]
		check(panel.get_meta("result") == row.result and panel.get_meta("recipe_key") == state.pair_key(row.a, row.b), "Paging must preserve alphabetical order without duplicates or missing rows")
	var count = game.recipe_loaded_count
	game.request_more_recipes()
	await settle()
	check(game.recipe_loaded_count == count, "Reaching the end must not duplicate the final batch")
	game.recipe_search.text = "no recipe can match this query"
	game.populate_recipes()
	check(game.recipe_rows.is_empty() and game.recipe_entries.get_child_count() == 1, "An empty paged result must show the normal empty state")
	game.queue_free()
	await process_frame
	print("RECIPE PAGINATION TESTS: ", "PASS" if failures.is_empty() else "FAIL", " — sixteen-row batches, real scrolling, stable position, stale callbacks, debounce, global search, filtering, order and exhaustion")
	quit(0 if failures.is_empty() else 1)
