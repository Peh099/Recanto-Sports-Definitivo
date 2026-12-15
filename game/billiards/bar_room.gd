extends RefCounted
const T := preload("res://game/billiards/table.gd")
const WOOD := Color("#703820")
const TRIM := Color("#b66b35")
const DARK := Color("#321e20")
const BRASS := Color("#efb95c")
const MINT := Color("#49ffce")
const RED := Color("#ff674b")

static func _light(w: Node3D, pos: Vector3, tint: Color) -> OmniLight3D:
	var lamp := OmniLight3D.new()
	lamp.position = pos
	lamp.light_color = tint
	lamp.light_energy = 1.65
	lamp.omni_range = 1.9
	w.add_child(lamp)
	return lamp

static func _bar(w: Node3D) -> void:
	# Recess the shelves behind the old wall, leaving the whole aisle open.
	T.box(w,Vector3(0,1.35,-0.65),Vector3(6,2.7,0.1),DARK)
	T.box(w,Vector3(0,0.36,-0.23),Vector3(5.9,0.72,0.55),WOOD)
	for i in range(-7,8):
		T.box(w,Vector3(i*0.39,0.36,0.05),Vector3(0.032,0.71,0.025),DARK)
	T.box(w,Vector3(0,0.74,-0.1),Vector3(5.9,0.085,0.37),TRIM)
	T.box(w,Vector3(0,0.675,0.055),Vector3(5.9,0.018,0.018),BRASS)
	T.box(w,Vector3(0,1.55,-0.52),Vector3(2.14,1.08,0.12),TRIM)
	T.box(w,Vector3(0,1.55,-0.445),Vector3(2.06,1,0.04),Color("#11282b"))
	_light(w,Vector3(0,1.58,-0.18),MINT).add_to_group("bar_tv")
	var glass := [Color("#308260"),Color("#ad5122"),Color("#44758c")]
	for side in [-1,1]:
		T.box(w,Vector3(side*2.97,1.35,-0.32),Vector3(0.12,2.7,0.7),DARK)
		for row in 2:
			var y := 1.04 + row*0.49
			T.box(w,Vector3(side*1.97,y,-0.46),Vector3(1.62,0.05,0.27),TRIM)
			for i in 7:
				var base := Vector3(side*(1.31+i*0.213),y+0.025,-0.42)
				var tint: Color = glass[(i+row)%3]
				var neck := base + Vector3.UP*(0.18+0.025*(i%3))
				T.rod(w,base,neck,0.061,tint,0.052)
				T.rod(w,neck,neck+Vector3.UP*0.09,0.029,tint,0.021)
				T.rod(w,base+Vector3.UP*0.055,base+Vector3.UP*0.125,0.061,BRASS)
		var bulb := Vector3(side*1.87,2.04,-0.04)
		T.rod(w,bulb,bulb+Vector3.UP*(CEILING_H - bulb.y),0.012,DARK)
		T.rod(w,bulb,bulb+Vector3.UP*0.18,0.245,Color("#b94d23"),0.065)
		T.rod(w,bulb-Vector3.UP*0.02,bulb,0.22,BRASS)
		_light(w,bulb-Vector3.UP*0.16,Color("#ffae51")).add_to_group("bar_luminaria")

const HALF := Vector2(4.8, 5.8)
const CEILING_H := 4.4
const BLUE := Color("#2783aa")
const SKY := Color("#87d9fb")
const CREAM := Color("#fff4cd")

## The jukebox's footprint against the back wall (bar_props.gd): centre and half size.
const JUKEBOX := Vector3(2.6, 0, 5.46)
const JUKEBOX_HALF := Vector2(0.45, 0.30)

static func can_walk(p: Vector3) -> bool:
	if absf(p.x) > HALF.x - 0.35 or absf(p.z) > HALF.y - 0.38:
		return false
	if p.x > 3.05 and absf(p.z) < 3.05:
		return false
	if absf(p.x - JUKEBOX.x) < JUKEBOX_HALF.x + 0.28 and absf(p.z - JUKEBOX.z) < JUKEBOX_HALF.y + 0.28:
		return false
	return absf(p.x) >= 1.12 or absf(p.z) >= 1.84

## The closest spot to [param p] where one may walk: whoever lines up a shot
## stands against the table, inside the strip can_walk keeps clear.
static func nearest_walkable(p: Vector3) -> Vector3:
	var floor_spot := Vector3(p.x, 0, p.z)
	if can_walk(floor_spot): return floor_spot
	for ring in range(1, 61):
		for i in 32:
			var spot := floor_spot + Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 32.0) * ring * 0.05
			if can_walk(spot): return spot
	return floor_spot

static func _chair(w: Node3D, z: float, side: float) -> void:
	var c := Node3D.new()
	w.add_child(c)
	c.position = Vector3(3.92,0,z+side*0.59)
	c.rotation.y = PI if side > 0 else 0.0
	T.box(c,Vector3(0,0.34,0),Vector3(0.42,0.05,0.42),CREAM)
	for x in [-0.17,0.17]:
		for d in [-0.17,0.17]:
			T.box(c,Vector3(x,0.17,d),Vector3(0.04,0.34,0.04),CREAM)
	for i in range(-2,3):
		T.box(c,Vector3(i*0.09,0.54,-0.18),Vector3(0.049,0.4,0.04),CREAM)
	T.box(c,Vector3(0,0.76,-0.18),Vector3(0.42,0.08,0.045),CREAM)

