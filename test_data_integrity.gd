extends Node
## Data integrity smoke tests for FEAR AMONG US.
## Run with Ziva's run_tests tool: res://tests/test_data_integrity.gd

func test_five_levels_defined() -> void:
	assert(Database.LEVELS.size() == 5, "Expected 5 levels")

func test_five_characters_defined() -> void:
	assert(Database.CHARACTERS.size() == 5, "Expected 5 characters")

func test_every_level_has_scene_and_stars() -> void:
	for level in Database.LEVELS:
		assert(String(level["scene"]) != "", "Level missing scene path")
		assert(int(level["star_count"]) > 0, "Level missing star count")

func test_level_progression_chain() -> void:
	assert(Database.get_next_level_id("level_01_awakening") == "level_02_cafeteria")
	assert(Database.get_next_level_id("level_02_cafeteria") == "level_03_no_signal")
	assert(Database.get_next_level_id("level_03_no_signal") == "level_04_bounce_protocol")
	assert(Database.get_next_level_id("level_04_bounce_protocol") == "level_05_last_bounce")
	assert(Database.get_next_level_id("level_05_last_bounce") == "", "Final level should have no successor")

func test_level_data_is_buildable() -> void:
	for level in Database.LEVELS:
		var data := LevelData.get_level(String(level["id"]))
		assert(not data.is_empty(), "No layout data for %s" % level["id"])
		assert(data.has("platforms"), "Level needs platforms")
		assert(data.has("goals"), "Level needs a goal")
		assert(data.get("platforms", []).size() > 0, "Level needs at least one platform")

func test_custom_characters_have_slots() -> void:
	var custom_count := 0
	for id in Database.CHARACTERS:
		if Database.get_character(String(id)).get("custom", false):
			custom_count += 1
	assert(custom_count == 2, "Expected exactly two custom character slots")

func test_bounce_pads_sit_on_platforms() -> void:
	# A pad floating over a gap can never be reached by walking or falling.
	for level in Database.LEVELS:
		var data := LevelData.get_level(String(level["id"]))
		var platforms: Array = data.get("platforms", [])
		for pad in data.get("bounce_pads", []):
			var px: float = pad["pos"].x
			var on_platform := false
			for p in platforms:
				var c: Vector3 = p["pos"]
				var s: Vector3 = p["size"]
				if px >= c.x - s.x * 0.5 and px <= c.x + s.x * 0.5:
					on_platform = true
					break
			assert(on_platform, "%s: bounce pad at x=%.1f is not over any platform" % [level["id"], px])

func test_every_level_has_start_and_terminus() -> void:
	for level in Database.LEVELS:
		var id := String(level["id"])
		var data := LevelData.get_level(id)
		assert(data.has("player_start"), "%s needs a player_start" % id)
		var has_finish: bool = data.get("goals", []).size() > 0 or LevelData.get_bosses(id).size() > 0
		assert(has_finish, "%s needs a goal or a boss" % id)

func test_heavy_health_constant() -> void:
	assert(Game.MAX_HEALTH == 3, "Health system should be three hearts")

func test_every_jump_is_possible() -> void:
	# The parkour guarantee: no level may contain a required jump the player
	# physically cannot make.
	for level in Database.LEVELS:
		var data := LevelData.get_level(String(level["id"]))
		var problems: Array = Parkour.audit(data.get("platforms", []))
		assert(problems.is_empty(),
			"%s has %d unreachable jump(s): %s" % [level["id"], problems.size(), str(problems)])

func test_jump_clears_designed_step() -> void:
	assert(Parkour.max_jump_height() > Parkour.MAX_CLIMB + 0.3,
		"A full jump must clear the tallest designed step with headroom")
	assert(Parkour.reachable_gap(0.0) > 4.0,
		"A flat running jump must cover a useful distance")

func test_dimension_is_traversable() -> void:
	var data := LevelData.get_level("dimension_mascot")
	assert(not data.is_empty(), "The mascot dimension must have layout data")
	var problems: Array = Parkour.audit(data.get("platforms", []))
	assert(problems.is_empty(), "Mascot dimension has unreachable jumps: %s" % str(problems))
	assert(data.get("player_start", null) != null, "Dimension needs a player start")

func test_dimension_has_a_way_out() -> void:
	var portals := LevelData.get_portals("dimension_mascot")
	assert(portals.size() > 0, "The mascot dimension needs an exit portal")
	assert(String(portals[0].get("scene", "")) == "@origin",
		"The dimension's exit should return the player to where they came from")

func test_portals_point_at_real_scenes() -> void:
	var found := 0
	for level in Database.LEVELS:
		for portal in LevelData.get_portals(String(level["id"])):
			var target := String(portal.get("scene", ""))
			if target == "@origin":
				continue
			assert(FileAccess.file_exists(target), "Portal target does not exist: %s" % target)
			found += 1
	assert(found > 0, "At least one level should lead into another dimension")