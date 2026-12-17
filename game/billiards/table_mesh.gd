extends RefCounted
## Full-size Brazilian table. The visual nose follows the collision segments,
## with cast brushed-metal pocket castings ("ferrinhos"), flush mitered wooden
## rails, closed cabinet apron, and sturdy corner legs.
const T := preload("res://game/billiards/table.gd")
const P := preload("res://game/billiards/physics.gd")

const RAIL_OUT := 0.180        ## outer wood rail face from P.HALF
const RAIL_TOP := 0.056        ## wood rail top above T.H (matches motion.gd)
const CAST_OUT := 0.185        ## brushed-metal pocket casting outer edge
const CAST_TOP := 0.060        ## metal casting cap height above T.H
const CAST_BOT := -0.014       ## metal casting outer skirt bottom relative to T.H

static func _arc(points: PackedVector2Array, center: Vector2, radius: float, a: float, b: float, steps := 20) -> void:
	for i in steps+1: points.append(center+Vector2.from_angle(lerpf(a,b,float(i)/steps))*radius)

static func felt_outline() -> PackedVector2Array:
	var p := PackedVector2Array()
	var h := P.HALF
	var corner := 0.064
	var mouth := 0.075
	var angle := acos(0.045/mouth)
	_arc(p,Vector2(h.x,h.y),corner,PI,PI*1.5)
	_arc(p,Vector2(h.x+0.045,0),mouth,PI-angle,PI+angle)
	_arc(p,Vector2(h.x,-h.y),corner,PI*0.5,PI)
	_arc(p,Vector2(-h.x,-h.y),corner,0,PI*0.5)
	_arc(p,Vector2(-h.x-0.045,0),mouth,-angle,angle)
	_arc(p,Vector2(-h.x,h.y),corner,-PI*0.5,0)
	return p

static func _polygon(parent: Node3D, polygon: PackedVector2Array, y: float, mat: Material) -> MeshInstance3D:
	var triangles := Geometry2D.triangulate_polygon(polygon)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(0,triangles.size(),3):
		var a := Vector3(polygon[triangles[i]].x,y,polygon[triangles[i]].y)
		var b := Vector3(polygon[triangles[i+1]].x,y,polygon[triangles[i+1]].y)
		var c := Vector3(polygon[triangles[i+2]].x,y,polygon[triangles[i+2]].y)
		if (b-a).cross(c-a).y < 0:
			var swap := b
			b = c
			c = swap
		for vertex: Vector3 in [a,b,c]:
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(vertex.x,vertex.z))
			st.add_vertex(vertex)
	var node := MeshInstance3D.new()
	node.mesh = st.commit()
	node.material_override = mat
	parent.add_child(node)
	return node

