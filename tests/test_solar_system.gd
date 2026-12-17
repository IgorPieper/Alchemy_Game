extends SceneTree
const State = preload("res://src/game_state.gd")
const ID = "solar_system"
const HOLE = "custom_black_hole"
var failures: Array = []
func check(ok: bool, message: String):
	if not ok:
		failures.append(message)
		push_error(message)
func _initialize():run.call_deferred()
func run():
	var directory="user://solar-system-"+str(Time.get_ticks_usec())
	DirAccess.make_dir_recursive_absolute(directory)
	var state=State.new()
	state.load_custom_content()
	state.save_path=directory+"/save.json"
	state.content_path=directory+"/content.json"
	var definition=state.challenge_definition(ID)
	check(definition.required==9 and definition.slots==9 and definition.regions.size()==9 and "custom_mercury_2" in definition.regions and "custom_mercury" not in definition.regions,"Require Sun and exactly eight planets, not the metal Mercury")
	check(not state.challenge_unlocked(ID) and not state.black_hole_can_absorb("water"),"The Sun gates the challenge and absorption starts disabled")
	check(state.results("custom_star","pressure")==[HOLE] and state.results("pressure","custom_star")==[HOLE],"Black Hole can be crafted normally before Solar System")
	state.unlocked.append_array(definition.regions)
	check(state.challenge_unlocked(ID),"Discovering Sun unlocks Solar System")
	for index in 8:check(state.toggle_challenge_ingredient(ID,definition.regions[index]).ok,"Select a planet or Sun")
	check(ID not in state.completed_challenges and not state.black_hole_can_absorb("water"),"Eight of nine does not grant absorption")
	var game=load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	game.state=state
	game.set_process(false)
	root.size=Vector2i(1280,800)
	await process_frame
	await process_frame
	game.clear_board(false)
	game.reset_undo()
	game.challenge_ui.show_page()
	var entry=game.challenge_ui.entries.get_children().filter(func(node):return node.get_meta("challenge_id")==ID)[0]
	check(entry.find_child("ChallengeIcon",true,false).texture==game.texture("custom_sun"),"Solar System always uses the Sun icon")
	game.challenge_ui.active_id=ID
	game.challenge_ui.show_detail()
	check(game.challenge_ui.counter.text=="8 / 9" and game.challenge_ui.slots_grid.get_child_count()==9,"All nine required slots are displayed")
	check(game.challenge_ui.detail_body.find_child("ChallengeRewardHint",true,false).text==state.ui_text("solar_system_reward_hint"),"The special ability is explained on the challenge page")
	game.challenge_ui.picker_buttons[definition.regions[8]].pressed.emit()
	check(ID in state.completed_challenges and "challenge_solar_system" in state.achievements and HOLE not in state.unlocked,"All nine grants the achievement and ability without granting Black Hole itself")
	check(game.achievement_ui.popup.visible and game.achievement_ui.current_id=="challenge_solar_system","Completion displays its achievement popup")
	var restored=State.new()
	restored.load_custom_content()
	restored.save_path=state.save_path
	restored.load_progress()
	check(restored.black_hole_can_absorb("water") and "challenge_solar_system" in restored.achievements,"Ability and achievement survive restarting")
	state.export_progress(directory+"/export.json")
	restored.reset_progress()
	check(not restored.black_hole_can_absorb("water"),"Reset removes the ability")
	check(restored.import_progress(state.read_progress_import(directory+"/export.json").data).ok and restored.black_hole_can_absorb("water"),"Import restores the ability")
	game.navigate("game")
	game.clear_board(false)
	var hole=game.add_token(HOLE,Vector2(70,80))
	var nearby=game.add_token("water",Vector2(120,80))
	var far=game.add_token("dirt",Vector2(320,80))
	state.completed_challenges.erase(ID)
	game.absorb_nearby_elements()
	check(nearby in game.tokens,"An ordinary Black Hole does not absorb anything")
	state.completed_challenges.append(ID)
	game.absorb_nearby_elements()
	check(hole in game.tokens and nearby not in game.tokens and far in game.tokens,"An empowered Black Hole absorbs only nearby board elements")
	game.undo_last_move()
	var restored_water=game.tokens.filter(func(token):return token.get_meta("element")=="water")
	check(restored_water.size()==1,"Undo restores absorbed elements")
	game.absorb_nearby_elements()
	check(restored_water[0] in game.tokens,"Undo is not immediately cancelled by absorption")
	restored_water[0].position=Vector2(320,180)
	game.absorb_nearby_elements()
	restored_water[0].position=hole.position+Vector2(40,0)
	game.absorb_nearby_elements()
	check(restored_water[0] not in game.tokens,"Moving away and approaching again allows absorption")
	state.tools_unlocked=true
	check(state.create_recipe(HOLE,"water",["cloud"],true).ok,"Create a Black Hole recipe in isolated content")
	var water=game.add_token("water",hole.position+Vector2(40,0))
	game.absorb_nearby_elements()
	check(water in game.tokens and not state.black_hole_can_absorb("water"),"An ingredient with a Black Hole recipe is never absorbed")
	game.attempt_combine(hole,water)
	check(game.tokens.any(func(token):return token.get_meta("element")=="cloud"),"The ordinary recipe still works")
	check(state.create_recipe(HOLE,"category:water",["steam"],false,[],[],"first_night").ok,"Create a gated category recipe")
	check(not state.black_hole_can_absorb("puddle") and state.results(HOLE,"puddle").is_empty(),"Category members with a recipe are exempt even while that recipe is locked")
	game.achievement_ui.show_page()
	for id in ["nether_portal","melt_snowman","now_you_are_blind","all_elements","all_recipes","challenge_solar_system"]:
		var panel=game.achievement_ui.entries.get_children().filter(func(node):return node.get_meta("achievement_id")==id)[0]
		check(panel.get_child(0).get_child(1) is VBoxContainer and not panel.get_child(0).get_child(1).get_child(1).text.is_empty(),"Locked and earned achievements show their unlock requirement: "+id)
	state.language="pl"
	game.achievement_ui.refresh()
	var solar=game.achievement_ui.entries.get_children().filter(func(node):return node.get_meta("achievement_id")=="challenge_solar_system")[0]
	check("Układ Słoneczny" in solar.get_child(0).get_child(1).get_child(1).text,"Achievement requirement follows the selected language")
	game.queue_free()
	await process_frame
	for name in DirAccess.get_files_at(directory):DirAccess.remove_absolute(directory.path_join(name))
	var icons=directory.path_join("custom_icons")
	if DirAccess.dir_exists_absolute(icons):
		for name in DirAccess.get_files_at(icons):DirAccess.remove_absolute(icons.path_join(name))
		DirAccess.remove_absolute(icons)
	DirAccess.remove_absolute(directory)
	print("SOLAR SYSTEM AND BLACK HOLE TESTS: ","PASS" if failures.is_empty() else "FAIL")
	quit(0 if failures.is_empty() else 1)
