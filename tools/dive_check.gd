extends SceneTree
## Drive the real matchup and shortstop drill with buffered actions.
## godot --headless --fixed-fps 60 -s res://tools/dive_check.gd -- --web-playtest --seed=3575

var director: MatchDirector
var before: MatchState
var stage := 0
var elapsed := 0.0
var held := false
var knee := false
var shown := false
var attempt: LivePlay


func _initialize() -> void:
	RenderingServer.render_loop_enabled = false
	root.add_child(load("res://app/main.tscn").instantiate())


func _process(delta: float) -> bool:
	elapsed += delta
	if elapsed > 20.0:
		push_error("Drill timeout at stage %d" % stage)
		quit(1)
		return false
	if stage == 4:
		OS.delay_msec(60)
		quit()
		return false
	if director == null:
		director = root.get_node_or_null("Main/MatchDirector")
		if director != null:
			director.use_wall_clock = false
		return false
	if held:
		Input.action_release(&"switch_fielder")
		Input.action_release(&"dive")
		Input.action_release(&"throw_base_1")
		held = false
	match stage:
		0:
			before = director.state
			Input.action_press(&"switch_fielder")
			held = true
			stage = 1
		1:
			if director._waiting_for_break and elapsed > 0.40:
				if director._play.time > 0.0:
					push_error("Drill started before the player was ready")
					quit(1)
				Input.action_press(&"sprint")
				Input.action_press(&"aim_left")
				stage = 2
		2:
			if director._play.time >= 1.30:
				attempt = director._play
				Input.action_press(&"dive")
				Input.action_press(&"throw_base_1")
				held = true
				stage = 3
		3:
			if director._play != null:
				var play := director._play
				if play.fielding != null:
					Input.action_release(&"sprint")
					Input.action_release(&"aim_left")
				if not play.legs.is_empty():
					knee = play.legs[0].get("transfer", "") == "knee"
					var actor := director._view._fielders[play.fielding.fielder_index]
					shown = shown or (actor._pose == ActorView.Pose.KNEE_THROW and String(actor._player.current_animation).begins_with("bb/KneeThrow"))
			if director.current_phase() == MatchDirector.Phase.PREGAME:
				if attempt.outs.size() != 1 or attempt.outs[0].base != 1:
					push_error("Expected a force out at first")
					quit(1)
					return false
				if not knee or not shown or director.state != before or before.outs != 0:
					push_error("Missing knee throw, motion or exhibition restore")
					quit(1)
					return false
				print("[drill] knee throw shown, exhibition restored")
				root.get_node("Main").queue_free()
				stage = 4
	return false
