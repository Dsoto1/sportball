extends TestCase
## Browser rendering budget: baked player levels of detail, the compact
## far copies, catcher gear only on the catcher, and dynamic resolution.


func _body() -> MeshInstance3D:
	var source := ActorView.BASE_BODY.instantiate()
	var body := source.find_child("SuperHero_Male", true, false) as MeshInstance3D
	body.get_parent().remove_child(body)
	source.free()
	return body


func test_levels_of_detail_keep_the_skinned_vertices() -> void:
	var body := _body()
	var painted := UniformLook.mesh_for(body, true)
	var lods := UniformLook.with_lods(painted)
	check_eq(lods.get_surface_count(), painted.get_surface_count(), "same surfaces")
	check_eq(lods.surface_get_array_len(0), painted.surface_get_array_len(0), "index levels only, same vertices")
	var arrays := lods.surface_get_arrays(0)
	check(arrays[Mesh.ARRAY_BONES] != null and arrays[Mesh.ARRAY_TEX_UV2] != null, "skin weights and regions kept")
	body.free()


func test_compact_far_copy_skins_a_fraction_of_the_vertices() -> void:
	var body := _body()
	var painted := UniformLook.mesh_for(body, true)
	var far := UniformLook.compact_lod(painted, 1800)
	var near_count := painted.surface_get_array_len(0)
	var far_count := far.surface_get_array_len(0)
	check(far_count < near_count / 3, "far copy has under a third of the vertices (%d of %d)" % [far_count, near_count])
	check(far.surface_get_array_index_len(0) / 3 >= 1800, "keeps at least the requested triangles")
	var arrays := far.surface_get_arrays(0)
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var uv2: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
	check_eq(bones.size(), weights.size(), "a weight per bone slot")
	check_eq(bones.size() % far_count, 0, "whole bone slots per vertex")
	check_eq(uv2.size(), far_count, "body regions per vertex")
	var max_index := 0
	for i: int in arrays[Mesh.ARRAY_INDEX]:
		max_index = maxi(max_index, i)
	check_eq(max_index, far_count - 1, "every kept vertex is used")
	# The regions painted on the kept vertices match the originals.
	var source_regions := {}
	for r: Vector2 in painted.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV2]:
		source_regions[r.x] = true
	for r: Vector2 in uv2:
		check(source_regions.has(r.x), "region %s exists on the full body" % r.x)
	body.free()


func test_dynamic_resolution_steps_and_bounds() -> void:
	check_near(WebQuality.next_scale(1.0, 40.0), 0.9, 0.001, "slow frames step down")
	check_near(WebQuality.next_scale(WebQuality.MIN_SCALE, 80.0), WebQuality.MIN_SCALE, 0.001, "never below the floor")
	check_near(WebQuality.next_scale(0.8, 10.0), 0.85, 0.001, "quick frames step back up")
	check_near(WebQuality.next_scale(1.0, 5.0), 1.0, 0.001, "never above full scale")
	check_near(WebQuality.next_scale(0.8, 18.0), 0.8, 0.001, "holds inside the band")
	check_near(WebQuality.start_scale(1920.0 * 1080.0), 1.0, 0.001, "1080p starts at full scale")
	check_near(WebQuality.start_scale(2560.0 * 1600.0), 0.7, 0.001, "a high-DPI laptop panel starts lower")
	check_near(WebQuality.start_scale(3840.0 * 2400.0), WebQuality.MIN_SCALE, 0.001, "and never below the floor")


func test_cached_park_rebuild_matches_the_first_build() -> void:
	var park := content().park(&"halo_dome")
	var home := content().team(&"gearheads")
	var away := content().team(&"glitterati")
	Stadium._crowd_cache.clear()
	Stadium._bowl_cache.clear()
	var first := Stadium.new()
	first.build(content().tuning_for(park), park, home, away, true)
	var second := Stadium.new()
	second.build(content().tuning_for(park), park, home, away, true)
	check(Stadium._crowd_cache.has(park.id) and Stadium._bowl_cache.has(park.id), "browser park cached")
	check_eq(second.get_node("SeatingBowl").mesh, first.get_node("SeatingBowl").mesh, "the bowl is shared")
	check_eq(second.rng.state, first.rng.state, "the park's random stream ends in the same place")
	var a := first.find_children("Crowd*", "MultiMeshInstance3D", false, false)
	var b := second.find_children("Crowd*", "MultiMeshInstance3D", false, false)
	check_eq(b.size(), a.size(), "same crowd batches")
	for i in a.size():
		var ma: MultiMesh = a[i].multimesh
		var mb: MultiMesh = b[i].multimesh
		check_eq(mb.instance_count, ma.instance_count, "same fans in batch %d" % i)
		check_eq(mb.buffer, ma.buffer, "same seats, shirts and reactions in batch %d" % i)
	first.free()
	second.free()
	# Desktop builds never use the browser caches.
	Stadium._crowd_cache.clear()
	var desk := Stadium.new()
	desk.build(content().tuning_for(park), park, home, away, false)
	check(not Stadium._crowd_cache.has(park.id), "desktop park not cached")
	desk.free()


