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
	var directory = "user://visual-content-test-" + str(Time.get_ticks_usec())
	DirAccess.make_dir_recursive_absolute(directory)
	var state = State.new()
	state.content_path = directory + "/content.json"
	state.save_path = directory + "/progress.json"
	state.tools_unlocked = true
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	game.state = state
	game.refresh_catalog()
	await process_frame
	await process_frame
	var editor = game.content_editor
	editor.open("recipe")
	check(editor.recipe_slots.size() == 3 and editor.recipe_slots.all(func(slot): return slot.empty), "New recipes must start with three empty visual slots")
	check(editor.editor_body.find_child("RecipeConflict", true, false) == null, "Incomplete ingredients must not show a conflict")
	editor.open_recipe_slot("a")
	editor.choose("glass")
	editor.open_recipe_slot("b")
	editor.choose("sand")
	var conflict = editor.editor_body.find_child("RecipeConflict", true, false)
	check(conflict != null and editor.save_button.disabled, "Choosing both existing ingredients must immediately show the existing recipe and block silent replacement")
	check(editor.existing_conflicts()[0].result == "hourglass" or editor.existing_conflicts()[0].result == ["hourglass"], "The conflict must show the precise existing result")
	conflict.find_child("EditExistingRecipe", true, false).pressed.emit()
	check(not editor.editing_recipe.is_empty() and editor.form.outputs == ["hourglass"] and editor.existing_conflicts().is_empty(), "Edit must open the original recipe without treating it as its own conflict")
	editor.open("recipe")
	editor.open_recipe_slot("a")
	editor.choose("water")
	editor.open_recipe_slot("b")
	editor.choose("fire")
	check(editor.existing_conflicts()[0].element1 == "water" or editor.existing_conflicts()[0].element2 == "water", "Conflict detection must show the concrete exception when one exists")
	editor.open_recipe_slot("a")
	editor.choose("puddle")
	check(editor.existing_conflicts().is_empty(), "A concrete recipe must not conflict with a covering category")
	editor.open_recipe_slot("a")
	editor.choose("water")
	editor.open_recipe_slot("outputs", 0)
	check(not editor.picker_multi and editor.picker_category_tab == null, "Each result slot must select exactly one item")
	editor.choose("sand")
	editor.editor_body.find_child("ReplaceExistingRecipe", true, false).pressed.emit()
	check(editor.conflicts_approved() and not editor.save_button.disabled, "Replace must authorize only the displayed conflict")
	state.create_recipe("water", "fire", ["mud"], true)
	editor.build_form()
	check(not editor.conflicts_approved() and editor.save_button.disabled, "A changed existing recipe must require a fresh replacement decision")
	editor.approve_replacement()
	editor.submit()
	check(state.results("water", "fire") == ["sand"], "Approved replacement must save the draft output")
	editor.open("recipe")
	editor.open_recipe_slot("outputs", 0)
	editor.choose("steam")
	check(not editor.recipe_slots[2].has_node("RemoveOutputButton"), "The sole result must have no removal control")
	editor.remove_output(0)
	check(editor.form.outputs == ["steam"], "Even direct removal must preserve the sole result")
	check(editor.form.outputs == ["steam"] and editor.recipe_slots.size() == 4 and editor.recipe_slots[-1].empty, "Choosing the first result must reveal one optional result slot")
	editor.recipe_slots[2].pressed.emit()
	editor.choose("sand")
	check(editor.form.outputs == ["sand"], "Clicking an occupied result must replace it instead of appending")
	editor.open_recipe_slot("outputs", 0)
	editor.begin_inline_item()
	editor.fields.name_en.text = "Visual result"
	editor.fields.name_pl.text = "Wizualny wynik"
	editor.import_selected("res://assets/elements/water.png")
	editor.submit()
	var item = state.custom_items[-1].id
	check(editor.form.outputs == [item] and editor.kind == "recipe", "Inline item creation must return to the exact result slot being replaced")
	for id in ["water", "fire", "dirt", "wind"]:
		editor.open_recipe_slot("outputs", editor.form.outputs.size())
		editor.choose(id)
	check(editor.form.outputs.size() == 5 and editor.recipe_slots.size() == 7 and not editor.recipe_slots.any(func(slot): return slot.get_meta("slot_key") == "outputs" and slot.empty), "Five outputs must hide the add-result placeholder")
	check(not state.create_recipe("water", "water", [item, "water", "fire", "dirt", "wind", "sand"]).ok, "The model must reject more than five results")
	check(not state.update_recipe("glass", "sand", "glass", "sand", [item, "water", "fire", "dirt", "wind", "sand"]).ok, "Editing must enforce the same result limit")
	var remove = editor.recipe_slots[4].get_node("RemoveOutputButton")
	check(remove.text == "×" and remove.icon == null and remove.get_theme_stylebox("normal").bg_color == Color("7e3040"), "Multiple results must use a red square × instead of a trash icon")
	editor.recipe_slots[4].get_node("RemoveOutputButton").pressed.emit()
	check(editor.form.outputs.size() == 4 and editor.recipe_slots[-1].empty, "Removing an optional output must reveal its add slot again")
	for dimensions in [Vector2i(360, 800), Vector2i(480, 800), Vector2i(1280, 800)]:
		root.size = dimensions
		for frame in 5:
			await process_frame
		for slot in editor.recipe_slots:
			check(slot.get_global_rect().end.x <= game.size.x - 16, "Recipe slots must wrap inside narrow phone and desktop layouts")
	while editor.form.outputs.size() > 1:
		editor.recipe_slots[2].get_node("RemoveOutputButton").pressed.emit()
	check(editor.form.outputs.size() == 1 and not editor.recipe_slots[2].has_node("RemoveOutputButton"), "The × control must disappear when only one result remains")
	editor.open("recipe")
	editor.form.b = "fire"
	editor.form.outputs = ["glass"]
	editor.open_recipe_slot("a")
	editor.set_picker_tab("categories")
	check(editor.picker_create_button.visible and editor.picker_create_button.text == game.t("create_new_category"), "Categories must be created from the ingredient category tab")
	editor.picker_create_button.pressed.emit()
	check(editor.kind == "category", "Inline category action must open the category form")
	editor.fields.name_en.text = "Visual waters"
	editor.fields.name_pl.text = "Wizualne wody"
	editor.form.members = ["water", "pond"]
	editor.submit()
	var category = "category:" + state.custom_categories[-1].id
	check(editor.kind == "recipe" and editor.form.a == category and editor.form.b == "fire" and editor.form.outputs == ["glass"], "Saving an inline category must preserve and fill the recipe")
	editor.open_recipe_slot("outputs", 0)
	check(editor.picker_category_tab == null and not editor.picker_buttons.has(category), "Categories must never be selectable as results")
	editor.begin_inline_category()
	check(editor.kind == "recipe", "Category creation must not be possible from a result slot")
	editor.return_to_form()
	var water = state.categories.water
	check(state.update_category("category:water", water.name_en, water.name, ["water", "sand"], "water").ok, "Built-in category membership must be editable")
	check(state.results("sand", "fire") == ["glass"] and state.ingredient_matches("category:water", "sand") and not state.ingredient_matches("category:water", "puddle"), "Membership edits must update matching while preserving concrete recipe exceptions")
	check(not state.update_category("category:water", water.name_en, water.name, [], "water").ok and state.is_category("category:water"), "Membership editing must not delete categories by emptying them")
	var restored = State.new()
	restored.content_path = state.content_path
	restored.load_custom_content()
	check(restored.ingredient_members("category:water") == ["water", "sand"], "Built-in category overrides must survive restarting")
	game.show_categories()
	var header = game.category_entries.get_child(0).get_child(0).get_child(0)
	check(header.has_node("EditCategoryButton") and not header.has_node("DeleteCategoryButton"), "Category browser must offer editing without direct deletion")
	editor.edit_category("category:water")
	editor.form.members = []
	editor.build_form()
	game.go_back()
	check(game.current_screen == "editor" and editor.feedback.visible and not state.ingredient_members("category:water").is_empty(), "Back must preserve invalid category edits without deleting the category")
	editor.edit_category("category:water")
	editor.open_picker("members", true, false)
	editor.choose("pond")
	var saved_content_path = state.content_path
	state.content_path = directory + "/missing/content.json"
	editor.return_to_form()
	game.go_back()
	check(game.current_screen == "editor" and editor.feedback.visible and "pond" not in state.ingredient_members("category:water"), "Failed category saves through Back must keep edits open and preserve stored membership")
	state.content_path = saved_content_path
	game.go_back()
	check(game.current_screen == "categories" and "pond" in state.ingredient_members("category:water"), "Back must save category member edits and return to the category browser")
	state.create_recipe(category, "dirt", ["mud"], true)
	state.create_recipe(category, "wind", ["dust"], true)
	state.delete_recipe(state.preview_recipe_deletion(category, "dirt"))
	check(state.is_category(category), "A category with another recipe must remain")
	var plan = state.preview_recipe_deletion(category, "wind")
	check(category in plan.categories, "Deleting the last category recipe must warn that the category will be removed")
	state.delete_recipe(plan)
	check(not state.is_category(category), "Categories must disappear through deletion of their last recipe")
	game.queue_free()
	await process_frame
	for file in DirAccess.get_files_at(directory + "/custom_icons"):
		DirAccess.remove_absolute((directory + "/custom_icons").path_join(file))
	DirAccess.remove_absolute(directory + "/custom_icons")
	for file in DirAccess.get_files_at(directory):
		DirAccess.remove_absolute(directory.path_join(file))
	DirAccess.remove_absolute(directory)
	print("VISUAL CONTENT TESTS: ", "PASS" if failures.is_empty() else "FAIL", " — visual slots, five outputs, conflicts, inline categories, category membership and lifecycle")
	quit(0 if failures.is_empty() else 1)
