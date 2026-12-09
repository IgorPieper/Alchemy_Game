extends RefCounted
## Pure recipe and progression model shared by desktop and mobile.

const STARTERS = ["water", "fire", "dirt", "wind"]
const SHARED_CONTENT_PATH = "res://data/development_content.json"
const USER_CONTENT_PATH = "user://custom_content.json"
const SAVE_PATH = "user://progress.json"
const POLISH_ORDER = {"ą": "a{", "ć": "c{", "ę": "e{", "ł": "l{", "ń": "n{", "ó": "o{", "ś": "s{", "ź": "z{", "ż": "z|"}
var catalog: Dictionary = {}
var recipes: Array = []
var recipe_index: Dictionary = {}
var categories: Dictionary = {}
var category_recipes: Array = []
var unlocked: Array = STARTERS.duplicate()
var discoveries: Array = []
var achievements: Array = []
var achievement_definitions: Array = []
var storage_ok := true
var save_path := SAVE_PATH
var sort_mode := 0
var tools_unlocked := false
var language := "en"
var hints_enabled := true
var achievement_notifications_enabled := true
var achievements_enabled := true
var ui_strings: Dictionary = {}
var user_content_path := USER_CONTENT_PATH
var content_path := USER_CONTENT_PATH
var bundled_content_path := SHARED_CONTENT_PATH
var custom_items: Array = []
var custom_categories: Array = []
var custom_recipes: Array = []
var content_storage_ok := true
var content_load_failed := false
var base_catalog: Dictionary = {}
var base_categories: Dictionary = {}
var base_recipes: Array = []
var base_category_recipes: Array = []
var custom_recipe_index: Dictionary = {}
var custom_rules: Array = []
var removed_recipe_keys: Array = []
var removed_pairs: Array = []
var removed_items: Array = []
var removed_categories: Array = []

func ui_text(key: String) -> String:
	return ui_strings.get(language, {}).get(key, ui_strings.get("en", {}).get(key, key))

func set_language(locale: String) -> void:
	if locale in ["en", "pl"]:
		language = locale
		save_progress()

func name_sort_key(id: String) -> String:
	var key = title(id).to_lower()
	for letter in POLISH_ORDER:
		key = key.replace(letter, POLISH_ORDER[letter])
	return key

func sorted_elements() -> Array:
	var ids = unlocked.duplicate()
	match sort_mode:
		0, 1:
			ids.sort_custom(func(a, b): return name_sort_key(a).naturalnocasecmp_to(name_sort_key(b)) < 0)
			if sort_mode == 1:
				ids.reverse()
		2:
			ids.reverse()
	return ids

func set_sort_mode(mode: int) -> void:
	if mode in [0, 1, 2, 3]:
		sort_mode = mode
		save_progress()

func enter_code(code: String) -> bool:
	if code.strip_edges() != "Igor Pieper":
		return false
	tools_unlocked = true
	save_progress()
	return true

func unlock_all() -> void:
	if not tools_unlocked:
		return
	var ids = catalog.keys()
	ids.sort_custom(func(a, b): return name_sort_key(a).naturalnocasecmp_to(name_sort_key(b)) < 0)
	for id in ids:
		if id not in unlocked:
			unlocked.append(id)
	save_progress()

func all_recipe_rows() -> Array:
	var rows: Array = []
	for recipe in recipes:
		var output = recipe.result if recipe.result is Array else [recipe.result]
		for id in output:
			rows.append({"result": id, "a": recipe.element1, "b": recipe.element2, "outputs": output, "excluded1": recipe.get("excluded1", []).duplicate(), "excluded2": recipe.get("excluded2", []).duplicate()})
	rows.sort_custom(func(a, b):
		var order = name_sort_key(a.result).naturalnocasecmp_to(name_sort_key(b.result))
		return order < 0 if order != 0 else pair_key(a.a, a.b) < pair_key(b.a, b.b)
	)
	return rows

func is_category(id: String) -> bool:
	return id.begins_with("category:") and categories.has(id.trim_prefix("category:"))

func ingredient_members(id: String) -> Array:
	if is_category(id):
		return categories[id.trim_prefix("category:")].members.duplicate()
	return [id] if catalog.has(id) else []

func ingredient_matches(required: String, actual: String) -> bool:
	return actual in ingredient_members(required)

func recipe_members(recipe: Dictionary, slot: int) -> Array:
	var id: String = recipe["element" + str(slot)]
	var excluded: Array = recipe.get("excluded" + str(slot), [])
	return ingredient_members(id).filter(func(member): return member not in excluded)

func recipe_matches(recipe: Dictionary, a: String, b: String) -> bool:
	var first = recipe_members(recipe, 1)
	var second = recipe_members(recipe, 2)
	return (a in first and b in second) or (b in first and a in second)

func recipe_pairs(recipe: Dictionary) -> Dictionary:
	var pairs: Dictionary = {}
	for a in recipe_members(recipe, 1):
		for b in recipe_members(recipe, 2):
			pairs[pair_key(a, b)] = [a, b]
	return pairs

func same_outputs(first: Variant, second: Variant) -> bool:
	var a: Array = first.duplicate() if first is Array else [first]
	var b: Array = second.duplicate() if second is Array else [second]
	a.sort()
	b.sort()
	return a == b

