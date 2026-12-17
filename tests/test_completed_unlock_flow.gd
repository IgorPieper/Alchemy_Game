extends SceneTree
const State = preload("res://src/game_state.gd")
var failures: Array=[]
func check(ok: bool, message: String):
	if not ok:
		failures.append(message)
		push_error(message)
func _initialize():run.call_deferred()
func run():
	var directory="user://completed-flow-"+str(Time.get_ticks_usec())
	DirAccess.make_dir_recursive_absolute(directory)
	var game=load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	var state=State.new()
	state.load_custom_content()
	state.save_path=directory+"/save.json"
	state.tools_unlocked=true
	game.state=state
	game.refresh_catalog()
	root.size=Vector2i(1280,800)
	await process_frame
	await process_frame
	game.navigate("developer")
	var start=Time.get_ticks_usec()
	game.unlock_everything()
	var elapsed=(Time.get_ticks_usec()-start)/1000.0
	print("UNLOCK BUTTON: ",elapsed," ms")
	check(state.catalog.keys().all(func(id):return id in state.unlocked) and game.progress_bar.value==state.catalog.size(),"Unlock-all grants every element and updates progress immediately")
	check(not game.catalog_pending.is_empty() and game.catalog_tiles.size()<state.catalog.size(),"Bulk unlock schedules tiles instead of loading every icon synchronously")
	check(elapsed<250,"Unlock-all must not block for seconds")
	game.current_filter="Sun"
	game.refresh_catalog()
	for frame in 20:await process_frame
	check(game.catalog_tiles.has("custom_sun") and game.grid.get_children().all(func(tile):return "sun" in state.title(tile.get_meta("element")).to_lower()),"Search cancels obsolete queued tiles and presents matching elements")
	game.current_filter=""
	game.refresh_catalog()
	for frame in 400:
		if game.catalog_pending.is_empty() and game.catalog_resource_jobs.is_empty():break
		await process_frame
	check(game.catalog_pending.is_empty() and game.catalog_resource_jobs.is_empty() and game.catalog_tiles.size()==state.catalog.size(),"All queued tiles finish without a full synchronous rebuild")
	var completed=state.completed_elements()
	var expected=state.sorted_elements().filter(func(id):return not completed.has(id))
	check(game.grid.get_children().map(func(tile):return tile.get_meta("element"))==expected,"Incremental loading retains the selected collection order")
	var export_button=game.developer_tiles.get_node("ExportContentButton")
	var peer=game.developer_tiles.get_child(0)
	check(export_button.get_theme_color("font_color")==peer.get_theme_color("font_color") and export_button.get_theme_stylebox("normal").border_color==peer.get_theme_stylebox("normal").border_color,"Export matches the other developer buttons")
	state.language="pl"
	check(state.ui_text("export_content")=="Eksportuj przepisy i elementy","Export label follows the requested wording")
	check(state.ui_text("solar_system_reward_hint")=="Po ukończeniu wyzwania czarna dziura otrzyma specjalną umiejętność.","Solar System hint reveals no ability details")
	game.challenge_ui.active_id="solar_system"
	game.challenge_ui.show_detail()
	for frame in 8:await process_frame
	check(game.challenge_ui.detail_scroll.scroll_vertical==0 and root.gui_get_focus_owner()!=game.challenge_ui.picker_search,"Opening a challenge starts at the top without the search scrolling it down")
	game.challenge_ui.detail_scroll.scroll_vertical=180
	game.challenge_ui.show_detail()
	for frame in 8:await process_frame
	check(game.challenge_ui.detail_scroll.scroll_vertical==0,"Reopening a previously scrolled challenge returns to the top")
	var key=InputEventKey.new()
	key.pressed=true
	key.unicode=ord("s")
	key.keycode=KEY_S
	game._input(key)
	check(root.gui_get_focus_owner()==game.challenge_ui.picker_search,"Typing still focuses the challenge search without clicking")
	state.completed_challenges=["world_regions"]
	state.achievements=["nether_portal"]
	game.challenge_ui.show_page()
	var last=game.challenge_ui.entries.get_child(-1)
	var frame_style=last.get_child(0).get_theme_stylebox("panel")
	check(last.get_meta("challenge_id")=="world_regions" and frame_style.border_color==Color.BLACK and frame_style.border_width_left==4 and last.find_child("ChallengeIcon",true,false).material!=null,"Completed challenges move below unfinished challenges with grayscale icons and thick black borders")
	game.achievement_ui.show_page()
	last=game.achievement_ui.entries.get_child(-1)
	frame_style=last.get_theme_stylebox("panel")
	check(last.get_meta("achievement_id")=="nether_portal" and frame_style.border_color==Color.BLACK and frame_style.border_width_left==4 and last.get_child(0).get_child(0).material!=null,"Completed achievements move below unfinished achievements with grayscale icons and thick black borders")
	game.queue_free()
	await process_frame
	for name in DirAccess.get_files_at(directory):DirAccess.remove_absolute(directory.path_join(name))
	DirAccess.remove_absolute(directory)
	print("COMPLETED STYLE AND UNLOCK FLOW TESTS: ","PASS" if failures.is_empty() else "FAIL")
	quit(0 if failures.is_empty() else 1)