## Solid 3D extruded prism from a 2D XZ polygon between [param y_bot] and [param y_top]
## with crisp outward-facing normals on top, bottom, and every side wall.
static func _extrude_prism(parent: Node3D, polygon: PackedVector2Array, y_bot: float, y_top: float, mat: Material) -> MeshInstance3D:
	# Ensure consistent winding so outward side normals always point outside.
	var signed_area := 0.0
	for i in polygon.size():
		var p0 := polygon[i]
		var p1 := polygon[(i + 1) % polygon.size()]
		signed_area += p0.x * p1.y - p1.x * p0.y
	var pts := polygon
	if signed_area < 0.0:
		pts = PackedVector2Array()
		for i in range(polygon.size() - 1, -1, -1):
			pts.append(polygon[i])
	var triangles := Geometry2D.triangulate_polygon(pts)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Top cap (+Y) and bottom cap (-Y).
	for i in range(0, triangles.size(), 3):
		var p0 := pts[triangles[i]]
		var p1 := pts[triangles[i + 1]]
		var p2 := pts[triangles[i + 2]]
		var ta := Vector3(p0.x, y_top, p0.y)
		var tb := Vector3(p1.x, y_top, p1.y)
		var tc := Vector3(p2.x, y_top, p2.y)
		if (tb - ta).cross(tc - ta).y < 0.0:
			var sw := tb
			tb = tc
			tc = sw
		for v: Vector3 in [ta, tb, tc]:
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(v.x, v.z))
			st.add_vertex(v)
		var ba := Vector3(ta.x, y_bot, ta.z)
		var bb := Vector3(tc.x, y_bot, tc.z)
		var bc := Vector3(tb.x, y_bot, tb.z)
		for v: Vector3 in [ba, bb, bc]:
			st.set_normal(Vector3.DOWN)
			st.set_uv(Vector2(v.x, v.z))
			st.add_vertex(v)
	# Vertical side walls (pts is CCW in XZ -> outward normal is (dy, 0, -dx) or (-dy, 0, dx);
	# compute directly from edge × UP and verify).
	for i in pts.size():
		var a2 := pts[i]
		var b2 := pts[(i + 1) % pts.size()]
		var edge := b2 - a2
		if edge.length_squared() < 1e-10:
			continue
		# For signed_area > 0 in (x, y=z), interior is to the left in 2D (+90°),
		# so outward normal is right-hand perpendicular: (edge.y, -edge.x).
		var n2 := Vector2(edge.y, -edge.x).normalized()
		var n := Vector3(n2.x, 0.0, n2.y)
		var v0 := Vector3(a2.x, y_bot, a2.y)
		var v1 := Vector3(b2.x, y_bot, b2.y)
		var v2 := Vector3(b2.x, y_top, b2.y)
		var v3 := Vector3(a2.x, y_top, a2.y)
		var tri_n := (v1 - v0).cross(v2 - v0)
		var order := [v0, v1, v2, v0, v2, v3] if tri_n.dot(n) >= 0.0 else [v0, v2, v1, v0, v3, v2]
		for v: Vector3 in order:
			st.set_normal(n)
			st.set_uv(Vector2(v.x + v.z, v.y))
			st.add_vertex(v)
	var node := MeshInstance3D.new()
	node.mesh = st.commit()
	node.material_override = mat
	parent.add_child(node)
	return node

static func _metal_material(color: Color, roughness := 0.24, metallic := 0.88) -> StandardMaterial3D:
	var m := T.material(color, roughness)
	m.metallic = metallic
	m.metallic_specular = 0.88
	return m