func recipe_conflicts(candidate: Dictionary, ignore_key := "") -> Array:
	var key = pair_key(candidate.element1, candidate.element2)
	if key == ignore_key:
		return []
	return recipes.filter(func(rule): return pair_key(rule.element1, rule.element2) == key and (candidate.result.is_empty() or not same_outputs(rule.result, candidate.result)))

func make_recipe(a: String, b: String, outputs: Array, excluded1: Array = [], excluded2: Array = []) -> Dictionary:
	var rule = {"element1": a, "element2": b, "result": []}
	for id in outputs:
		if id not in rule.result:
			rule.result.append(id)
	for slot in [1, 2]:
		var excluded: Array = excluded1 if slot == 1 else excluded2
		var members = ingredient_members(a if slot == 1 else b)
		var kept: Array = []
		for id in excluded:
			if id in members and id not in kept:
				kept.append(id)
		if not kept.is_empty():
			rule["excluded" + str(slot)] = kept
	return rule

func category_ids() -> Array:
	var ids: Array = []
	for id in categories:
		ids.append("category:" + id)
	ids.sort_custom(func(a, b): return name_sort_key(a).naturalnocasecmp_to(name_sort_key(b)) < 0)
	return ids

func _init() -> void:
	achievement_definitions = JSON.parse_string(FileAccess.get_file_as_string("res://data/achievements.json"))
	# Source runs and the local Windows build edit the authoritative project file.
	if OS.has_feature("editor"):
		content_path = SHARED_CONTENT_PATH
	else:
		var project_root = OS.get_executable_path().get_base_dir().path_join("../..").simplify_path()
		if FileAccess.file_exists(project_root.path_join("project.godot")) and FileAccess.file_exists(project_root.path_join("data/development_content.json")):
			content_path = project_root.path_join("data/development_content.json")
	ui_strings = JSON.parse_string(FileAccess.get_file_as_string("res://data/ui_text.json"))
	var entries = JSON.parse_string(FileAccess.get_file_as_string("res://data/elements.json"))
	for entry in entries:
		catalog[entry.id] = entry
	var groups = JSON.parse_string(FileAccess.get_file_as_string("res://data/categories.json"))
	for group in groups:
		categories[group.id] = group
	base_catalog = catalog.duplicate(true)
	base_categories = categories.duplicate(true)
	base_category_recipes = JSON.parse_string(FileAccess.get_file_as_string("res://data/category_recipes.json"))
	base_recipes = JSON.parse_string(FileAccess.get_file_as_string("res://data/combinations.json"))
	rebuild_content()

func rebuild_content() -> void:
	catalog = base_catalog.duplicate(true)
	categories = base_categories.duplicate(true)
	for item in custom_items:
		catalog[item.id] = item.duplicate(true)
	for id in removed_items:
		catalog.erase(id)
	for category in custom_categories:
		categories[category.id] = category.duplicate(true)
	for id in categories.keys():
		var group: Dictionary = categories[id]
		group.members = group.members.filter(func(member): return catalog.has(member))
		if id in removed_categories or group.members.is_empty():
			categories.erase(id)
		elif not catalog.has(group.icon):
			group.icon = group.members[0]
	category_recipes.clear()
	custom_recipe_index.clear()
	recipe_index.clear()
	recipes.clear()
	var newest = custom_recipes.filter(valid_active_recipe)
	newest.reverse()
	custom_rules = newest
	for recipe in newest:
		if is_category(recipe.element1) or is_category(recipe.element2):
			category_recipes.append(recipe)
		else:
			custom_recipe_index[pair_key(recipe.element1, recipe.element2)] = recipe.result
	category_recipes.append_array(base_category_recipes.filter(valid_active_recipe))
	for recipe in base_recipes:
		if valid_active_recipe(recipe):
			recipe_index[pair_key(recipe.element1, recipe.element2)] = recipe.result
	var candidates = newest + base_category_recipes.filter(valid_active_recipe) + base_recipes.filter(valid_active_recipe)
	var shown: Dictionary = {}
	for recipe in candidates:
		var key = pair_key(recipe.element1, recipe.element2)
		if shown.has(key):
			continue
		if not recipe_members(recipe, 1).any(func(a): return recipe_members(recipe, 2).any(func(b): return winning_recipe_key(a, b) == key)):
			continue
		shown[key] = true
		recipes.append(recipe)

func pair_key(a: String, b: String) -> String:
	var pair = [a, b]
	pair.sort()
	return "|".join(pair)

func matching_recipe(a: String, b: String) -> Dictionary:
	if not catalog.has(a) or not catalog.has(b) or pair_key(a, b) in removed_pairs:
		return {}
	# Concrete pairs always win, even when a category rule was saved later.
	for rule in custom_rules:
		if not is_category(rule.element1) and not is_category(rule.element2) and recipe_matches(rule, a, b):
			return rule
	if recipe_index.has(pair_key(a, b)):
		return {"element1": a, "element2": b, "result": recipe_index[pair_key(a, b)]}
	# One category is more specific than two. Within a tier, custom rules are
	# ordered newest first, followed by built-in rules in their file order.
	for category_count in [1, 2]:
		for rule in category_recipes:
			var count = int(is_category(rule.element1)) + int(is_category(rule.element2))
			if count == category_count and recipe_matches(rule, a, b):
				return rule
	return {}

