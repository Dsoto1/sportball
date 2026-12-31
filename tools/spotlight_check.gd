extends SceneTree
## Exercise each celebration and the timing challenge on the match rig.
## godot --fixed-fps 60 -s res://tools/spotlight_check.gd -- --web-playtest --seed=3575 --shots
const IDs := [&"rwg_brightwater", &"rwg_calloway", &"nhg_vandermeer", &"nhg_who"]
var d: MatchDirector
var stage := 0
var index := 0
var pressed := false
var captured := false
var elapsed := 0.0
var star: PlayerDef


func _initialize() -> void:
	RenderingServer.render_loop_enabled = false
	root.add_child(load("res://app/main.tscn").instantiate())


func _shot(label: String) -> void:
	if not OS.get_cmdline_user_args().has("--shots"):
		return
	RenderingServer.force_draw()
	RenderingServer.force_draw()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://build/identity"))
	root.get_texture().get_image().save_png("res://build/identity/%s.png" % label)


func _fail(reason: String) -> void:
	push_error(reason)
	quit(1)


func _process(delta: float) -> bool:
	elapsed += delta
	if elapsed > 24:
		_fail("Stalled spotlight")
		return false
	if stage == 6:
		quit()
		return false
	if d == null:
		d = root.get_node_or_null("Main/MatchDirector")
		if d != null:
			d.use_wall_clock = false
		return false
	Input.action_release(&"show_play")
	Input.action_release(&"pitch_primary")
	match stage:
		0:
			d._hud.show_card([])
			d._enter_pre_pitch()
			d._open_sub_menu()
			stage = 1
		1:
			_shot("scout")
			d._close_sub_menu()
			stage = 2
		2:
			if index == 0:
				_shot("read")
				var hitter := d.roster.player(d.state.current_batter())
				var actor: ActorView = d._view._runners[hitter.id]
				actor.hide()
				if not d._view.start_spotlight(hitter, -1) or not actor.visible:
					_fail("Scoring runner did not return")
					return false
				d._view.end_spotlight()
				if actor.visible:
					_fail("Scoring runner stayed on the field")
					return false
			star = d.roster.player(IDs[index])
			d.state.is_top = index >= 2
			d.user_team = d.state.fielding_team()
			d._view.reset_for_pitch(d.state)
			d._view.set_camera_mode(MatchView.CameraMode.FIELD)
			d._hud.show_pitching(false)
			d._hud.show_batting(false)
			d._set_phase(MatchDirector.Phase.BALL_IN_PLAY)
			var pos: StringName = d.state.defense[d.user_team].find_key(star.id)
			d._feature_index = d.tuning.fielder_ids.find(pos)
			d._featured_player = star
			var outcome := PlayOutcome.new()
			outcome.kind = PlayOutcome.KIND_DOUBLE_PLAY
			outcome.outs.assign([{"kind": PlayOutcome.OUT_FORCE, "base": 2}, {"kind": PlayOutcome.OUT_FORCE, "base": 1}])
			d._show.award(outcome, null, false, star)
			d._outcome = outcome
			d._finish_broadcast(false)
			captured = false
			pressed = false
			stage = 3
		3:
			var u := (d._phase_time - d._feature_at) / d.FEATURE_TIME
			if not pressed and u > (0.22 if index == 0 else 0.51):
				Input.action_press(&"show_play")
				pressed = true
			if u >= 0.55 and not captured:
				if d._show.encore != ("EARLY" if index == 0 else "ENCORE"):
					_fail("Wrong timing grade")
					return false
				print("[identity] ", star.display_name, " ", PlayerIdentity.MOVES[index], " ", d._show.encore, " ", d._show.points)
				_shot("move%d" % index)
				captured = true
			if u >= 0.82:
				d._set_phase(MatchDirector.Phase.PREGAME)
				if d._view._featured != null or d._hud.arcade.visible:
					_fail("Camera or HUD survived reset")
				index += 1
				stage = 2 if index < IDs.size() else 4
		4:
			d._hud.show_final("FINAL", d.roster.teams, [[3, 6, 0], [2, 7, 1]], 0, d._show)
			stage = 5
		5:
			_shot("final")
			root.get_node("Main").queue_free()
			stage = 6
	return false