## Brushed-steel corner pocket casting ("ferrinho" em L arredondado) hugging the
## corner pocket mouth and overlapping both adjacent wooden rails cleanly.
static func _corner_casting(parent: Node3D, sx: float, sy: float, metal: Material, liner: Material, rivet_mat: Material) -> void:
	var center := Vector2(sx * P.HALF.x, sy * P.HALF.y)
	var ox := sx * (P.HALF.x + CAST_OUT)
	var oy := sy * (P.HALF.y + CAST_OUT)
	var arm_x := sx * (P.HALF.x - 0.072)       ## reaches past the end rail joint
	var arm_y := sy * (P.HALF.y - 0.072)       ## reaches past the side rail joint
	var inner_x := sx * (P.HALF.x + 0.030)     ## meets cushion nose cleanly
	var inner_y := sy * (P.HALF.y + 0.030)
	var r_pocket := P.POCKET_R + 0.011
	var r_corner := 0.044
	var c_corner := Vector2(ox - sx * r_corner, oy - sy * r_corner)
	# Build closed 2D outline of the L-shaped casting (in local +X/+Y corner space,
	# then sign-mirror by (sx, sy) so all 4 corners are perfectly symmetrical).
	var local_pts := PackedVector2Array()
	var lx_out := P.HALF.x + CAST_OUT
	var ly_out := P.HALF.y + CAST_OUT
	var lx_arm := P.HALF.x - 0.072
	var ly_arm := P.HALF.y - 0.072
	var lx_in := P.HALF.x + 0.030
	var ly_in := P.HALF.y + 0.030
	var lc_outer := Vector2(lx_out - r_corner, ly_out - r_corner)
	var lc_pocket := Vector2(P.HALF.x, P.HALF.y)
	# Outer edge: start at X-arm outer end -> rounded outer corner -> Y-arm outer end.
	local_pts.append(Vector2(lx_arm, ly_out))
	_arc(local_pts, lc_outer, r_corner, PI * 0.5, 0.0, 12)
	local_pts.append(Vector2(lx_out, ly_arm))
	# Step inward on the Y-arm (side rail end) to the pocket mouth rim.
	local_pts.append(Vector2(lx_in, ly_arm))
	# Circular cutout around the pocket mouth from the side rail to the end rail.
	var a_start := atan2(ly_arm - lc_pocket.y, lx_in - lc_pocket.x)
	var a_end := atan2(ly_in - lc_pocket.y, lx_arm - lc_pocket.x)
	# Ensure arc sweeps through the outer (+X, +Y) pocket lip side (toward angle PI*0.25).
	_arc(local_pts, lc_pocket, r_pocket, -PI * 0.35, PI * 0.85, 22)
	local_pts.append(Vector2(lx_arm, ly_in))
	var poly := PackedVector2Array()
	for q in local_pts:
		poly.append(Vector2(q.x * sx, q.y * sy))
	# Main thick top casting plate flush on top of the rails.
	_extrude_prism(parent, poly, T.H + RAIL_TOP - 0.004, T.H + CAST_TOP, metal)
	# Outer skirt wrap covering the vertical face of the rail corner (no wood gap).
	var skirt_local := PackedVector2Array()
	skirt_local.append(Vector2(lx_arm, ly_out))
	_arc(skirt_local, lc_outer, r_corner, PI * 0.5, 0.0, 12)
	skirt_local.append(Vector2(lx_out, ly_arm))
	skirt_local.append(Vector2(lx_out - 0.012, ly_arm))
	_arc(skirt_local, lc_outer, maxf(0.008, r_corner - 0.012), 0.0, PI * 0.5, 10)
	skirt_local.append(Vector2(lx_arm, ly_out - 0.012))
	var skirt := PackedVector2Array()
	for q in skirt_local:
		skirt.append(Vector2(q.x * sx, q.y * sy))
	_extrude_prism(parent, skirt, T.H + CAST_BOT, T.H + CAST_TOP - 0.001, metal)
	# Dark molded rubber/leather throat liner inside the metal rim.
	_pocket_liner(parent, center, P.POCKET_R + 0.003, r_pocket + 0.003, T.H - 0.002, T.H + CAST_TOP - 0.002, liner)
	# Flush metallic screw rivets on each wing of the corner casting.
	for rpos: Vector2 in [Vector2(lx_arm + 0.022, ly_out - 0.055), Vector2(lx_out - 0.055, ly_arm + 0.022)]:
		var rivet := T.rod(parent, Vector3(rpos.x * sx, T.H + CAST_TOP - 0.001, rpos.y * sy),
			Vector3(rpos.x * sx, T.H + CAST_TOP + 0.0022, rpos.y * sy), 0.0055, Color.WHITE)
		rivet.material_override = rivet_mat
	# Unused local helper references kept clean.
	var _unused := Vector2(ox + inner_x + arm_x, oy + inner_y + arm_y) + Vector2(a_start, a_end)
	var _unused2 := c_corner

## Brushed-steel side pocket casting ("ferrinho" central em U) bridging the two
## long rails cleanly around each middle pocket.
static func _side_casting(parent: Node3D, sx: float, metal: Material, liner: Material, rivet_mat: Material) -> void:
	var center := Vector2(sx * (P.HALF.x + 0.045), 0.0)
	var lx_out := P.HALF.x + CAST_OUT
	var lx_in := P.HALF.x + 0.028
	var half_z := 0.102
	var r_pocket := P.POCKET_R + 0.011
	var local_pts := PackedVector2Array()
	# Outer straight edge along Z (from -half_z to +half_z) with slight corner chamfers.
	local_pts.append(Vector2(lx_out, -half_z))
	local_pts.append(Vector2(lx_out, half_z))
	local_pts.append(Vector2(lx_in, half_z))
	# Semicircular cutout hugging the outer pocket mouth (angles +PI*0.62 -> -PI*0.62 through 0).
	_arc(local_pts, Vector2(P.HALF.x + 0.045, 0.0), r_pocket, PI * 0.64, -PI * 0.64, 22)
	local_pts.append(Vector2(lx_in, -half_z))
	var poly := PackedVector2Array()
	for q in local_pts:
		poly.append(Vector2(q.x * sx, q.y))
	_extrude_prism(parent, poly, T.H + RAIL_TOP - 0.004, T.H + CAST_TOP, metal)
	# Vertical outer flange wrapping down the side of the rail.
	var flange := T.box(parent, Vector3(sx * (lx_out - 0.006), T.H + (CAST_TOP + CAST_BOT) * 0.5, 0.0),
		Vector3(0.012, CAST_TOP - CAST_BOT, half_z * 2.0), Color.WHITE)
	flange.material_override = metal
	# Dark rubber/leather liner collar inside the side pocket mouth.
	_pocket_liner(parent, center, P.POCKET_R + 0.003, r_pocket + 0.003, T.H - 0.002, T.H + CAST_TOP - 0.002, liner)
	# Two subtle metallic screw rivets on the casting wings.
	for sz: float in [-1.0, 1.0]:
		var rivet := T.rod(parent, Vector3(sx * (lx_out - 0.042), T.H + CAST_TOP - 0.001, sz * (half_z - 0.018)),
			Vector3(sx * (lx_out - 0.042), T.H + CAST_TOP + 0.0022, sz * (half_z - 0.018)), 0.0055, Color.WHITE)
		rivet.material_override = rivet_mat