func results(a: String, b: String) -> Array:
	var recipe = matching_recipe(a, b)
	if recipe.is_empty():
		return []
	return recipe.result.duplicate() if recipe.result is Array else [recipe.result]

func valid_active_recipe(recipe: Dictionary) -> bool:
	if pair_key(recipe.element1, recipe.element2) in removed_recipe_keys:
		return false
	var output = recipe.result if recipe.result is Array else [recipe.result]
	return not recipe_members(recipe, 1).is_empty() and not recipe_members(recipe, 2).is_empty() and output.all(func(id): return catalog.has(id))

func combine(a: String, b: String) -> Dictionary:
	var output = results(a, b)
	var awards: Array = []
	if achievements_enabled and catalog.has(a) and catalog.has(b):
		for achievement in achievement_definitions:
			if achievement.id not in achievements and achievement.pairs.any(func(pair): return recipe_matches({"element1": pair[0], "element2": pair[1]}, a, b)):
				achievements.append(achievement.id)
				awards.append(achievement.id)
	var learned_recipe := false
	if not output.is_empty():
		var rule_key = winning_recipe_key(a, b)
		learned_recipe = not discoveries.any(func(entry): return winning_recipe_key(entry.a, entry.b) == rule_key)
	var fresh: Array = []
	for id in output:
		if id not in unlocked:
			unlocked.append(id)
			fresh.append(id)
	if not output.is_empty():
		var key = pair_key(a, b)
		if not discoveries.any(func(d): return pair_key(d.a, d.b) == key):
			discoveries.append({"a": a, "b": b, "results": output})
	if not output.is_empty() or not awards.is_empty():
		save_progress()
	return {"results": output, "new": fresh, "achievements": awards, "new_recipe": learned_recipe}

func completed_elements() -> Dictionary:
	var complete: Dictionary = {}
	for id in unlocked:
		if catalog.has(id):
			complete[id] = true
	var used: Dictionary = {}
	for entry in discoveries:
		used[pair_key(entry.a, entry.b)] = entry.results
	var checked: Dictionary = {}
	for rule in recipes:
		var pairs = recipe_pairs(rule)
		for key in pairs:
			if checked.has(key):
				continue
			checked[key] = true
			var pair: Array = pairs[key]
			if not complete.has(pair[0]) and not complete.has(pair[1]):
				continue
			var output = results(pair[0], pair[1])
			if output.is_empty():
				continue
			if not used.has(key) or output.any(func(id): return id not in unlocked):
				complete.erase(pair[0])
				complete.erase(pair[1])
	return complete

func available_discoveries(limit := 3) -> Array:
	var suggestions: Array = []
	for row in all_recipe_rows():
		if row.result in unlocked or row.result in suggestions:
			continue
		var first = ingredient_members(row.a).filter(func(id): return id in unlocked and id not in row.excluded1)
		var second = ingredient_members(row.b).filter(func(id): return id in unlocked and id not in row.excluded2)
		if first.any(func(a): return second.any(func(b): return row.result in results(a, b))):
			suggestions.append(row.result)
			if suggestions.size() >= limit:
				break
	return suggestions

func title(id: String) -> String:
	if is_category(id):
		return categories[id.trim_prefix("category:")].get("name" if language == "pl" else "name_en", id)
	return catalog.get(id, {}).get("name" if language == "pl" else "name_en", id)

func save_progress() -> bool:
	var file = FileAccess.open(save_path + ".tmp", FileAccess.WRITE)
	if file == null:
		storage_ok = false
		return false
	file.store_string(JSON.stringify({"version": 1, "unlocked": unlocked, "discoveries": discoveries, "achievements": achievements, "sort_mode": sort_mode, "tools_unlocked": tools_unlocked, "language": language, "preferences": {"hints_enabled": hints_enabled, "achievement_notifications_enabled": achievement_notifications_enabled, "achievements_enabled": achievements_enabled}}))
	file.flush()
	var written = file.get_error() == OK
	file.close()
	if not written:
		storage_ok = false
		DirAccess.remove_absolute(save_path + ".tmp")
		return false
	storage_ok = DirAccess.rename_absolute(save_path + ".tmp", save_path) == OK
	return storage_ok

func load_progress() -> void:
	if not FileAccess.file_exists(save_path):
		return
	var data = JSON.parse_string(FileAccess.get_file_as_string(save_path))
	if not data is Dictionary or data.get("version") != 1:
		return
	var preferences = data.get("preferences", {})
	if preferences is Dictionary:
		for key in ["hints_enabled", "achievement_notifications_enabled", "achievements_enabled"]:
			if preferences.get(key) is bool:
				set(key, preferences[key])
	var saved_sort = data.get("sort_mode", 0)
	if saved_sort is float or saved_sort is int:
		var mode = int(saved_sort)
		if mode in [0, 1, 2, 3] and saved_sort == mode:
			sort_mode = mode
	tools_unlocked = data.get("tools_unlocked", false) == true
	if data.get("language", "en") in ["en", "pl"]:
		language = data.get("language", "en")
	var awards = data.get("achievements", [])
	if awards is Array:
		for id in awards:
			if id is String and id not in achievements and achievement_definitions.any(func(entry): return entry.id == id):
				achievements.append(id)
	var saved = data.get("unlocked", [])
	if saved is Array:
		for id in saved:
			if id is String and catalog.has(id) and id not in unlocked:
				unlocked.append(id)
	var history = data.get("discoveries", [])
	if history is Array:
		for entry in history:
			if entry is Dictionary and entry.get("a") is String and entry.get("b") is String:
				var output = results(entry.a, entry.b)
				if not output.is_empty():
					discoveries.append({"a": entry.a, "b": entry.b, "results": output})

