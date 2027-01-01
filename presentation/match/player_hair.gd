extends RefCounted
## Single-surface cuts. Coordinates use the sculpt's millimetre frame.
## The shorter helmet root clears the guards and the low rear shell.
const Cut := preload("res://presentation/match/roster_look.gd").Cut
static var _cache := {}
var _st := SurfaceTool.new()
var _seed := 0.0


static func mesh_for(cut: int, covered: bool) -> ArrayMesh:
	if cut == Cut.FADE:
		return null # tight fade on the scalp itself
	var key := Vector2i(cut, int(covered))
	if not _cache.has(key):
		_cache[key] = new()._build(cut, covered)
	return _cache[key]


func _build(cut: int, covered: bool) -> ArrayMesh:
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var y := -42.0 if covered else -15.0
	var root := Vector3(0, y, -93)
	if not covered:
		_temples(cut)
	match cut:
		Cut.PONY:
			_ponytail(root)
		Cut.BRAID:
			_plait(root, 1.0, 0.0)
		Cut.TWISTS:
			for s: float in [-1, 1]:
				_plait(Vector3(44*s, y-5, -68), 0.73, s)
		Cut.PUFF:
			_puff(root)
		_:
			_nape(cut, covered)
	_st.index()
	return _st.commit()


func _temples(cut: int) -> void:
	for s: float in [-1, 1]:
		if cut == Cut.COILS:
			for i in 3:
				_curl(Vector3(s*(68 + 5*i), 10-4*i, 50-16*i), 13 + 2*i)
			continue
		var long := cut in [Cut.FLOW, Cut.TWISTS, Cut.PONY, Cut.BRAID]
		_lock(Vector3(64*s,23,43), Vector3(81*s,4,43), Vector3(73*s,-54 if long else -29,27), 10, 0.28)
		if long:
			_lock(Vector3(68*s,21,34), Vector3(74*s,-20,31), Vector3(86*s,-42,9), 9, 0.26)
		if cut in [Cut.SWEEP, Cut.FLOW, Cut.PONY]:
			_lock(Vector3(44*s,32,76), Vector3(62*s,13,68), Vector3(74*s,1 if s < 0 else -16,45), 10, 0.12)


func _nape(cut: int, covered: bool) -> void:
	var y := -38.0 if covered else -6.0
	for i in range(-5, 6):
		var a := i * 0.25
		var root := Vector3(sin(a)*73, y - (20.0 if covered else 0.0)*absf(sin(a)), -cos(a)*85-5)
		var jitter := sin(i*9.1)
		var out := Vector3(sin(a), 0, -cos(a))
		var anchor := root - out*17 + Vector3.UP*12
		match cut:
			Cut.COILS:
				_curl(root + out*5 + Vector3.DOWN*(11+jitter*4), 20+4*jitter)
				if i < 5:
					_curl(root + Vector3(9,-33+jitter*4,10), 16.5)
			Cut.SWEEP:
				_lock(anchor, root+out*20+Vector3(8,-42,0), root + Vector3(23,-58+14*jitter,11), 16, 0.17)
			Cut.FLOW:
				var flick := out*(38+13*jitter) + Vector3(10,-84+jitter*13,-9)
				_lock(anchor, root+out*7+Vector3(-10,-71,18), root+flick, 19, 0.11)
				_lock(anchor+out*4, root+out*18+Vector3(4,-40,0), root+flick*0.72, 14, 0.09)
			Cut.LOCS:
				var tip := root + out*41 + Vector3(jitter*10,-91+jitter*18,-16)
				var bend := root + out*15 + Vector3(-jitter*32,-60,0)
				_lock(anchor,bend,tip,11,0.73,0.70)
				_lock(tip,tip+(tip-bend).normalized()*5,tip+(tip-bend).normalized()*8,8.03,0.0,0.70,2,false,0.70)
				if i % 3 == 0:
					var axis := (tip-bend).normalized()
					_band(tip-axis*18, axis, 10.6, 0.58)


