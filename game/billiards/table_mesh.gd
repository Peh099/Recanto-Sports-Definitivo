extends RefCounted
## Full-size Brazilian table. The visual nose follows the collision segments.
const T := preload("res://game/billiards/table.gd")
const P := preload("res://game/billiards/physics.gd")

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
	var m := T.material(Color("#256c32"),0.88)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	node.material_override = m
	parent.add_child(node)

static func _ring(parent: Node3D, center: Vector2, inner: float, outer: float, height: float, color: Color) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 64:
		var a := Vector2.from_angle(TAU*i/64)
		var b := Vector2.from_angle(TAU*(i+1)/64)
		for p: Vector2 in [center+a*inner,center+b*outer,center+a*outer,center+a*inner,center+b*inner,center+b*outer]:
			st.set_normal(Vector3.UP)
			st.add_vertex(Vector3(p.x,height,p.y))
	var node := MeshInstance3D.new()
	node.mesh = st.commit()
	var metal := T.material(color,0.24)
	metal.metallic = 0.88
	metal.metallic_specular = 0.82
	node.material_override = metal
	node.material_override.cull_mode = BaseMaterial3D.CULL_DISABLED
	parent.add_child(node)

static func build(parent: Node3D, physics: RefCounted) -> void:
	var wood := ShaderMaterial.new()
	wood.shader = load("res://game/billiards/wood.gdshader")
	var cloth := ShaderMaterial.new()
	cloth.shader = load("res://game/billiards/cloth.gdshader")
	var felt := _polygon(parent,felt_outline(),T.H,cloth)
	felt.name = "Pano"
	var floor_mat := T.material(Color("#24201c"),0.56)
	var floor := T.box(parent,Vector3(0,-0.04,0),Vector3(10,0.08,10),Color.WHITE)
	floor.material_override = floor_mat
	for i in range(-15,16):
		T.box(parent,Vector3(i*0.32,0.001,0),Vector3(0.004,0.001,10),Color("#161512"))
	# Cabinet, recessed slate bed, rails and brass trim; top is 83.6 cm.
	for side in [-1,1]:
		var end := T.box(parent,Vector3(0,T.H-0.14,side*(P.HALF.y+0.105)),Vector3(P.HALF.x*2-0.20,0.25,0.145),Color.WHITE)
		end.material_override = wood
		for sign_z in [-1,1]:
			var apron := T.box(parent,Vector3(side*(P.HALF.x+0.105),T.H-0.14,sign_z*(P.HALF.y*0.5+0.04)),Vector3(0.145,0.25,P.HALF.y-0.20),Color.WHITE)
			apron.material_override = wood
			var rail := T.box(parent,Vector3(side*(P.HALF.x+0.105),T.H+0.024,sign_z*(P.HALF.y*0.5+0.018)),Vector3(0.15,0.064,P.HALF.y-0.15),Color.WHITE)
			rail.material_override = wood
		var end_rail := T.box(parent,Vector3(0,T.H+0.024,side*(P.HALF.y+0.105)),Vector3(P.HALF.x*2-0.15,0.064,0.15),Color.WHITE)
		end_rail.material_override = wood
		T.box(parent,Vector3(side*(P.HALF.x+0.18),T.H-0.045,0),Vector3(0.005,0.009,P.HALF.y*2+0.25),Color("#9b7841"))
		for z in [-P.HALF.y*0.75,-P.HALF.y*0.25,P.HALF.y*0.25,P.HALF.y*0.75]:
			var marker := T.box(parent,Vector3(side*(P.HALF.x+0.11),T.H+0.057,z),Vector3(0.012,0.001,0.012),Color("#d2c39a"))
			marker.rotation.y = PI*0.25
	for x in [-P.HALF.x*0.8,P.HALF.x*0.8]:
		for z in [-P.HALF.y*0.8,P.HALF.y*0.8]:
			var leg := T.rod(parent,Vector3(x,0.03,z),Vector3(x,T.H-0.13,z),0.085,Color.WHITE,0.065)
			leg.material_override = wood
			T.rod(parent,Vector3(x,0.015,z),Vector3(x,0.045,z),0.09,Color("#8d774c"))
	for segment in physics.rails: _cushion(parent,segment)
	var labels := Node3D.new()
	labels.name = "PocketLabels"
	parent.add_child(labels)
	labels.visible = false
	for i in P.POCKETS.size():
		var p: Vector2 = P.POCKETS[i]
		var well := MeshInstance3D.new()
		var shape := CylinderMesh.new()
		shape.top_radius = P.POCKET_R+0.008
		shape.bottom_radius = P.POCKET_R*0.8
		shape.height = 0.22
		shape.cap_top = false
		shape.radial_segments = 48
		well.mesh = shape
		well.material_override = T.material(Color("#090b08"),0.95)
		well.material_override.cull_mode = BaseMaterial3D.CULL_DISABLED
		parent.add_child(well)
		well.position = Vector3(p.x,T.H-0.105,p.y)
		# Metal plate fills the cutout around the pocket; the dark mouth stays unchanged.
		_ring(parent,p,P.POCKET_R+0.008,P.POCKET_R+0.092,T.H-0.002,Color("#7e878b"))
		_ring(parent,p,P.POCKET_R+0.002,P.POCKET_R+0.028,T.H+0.004,Color("#211d13"))
		var number := Label3D.new()
		number.text = str(i+1)
		number.font_size = 32
		number.pixel_size = 0.002
		number.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		labels.add_child(number)
		number.position = Vector3(p.x*1.15,T.H+0.08,p.y*1.07)
	if physics.pool_mode:
		T.line(parent,[Vector3(-P.HALF.x,T.H+0.0006,P.HALF.y*0.5),Vector3(P.HALF.x,T.H+0.0006,P.HALF.y*0.5)],Color("#758a66"),0.0005)
		T.rod(parent,Vector3(P.FOOT_SPOT.x,T.H,P.FOOT_SPOT.y),Vector3(P.FOOT_SPOT.x,T.H+0.0005,P.FOOT_SPOT.y),0.002,Color("#aec098"))
	else:
		T.line(parent,[Vector3(-P.HALF.x,T.H+0.0006,P.D_CENTER.y),Vector3(P.HALF.x,T.H+0.0006,P.D_CENTER.y)],Color("#a7ba93"),0.0007)
		var arc: Array[Vector3] = []
		for i in 65:
			var a := PI*i/64
			arc.append(Vector3(cos(a)*P.D_RADIUS,T.H+0.0006,P.D_CENTER.y+sin(a)*P.D_RADIUS))
		T.line(parent,arc,Color("#a7ba93"),0.0007)
		for p: Vector2 in P.SPOTS:
			T.rod(parent,Vector3(p.x,T.H,p.y),Vector3(p.x,T.H+0.0005,p.y),0.002,Color("#aec098"))
		# Quiet club room; no floating lamps or oversized labels hiding the table.
	for side in [-1,1]:
		T.box(parent,Vector3(side*3,1.35,0),Vector3(0.12,2.7,8),Color("#303b35"))
		T.box(parent,Vector3(side*2.6,0.3,0),Vector3(0.45,0.6,3.4),Color("#282220"))
		T.box(parent,Vector3(0,1.35,side*3.7),Vector3(6,2.7,0.1),Color("#303b35"))
		T.box(parent,Vector3(0,0.5,side*3.62),Vector3(6,0.95,0.04),Color("#201b18"))
	for z in [-0.75,0.75]:
		var light := OmniLight3D.new()
		light.position = Vector3(0,2.4,z)
		light.light_color = Color("#fff3dd")
		light.light_energy = 0.85
		light.omni_range = 5
		parent.add_child(light)