func set_preference(key: String, enabled: bool) -> bool:
	if key not in ["hints_enabled", "achievement_notifications_enabled", "achievements_enabled"]:
		return false
	var previous = get(key)
	set(key, enabled)
	if not save_progress():
		set(key, previous)
		return false
	return true

func has_progress() -> bool:
	return unlocked.any(func(id): return id not in STARTERS) or not discoveries.is_empty() or not achievements.is_empty()

func export_progress(path: String) -> bool:
	if ProjectSettings.globalize_path(path).simplify_path() == ProjectSettings.globalize_path(save_path).simplify_path():
		return false
	var destination = path if path.begins_with("content://") else path + ".tmp"
	var file = FileAccess.open(destination, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify({"format": "alchemy-progress", "version": 1, "unlocked": unlocked, "discoveries": discoveries, "achievements": achievements}, "  "))
	file.flush()
	var written = file.get_error() == OK
	file.close()
	if not written:
		if destination != path:
			DirAccess.remove_absolute(destination)
		return false
	return destination == path or DirAccess.rename_absolute(destination, path) == OK

func read_progress_import(path: String) -> Dictionary:
	var file = FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() > 8 * 1024 * 1024:
		return content_error("import_invalid")
	var text = file.get_as_text()
	file.close()
	var parser = JSON.new()
	if parser.parse(text) != OK:
		return content_error("import_invalid")
	return validate_progress_import(parser.data)

func validate_progress_import(data: Variant) -> Dictionary:
	if not data is Dictionary or data.get("version") != 1 or data.get("format", "alchemy-progress") != "alchemy-progress":
		return content_error("import_invalid")
	if not data.get("unlocked") is Array or not data.get("discoveries", []) is Array or not data.get("achievements", []) is Array:
		return content_error("import_invalid")
	if data.unlocked.any(func(value): return not value is String) or data.get("achievements", []).any(func(value): return not value is String):
		return content_error("import_invalid")
	var found: Array = STARTERS.duplicate()
	for id in data.unlocked:
		if catalog.has(id) and id not in found:
			found.append(id)
	var awards: Array = []
	for id in data.get("achievements", []):
		if id not in awards and achievement_definitions.any(func(entry): return entry.id == id):
			awards.append(id)
	var history: Array = []
	var seen: Dictionary = {}
	for entry in data.get("discoveries", []):
		if not entry is Dictionary or not entry.get("a") is String or not entry.get("b") is String:
			return content_error("import_invalid")
		var output = results(entry.a, entry.b)
		var key = pair_key(entry.a, entry.b)
		if entry.a in found and entry.b in found and not output.is_empty() and output.all(func(id): return id in found) and not seen.has(key):
			history.append({"a": entry.a, "b": entry.b, "results": output})
			seen[key] = true
	return {"ok": true, "data": {"version": 1, "unlocked": found, "discoveries": history, "achievements": awards}}

func import_progress(data: Dictionary) -> Dictionary:
	var checked = validate_progress_import(data)
	if not checked.ok:
		return checked
	var previous = {"unlocked": unlocked.duplicate(), "discoveries": discoveries.duplicate(true), "achievements": achievements.duplicate()}
	unlocked = checked.data.unlocked
	discoveries = checked.data.discoveries
	achievements = checked.data.achievements
	if not save_progress():
		for key in previous:
			set(key, previous[key])
		return content_error("import_failed")
	return {"ok": true}

func reset_progress() -> void:
	unlocked = STARTERS.duplicate()
	discoveries.clear()
	achievements.clear()
	tools_unlocked = false
	save_progress()

func valid_content_name(value: String) -> bool:
	return not value.strip_edges().is_empty() and value.strip_edges().length() <= 80

func new_content_id(name_en: String, existing: Dictionary) -> String:
	var slug := ""
	for character in name_en.to_lower():
		slug += character if (character >= "a" and character <= "z") or (character >= "0" and character <= "9") else "_"
	while "__" in slug:
		slug = slug.replace("__", "_")
	var base = "custom_" + slug.strip_edges().left(48)
	var id = base
	var number := 2
	while existing.has(id):
		id = base + "_" + str(number)
		number += 1
	return id

func content_error(key: String) -> Dictionary:
	return {"ok": false, "error": key}

func resolved_content_texture(path: String) -> String:
	if path.begins_with("res://data/custom_icons/") and content_path.is_absolute_path() and not content_path.begins_with("res://") and not content_path.begins_with("user://"):
		return content_path.get_base_dir().path_join("custom_icons").path_join(path.get_file())
	return path

func content_texture_exists(path: String) -> bool:
	path = resolved_content_texture(path)
	return FileAccess.file_exists(path) or (path.begins_with("res://") and ResourceLoader.exists(path))