func _ponytail(root: Vector3) -> void:
	for i in 8:
		var a := i*TAU/8.0
		var v := Vector3(32*cos(a), 34*sin(a), 0)
		var tip := Vector3(18, -112+sin(a)*39, -134+cos(3*a)*18)
		_lock(root+v*0.26,root+v*1.46+Vector3(-21,39,-91),root+v*0.56+tip,20,0.07,1.0,7)
	_lock(root,root+Vector3(-13,22,-98),root+Vector3(13,-119,-153),32,0.11,1.0,7)
	_band(root+Vector3(0,4,-28),Vector3.FORWARD,34,0.12)


func _puff(root: Vector3) -> void:
	var center := root + Vector3(0,-14,-67)
	_curl(center,47)
	for i in 17:
		var t := 1.0-2.0*(i+0.5)/17.0
		var r := sqrt(1.0-t*t)
		var delta := Vector3(r*cos(2.4*i), t, r*sin(2.4*i))
		_curl(center+delta*44, 23+4*cos(i))
	_band(root+Vector3.FORWARD*19, Vector3.FORWARD,35,0.0)


func _plait(root: Vector3, size: float, side: float) -> void:
	# Sweep out over the shoulder line before the tips fall.
	var axis := Vector3(side * 0.36, -0.62, -0.80).normalized()
	var across := axis.cross(Vector3.UP if side != 0.0 else Vector3.BACK).normalized()
	var depth := axis.cross(across)
	_band(root+axis*19,axis,30*size,0.0)
	for i in 6:
		var center := root + axis * (24+i*25)*size
		var width := (16-i*1.05)*size
		for s: float in [-1,1]:
			var a := center + depth*s*width*0.68
			var b := center + across*s*width*2.4 + axis*14*size
			var c := center - depth*s*width*0.68 + axis*25*size
			_lock(a,b,c,width,0.88,(i+1)/7.0,3 if side != 0.0 else 4,false,i/7.0)
	var end := root + axis*174*size
	_band(end,axis,16*size,6.0/7)
	for i in range(-1,2):
		_lock(end, end+axis*26*size, end+(axis*47+across*16*i)*size,10*size,0.09,1.0,4,false,6.0/7)


func _band(center: Vector3, axis: Vector3, radius: float, motion: float) -> void:
	_lock(center-axis*6,center,center+axis*6,radius,1.0,motion,1,true,motion)


func _curl(center: Vector3, radius: float) -> void:
	var delta := Vector3.UP*radius
	_lock(center-delta, center, center+delta, radius, 1.0, 0.0, 4, false, 0.0, true)


## Sweep a ring along a quadratic curve. Free length runs continuously
## through each section of a braid so the cuffs and knots move together.
func _lock(a: Vector3, b: Vector3, c: Vector3, radius: float, taper: float,
		motion := 0.0, steps := 4, band := false, start := 0.0, curl := false) -> void:
	var sides := 10 if band else 6
	_seed = fmod(_seed+0.382,1.0)
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var uv := PackedVector2Array()
	for j in steps+1:
		var t := float(j)/steps
		var center := a.lerp(b,t).lerp(b.lerp(c,t),t)
		var axis := (b-a).lerp(c-b,t).normalized()
		var right := axis.cross(Vector3.RIGHT).normalized()
		var up := axis.cross(right)
		var r := radius * (1.0 - (1.0-taper)*t*t)
		if curl:
			r = radius * sqrt(maxf(0.0,4*t*(1-t)))
		for i in sides+1:
			var u := float(i)/sides
			var radial := right*cos(u*TAU)+up*sin(u*TAU)
			var point := center+r*radial
			points.append(0.001*point)
			normals.append((point-b).normalized() if curl else (radial + axis*t*(1-taper)*0.58).normalized())
			uv.append(Vector2(lerpf(start,motion,t), -1.0 if band else _seed+u))
			if i == 0 or j == 0:
				continue
			var k := points.size()-1
			var corners := [k-2-sides,k-1,k,k,k-1-sides,k-2-sides]
			if curl and j == 1:
				corners = corners.slice(0,3)
			elif (curl or taper == 0.0) and j == steps:
				corners = corners.slice(3)
			for idx in corners:
				_st.set_normal(normals[idx])
				_st.set_uv(uv[idx])
				_st.add_vertex(points[idx])