## Cylindrical ring wall lining the inner throat of a pocket casting.
static func _pocket_liner(parent: Node3D, center: Vector2, inner: float, outer: float, y_bot: float, y_top: float, mat: Material) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := 36
	for i in segs:
		var a0 := Vector2.from_angle(TAU * float(i) / segs)
		var a1 := Vector2.from_angle(TAU * float(i + 1) / segs)
		# Keep the cloth-facing half flush so the ball can roll in.
		if y_top > T.H and (a0 + a1).dot(center.sign()) < -0.001: continue
		var i0 := center + a0 * inner
		var i1 := center + a1 * inner
		var o0 := center + a0 * outer
		var o1 := center + a1 * outer
		# Top bevel ring.
		for p: Vector2 in [i0, o1, o0, i0, i1, o1]:
			st.set_normal(Vector3.UP)
			st.add_vertex(Vector3(p.x, y_top, p.y))
		# Inner vertical throat wall (inward-facing).
		var n0 := Vector3(-a0.x, 0.0, -a0.y)
		var n1 := Vector3(-a1.x, 0.0, -a1.y)
		var t0 := Vector3(i0.x, y_top, i0.y)
		var t1 := Vector3(i1.x, y_top, i1.y)
		var b0 := Vector3(i0.x, y_bot, i0.y)
		var b1 := Vector3(i1.x, y_bot, i1.y)
		st.set_normal(n0); st.add_vertex(t0)
		st.set_normal(n0); st.add_vertex(b0)
		st.set_normal(n1); st.add_vertex(b1)
		st.set_normal(n0); st.add_vertex(t0)
		st.set_normal(n1); st.add_vertex(b1)
		st.set_normal(n1); st.add_vertex(t1)
	var node := MeshInstance3D.new()
	node.mesh = st.commit()
	node.material_override = mat
	parent.add_child(node)

static func _cushion(parent: Node3D, segment: Array) -> void:
	var a: Vector2 = segment[0]
	var b: Vector2 = segment[1]
	if a.distance_to(b) < 0.3: return
	var along := a.direction_to(b)
	var outward := Vector2(-along.y,along.x)
	if outward.dot((a+b)*0.5) < 0: outward = -outward
	var profile := [Vector2(0,0.036),Vector2(0.027,0.053),Vector2(0.080,0.053),Vector2(0.080,0.002),Vector2(0.009,0.002)]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in profile.size():
		var next := (i+1)%profile.size()
		var qa: Vector2 = profile[i]
		var qb: Vector2 = profile[next]
		var aa := a+along*minf(qa.x,0.05)+outward*qa.x
		var ab := b-along*minf(qa.x,0.05)+outward*qa.x
		var ba := a+along*minf(qb.x,0.05)+outward*qb.x
		var bb := b-along*minf(qb.x,0.05)+outward*qb.x
		var vertices := [Vector3(aa.x,T.H+qa.y,aa.y),Vector3(ab.x,T.H+qa.y,ab.y),Vector3(bb.x,T.H+qb.y,bb.y),Vector3(ba.x,T.H+qb.y,ba.y)]
		for index in [0,1,2,0,2,3]: st.add_vertex(vertices[index])
	for end in [0,1]:
		var cap: Array[Vector3] = []
		for q: Vector2 in profile:
			var at: Vector2 = (a+along*minf(q.x,0.05) if end == 0 else b-along*minf(q.x,0.05))+outward*q.x
			cap.append(Vector3(at.x,T.H+q.y,at.y))
		for i in range(1,cap.size()-1):
			for point: Vector3 in [cap[0],cap[i],cap[i+1]]: st.add_vertex(point)
	st.generate_normals()
	var node := MeshInstance3D.new()
	node.mesh = st.commit()
	var m := T.material(Color("#1f7a39"),0.84)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	node.material_override = m
	parent.add_child(node)

