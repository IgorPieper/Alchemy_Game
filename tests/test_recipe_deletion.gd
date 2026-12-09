extends SceneTree

const State = preload("res://src/game_state.gd")
var failures: Array[String] = []

func check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
		push_error(message)

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var directory = "user://deletion-test-" + str(Time.get_ticks_usec())
	DirAccess.make_dir_recursive_absolute(directory)
	var basic = State.new()
	basic.content_path = directory + "/basic.json"
	basic.save_path = directory + "/basic-progress.json"
	check(not basic.preview_recipe_deletion("glass", "sand").ok, "Deleting recipes must require developer access")
	basic.tools_unlocked = true
	var count_before = basic.catalog.size()
	var plan = basic.preview_recipe_deletion("glass", "sand")
	check(plan.ok and plan.items == ["hourglass"], "Removing the only hourglass recipe must warn about removing hourglass")
	check(basic.catalog.size() == count_before and not FileAccess.file_exists(basic.content_path), "Preview must not modify data or write files")
	var result = basic.delete_recipe(plan)
	check(result.ok and not basic.catalog.has("hourglass"), "Confirmation must remove the orphan item")
	check(basic.results("sand", "glass").is_empty(), "Deleted built-in reactions must not return through fallback")
	for starter in State.STARTERS:
		check(basic.catalog.has(starter), "Starting elements must never be removed")
	var restarted = State.new()
	restarted.content_path = basic.content_path
	restarted.save_path = basic.save_path
	restarted.load_custom_content()
	restarted.load_progress()
	check(not restarted.catalog.has("hourglass") and restarted.results("glass", "sand").is_empty(), "Deletion must survive restarting")
	restarted.reset_progress()
	check(not restarted.catalog.has("hourglass"), "Resetting discovery progress must preserve content deletion")
	var water = State.new()
	water.content_path = directory + "/water.json"
	water.save_path = directory + "/water-progress.json"
	water.tools_unlocked = true
	var water_plan = water.preview_recipe_deletion("category:water", "fire")
	check(water_plan.items.is_empty(), "Alternative steam recipes must keep steam available")
	check(water.delete_recipe(water_plan).ok, "Category recipes must be deletable")
	for member in water.ingredient_members("category:water"):
		check(water.results(member, "fire").is_empty(), "Deleting category rule must disable all reactions provided by that rule")
	check(water.results("heat", "water") == ["steam", "boiling_water"], "Unrelated alternative recipes must remain")
	var cascade = State.new()
	cascade.content_path = directory + "/cascade.json"
	cascade.save_path = directory + "/cascade-progress.json"
	cascade.tools_unlocked = true
	var a = cascade.create_item("Chain A", "Łańcuch A", "water").id
	var b = cascade.create_item("Chain B", "Łańcuch B", "water").id
	var c = cascade.create_item("Chain C", "Łańcuch C", "water").id
	var draft = cascade.create_item("Draft", "Szkic", "water").id
	cascade.create_recipe("water", "water", [a, b, c])
	var group = cascade.create_category("Chain group", "Grupa łańcucha", [b], b).id
	var retained_group = cascade.create_category("Retained", "Zachowana", [a, draft], a).id
	var original_bytes = FileAccess.get_file_as_bytes(cascade.content_path)
	var cascade_plan = cascade.preview_recipe_deletion("water", "water")
	check(cascade_plan.items.size() == 3 and a in cascade_plan.items and b in cascade_plan.items and c in cascade_plan.items, "Preview must include every item used only in the deleted reaction")
	check(group in cascade_plan.categories and retained_group not in cascade_plan.categories, "Only categories emptied by removal must disappear")
	check(cascade_plan.recipe_count == 1, "Preview must count the removed reaction once for multiple outputs")
	check(cascade.catalog.has(a) and FileAccess.get_file_as_bytes(cascade.content_path) == original_bytes, "Cascade preview must be read-only")
	var good_path = cascade.content_path
	cascade.content_path = directory + "/missing/content.json"
	check(not cascade.delete_recipe(cascade_plan).ok and cascade.catalog.has(a) and cascade.removed_items.is_empty(), "Failed saves must roll back deletion")
	cascade.content_path = good_path
	check(cascade.delete_recipe(cascade_plan).ok, "Cascade deletion must apply after confirmation")
	check(cascade.catalog.has(draft) and not cascade.catalog.has(a) and not cascade.is_category(group), "Unrelated draft items must survive")
	check(cascade.categories[retained_group.trim_prefix("category:")].icon == draft, "Surviving category icons must fall back to a surviving member")
	var recreated = cascade.create_item("Chain A", "Łańcuch A", "water")
	check(recreated.ok and recreated.id != a and not cascade.catalog.has(a), "Creating the same name must not resurrect deleted internal identifiers")
	var restored_cascade = State.new()
	restored_cascade.content_path = cascade.content_path
	restored_cascade.save_path = cascade.save_path
	restored_cascade.load_custom_content()
	restored_cascade.load_progress()
	check(not restored_cascade.catalog.has(a) and not restored_cascade.catalog.has(b) and not restored_cascade.catalog.has(c), "Removed custom items must not return after loading their retained definitions")
	check(not restored_cascade.is_category(group) and restored_cascade.is_category(retained_group), "Category pruning must persist after restart")
	check(restored_cascade.catalog.has(recreated.id) and restored_cascade.catalog.has(draft), "New and unrelated draft items must survive loading deletion records")
	var references = State.new()
	references.content_path = directory + "/references.json"
	references.save_path = directory + "/references-progress.json"
	references.tools_unlocked = true
	var direct = references.create_item("Direct reference", "Użyty bezpośrednio", "water").id
	var indirect = references.create_item("Category reference", "Użyty przez kategorię", "water").id
	references.create_recipe("water", "water", [direct, indirect])
	references.create_recipe(direct, "fire", ["steam"])
	var referenced_group = references.create_category("Referenced group", "Używana grupa", [indirect], indirect).id
	references.create_recipe(referenced_group, "dirt", ["mud"])
	var referenced_plan = references.preview_recipe_deletion("water", "water")
	check(referenced_plan.items.is_empty() and referenced_plan.categories.is_empty(), "Items used in other recipes, including through categories, must be preserved")
	references.delete_recipe(referenced_plan)
	check(references.catalog.has(direct) and references.catalog.has(indirect) and references.is_category(referenced_group), "Deleting a creation rule must keep direct and category references intact")
	var last_direct_use = references.preview_recipe_deletion(direct, "fire")
	check(direct in last_direct_use.items and indirect not in last_direct_use.items, "An ingredient used only in the deleted reaction must be removed, while category references still protect other items")
	var multi = State.new()
	multi.content_path = directory + "/multi.json"
	multi.save_path = directory + "/multi-progress.json"
	multi.tools_unlocked = true
	var first = multi.create_item("First output", "Pierwszy wynik", "water").id
	var second = multi.create_item("Second output", "Drugi wynik", "water").id
	multi.create_recipe("water", "water", [first, second])
	multi.create_recipe("water", "wind", [first], true)
	var multi_plan = multi.preview_recipe_deletion("water", "water")
	check(multi_plan.outputs.size() == 2 and multi_plan.items == [second], "Deleting a multi-output recipe must retain products with another creation recipe")
	var stale = multi_plan.duplicate(true)
	multi.create_category("New group", "Nowa grupa", [first], first)
	check(not multi.delete_recipe(stale).ok and multi.catalog.has(second), "Stale confirmations must not apply after content changes")
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	game.state = multi
	game.state.language = "en"
	game.refresh_catalog()
	await process_frame
	await process_frame
	game.add_token(second, game.next_position())
	game.show_all_recipes()
	game.request_recipe_deletion("water", "water")
	check(game.recipe_delete_page.visible and second in game.pending_recipe_deletion.items and multi.catalog.has(second), "Recipe deletion UI must show consequences before changing data")
	check(game.recipe_delete_confirm.text == "Delete", "Destructive confirmation must use only the short Delete label")
	check(game.recipe_delete_body.get_children().filter(func(child): return child.has_meta("deletion_notice")).size() == 1, "Confirmation must show one short notice for the removed item")
	game.go_back()
	check(game.current_screen == "recipes" and multi.catalog.has(second), "Cancelling confirmation must leave the recipe intact")
	game.request_recipe_deletion("category:water", "fire")
	check(game.pending_recipe_deletion.items.is_empty() and not game.recipe_delete_body.get_children().any(func(child): return child.has_meta("deletion_notice")), "No item warning must be shown when no item will be removed")
	game.go_back()
	game.request_recipe_deletion("water", "water")
	game.recipe_delete_confirm.pressed.emit()
	check(game.current_screen == "recipes" and not multi.catalog.has(second), "Confirm button must apply the selected deletion")
	check(not game.tokens.any(func(token): return token.get_meta("element") == second), "Removed items must disappear from the board")
	for dimensions in [Vector2i(480, 800), Vector2i(1280, 800)]:
		root.size = dimensions
		await process_frame
		await process_frame
		await process_frame
		check(game.recipe_delete_page.size == game.size, "Confirmation screen must fit phone and desktop viewports")
	game.queue_free()
	await process_frame
	for file in DirAccess.get_files_at(directory):
		DirAccess.remove_absolute(directory.path_join(file))
	DirAccess.remove_absolute(directory)
	print("RECIPE DELETION TESTS: ", "PASS" if failures.is_empty() else "FAIL", " — read-only previews, cascade, alternatives, categories, persistence, rollback, stale plans, confirmation UI")
	quit(0 if failures.is_empty() else 1)
