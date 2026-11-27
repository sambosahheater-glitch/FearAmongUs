class_name AutoplayDriver
extends Node
## AutoplayDriver — a headless-ish end-to-end parkour probe.
##
## Drives the real player through a level with simple edge/step detection and
## reports how far it got. It exists to prove the levels are traversable in
## the actual running game, not just on paper. Run it via
## res://tests/autoplay_level1.tscn and read the printed VERDICT line.

@export var max_seconds := 45.0

var _player: Player
var _builder: LevelBuilder
var _time := 0.0
var _max_x := -999.0
var _stuck_time := 0.0
var _last_x := -999.0
var _jump_timer := 0.0
var _reported := false

func _ready() -> void:
	await get_tree().process_frame
	_player = get_tree().get_first_node_in_group("player") as Player
	_builder = get_tree().get_first_node_in_group("level_builder") as LevelBuilder
	print("AUTOPLAY: player=", _player != null, " builder=", _builder != null)

## Highest standable surface at world x, or -999 if there is nothing there.
func _ground_top(x: float) -> float:
	if _builder == null:
		return -999.0
	var best := -999.0
	for p in _builder.data.get("platforms", []):
		var c: Vector3 = p["pos"]
		var s: Vector3 = p["size"]
		if x >= c.x - s.x * 0.5 and x <= c.x + s.x * 0.5:
			best = maxf(best, c.y + s.y * 0.5)
	return best

func _physics_process(delta: float) -> void:
	if _player == null or _reported:
		return
	_time += delta
	var x: float = _player.global_position.x
	var y: float = _player.global_position.y
	_max_x = maxf(_max_x, x)

	# Stuck detector: no forward progress for a while means something blocked us.
	if absf(x - _last_x) < 0.15:
		_stuck_time += delta
	else:
		_stuck_time = 0.0
		_last_x = x

	Input.action_press("move_right")
	Input.action_press("run")

	var want_jump := false
	if _player.is_on_floor():
		var here := _ground_top(x)
		var ahead := _ground_top(x + 2.6)
		var near_ahead := _ground_top(x + 1.4)
		if ahead < -50.0 or near_ahead < -50.0:
			want_jump = true                      # gap ahead
		elif ahead < here - 0.6:
			want_jump = true                      # ledge: step off into a jump
		elif ahead > y + 0.7:
			want_jump = true                      # step up
		if _stuck_time > 1.0:
			want_jump = true                      # nudge out of a stuck spot
	# Hold the jump long enough to get the full arc — releasing early triggers
	# the player's variable-jump cut and turns it into a useless hop.
	if _jump_timer > 0.0:
		_jump_timer -= delta
		if _jump_timer <= 0.0:
			Input.action_release("jump")
	elif want_jump:
		Input.action_press("jump")
		_jump_timer = 0.34

	if int(_time) != int(_time - delta):
		print("AUTOPLAY t=%.0fs  x=%.1f  y=%.1f  hearts=%d" % [_time, x, y, Game.health])

	var reached_goal := x > 118.0
	if reached_goal or _time > max_seconds or Game.health <= 0:
		_reported = true
		Input.action_release("move_right")
		Input.action_release("run")
		Input.action_release("jump")
		if reached_goal:
			print("VERDICT: PASS - reached x=%.1f in %.1fs" % [x, _time])
		elif Game.health <= 0:
			print("VERDICT: DIED at x=%.1f after %.1fs (max x=%.1f)" % [x, _time, _max_x])
		else:
			print("VERDICT: TIMEOUT at x=%.1f after %.1fs (max x=%.1f)" % [x, _time, _max_x])