func read_custom_image(path: String) -> Image:
	path = resolved_content_texture(path)
	if not FileAccess.file_exists(path) and path.begins_with("res://") and ResourceLoader.exists(path):
		var resource = load(path)
		return resource.get_image() if resource is Texture2D else null
	# Android's system picker returns a content URI, often without an extension.
	# Read through FileAccess and recognize the actual image bytes on both platforms.
	var file = FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() > 64 * 1024 * 1024:
		return null
	var bytes = file.get_buffer(file.get_length())
	file.close()
	var image = Image.new()
	var error = ERR_FILE_UNRECOGNIZED
	if bytes.size() >= 8 and bytes.slice(0, 8) == PackedByteArray([137, 80, 78, 71, 13, 10, 26, 10]):
		error = image.load_png_from_buffer(bytes)
	elif bytes.size() >= 3 and bytes[0] == 255 and bytes[1] == 216 and bytes[2] == 255:
		error = image.load_jpg_from_buffer(bytes)
	elif bytes.size() >= 12 and bytes.slice(0, 4).get_string_from_ascii() == "RIFF" and bytes.slice(8, 12).get_string_from_ascii() == "WEBP":
		error = image.load_webp_from_buffer(bytes)
	return image if error == OK and not image.is_empty() else null

func save_custom_content() -> bool:
	var file = FileAccess.open(content_path + ".tmp", FileAccess.WRITE)
	if file == null:
		content_storage_ok = false
		return false
	file.store_string(JSON.stringify(content_document()))
	file.close()
	content_storage_ok = DirAccess.rename_absolute(content_path + ".tmp", content_path) == OK
	return content_storage_ok

func load_custom_content() -> void:
	var load_path = content_path
	if content_path == user_content_path and FileAccess.file_exists(bundled_content_path):
		var local = JSON.parse_string(FileAccess.get_file_as_string(content_path)) if FileAccess.file_exists(content_path) else null
		if not local is Dictionary or local.get("base_revision", "") != bundled_content_revision():
			load_path = bundled_content_path
	if not FileAccess.file_exists(load_path):
		return
	var parser = JSON.new()
	if parser.parse(FileAccess.get_file_as_string(load_path)) != OK:
		content_load_failed = true
		return
	var data = parser.data
	if not data is Dictionary or data.get("version") != 1 or not data.get("items", []) is Array or not data.get("categories", []) is Array or not data.get("recipes", []) is Array:
		content_load_failed = true
		return
	content_load_failed = false
	custom_items.clear()
	custom_categories.clear()
	custom_recipes.clear()
	removed_recipe_keys.clear()
	removed_pairs.clear()
	removed_items.clear()
	removed_categories.clear()
	rebuild_content()
	for item in data.get("items", []):
		if not item is Dictionary or not item.get("id") is String or not item.get("name") is String or not item.get("name_en") is String or not item.get("texture") is String:
			continue
		if not item.id.begins_with("custom_") or catalog.has(item.id) or not valid_content_name(item.name) or not valid_content_name(item.name_en):
			continue
		var known_texture = base_catalog.values().any(func(entry): return entry.texture == item.texture)
		if not known_texture and not (item.texture.get_extension().to_lower() == "png" and (item.texture.begins_with("user://") or item.texture.begins_with("res://data/custom_icons/") or item.texture.begins_with(content_path.get_base_dir().path_join("custom_icons") + "/")) and content_texture_exists(item.texture)):
			continue
		custom_items.append({"id": item.id, "name": item.name, "name_en": item.name_en, "texture": item.texture, "starter": false})
		rebuild_content()
	for group in data.get("categories", []):
		if not group is Dictionary or not group.get("id") is String or not group.get("name") is String or not group.get("name_en") is String or not group.get("icon") is String or not group.get("members") is Array:
			continue
		if (not group.id.begins_with("custom_") and not base_categories.has(group.id)) or custom_categories.any(func(entry): return entry.id == group.id) or not valid_content_name(group.name) or not valid_content_name(group.name_en) or not catalog.has(group.icon):
			continue
		var members: Array = []
		for id in group.members:
			if id is String and catalog.has(id) and id not in members:
				members.append(id)
		if members.is_empty():
			continue
		custom_categories.append({"id": group.id, "name": group.name, "name_en": group.name_en, "icon": group.icon, "members": members})
		rebuild_content()
	for recipe in data.get("recipes", []):
		if not recipe is Dictionary or not recipe.get("element1") is String or not recipe.get("element2") is String:
			continue
		var output = recipe.get("result", [])
		output = [output] if output is String else output
		if not output is Array or output.is_empty() or output.any(func(id): return not id is String or not catalog.has(id)) or ingredient_members(recipe.element1).is_empty() or ingredient_members(recipe.element2).is_empty():
			continue
		if not recipe.get("excluded1", []) is Array or not recipe.get("excluded2", []) is Array:
			continue
		custom_recipes.append(make_recipe(recipe.element1, recipe.element2, output, recipe.get("excluded1", []), recipe.get("excluded2", [])))
	for property in ["removed_recipe_keys", "removed_pairs", "removed_items", "removed_categories"]:
		var values = data.get(property, [])
		if values is Array:
			set(property, values.filter(func(value): return value is String))
	rebuild_content()

