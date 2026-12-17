extends SceneTree
const State = preload("res://src/game_state.gd")
var failures: Array[String] = []
func check(value: bool, message: String) -> void:
 if not value:
  failures.append(message)
  push_error(message)
func _initialize():
 run.call_deferred()
func run():
 var path="user://reaction-speed-"+str(Time.get_ticks_usec())+".json"
 var state=State.new()
 state.load_custom_content()
 state.save_path=path
 for partner in ["custom_sun","custom_star"]:
  for reversed in [false,true]:
   state.achievements.clear()
   var expected=state.results("custom_telescope",partner)
   var result=state.combine(partner,"custom_telescope") if reversed else state.combine("custom_telescope",partner)
   check(result.achievements==["now_you_are_blind"] and result.results==expected,"Both celestial bodies must award the achievement in either order without inventing a recipe result")
   check(state.combine("custom_telescope",partner).achievements.is_empty(),"The achievement must only award once")
 state.achievements.clear()
 state.achievements_enabled=false
 check(state.combine("custom_telescope","custom_sun").achievements.is_empty(),"Disabling achievements must also disable this award")
 state.achievements_enabled=true
 var game=load("res://scenes/main.tscn").instantiate()
 root.add_child(game)
 game.state=state
 game.achievement_ui.show_page()
 var panel=game.achievement_ui.entries.get_children().filter(func(entry):return entry.get_meta("achievement_id")=="now_you_are_blind")[0]
 check(panel.get_child(0).get_child(0).texture==game.texture("custom_telescope"),"The Telescope achievement icon must be visible while locked")
 state.combine("water","fire")
 var complete=state.completed_elements()
 var signature=state.completion_cache_signature
 var cached=state.completion_cache.duplicate(true)
 for i in 5:
  check(state.completed_elements()==complete and state.completion_cache_signature==signature and state.completion_cache==cached,"Progress refresh must reuse the expanded category cache without changing completion results")
 var before=FileAccess.get_file_as_string(path)
 state.combine("water","fire")
 check(FileAccess.get_file_as_string(path)==before,"A known repeated reaction must not rewrite unchanged player progress")
 state.unlocked=state.catalog.keys()
 game.refresh_catalog()
 await process_frame
 game.clear_board(false)
 var a=game.add_token("water",Vector2(20,20))
 var b=game.add_token("fire",Vector2(130,20))
 var revision=game.catalog_revision
 game.attempt_combine(a,b)
 check(game.catalog_revision==revision and game.tokens.size()>0,"A repeated reaction must create its board result synchronously without refreshing an unchanged collection")
 var original=state.completion_cache_signature
 state.removed_pairs.append(state.pair_key("water","fire"))
 state.completed_elements()
 check(state.completion_cache_signature!=original and not state.completion_cache.has(state.pair_key("water","fire")),"Changing recipe removals must invalidate cached completion pairs")
 game.queue_free()
 await process_frame
 DirAccess.remove_absolute(path)
 print("REACTION SPEED AND BLIND ACHIEVEMENT TESTS: ","PASS" if failures.is_empty() else "FAIL"," — both pairs/orders, icon, preferences, synchronous result, unchanged save avoidance and cache invalidation")
 quit(0 if failures.is_empty() else 1)