func test_performance_idle_stops_throttling_on_live_play() -> void:
	var actor := ActorView.new()
	actor.setup(Color.WHITE, "CF")
	var original := WebQuality.preset
	WebQuality.preset = "performance"
	actor.watch_plate(0.016, 0.1)
	check(actor._idle_manual, "background pose sampled manually")
	actor.watch_plate(0.04, 0.14)
	check_near(actor._idle_elapsed, 0.0, 0.001, "accumulated time consumed")
	actor._resume_animation()
	check_eq(actor._player.callback_mode_process, AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE, "live stride runs at full rate")
	actor.watch_plate(0.01, 0.2)
	actor.reset_pose()
	check(not actor._idle_manual, "next setup restores normal animation")
	WebQuality.preset = original
	actor.free()


func test_windup_keeps_scouting_across_input_device_changes() -> void:
	var hud := MatchHud.new()
	hud._ready()
	var families: Array[PitchFamilyDef] = [content().pitch(&"slider")]
	hud.show_batting(true, families)
	hud.show_pitching(false)
	hud.set_gamepad(true)
	check_eq(hud._families, families, "scout list survives hiding pitch controls")
	check(hud._pitch_rows[0].row.visible, "first scouting row visible")
	hud.free()


func test_neck_follows_the_shirt_at_the_base_and_head_at_the_top() -> void:
	var body := _body()
	var arrays := UniformLook.mesh_for(body).surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var upper := 0
	var base := 0
	for i in verts.size():
		if colors[i].r > 0.5:
			continue
		var total := 0.0
		var head := 0.0
		var spine := 0.0
		for k in 4:
			var slot := 4 * i + k
			total += weights[slot]
			match body.skin.get_bind_name(bones[slot]):
				&"Head": head += weights[slot]
				&"spine_03": spine += weights[slot]
		check_near(total, 1.0, 0.001, "normalized neck influences")
		if head > 0.99:
			upper += 1
			var p := verts[i] - ActorView.CROWN
			check(p.y > -0.035 and p.y < 0.0 and p.length() < 0.075, "top tucked inside skull")
		if spine > 0.7:
			base += 1
			check(head == 0.0 and verts[i].y < 1.52, "shirt stays down as the head turns")
	check_eq(upper, UniformLook.SIDES)
	check_eq(base, UniformLook.SIDES)
	body.free()


func test_arms_share_body_surface_and_blend_at_each_joint() -> void:
	var body := _body()
	var arrays := UniformLook.mesh_for(body).surface_get_arrays(0)
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var blends := {}
	for i in colors.size():
		if colors[i].g > 0.5:
			continue
		var total := 0.0
		for k in 4:
			var slot := i * 4 + k
			var w := weights[slot]
			total += w
			if w > 0.15 and w < 0.85:
				blends[String(body.skin.get_bind_name(bones[slot]))] = true
		check_near(total, 1.0, 0.001, "normalized skinning")
	for side in ["_l", "_r"]:
		for joint in ["clavicle", "upperarm", "lowerarm", "hand"]:
			check(blends.has(joint + side), "blended at %s%s" % [joint, side])
	body.free()


func test_shirt_is_closed_behind_both_shoulders() -> void:
	var body := _body()
	var shirt := UniformLook.shell_for(body)
	for mesh: ArrayMesh in [shirt, UniformLook.compact_lod(shirt, 600)]:
		var arrays := mesh.surface_get_arrays(0)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		# Match by position across UV seams. In the shoulder panel every
		# edge needs a second face, even under the raised sleeve.
		var edges := {}
		for t in range(0, indices.size(), 3):
			for c in 3:
				var a := Vector3i((verts[indices[t + c]] * 1000).round())
				var b := Vector3i((verts[indices[t + (c + 1) % 3]] * 1000).round())
				if a == b or mini(a.y, b.y) < 1275 or maxi(absi(a.x), absi(b.x)) < 125:
					continue
				var edge := [a, b] if a < b else [b, a]
				edges[edge] = edges.get(edge, 0) + 1
		check(edges.size() > 50, "side panels present")
		check(not edges.values().has(1), "no gaps through the jersey from the mound camera")
	body.free()