func create_item(name_en: String, name_pl: String, icon_source: String) -> Dictionary:
	if not tools_unlocked:
		return content_error("editor_locked")
	if content_load_failed:
		return content_error("editor_load_error")
	if not valid_content_name(name_en) or (not name_pl.strip_edges().is_empty() and not valid_content_name(name_pl)):
		return content_error("editor_names_required")
	if name_pl.strip_edges().is_empty():
		name_pl = name_en.strip_edges()
	if icon_source.strip_edges().is_empty():
		return content_error("editor_image_error")
	var reserved = base_catalog.duplicate()
	for item in custom_items:
		reserved[item.id] = true
	var id = new_content_id(name_en, reserved)
	var path := ""
	var imported := false
	if catalog.has(icon_source):
		path = catalog[icon_source].texture
	else:
		var image = read_custom_image(icon_source)
		if image == null or image.is_empty():
			return content_error("editor_image_error")
		if maxi(image.get_width(), image.get_height()) > 2048:
			var ratio = 2048.0 / maxi(image.get_width(), image.get_height())
			image.resize(maxi(1, int(image.get_width() * ratio)), maxi(1, int(image.get_height() * ratio)), Image.INTERPOLATE_LANCZOS)
		var directory = content_path.get_base_dir().path_join("custom_icons")
		if content_path != user_content_path and content_path.get_file() == "development_content.json":
			directory = SHARED_CONTENT_PATH.get_base_dir().path_join("custom_icons") if OS.has_feature("editor") else content_path.get_base_dir().path_join("custom_icons")
		if DirAccess.make_dir_recursive_absolute(directory) != OK:
			return content_error("editor_save_error")
		path = directory.path_join(id + ".png")
		if image.save_png(path) != OK:
			return content_error("editor_save_error")
		imported = true
		if content_path.get_file() == "development_content.json":
			path = "res://data/custom_icons/" + id + ".png"
	custom_items.append({"id": id, "name": name_pl.strip_edges(), "name_en": name_en.strip_edges(), "texture": path, "starter": false})
	if not save_custom_content():
		custom_items.pop_back()
		if imported:
			DirAccess.remove_absolute(resolved_content_texture(path))
		return content_error("editor_save_error")
	rebuild_content()
	save_progress()
	return {"ok": true, "id": id}

func create_category(name_en: String, name_pl: String, members: Array, icon_id: String) -> Dictionary:
	if not tools_unlocked:
		return content_error("editor_locked")
	if content_load_failed:
		return content_error("editor_load_error")
	if not valid_content_name(name_en) or not valid_content_name(name_pl):
		return content_error("editor_names_required")
	if members.is_empty() or not catalog.has(icon_id) or members.any(func(id): return not id is String or not catalog.has(id)):
		return content_error("editor_members_required")
	var unique: Array = []
	for member in members:
		if member not in unique:
			unique.append(member)
	var reserved = base_categories.duplicate()
	for group in custom_categories:
		reserved[group.id] = true
	var id = new_content_id(name_en, reserved)
	custom_categories.append({"id": id, "name": name_pl.strip_edges(), "name_en": name_en.strip_edges(), "icon": icon_id, "members": unique})
	if not save_custom_content():
		custom_categories.pop_back()
		return content_error("editor_save_error")
	rebuild_content()
	return {"ok": true, "id": "category:" + id}

func update_category(id: String, name_en: String, name_pl: String, members: Array, icon_id: String) -> Dictionary:
	if not tools_unlocked:
		return content_error("editor_locked")
	if content_load_failed:
		return content_error("editor_load_error")
	var key = id.trim_prefix("category:")
	if not categories.has(key):
		return content_error("editor_members_required")
	if not valid_content_name(name_en) or not valid_content_name(name_pl):
		return content_error("editor_names_required")
	if members.is_empty() or members.any(func(member): return not catalog.has(member)) or not catalog.has(icon_id):
		return content_error("editor_members_required")
	var unique: Array = []
	for member in members:
		if member not in unique:
			unique.append(member)
	var previous = {"custom_categories": custom_categories.duplicate(true), "custom_recipes": custom_recipes.duplicate(true), "removed_recipe_keys": removed_recipe_keys.duplicate()}
	custom_categories = custom_categories.filter(func(group): return group.id != key)
	custom_categories.append({"id": key, "name": name_pl.strip_edges(), "name_en": name_en.strip_edges(), "icon": icon_id if icon_id in unique else unique[0], "members": unique})
	normalize_redundant_recipes()
	if not save_custom_content():
		for property in previous:
			set(property, previous[property])
		rebuild_content()
		return content_error("editor_save_error")
	discoveries = discoveries.filter(func(entry): return not results(entry.a, entry.b).is_empty())
	for entry in discoveries:
		entry.results = results(entry.a, entry.b)
	save_progress()
	return {"ok": true, "id": "category:" + key}

func normalize_redundant_recipes() -> void:
	rebuild_content()
	var changed := true
	while changed:
		changed = false
		var candidates = custom_rules + base_category_recipes.filter(valid_active_recipe) + base_recipes.filter(valid_active_recipe)
		for rule in candidates:
			var key = pair_key(rule.element1, rule.element2)
			var covered = recipe_pairs(rule)
			if covered.is_empty():
				continue
			var rank = int(is_category(rule.element1)) + int(is_category(rule.element2))
			var has_general = candidates.any(func(other):
				var other_rank = int(is_category(other.element1)) + int(is_category(other.element2))
				return pair_key(other.element1, other.element2) != key and other_rank >= rank and same_outputs(other.result, rule.result) and covered.values().all(func(pair): return recipe_matches(other, pair[0], pair[1]))
			)
			if not has_general:
				continue
			var before: Dictionary = {}
			for concrete in covered:
				before[concrete] = results(covered[concrete][0], covered[concrete][1])
			removed_recipe_keys.append(key)
			rebuild_content()
			if covered.keys().all(func(concrete): return same_outputs(before[concrete], results(covered[concrete][0], covered[concrete][1]))):
				custom_recipes = custom_recipes.filter(func(entry): return pair_key(entry.element1, entry.element2) != key)
				rebuild_content()
				changed = true
				break
			removed_recipe_keys.erase(key)
			rebuild_content()

