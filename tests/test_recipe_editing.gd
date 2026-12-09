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
	var directory = "user://editing-test-" + str(Time.get_ticks_usec())
	DirAccess.make_dir_recursive_absolute(directory)
	var state = State.new()
	state.content_path = directory + "/content.json"
	state.save_path = directory + "/progress.json"
	check(not state.update_recipe("glass", "sand", "glass", "sand", ["glass"]).ok, "Editing must require developer access")
	state.tools_unlocked = true
	check(state.update_recipe("glass", "sand", "glass", "sand", ["glass"]).ok, "An existing built-in recipe must be editable without an extra replacement toggle")
	check(state.results("sand", "glass") == ["glass"], "Edited result must immediately replace the original")
	check(state.catalog.has("hourglass"), "Editing must not silently delete existing item definitions")
	check(state.update_recipe("glass", "sand", "fire", "fire", ["hourglass"]).ok, "Editing must support changing ingredient pairs")
	check(state.results("glass", "sand").is_empty() and state.results("fire", "fire") == ["hourglass"], "Moving a recipe must not resurrect the old built-in reaction")
	check(not state.update_recipe("fire", "fire", "water", "wind", ["hourglass"]).ok, "Moving onto another reaction must require explicit replacement")
	check(state.update_recipe("fire", "fire", "water", "wind", ["hourglass"], true).ok, "Explicit replacement must support moving recipes")
	check(state.results("fire", "fire").is_empty() and state.results("water", "wind") == ["hourglass"], "Only the new pair must use the edited reaction")
	var original = FileAccess.get_file_as_bytes(state.content_path)
	var good_path = state.content_path
	state.content_path = directory + "/missing/content.json"
	check(not state.update_recipe("water", "wind", "water", "wind", ["mud"]).ok, "A failed save must be reported")
	state.content_path = good_path
	check(state.results("water", "wind") == ["hourglass"] and FileAccess.get_file_as_bytes(good_path) == original, "Failed editing must leave the previous recipe and file intact")
	check(not state.update_recipe("water", "wind", "water", "wind", ["mud"], false, ["wrong"]).ok, "Stale editing forms must not overwrite changed recipe results")
	var restored = State.new()
	restored.content_path = state.content_path
	restored.load_custom_content()
	check(restored.results("water", "wind") == ["hourglass"] and restored.results("glass", "sand").is_empty(), "Edits and old-pair removals must survive restarting")
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	game.state = state
	game.state.language = "en"
	game.refresh_catalog()
	await process_frame
	await process_frame
	game.show_all_recipes()
	game.recipe_search.text = state.title("hourglass")
	game.populate_recipes()
	var matching = game.recipe_entries.get_children().filter(func(child): return child.get_meta("recipe_key", "") == state.pair_key("water", "wind"))
	check(matching.size() == 1, "Recipe browser must contain the edited reaction")
	var header = matching[0].get_child(0).get_child(0)
	var edit_button = header.get_node("EditRecipeButton")
	check(header.has_node("DeleteRecipeButton"), "Edit and Delete must appear together")
	edit_button.pressed.emit()
	var editor = game.content_editor
	check(game.current_screen == "editor" and editor.form.a == "water" and editor.form.b == "wind" and editor.form.outputs == ["hourglass"], "Edit button must prefill the entire existing recipe")
	game.go_back()
	check(game.current_screen == "recipes" and FileAccess.get_file_as_bytes(good_path) == original, "Cancelling editing must return without writing changes")
	editor.edit_recipe("water", "wind")
	editor.open_picker("outputs", true, false)
	editor.begin_inline_item()
	editor.fields.name_en.text = "Edited output"
	editor.fields.name_pl.text = "Wynik edycji"
	editor.import_selected("res://assets/elements/water.png")
	editor.submit()
	var new_item = state.custom_items[-1].id
	check(not editor.editing_recipe.is_empty() and editor.form.outputs == ["hourglass", new_item], "Inline item creation must preserve the recipe being edited")
	editor.form.a = "water"
	editor.form.b = "water"
	editor.build_form()
	editor.submit()
	check(game.current_screen == "recipes" and state.results("water", "water") == ["hourglass", new_item], "Saving the editor must update the recipe and return to the recipe list")
	check(state.results("water", "wind").is_empty(), "The original pair must remain removed after inline creation and editing")
	game.queue_free()
	await process_frame
	for file in DirAccess.get_files_at(directory + "/custom_icons"):
		DirAccess.remove_absolute((directory + "/custom_icons").path_join(file))
	DirAccess.remove_absolute(directory + "/custom_icons")
	for file in DirAccess.get_files_at(directory):
		DirAccess.remove_absolute(directory.path_join(file))
	DirAccess.remove_absolute(directory)
	print("RECIPE EDITING TESTS: ", "PASS" if failures.is_empty() else "FAIL", " — prefilled forms, cancel, ingredient changes, conflicts, persistence, rollback, inline item creation")
	quit(0 if failures.is_empty() else 1)
