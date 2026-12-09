extends SceneTree

const State = preload("res://src/game_state.gd")
var failures: Array[String] = []

func check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
		push_error(message)

func _init() -> void:
	var game = State.new()
	game.save_path = "user://test_progress.json"
	check(game.catalog.size() == 53, "All 53 original elements must be present")
	check(game.recipes.size() == 73, "Original recipes and the supplementary category rule must be present")
	for recipe in game.recipes:
		var expected = recipe.result if recipe.result is Array else [recipe.result]
		for a in game.ingredient_members(recipe.element1):
			for b in game.ingredient_members(recipe.element2):
				if game.winning_recipe_key(a, b) != game.pair_key(recipe.element1, recipe.element2):
					continue
				check(game.results(a, b) == expected, "Recipe changed")
				check(game.results(b, a) == expected, "Order must not matter")
		for id in expected:
			check(game.catalog.has(id), "Missing catalog entry: " + id)
			check(ResourceLoader.exists("res://" + game.catalog[id].texture), "Missing graphic: " + id)
	check(game.results("wind", "wind") == ["tornado"], "Identical ingredients must work")
	check(game.results("sand", "glass") == ["hourglass"], "Sand and glass must create an hourglass")
	check(game.results("glass", "sand") == ["hourglass"], "Hourglass recipe must work in both orders")
	check(game.results("water", "fire") == ["steam", "boiling_water"], "An exact Water + Fire recipe must override its category")
	check(game.results("wind", "fire") == ["smoke", "heat"], "Multiple results must work")
	check(game.results("water", "water").is_empty(), "Unknown combination must leave ingredients intact")
	var reached = State.STARTERS.duplicate()
	var changed := true
	while changed:
		changed = false
		for recipe in game.recipes:
			for a in game.ingredient_members(recipe.element1):
				for b in game.ingredient_members(recipe.element2):
					if a in reached and b in reached:
						for id in game.results(a, b):
							if id not in reached:
								reached.append(id)
								changed = true
	check(reached.size() == 53, "Every element must be reachable from the four starters")
	# Preserve an existing player's save when this test is run manually.
	var path = game.save_path
	var existed = FileAccess.file_exists(path)
	var original = FileAccess.get_file_as_bytes(path) if existed else PackedByteArray()
	game.combine("wind", "fire")
	check(game.storage_ok, "Progress must be writable")
	check(game.unlocked.size() == 6, "Both results must unlock")
	check(game.discoveries.size() == 1, "A successful reaction must enter the journal")
	game.combine("fire", "wind")
	check(game.discoveries.size() == 1, "Journal must deduplicate ingredient order")
	var restored = State.new()
	restored.save_path = path
	restored.load_progress()
	check(restored.unlocked == game.unlocked, "Progress must survive restarting")
	check(restored.discoveries == game.discoveries, "Journal must survive restarting")
	var file = FileAccess.open(path, FileAccess.WRITE)
	file.store_string('{"version":1,"unlocked":["water","bogus",null],"discoveries":[{},3]}')
	file.close()
	var resilient = State.new()
	resilient.save_path = path
	resilient.load_progress()
	check(resilient.unlocked.size() == 4, "Invalid save entries must be ignored")
	if existed:
		file = FileAccess.open(path, FileAccess.WRITE)
		file.store_buffer(original)
		file.close()
	else:
		DirAccess.remove_absolute(path)
	print("GAME TESTS: ", "PASS" if failures.is_empty() else "FAIL", " — recipes, reachability, assets, save/load, journal, corrupt data")
	quit(0 if failures.is_empty() else 1)