func store_recipe(rule: Dictionary, old_key := "") -> Dictionary:
	var snapshot = {"custom_recipes": custom_recipes.duplicate(true), "removed_recipe_keys": removed_recipe_keys.duplicate(), "removed_pairs": removed_pairs.duplicate()}
	var key = pair_key(rule.element1, rule.element2)
	if not old_key.is_empty() and old_key != key:
		var source = recipes.filter(func(entry): return pair_key(entry.element1, entry.element2) == old_key)
		if not source.is_empty():
			for concrete in recipe_pairs(source[0]):
				var pair = recipe_pairs(source[0])[concrete]
				if winning_recipe_key(pair[0], pair[1]) == old_key and concrete not in removed_pairs:
					removed_pairs.append(concrete)
		if old_key not in removed_recipe_keys:
			removed_recipe_keys.append(old_key)
	removed_recipe_keys.erase(key)
	for concrete in recipe_pairs(rule):
		removed_pairs.erase(concrete)
	custom_recipes = custom_recipes.filter(func(entry): return pair_key(entry.element1, entry.element2) not in [key, old_key])
	custom_recipes.append(rule)
	normalize_redundant_recipes()
	if not save_custom_content():
		for property in snapshot:
			set(property, snapshot[property])
		rebuild_content()
		return content_error("editor_save_error")
	discoveries = discoveries.filter(func(entry): return not results(entry.a, entry.b).is_empty())
	for entry in discoveries:
		entry.results = results(entry.a, entry.b)
	save_progress()
	return {"ok": true}

func create_recipe(a: String, b: String, outputs: Array, replace_existing := false, excluded1: Array = [], excluded2: Array = []) -> Dictionary:
	if not tools_unlocked:
		return content_error("editor_locked")
	if content_load_failed:
		return content_error("editor_load_error")
	var rule = make_recipe(a, b, outputs, excluded1, excluded2)
	if recipe_members(rule, 1).is_empty() or recipe_members(rule, 2).is_empty() or outputs.is_empty() or outputs.size() > 5 or outputs.any(func(id): return not id is String or not catalog.has(id)):
		return content_error("editor_recipe_required")
	if not replace_existing and not recipe_conflicts(rule).is_empty():
		return content_error("editor_recipe_conflict")
	return store_recipe(rule)

func bundled_content_revision() -> String:
	return FileAccess.get_file_as_string(bundled_content_path).sha256_text() if FileAccess.file_exists(bundled_content_path) else ""

func content_document() -> Dictionary:
	return {"base_revision": bundled_content_revision() if content_path == user_content_path else "","version": 1, "items": custom_items, "categories": custom_categories, "recipes": custom_recipes, "removed_recipe_keys": removed_recipe_keys, "removed_pairs": removed_pairs, "removed_items": removed_items, "removed_categories": removed_categories}

func producing_items() -> Dictionary:
	var produced: Dictionary = {}
	for recipe in recipes:
		var outputs = recipe.result if recipe.result is Array else [recipe.result]
		for id in outputs:
			produced[id] = true
	return produced

func referenced_items() -> Dictionary:
	var referenced: Dictionary = {}
	for recipe in recipes:
		var ids = ingredient_members(recipe.element1) + ingredient_members(recipe.element2)
		ids.append_array(recipe.result if recipe.result is Array else [recipe.result])
		for id in ids:
			referenced[id] = true
	return referenced

func winning_recipe_key(a: String, b: String) -> String:
	var rule = matching_recipe(a, b)
	return pair_key(rule.element1, rule.element2) if not rule.is_empty() else ""

func recipe_application_counts(a: String, b: String) -> Array:
	var pairs: Dictionary = {}
	var active := 0
	var key = pair_key(a, b)
	for first in ingredient_members(a):
		for second in ingredient_members(b):
			var concrete = pair_key(first, second)
			if pairs.has(concrete):
				continue
			pairs[concrete] = true
			if winning_recipe_key(first, second) == key:
				active += 1
	return [active, pairs.size()]

func referenced_categories() -> Dictionary:
	var used: Dictionary = {}
	for recipe in recipes:
		for ingredient in [recipe.element1, recipe.element2]:
			if is_category(ingredient):
				used[ingredient.trim_prefix("category:")] = true
	return used

