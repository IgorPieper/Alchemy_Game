extends SceneTree

const State = preload("res://src/game_state.gd")
var failures: Array[String] = []

func check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
		push_error(message)

func _init() -> void:
	var current = State.new()
	current.load_custom_content()
	check(not current.catalog.has("rainwater"), "The shared game must retain the developer's rainwater deletion")
	check(current.results("rain", "water").is_empty() and current.results("terrarium", "water").is_empty(), "Both deleted recipes must stay removed for everyone")
	var directory = "user://shared-test-" + str(Time.get_ticks_usec())
	DirAccess.make_dir_recursive_absolute(directory)
	var shared = directory + "/shared.json"
	var local = directory + "/local.json"
	var author = State.new()
	author.content_path = shared
	author.save_path = directory + "/progress.json"
	author.tools_unlocked = true
	var item = author.create_item("Shared item", "Wspólny przedmiot", "water").id
	var category = author.create_category("Shared category", "Wspólna kategoria", [item], item).id
	check(author.create_recipe(category, "fire", ["glass"]).ok, "Shared items, categories and recipes must be writable")
	var player = State.new()
	player.content_path = local
	player.user_content_path = local
	player.bundled_content_path = shared
	player.save_path = directory + "/player-progress.json"
	player.load_custom_content()
	check(player.catalog.has(item) and player.results(item, "fire") == ["glass"], "A fresh install must receive all authored content")
	player.tools_unlocked = true
	check(player.create_recipe("fire", "fire", [item]).ok, "Device edits must save against the current shared revision")
	var restored = State.new()
	restored.content_path = local
	restored.user_content_path = local
	restored.bundled_content_path = shared
	restored.load_custom_content()
	check(restored.results("fire", "fire") == [item], "Device edits must survive restarting the same build")
	check(author.delete_recipe(author.preview_recipe_deletion(category, "fire")).ok, "Author must be able to remove shared content")
	restored.load_custom_content()
	check(not restored.catalog.has(item) and restored.results("fire", "fire").is_empty(), "A changed shared revision must replace stale device overrides")
	for file in DirAccess.get_files_at(directory):
		DirAccess.remove_absolute(directory.path_join(file))
	DirAccess.remove_absolute(directory)
	print("SHARED CONTENT TESTS: ", "PASS" if failures.is_empty() else "FAIL", " — project deletions, new installs, additions, revision upgrades")
	quit(0 if failures.is_empty() else 1)