static func _street(w: Node3D) -> void:
	T.box(w,Vector3(0,-0.06,-7),Vector3(35,0.12,2.4),Color("#c8baa0"))
	T.box(w,Vector3(0,-0.15,-11),Vector3(35,0.16,5.6),Color("#505463"))
	T.box(w,Vector3(0,-0.07,-14.6),Vector3(35,0.14,1.6),Color("#c8baa0"))
	for i in range(-5,6):
		var x := i*3.6
		var h := 3.2 + (i*i%4)*1.2
		var tint: Color = [Color("#e57e55"),Color("#f4bf50"),Color("#46b595"),Color("#db8888")][posmod(i,4)]
		T.box(w,Vector3(x,h/2,-16),Vector3(3.59,h,1.3),tint)
		T.box(w,Vector3(x,h,-16),Vector3(3.65,0.15,1.6),WOOD)
		T.box(w,Vector3(x-0.95,1,-15.3),Vector3(0.97,2,0.12),DARK)
		for y in [1.25,3.45]:
			if y > h: continue
			T.box(w,Vector3(x+0.6,y,-15.29),Vector3(1.3,1.05,0.14),CREAM)
			for dx in [-0.3,0.3]:
				T.box(w,Vector3(x+0.6+dx,y,-15.2),Vector3(0.53,0.9,0.05),Color("#245068"))
		T.box(w,Vector3(x,2.2,-15),Vector3(3,0.12,0.9),TRIM)
		T.box(w,Vector3(x,0.004,-11),Vector3(1.6,0.01,0.08),BRASS)
	for x in [-4,4]:
		T.rod(w,Vector3(x,0,-7.9),Vector3(x,5,-7.9),0.095,WOOD)
	for y in [3.6,3.8,4.2]:
		T.rod(w,Vector3(-12,y,-7.9),Vector3(12,y,-7.9),0.014,DARK)

static func _flags(w: Node3D) -> void:
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.mesh = BoxMesh.new()
	batch.instance_count = 4*128
	var rng := RandomNumberGenerator.new()
	rng.seed = 381
	for row in 4:
		for i in 128:
			var length := rng.randf_range(0.16,0.56)
			var b := Basis(Vector3.BACK,rng.randf_range(-0.56,0.56)).scaled_local(Vector3(0.046,length,0.006))
			var pos := Vector3((i-63.5)*0.075,CEILING_H - 0.12 - length/2 - 0.17*sin(i*PI/128),-5.55+row*3.45)
			batch.set_instance_transform(row*128+i,Transform3D(b,pos))
			batch.set_instance_color(row*128+i,[BRASS,CREAM,Color("#15965e"),Color("#267cf4")][rng.randi()%4])
	var ribbons := MultiMeshInstance3D.new()
	ribbons.name = "CeilingRibbons"
	ribbons.multimesh = batch
	var mat := T.material(Color.WHITE)
	mat.vertex_color_use_as_albedo = true
	ribbons.material_override = mat
	w.add_child(ribbons)

static func build(parent: Node3D) -> void:
	var w := Node3D.new()
	w.name = "BarRoom"
	parent.add_child(w)
	_street(w)
	_flags(w)
	var counter := Node3D.new()
	w.add_child(counter)
	counter.position.x = -HALF.x
	counter.rotation.y = PI/2
	_bar(counter)
	var bar_header_h := CEILING_H - 2.7
	var street_header_h := CEILING_H - 2.66
	for side in [-1,1]:
		if side == 1:
			T.box(w,Vector3(4.86,CEILING_H*0.5,0),Vector3(0.12,CEILING_H,11.6),BLUE)
		else:
			for end in [-1,1]:
				T.box(w,Vector3(-4.86,CEILING_H*0.5,end*4.37),Vector3(0.12,CEILING_H,2.86),BLUE)
			T.box(w,Vector3(-4.86,2.7+bar_header_h*0.5,0),Vector3(0.12,bar_header_h,6),BLUE)
		T.box(w,Vector3(side*3.68,CEILING_H*0.5,-5.87),Vector3(2.25,CEILING_H,0.14),BLUE)
		T.box(w,Vector3(side*4.79,0.16,0),Vector3(0.04,0.32,11.6),Color("#125374"))
	T.box(w,Vector3(0,CEILING_H*0.5,5.86),Vector3(9.6,CEILING_H,0.12),BLUE)
	T.box(w,Vector3(0,2.66+street_header_h*0.5,-5.8),Vector3(9.6,street_header_h,0.24),BLUE)
	for panel in w.get_children():
		if panel is MeshInstance3D and panel.material_override.albedo_color.is_equal_approx(BLUE):
			var plaster := ShaderMaterial.new()
			plaster.shader = load("res://game/billiards/plaster.gdshader")
			panel.material_override = plaster
	var roof := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(9.6,11.6)
	roof.mesh = plane
	roof.rotation.x = PI
	roof.position.y = CEILING_H
	roof.material_override = T.material(Color("#493127"),1.0)
	roof.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	w.add_child(roof)
	for z in [-1.58,1.58]:
		T.box(w,Vector3(3.92,0.64,z),Vector3(0.8,0.075,0.8),RED)
		for side in [-1,1]:
			_chair(w,z,side)
			for dx in [-0.32,0.32]:
				T.box(w,Vector3(3.92+dx,0.31,z+side*0.32),Vector3(0.065,0.62,0.065),RED)
		T.rod(w,Vector3(3.95,0.68,z),Vector3(3.95,0.86,z),0.065,BRASS)
	for i in 3:
		var mural := Node3D.new()
		w.add_child(mural)
		mural.position = [Vector3(3.65,1.45,-5.78),Vector3(0,1.48,5.77),Vector3(4.77,1.48,0)][i]
		mural.rotation.y = [0.0,PI,-PI/2][i]
		var paint := T.box(mural,Vector3.ZERO,Vector3(2.08,1.62,0.005),BLUE)
		var mat := ShaderMaterial.new()
		mat.shader = load("res://game/billiards/mural.gdshader")
		paint.material_override = mat