static func _diamond_sight(parent: Node3D, at: Vector3, mat: Material, rim_mat: Material) -> void:
	var frame := T.box(parent, at + Vector3(0.0, -0.0002, 0.0), Vector3(0.017, 0.0014, 0.017), Color.WHITE)
	frame.rotation.y = PI * 0.25
	frame.material_override = rim_mat
	var inlay := T.box(parent, at + Vector3(0.0, 0.0004, 0.0), Vector3(0.012, 0.0014, 0.012), Color.WHITE)
	inlay.rotation.y = PI * 0.25
	inlay.material_override = mat

static func build(parent: Node3D, physics: RefCounted) -> void:
	var wood := ShaderMaterial.new()
	wood.shader = load("res://game/billiards/wood.gdshader")
	var cloth := ShaderMaterial.new()
	cloth.shader = load("res://game/billiards/cloth.gdshader")
	var chrome := _metal_material(Color("#c4ccd1"), 0.22, 0.90)
	var rivet_mat := _metal_material(Color("#dce3e8"), 0.16, 0.95)
	var dark_trim := T.material(Color("#171412"), 0.36)
	var liner_mat := T.material(Color("#18191b"), 0.72)
	liner_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var pearl := T.material(Color("#efe5c8"), 0.22)
	pearl.metallic = 0.15

	var felt := _polygon(parent,felt_outline(),T.H,cloth)
	felt.name = "Pano"
	T.box(parent,Vector3(0,-0.04,0),Vector3(9.6,0.08,11.6),Color("#a45242"))
	for i in range(-5,6):
		T.box(parent,Vector3(i*0.9,0.001,0),Vector3(0.006,0.001,11.6),Color("#73382d"))
		T.box(parent,Vector3(0,0.001,i),Vector3(9.6,0.001,0.006),Color("#73382d"))

	# Closed recessed slate base & full-length continuous cabinet aprons (zero gaps or loose wood).
	_extrude_prism(parent, felt_outline(), T.H - 0.085, T.H - 0.005, dark_trim)
	var apron_thick := 0.060
	var apron_h := 0.235
	var apron_y := T.H - 0.006 - apron_h * 0.5
	var apron_x := P.HALF.x + RAIL_OUT - apron_thick * 0.5 - 0.012
	var apron_z := P.HALF.y + RAIL_OUT - apron_thick * 0.5 - 0.012
	for side: float in [-1.0, 1.0]:
		# Support the cushions between mouths without blocking the shafts.
		var span := P.HALF.y - 0.132
		for end_sign: float in [-1.0, 1.0]:
			var support := T.box(parent, Vector3(side * (P.HALF.x + 0.048), T.H - 0.046, end_sign * (0.068 + span * 0.5)),
				Vector3(0.13, 0.084, span), Color.WHITE)
			support.material_override = dark_trim
		var crossbar := T.box(parent, Vector3(0, T.H - 0.046, side * (P.HALF.y + 0.048)),
			Vector3(2.0 * (P.HALF.x - 0.064), 0.084, 0.13), Color.WHITE)
		crossbar.material_override = dark_trim
		# Continuous full-length side apron and end apron (tight mitered box, no detached strips).
		var side_apron := T.box(parent, Vector3(side * apron_x, apron_y, 0.0),
			Vector3(apron_thick, apron_h, (P.HALF.y + RAIL_OUT - 0.012) * 2.0), Color.WHITE)
		side_apron.material_override = wood
		var end_apron := T.box(parent, Vector3(0.0, apron_y, side * apron_z),
			Vector3((P.HALF.x + RAIL_OUT - 0.012) * 2.0 - apron_thick * 2.0, apron_h, apron_thick), Color.WHITE)
		end_apron.material_override = wood
		# Flush bottom dark bevel strip integrated right onto the cabinet base.
		var side_lip := T.box(parent, Vector3(side * (apron_x + apron_thick * 0.5 + 0.002), apron_y - apron_h * 0.5 + 0.012, 0.0),
			Vector3(0.006, 0.022, (P.HALF.y + RAIL_OUT - 0.014) * 2.0), Color.WHITE)
		side_lip.material_override = dark_trim
		var end_lip := T.box(parent, Vector3(0.0, apron_y - apron_h * 0.5 + 0.012, side * (apron_z + apron_thick * 0.5 + 0.002)),
			Vector3((P.HALF.x + RAIL_OUT - 0.014) * 2.0, 0.022, 0.006), Color.WHITE)
		end_lip.material_override = dark_trim
		# Wooden top rails butt cleanly under the corner & side metal pocket castings.
		var rail_w := 0.150
		var rail_h := 0.064
		var rail_y := T.H + RAIL_TOP - rail_h * 0.5
		var rail_cx := P.HALF.x + RAIL_OUT - rail_w * 0.5
		var rail_cz := P.HALF.y + RAIL_OUT - rail_w * 0.5
		var long_start := 0.088
		var long_end := P.HALF.y - 0.064
		var long_len := long_end - long_start
		var long_mid := (long_start + long_end) * 0.5
		for sign_z: float in [-1.0, 1.0]:
			var rail := T.box(parent, Vector3(side * rail_cx, rail_y, sign_z * long_mid),
				Vector3(rail_w, rail_h, long_len), Color.WHITE)
			rail.material_override = wood
			# Crisp outer rail accent strip glued flush to the rail side (no floating gap).
			var rail_edge := T.box(parent, Vector3(side * (P.HALF.x + RAIL_OUT + 0.001), T.H + RAIL_TOP - 0.056, sign_z * long_mid),
				Vector3(0.004, 0.012, long_len), Color.WHITE)
			rail_edge.material_override = dark_trim
		var end_len := (P.HALF.x - 0.064) * 2.0
		var end_rail := T.box(parent, Vector3(0.0, rail_y, side * rail_cz),
			Vector3(end_len, rail_h, rail_w), Color.WHITE)
		end_rail.material_override = wood
		var end_edge := T.box(parent, Vector3(0.0, T.H + RAIL_TOP - 0.056, side * (P.HALF.y + RAIL_OUT + 0.001)),
			Vector3(end_len, 0.012, 0.004), Color.WHITE)
		end_edge.material_override = dark_trim
		# Diamond sights along both long rails (6 per side) and short end rails (3 per end).
		for z: float in [-P.HALF.y * 0.75, -P.HALF.y * 0.50, -P.HALF.y * 0.25, P.HALF.y * 0.25, P.HALF.y * 0.50, P.HALF.y * 0.75]:
			_diamond_sight(parent, Vector3(side * (P.HALF.x + 0.112), T.H + RAIL_TOP + 0.0005, z), pearl, dark_trim)
		for x: float in [-P.HALF.x * 0.5, 0.0, P.HALF.x * 0.5]:
			_diamond_sight(parent, Vector3(x, T.H + RAIL_TOP + 0.0005, side * (P.HALF.y + 0.112)), pearl, dark_trim)

	# Recessed commercial ball-return box detail on one long side apron (inspired by ref).
	var tray := T.box(parent, Vector3(apron_x + apron_thick * 0.5 + 0.004, apron_y - 0.01, 0.0),
		Vector3(0.012, 0.085, 0.34), Color.WHITE)
	tray.material_override = dark_trim
	var tray_trim := T.box(parent, Vector3(apron_x + apron_thick * 0.5 + 0.008, apron_y + 0.036, 0.0),
		Vector3(0.008, 0.009, 0.35), Color.WHITE)
	tray_trim.material_override = chrome

	# Sturdy commercial square legs anchored directly into the cabinet corners + chrome levelers.
	var leg_h := T.H - P.WELL_DEPTH - 0.034
	var leg_x := P.HALF.x + 0.094
	var leg_z := P.HALF.y + 0.058
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var leg := T.box(parent, Vector3(sx * leg_x, 0.032 + leg_h * 0.5, sz * leg_z),
				Vector3(0.132, leg_h, 0.132), Color.WHITE)
			leg.material_override = wood
			var foot := T.box(parent, Vector3(sx * leg_x, 0.016, sz * leg_z),
				Vector3(0.142, 0.032, 0.142), Color.WHITE)
			foot.material_override = chrome

	for segment in physics.rails: _cushion(parent,segment)

	# Cast brushed-metal pocket castings ("ferrinhos") at all 4 corners and 2 middle pockets.
	for sx: float in [-1.0, 1.0]:
		for sy: float in [-1.0, 1.0]:
			_corner_casting(parent, sx, sy, chrome, liner_mat, rivet_mat)
		_side_casting(parent, sx, chrome, liner_mat, rivet_mat)

	var labels := Node3D.new()
	labels.name = "PocketLabels"
	parent.add_child(labels)
	labels.visible = false
	for i in P.POCKETS.size():
		var p: Vector2 = P.POCKETS[i]
		_pocket_liner(parent, p, P.WELL_TOP, 0.076, T.H - 0.012, T.H - 0.001, liner_mat)
		var well := MeshInstance3D.new()
		var shape := CylinderMesh.new()
		shape.top_radius = P.WELL_TOP
		shape.bottom_radius = P.WELL_BASE
		shape.height = P.WELL_DEPTH
		shape.cap_top = false
		shape.radial_segments = 48
		well.mesh = shape
		well.material_override = T.material(Color("#070807"), 0.96)
		well.material_override.cull_mode = BaseMaterial3D.CULL_DISABLED
		parent.add_child(well)
		well.position = Vector3(p.x, T.H - P.WELL_DEPTH * 0.5, p.y)
		var number := Label3D.new()
		number.text = str(i+1)
		number.font_size = 32
		number.pixel_size = 0.002
		number.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		labels.add_child(number)
		number.position = Vector3(p.x*1.15,T.H+0.085,p.y*1.07)

	if physics.pool_mode:
		T.line(parent,[Vector3(-P.HALF.x,T.H+0.0006,P.HALF.y*0.5),Vector3(P.HALF.x,T.H+0.0006,P.HALF.y*0.5)],Color("#9ec092"),0.0007)
		T.rod(parent,Vector3(P.FOOT_SPOT.x,T.H,P.FOOT_SPOT.y),Vector3(P.FOOT_SPOT.x,T.H+0.0006,P.FOOT_SPOT.y),0.0035,Color("#dcebd4"))
	else:
		T.line(parent,[Vector3(-P.HALF.x,T.H+0.0006,P.D_CENTER.y),Vector3(P.HALF.x,T.H+0.0006,P.D_CENTER.y)],Color("#a7ba93"),0.0007)
		var arc: Array[Vector3] = []
		for i in 65:
			var a := PI*i/64
			arc.append(Vector3(cos(a)*P.D_RADIUS,T.H+0.0006,P.D_CENTER.y+sin(a)*P.D_RADIUS))
		T.line(parent,arc,Color("#a7ba93"),0.0007)
		for p: Vector2 in P.SPOTS:
			T.rod(parent,Vector3(p.x,T.H,p.y),Vector3(p.x,T.H+0.0005,p.y),0.002,Color("#aec098"))

	load("res://game/billiards/bar_room.gd").build(parent)
	for z in [-0.75,0.75]:
		var light := OmniLight3D.new()
		light.position = Vector3(0,T.H+1.57,z)
		light.light_color = Color("#fff6e6")
		light.light_energy = 1.05
		light.omni_range = 5.5
		light.add_to_group("bar_mesa")
		parent.add_child(light)
