extends SceneTree
## Bake both handednesses on the build machine. The browser receives only
## the retargeted motions, five generic clips and reduced catcher gear.
##   godot --headless --path . -s res://tools/bake_web_actors.gd

const GENERIC := [&"Idle", &"Jog_Fwd", &"Sprint", &"Death01", &"Dance"]


func _initialize() -> void:
	var start := Time.get_ticks_msec()
	if WebProfile.enabled() or not BaseballMoves.has_mocap():
		push_error("Bake from a native checkout with the original captures available.")
		quit(1)
		return
	var body := ActorView.BODY.instantiate()
	var ok := _bake(body)
	body.free()
	ok = ok and _bake_uniform()
	for gear: String in ["catcher_mask", "chest_protector", "shin_guard", "catcher_mitt"]:
		ok = ok and _bake_gear(gear)
	if ok:
		print("[web actors] ready in %d ms" % (Time.get_ticks_msec() - start))
	else:
		push_error("Could not prepare the browser animation library and rig.")
	quit(0 if ok else 1)


func _bake(body: Node) -> bool:
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://web_generated")) != OK:
		return false
	var player := body.find_child("AnimationPlayer") as AnimationPlayer
	var skeleton := body.find_child("Skeleton3D") as Skeleton3D
	var moves := BaseballMoves.library(skeleton, player)
	for spec: Array in BaseballMoves.MOCAP:
		for suffix in ["", "_L"]:
			if not moves.has_animation(spec[0] + suffix):
				push_error("Missing animation: %s%s" % [spec[0], suffix])
				return false
	var generic := AnimationLibrary.new()
	for clip: StringName in GENERIC:
		if generic.add_animation(clip, player.get_animation(clip).duplicate()) != OK:
			return false
	player.remove_animation_library(&"")
	player.add_animation_library(&"", generic)
	# The mannequin never appears. ActorView fits the uniformed body instead.
	body.find_child("Mannequin").free()
	body.scene_file_path = ""
	var rig := PackedScene.new()
	if rig.pack(body) != OK:
		return false
	for item: Array in [[rig, ActorView.WEB_BODY], [moves, BaseballMoves.WEB_MOVES]]:
		var path: String = item[1]
		if ResourceSaver.save(item[0], path, ResourceSaver.FLAG_COMPRESS) != OK:
			return false
		if not ResourceLoader.get_dependencies(path).is_empty():
			push_error("Unexpected dependency in %s: %s" % [path, ResourceLoader.get_dependencies(path)])
			return false
		print("[web actors] %s: %d bytes" % [path, FileAccess.get_size(path)])
	return true


## The painted body and the cloth shell, as the browser wears them (feet
## tucked into cleats), with levels of detail for the distant fielders.
func _bake_uniform() -> bool:
	var source := ActorView.BASE_BODY.instantiate()
	var body := source.find_child("SuperHero_Male", true, false) as MeshInstance3D
	var painted := UniformLook.mesh_for(body, true)
	var shell := UniformLook.shell_for(body)
	var meshes := [
		[UniformLook.with_lods(painted), UniformLook.WEB_BODY_MESH],
		[UniformLook.with_lods(shell), UniformLook.WEB_SHELL_MESH],
		[UniformLook.with_lods(UniformLook.compact_lod(painted, 1800)), UniformLook.WEB_BODY_FAR],
		[UniformLook.with_lods(UniformLook.compact_lod(shell, 600)), UniformLook.WEB_SHELL_FAR],
	]
	source.free()
	for item: Array in meshes:
		var mesh: ArrayMesh = item[0]
		if ResourceSaver.save(mesh, item[1], ResourceSaver.FLAG_COMPRESS) != OK:
			return false
		print("[web actors] %s: %d triangles, %d vertices, %d bytes" % [item[1], mesh.surface_get_array_index_len(0) / 3, mesh.surface_get_array_len(0), FileAccess.get_size(item[1])])
	return true


## Preserve the UVs and the original paint, but ship just one reduced
## surface per accessory. Re-index only the vertices used at that detail.
func _bake_gear(name: String) -> bool:
	var source := load(ActorView.GEAR_DIR + name + ".glb") as PackedScene
	if source == null:
		return false
	var gear := source.instantiate()
	var mesh := (gear.find_child("Mesh") as MeshInstance3D).mesh
	gear.free()
	var simplifier := ImporterMesh.new()
	simplifier.add_surface(Mesh.PRIMITIVE_TRIANGLES, mesh.surface_get_arrays(0))
	simplifier.generate_lods(60, 25, [])
	var level := simplifier.get_surface_lod_count(0) - 1
	if level < 0:
		push_error("No reduced level of detail available for %s" % name)
		return false
	var arrays := simplifier.get_surface_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var reduced := SurfaceTool.new()
	reduced.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in simplifier.get_surface_lod_indices(0, level):
		reduced.set_normal(normals[i])
		reduced.set_uv(uvs[i])
		reduced.add_vertex(verts[i])
	reduced.index()
	var material := StandardMaterial3D.new()
	material.albedo_texture = (mesh.surface_get_material(0) as StandardMaterial3D).albedo_texture
	material.roughness = 0.82
	reduced.set_material(material)
	var out := reduced.commit()
	var path := ActorView.WEB_GEAR % name
	if ResourceSaver.save(out, path, ResourceSaver.FLAG_COMPRESS) != OK:
		return false
	print("[web actors] %s: %d triangles, %d bytes" % [name, out.surface_get_array_index_len(0) / 3, FileAccess.get_size(path)])
	return true