func preview_recipe_deletion(a: String, b: String) -> Dictionary:
	if not tools_unlocked:
		return content_error("editor_locked")
	if content_load_failed:
		return content_error("editor_load_error")
	var key = pair_key(a, b)
	var matching = recipes.filter(func(recipe): return pair_key(recipe.element1, recipe.element2) == key)
	if matching.is_empty():
		return content_error("delete_recipe_changed")
	var simulated = get_script().new()
	simulated.base_catalog = base_catalog.duplicate(true)
	simulated.base_categories = base_categories.duplicate(true)
	simulated.base_recipes = base_recipes.duplicate(true)
	simulated.base_category_recipes = base_category_recipes.duplicate(true)
	for property in ["custom_items", "custom_categories", "custom_recipes", "removed_recipe_keys", "removed_pairs", "removed_items", "removed_categories"]:
		simulated.set(property, get(property).duplicate(true))
	simulated.removed_recipe_keys.append(key)
	# Block only concrete reactions currently supplied by this rule. Hidden older
	# definitions must not silently return; unrelated higher-priority rules survive.
	for concrete in recipe_pairs(matching[0]):
		var pair = recipe_pairs(matching[0])[concrete]
		if winning_recipe_key(pair[0], pair[1]) == key and concrete not in simulated.removed_pairs:
			simulated.removed_pairs.append(concrete)
	var referenced_before = referenced_items()
	var categories_before = referenced_categories()
	var deleted_items: Array = []
	var deleted_categories: Array = []
	while true:
		simulated.rebuild_content()
		var categories_after = simulated.referenced_categories()
		var category_changed := false
		for id in categories_before:
			if not categories_after.has(id) and id not in simulated.removed_categories:
				simulated.removed_categories.append(id)
				deleted_categories.append("category:" + id)
				category_changed = true
		if category_changed:
			simulated.rebuild_content()
		var referenced_after = simulated.referenced_items()
		var orphaned: Array = []
		for id in referenced_before:
			if id not in STARTERS and simulated.catalog.has(id) and not referenced_after.has(id):
				orphaned.append(id)
		for id in categories:
			if not simulated.categories.has(id) and id not in simulated.removed_categories:
				simulated.removed_categories.append(id)
				deleted_categories.append("category:" + id)
		if orphaned.is_empty():
			break
		simulated.removed_items.append_array(orphaned)
		deleted_items.append_array(orphaned)
	deleted_items.sort_custom(func(first, second): return name_sort_key(first).naturalnocasecmp_to(name_sort_key(second)) < 0)
	deleted_categories.sort_custom(func(first, second): return name_sort_key(first).naturalnocasecmp_to(name_sort_key(second)) < 0)
	var after_keys: Dictionary = {}
	for recipe in simulated.recipes:
		after_keys[pair_key(recipe.element1, recipe.element2)] = true
	var affected := 0
	for recipe in recipes:
		if not after_keys.has(pair_key(recipe.element1, recipe.element2)):
			affected += 1
	var output = matching[0].result
	return {"ok": true, "a": a, "b": b, "outputs": output if output is Array else [output], "items": deleted_items, "categories": deleted_categories, "recipe_count": affected, "signature": JSON.stringify(content_document()).sha256_text(), "changes": {"removed_recipe_keys": simulated.removed_recipe_keys, "removed_pairs": simulated.removed_pairs, "removed_items": simulated.removed_items, "removed_categories": simulated.removed_categories}}

func delete_recipe(plan: Dictionary) -> Dictionary:
	if not tools_unlocked:
		return content_error("editor_locked")
	if not plan.get("ok", false) or plan.get("signature", "") != JSON.stringify(content_document()).sha256_text():
		return content_error("delete_recipe_changed")
	var verified = preview_recipe_deletion(plan.a, plan.b)
	if not verified.ok:
		return verified
	var previous: Dictionary = {}
	for property in verified.changes:
		previous[property] = get(property).duplicate(true)
		set(property, verified.changes[property].duplicate(true))
	if not save_custom_content():
		for property in previous:
			set(property, previous[property])
		return content_error("editor_save_error")
	rebuild_content()
	unlocked = unlocked.filter(func(id): return catalog.has(id))
	discoveries = discoveries.filter(func(entry): return catalog.has(entry.a) and catalog.has(entry.b) and not results(entry.a, entry.b).is_empty())
	for entry in discoveries:
		entry.results = results(entry.a, entry.b)
	save_progress()
	return {"ok": true, "items": verified.items, "categories": verified.categories}

func update_recipe(old_a: String, old_b: String, a: String, b: String, outputs: Array, replace_existing := false, expected_outputs: Array = [], excluded1: Array = [], excluded2: Array = []) -> Dictionary:
	if not tools_unlocked:
		return content_error("editor_locked")
	if content_load_failed:
		return content_error("editor_load_error")
	var old_key = pair_key(old_a, old_b)
	var source = recipes.filter(func(recipe): return pair_key(recipe.element1, recipe.element2) == old_key)
	if source.is_empty():
		return content_error("delete_recipe_changed")
	var current_outputs = source[0].result if source[0].result is Array else [source[0].result]
	if not expected_outputs.is_empty() and not same_outputs(expected_outputs, current_outputs):
		return content_error("delete_recipe_changed")
	var rule = make_recipe(a, b, outputs, excluded1, excluded2)
	if recipe_members(rule, 1).is_empty() or recipe_members(rule, 2).is_empty() or outputs.is_empty() or outputs.size() > 5 or outputs.any(func(id): return not id is String or not catalog.has(id)):
		return content_error("editor_recipe_required")
	if not replace_existing and not recipe_conflicts(rule, old_key).is_empty():
		return content_error("editor_recipe_conflict")
	return store_recipe(rule, old_key)
