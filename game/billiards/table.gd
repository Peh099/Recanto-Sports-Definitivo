extends RefCounted
const P := preload("res://game/billiards/physics.gd")
const H := 0.78
const COLORS := [Color("#f8f4dd"),Color("#d32f36"),Color("#efcc32"),Color("#279353"),Color("#74442e"),Color("#2273ba"),Color("#ed8caa"),Color("#161a24")]

static func material(color: Color, roughness := 0.55) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	return m

static func box(parent: Node3D, at: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	node.mesh = mesh
	node.material_override = material(color)
	parent.add_child(node)
	node.position = at
	return node

static func rod(parent: Node3D, a: Vector3, b: Vector3, radius: float, color: Color, end_radius := -1.0) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius if end_radius < 0 else end_radius
	mesh.bottom_radius = radius
	mesh.height = maxf(0.0001,a.distance_to(b))
	mesh.radial_segments = 16
	node.mesh = mesh
	node.material_override = material(color,0.32)
	parent.add_child(node)
	node.position = (a+b)*0.5
	var along := (b-a).normalized()
	var right := along.cross(Vector3.FORWARD if absf(along.z) < 0.9 else Vector3.RIGHT).normalized()
	node.basis = Basis(right,along,right.cross(along)).orthonormalized()
	return node

static func line(parent: Node3D, points: Array[Vector3], color: Color, width := 0.0015) -> void:
	for i in range(points.size()-1): rod(parent,points[i],points[i+1],width,color)

static func build(parent: Node3D, physics: RefCounted) -> void:
	box(parent,Vector3(0,-0.045,0),Vector3(10,0.08,11),Color("#202531"))
	for x in range(-5,6): box(parent,Vector3(x,-0.002,0),Vector3(0.009,0.001,11),Color("#333a43"))
	for x in [-0.56,0.56]:
		for z in [-1.12,1.12]:
			rod(parent,Vector3(x,0.03,z),Vector3(x,H-0.12,z),0.08,Color("#2e2321"),0.06)
	# Slate and cloth are triangulated around six openings, not painted circles.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nx := 100
	var nz := 200
	for ix in nx:
		for iz in nz:
			var a := Vector2(lerpf(-P.HALF.x,P.HALF.x,float(ix)/nx),lerpf(-P.HALF.y,P.HALF.y,float(iz)/nz))
			var b := a+Vector2(2*P.HALF.x/nx,2*P.HALF.y/nz)
			var middle := (a+b)*0.5
			var hole := false
			for pocket: Vector2 in P.POCKETS:
				if middle.distance_to(pocket) < P.POCKET_R+0.006: hole = true
			if hole: continue
			for q: Vector2 in [a,Vector2(a.x,b.y),b,a,b,Vector2(b.x,a.y)]:
				st.set_normal(Vector3.UP)
				st.set_uv(q*8)
				st.add_vertex(Vector3(q.x,H,q.y))
	var cloth := MeshInstance3D.new()
	cloth.mesh = st.commit()
	var cloth_mat := ShaderMaterial.new()
	cloth_mat.shader = load("res://game/billiards/cloth.gdshader")
	cloth.material_override = cloth_mat
	parent.add_child(cloth)
	for rail in physics.rails:
		var a: Vector2 = rail[0]
		var b: Vector2 = rail[1]
		rod(parent,Vector3(a.x,H+0.023,a.y),Vector3(b.x,H+0.023,b.y),0.026,Color("#174f45"))
	for side in [-1,1]:
		for end in [-1,1]:
			box(parent,Vector3(side*0.75,H-0.015,end*0.68),Vector3(0.14,0.19,1.16),Color("#59372d"))
		box(parent,Vector3(0,H-0.015,side*1.385),Vector3(1.46,0.19,0.14),Color("#59372d"))
		for d in [-0.95,-0.32,0.32,0.95]:
			rod(parent,Vector3(side*0.75,H+0.083,d),Vector3(side*0.75,H+0.086,d),0.009,Color("#e8d6ab"))
	for index in P.POCKETS.size():
		var p: Vector2 = P.POCKETS[index]
		rod(parent,Vector3(p.x,H-0.19,p.y),Vector3(p.x,H-0.01,p.y),0.071,Color("#090e14"))
		var number := Label3D.new()
		number.text = str(index+1)
		number.font_size = 32
		number.pixel_size = 0.0016
		number.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		parent.add_child(number)
		number.position = Vector3(p.x*1.2,H+0.14,p.y*1.07)
	line(parent,[Vector3(-P.HALF.x,H+0.001,P.D_CENTER.y),Vector3(P.HALF.x,H+0.001,P.D_CENTER.y)],Color("#c0ceab"),0.001)
	var arc: Array[Vector3] = []
	for i in 65:
		var t := PI*i/64.0
		arc.append(Vector3(cos(t)*P.D_RADIUS,H+0.002,P.D_CENTER.y+sin(t)*P.D_RADIUS))
	line(parent,arc,Color("#c0ceab"),0.001)
	for p: Vector2 in P.SPOTS:
		rod(parent,Vector3(p.x,H,p.y),Vector3(p.x,H+0.001,p.y),0.003,Color("#dbdebc"))
	# Original Recanto room: table lamp, warm panels, spectator benches.
	for side in [-1,1]:
		box(parent,Vector3(side*3,1.4,0),Vector3(0.12,2.8,7),Color("#202b34"))
		box(parent,Vector3(side*2.65,0.3,0),Vector3(0.5,0.6,3.6),Color("#59372d"))
	box(parent,Vector3(0,1.4,-3.6),Vector3(6,2.8,0.1),Color("#233c3d"))
	var brand := Label3D.new()
	brand.text = "RECANTO\nSINUCA BRASILEIRA"
	brand.font = preload("res://game/ui/recanto/BarlowCondensed-ExtraBold.ttf")
	brand.font_size = 72
	brand.pixel_size = 0.005
	parent.add_child(brand)
	brand.position = Vector3(0,1.8,-3.52)
	for z in [-0.65,0.65]:
		box(parent,Vector3(0,2.75,z),Vector3(1.25,0.09,0.35),Color("#bf9b61"))
		var light := OmniLight3D.new()
		light.position = Vector3(0,2.45,z)
		light.light_color = Color("#fff0d5")
		light.light_energy = 1.1
		light.omni_range = 5.0
		parent.add_child(light)

static func ball(parent: Node3D, id: int) -> Node3D:
	var root := Node3D.new()
	parent.add_child(root)
	var node := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = P.R
	mesh.height = 2*P.R
	mesh.radial_segments = 32
	mesh.rings = 16
	node.mesh = mesh
	var m := material(COLORS[id],0.18)
	m.clearcoat_enabled = true
	m.clearcoat = 0.5
	node.material_override = m
	root.add_child(node)
	if id > 0:
		var number := Label3D.new()
		number.text = str(id)
		number.font_size = 48
		number.pixel_size = 0.00055
		number.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		number.position.y = P.R+0.008
		number.modulate = Color.WHITE
		root.add_child(number)
	return root
