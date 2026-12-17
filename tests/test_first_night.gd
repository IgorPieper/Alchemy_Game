extends SceneTree
const State = preload("res://src/game_state.gd")
var failures: Array = []
func check(ok: bool, message: String):
 if not ok:
  failures.append(message)
  push_error(message)
func _initialize():
 run.call_deferred()
func run():
 var state=State.new()
 state.load_custom_content()
 var directory="user://first-night-"+str(Time.get_ticks_usec())
 DirAccess.make_dir_recursive_absolute(directory)
 state.save_path=directory+"/save.json"
 var definition=state.challenge_definition("first_night")
 check(definition.regions.size()==10 and definition.required==9 and "gravel" in definition.regions,"Require nine of ten stones including gravel")
 check(definition.critical and definition.reward_type=="recipes" and definition.icon==state.catalog.custom_cave.texture,"Gold progression challenge must use the supplied Cave icon")
 check(state.ui_text("first_night_instruction")=="Add at least 90% of the stones." and state.ui_text("challenge_recipe_reward")=="Recipes","English challenge labels must resolve")
 check(not state.challenge_unlocked("first_night"),"First Night requires discovering Mountain")
 state.unlocked.append_array(definition.regions)
 state.unlocked.append_array(["custom_mountain","custom_mountain_range","custom_void"])
 check(state.challenge_unlocked("first_night") and state.challenge_capacity(definition)==10,"Mountain unlocks ten selectable slots")
 for mountain in ["custom_mountain","custom_mountain_range"]:
  check(state.results(mountain,"custom_void").is_empty(),"Cave recipes must be locked before the challenge")
 for index in 8:
  check(state.toggle_challenge_ingredient("first_night",definition.regions[index]).ok,"Select a stone")
 check("first_night" not in state.completed_challenges,"Eight stones must not complete the challenge")
 var game=load("res://scenes/main.tscn").instantiate()
 root.add_child(game)
 game.state=state
 game.challenge_ui.active_id="first_night"
 game.challenge_ui.show_detail()
 check(game.challenge_ui.slots_grid.get_child_count()==10 and game.challenge_ui.counter.text=="8 / 9","Challenge counter uses nine required stones")
 check(game.challenge_ui.reward_panel.get_child(0).get_child(1).texture==game.texture("custom_cave"),"Cave icon is shown in reward panel")
 var result=state.toggle_challenge_ingredient("first_night",definition.regions[8])
 check(result.ok and "first_night" in state.completed_challenges and result.achievements == ["challenge_first_night"] and result.new.is_empty() and "custom_cave" not in state.unlocked,"Ninth stone unlocks recipes without directly awarding Cave")
 check(not state.toggle_challenge_ingredient("first_night",definition.regions[9]).ok,"Completed challenge is locked")
 var restored=State.new()
 restored.load_custom_content()
 restored.save_path=state.save_path
 restored.load_progress()
 check("first_night" in restored.completed_challenges and "custom_cave" not in restored.unlocked,"Restart preserves completion without granting Cave")
 var exported=directory+"/export.json"
 check(state.export_progress(exported),"Export progress")
 state.reset_progress()
 check(state.import_progress(state.read_progress_import(exported).data).ok and "custom_cave" not in state.unlocked,"Import does not grant Cave automatically")
 for mountain in ["custom_mountain","custom_mountain_range"]:
  check(state.results(mountain,"custom_void")==["custom_cave"] and state.results("custom_void",mountain)==["custom_cave"],"Both Cave recipes work in both orders after completion")
 var crafted=state.combine("custom_mountain","custom_void")
 check(crafted.results == ["custom_cave"] and "custom_cave" in state.unlocked,"Cave is discovered by crafting after completing the challenge")
 game.queue_free()
 await process_frame
 for file in DirAccess.get_files_at(directory):DirAccess.remove_absolute(directory.path_join(file))
 DirAccess.remove_absolute(directory)
 print("FIRST NIGHT TESTS: ","PASS" if failures.is_empty() else "FAIL")
 quit(0 if failures.is_empty() else 1)


