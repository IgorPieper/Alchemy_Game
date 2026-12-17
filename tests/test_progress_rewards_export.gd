extends SceneTree
const State = preload("res://src/game_state.gd")
const Export = preload("res://src/content_export.gd")
var failures: Array = []
func check(ok: bool, message: String):
	if not ok:
		failures.append(message)
		push_error(message)
func _initialize(): run.call_deferred()
func run():
	var directory = "user://rewards-export-" + str(Time.get_ticks_usec())
	DirAccess.make_dir_recursive_absolute(directory)
	var state = State.new()
	state.load_custom_content()
	state.save_path = directory + "/save.json"
	var definition = state.challenge_definition("first_night")
	var legacy = definition.regions.slice(0, 9) + ["fire", "water", "wind"]
	var imported = state.validate_progress_import({"version":1,"unlocked":State.STARTERS+definition.regions,"challenge_progress":{"first_night":legacy},"completed_challenges":["first_night"]})
	check(imported.ok and "first_night" in imported.data.completed_challenges and imported.data.challenge_progress.first_night.size()==10 and "challenge_first_night" in imported.data.achievements,"Old twelve-slot completed solutions retain completion and gain the challenge achievement")
	check(state.import_progress(imported.data).ok and "custom_cave" not in state.unlocked,"Migration does not award Cave directly")
	check(state.challenge_unlocked("first_night"),"A previously completed challenge remains accessible")
	var game=load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	game.state=state
	game.challenge_ui.active_id="first_night"
	game.challenge_ui.show_detail()
	check(game.challenge_ui.slots_grid.get_child_count()==10,"Migrated challenge has ten slots")
	game.achievement_ui.show_page()
	var panel=game.achievement_ui.entries.get_children().filter(func(node):return node.get_meta("achievement_id")=="challenge_first_night")[0]
	check(panel.get_child(0).get_child(0).texture==game.texture("custom_cave"),"Challenge achievement always uses its challenge icon")
	state.tools_unlocked=true
	check(Export.save(state,directory+"/items.txt") and Export.save(state,directory+"/items.csv"),"Developer can export both formats")
	var text=FileAccess.get_file_as_string(directory+"/items.txt")
	check("Cave" in text and "First Night" in text and "=" in text,"TXT includes current items, recipes and challenge requirements")
	var file=FileAccess.open(directory+"/items.csv",FileAccess.READ)
	var parsed: Array=[]
	while file.get_position()<file.get_length():
		parsed.append(Array(file.get_csv_line()))
	file.close()
	parsed[0][0]=parsed[0][0].trim_prefix("\ufeff")
	check(parsed==Export.records(state),"CSV round-trips every current record and field")
	state.catalog.water.name="Woda, \"źródlana\"\nNowa linia"
	check(Export.save(state,directory+"/quoted.csv"),"CSV accepts punctuation and newlines")
	file=FileAccess.open(directory+"/quoted.csv",FileAccess.READ)
	var quoted=false
	while file.get_position()<file.get_length():
		var row=file.get_csv_line()
		if row.size()>2 and row[1]=="water":quoted=row[2]==state.catalog.water.name
	file.close()
	check(quoted,"CSV preserves Polish text, commas, quotes and multiline names")
	state.tools_unlocked=false
	check(not Export.save(state,directory+"/blocked.txt") and not FileAccess.file_exists(directory+"/blocked.txt"),"Export requires developer access")
	var small=State.new()
	small.save_path=directory+"/milestones.json"
	small.base_catalog={"water":small.catalog.water,"fire":small.catalog.fire,"steam":small.catalog.steam,"cloud":small.catalog.cloud}
	small.base_categories={"wet":{"id":"wet","name":"Mokre","name_en":"Wet","icon":"water","members":["water","steam"]}}
	small.base_recipes=[small.make_recipe("water","fire",["steam"])]
	small.base_category_recipes=[small.make_recipe("category:wet","fire",["cloud"])]
	small.rebuild_content()
	check(small.combine("water","fire").achievements.is_empty(),"Partial progress must not award completion achievements")
	var last=small.combine("steam","fire")
	check(last.achievements.has("all_elements") and last.achievements.has("all_recipes"),"Last element and last recipe grant the two completion achievements")
	check(small.combine("fire","steam").achievements.is_empty(),"Completion achievements are awarded once")
	small.achievements.clear()
	small.achievements_enabled=false
	check(small.collect_progress_achievements(small.unlocked,small.discoveries,[],[]).is_empty(),"Disabling achievements disables milestone awards")
	small.achievements_enabled=true
	var restored=State.new()
	restored.load_custom_content()
	restored.save_path=state.save_path
	restored.load_progress()
	check("challenge_first_night" in restored.achievements,"Challenge achievement survives restarting")
	game.queue_free()
	await process_frame
	for name in DirAccess.get_files_at(directory):DirAccess.remove_absolute(directory.path_join(name))
	DirAccess.remove_absolute(directory)
	print("REWARDS AND CONTENT EXPORT TESTS: ","PASS" if failures.is_empty() else "FAIL")
	quit(0 if failures.is_empty() else 1)
