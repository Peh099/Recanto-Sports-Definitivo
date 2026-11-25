extends RefCounted
## Film-only art direction. Uses the game's athlete, with a physical night set.

static func paint(hex: String, roughness := 0.55, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(hex).srgb_to_linear()
	m.roughness = roughness
	m.metallic = metal
	return m

static func mesh(parent: Node3D, shape: Mesh, pos: Vector3, mat: Material) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = shape
	n.material_override = mat
	n.position = pos
	parent.add_child(n)
	return n

static func box(parent: Node3D, pos: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	var shape := BoxMesh.new()
	shape.size = size
	return mesh(parent,shape,pos,mat)

static func rod(parent: Node3D, a: Vector3, b: Vector3, radius: float, mat: Material) -> Node3D:
	var shape := CylinderMesh.new()
	shape.top_radius = radius
	shape.bottom_radius = radius
	shape.height = a.distance_to(b)
	shape.radial_segments = 12
	var n := mesh(parent,shape,(a+b)*0.5,mat)
	var y := a.direction_to(b)
	var x := Vector3.FORWARD.cross(y)
	if x.length_squared() < 0.001: x = Vector3.RIGHT.cross(y)
	x = x.normalized()
	n.basis = Basis(x,y,x.cross(y))
	return n

static func sphere(parent: Node3D, radius: float, mat: Material) -> MeshInstance3D:
	var shape := SphereMesh.new()
	shape.radius = radius
	shape.height = radius*2
	shape.radial_segments = 96
	shape.rings = 48
	return mesh(parent,shape,Vector3.ZERO,mat)

static func luminous(hex: String, energy := 2.0) -> StandardMaterial3D:
	var m := paint(hex)
	m.emission_enabled = true
	m.emission = Color(hex).srgb_to_linear()
	m.emission_energy_multiplier = energy
	return m

static func environment(root: Node3D) -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color('#050917').srgb_to_linear()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color('#8193b2').srgb_to_linear()
	env.ambient_light_energy = 0.42
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.92
	env.ssao_enabled = true
	env.ssao_radius = 0.5
	env.ssao_intensity = 1.15
	env.ssil_enabled = true
	env.ssil_intensity = 0.3
	env.glow_enabled = true
	env.glow_intensity = 0.18
	env.glow_bloom = 0.0
	env.fog_enabled = true
	env.fog_light_color = Color('#222d4a').srgb_to_linear()
	env.fog_density = 0.008
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.012
	env.volumetric_fog_albedo = Color('#7e8ba8').srgb_to_linear()
	env.volumetric_fog_emission = Color('#080d1b').srgb_to_linear()
	env.volumetric_fog_ambient_inject = 0.15
	var w := WorldEnvironment.new()
	w.environment = env
	root.add_child(w)

static func soft_light(parent: Node3D, pos: Vector3, target: Vector3, hex: String, energy: float, angle := 42.0) -> SpotLight3D:
	var light := SpotLight3D.new()
	parent.add_child(light)
	light.position = pos
	light.look_at(target)
	light.light_color = Color(hex)
	light.light_energy = energy
	light.spot_range = 28
	light.spot_angle = angle
	light.spot_attenuation = 0.6
	light.light_size = 0.7
	light.shadow_enabled = true
	light.shadow_blur = 2.0
	light.light_volumetric_fog_energy = 0.22
	return light

static func court(parent: Node3D) -> void:
	var floor_shader := Shader.new()
	floor_shader.code = """
shader_type spatial;
float hash(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
void fragment(){
 vec2 cell=floor(UV*650.0);
 float grain=mix(hash(cell),0.5,smoothstep(0.2,0.8,max(fwidth(UV.x*650.0),fwidth(UV.y*650.0))));
 float damp=0.5+0.5*sin(UV.x*19.0+sin(UV.y*15.0));
 ALBEDO=mix(vec3(0.012,0.021,0.035),vec3(0.026,0.039,0.052),grain*0.10+damp*0.35);
 ROUGHNESS=mix(0.40,0.58,damp);
 SPECULAR=0.35;
 METALLIC=0.0;
 NORMAL_MAP=vec3(0.5+(grain-0.5)*0.015,0.5+(grain-0.5)*0.015,1.0);
}
"""
	var floor_mat := ShaderMaterial.new()
	floor_mat.shader = floor_shader
	box(parent,Vector3(0,-0.09,0),Vector3(45,0.16,45),floor_mat)
	var stripe := paint('#b7b4aa',0.5)
	for x in [-5.0,5.0]: box(parent,Vector3(x,0.002,0),Vector3(0.035,0.004,16),stripe)
	for z in [-7.0,0.0,7.0]: box(parent,Vector3(0,0.002,z),Vector3(10,0.004,0.035),stripe)
	var metal := paint('#182136',0.4,0.65)
	var wood := paint('#473e3c',0.6)
	# Fence, seating and light fixtures are real geometry, not a flat backdrop.
	for x in [-7.8,7.8]:
		for z in [-10.0,-6.0,-2.0,2.0,6.0,10.0]:
			rod(parent,Vector3(x,0,z),Vector3(x,4.2,z),0.035,metal)
		for y in [0.4,2.0,4.1]: rod(parent,Vector3(x,y,-10),Vector3(x,y,10),0.024,metal)
		for row in range(19):
			var y := row*0.21+0.2
			rod(parent,Vector3(x,y,-10),Vector3(x,y,10),0.004,metal)
		for col in range(81):
			var z := -10+float(col)*0.25
			rod(parent,Vector3(x,0.2,z),Vector3(x,4,z),0.004,metal)
		for step in range(3):
			var pos := Vector3(x*0.78,0.25+step*0.28,-6.0-step*0.55)
			box(parent,pos,Vector3(2.5,0.08,0.45),wood)
			rod(parent,pos+Vector3(-1,-pos.y,0),pos+Vector3(-1,0,0),0.035,metal)
			rod(parent,pos+Vector3(1,-pos.y,0),pos+Vector3(1,0,0),0.035,metal)
	box(parent,Vector3(0,0.42,-11),Vector3(28,0.84,0.3),paint('#0c1223'))
	for x in [-8.0,-4.0,4.0,8.0]:
		rod(parent,Vector3(x,0,-9),Vector3(x,6,-9),0.065,metal)
		box(parent,Vector3(x,5.9,-8.9),Vector3(1.2,0.12,0.16),luminous('#dceaff',2.5))
	# Restrained practical lights carry the game's coral / mint / lavender palette.
	for i in range(21):
		var x := -10.0+i
		box(parent,Vector3(x,0.12,-10.7),Vector3(0.55,0.06,0.05),luminous(['#ff806e','#5bdec0','#b9a5ec'][i%3],1.2))

static func hoop(parent: Node3D) -> Node3D:
	var root := Node3D.new()
	parent.add_child(root)
	root.position = Vector3(0,2.65,-3.2)
	var metal := paint('#223047',0.32,0.7)
	rod(root,Vector3(0,-2.65,-1.0),Vector3(0,0.7,-1),0.07,metal)
	rod(root,Vector3(0,0.1,-1),Vector3(0,0.1,-0.3),0.055,metal)
	box(root,Vector3(0,0.38,-0.48),Vector3(1.4,0.9,0.045),paint('#9eaebe',0.22,0.25))
	var white := paint('#eee4d2',0.4)
	for x in [-0.23,0.23]: box(root,Vector3(x,0.24,-0.447),Vector3(0.018,0.32,0.008),white)
	for y in [0.08,0.40]: box(root,Vector3(0,y,-0.447),Vector3(0.47,0.018,0.008),white)
	var ring := TorusMesh.new()
	ring.inner_radius = 0.29
	ring.outer_radius = 0.315
	ring.rings = 64
	ring.ring_segments = 16
	mesh(root,ring,Vector3.ZERO,paint('#ed754e',0.28,0.25))
	var cord := paint('#c9d3d6',0.85)
	for k in range(24):
		var a := float(k)*TAU/24
		for j in range(5):
			var y0 := float(j)/5
			var y1 := float(j+1)/5
			var r0 := lerpf(0.30,0.18,y0)
			var r1 := lerpf(0.30,0.18,y1)
			var angle0 := a+(0.12 if j%2 == 1 else 0.0)
			var angle1 := a+(0.12 if (j+1)%2 == 1 else 0.0)
			rod(root,Vector3(cos(angle0)*r0,-y0*0.45,sin(angle0)*r0),Vector3(cos(angle1)*r1,-y1*0.45,sin(angle1)*r1),0.0035,cord)
	return root

static func net(parent: Node3D, height: float) -> Node3D:
	var root := Node3D.new()
	parent.add_child(root)
	root.position.z = -1.8
	var metal := paint('#233349',0.4,0.6)
	var rope := paint('#3b4555',0.8)
	for x in [-4.0,4.0]: rod(root,Vector3(x,0,0),Vector3(x,height+0.16,0),0.045,metal)
	for row in range(9):
		var y := height-float(row)*0.08
		rod(root,Vector3(-4,y,0),Vector3(4,y,0),0.004,rope)
	for col in range(81):
		var x := -4.0+float(col)*0.10
		rod(root,Vector3(x,height-0.64,0),Vector3(x,height,0),0.003,rope)
	box(root,Vector3(0,height+0.012,0),Vector3(8,0.045,0.025),paint('#d2d3c9',0.75))
	return root

static func racket(parent: Node3D) -> Node3D:
	var root := Node3D.new()
	parent.add_child(root)
	var graphite := paint('#152133',0.28,0.65)
	var accent := paint('#58cfae',0.32,0.25)
	var ring := TorusMesh.new()
	ring.inner_radius = 0.205
	ring.outer_radius = 0.221
	ring.rings = 96
	ring.ring_segments = 16
	var rim := mesh(root,ring,Vector3(0,0.46,0),accent)
	rim.rotation.x = PI/2
	rim.scale.x = 0.76
	rod(root,Vector3(-0.09,0.27,0),Vector3(0,0.13,0),0.009,graphite)
	rod(root,Vector3(0.09,0.27,0),Vector3(0,0.13,0),0.009,graphite)
	rod(root,Vector3(0,-0.07,0),Vector3(0,0.14,0),0.018,graphite)
	for i in range(13):
		var x := (i-6)*0.023
		var dy := sqrt(maxf(0,1-pow(x/0.158,2)))*0.204
		rod(root,Vector3(x,0.46-dy,0),Vector3(x,0.46+dy,0),0.0013,paint('#d6d9ca',0.7))
	for i in range(17):
		var y := (i-8)*0.023
		var dx := sqrt(maxf(0,1-pow(y/0.207,2)))*0.156
		rod(root,Vector3(-dx,0.46+y,0),Vector3(dx,0.46+y,0),0.0013,paint('#d6d9ca',0.7))
	for i in range(14):
		var wrap := TorusMesh.new()
		wrap.inner_radius = 0.018
		wrap.outer_radius = 0.020
		wrap.rings = 16
		wrap.ring_segments = 6
		mesh(root,wrap,Vector3(0,-0.06+i*0.013,0),paint('#323b4e',0.75))
	return root

static func neighborhood(parent: Node3D) -> void:
	var buildings := [
		preload("res://game/basketball/models/city/building-a.glb"),
		preload("res://game/basketball/models/city/building-d.glb"),
		preload("res://game/basketball/models/city/building-g.glb"),
	]
	for i in range(13):
		var building := buildings[i % buildings.size()].instantiate() as Node3D
		parent.add_child(building)
		building.position = Vector3((i - 6) * 3.5, 0, -13 - (i % 3) * 2.5)
		building.scale = Vector3.ONE * (1.6 + (i % 4) * 0.4)

static func tennis_surface(parent: Node3D) -> void:
	box(parent, Vector3(0, -0.034, 0), Vector3(19, 0.04, 27), paint("#34766e", 0.93))
	var stripe := paint("#e1dec9", 0.9)
	for x in [-8.0, 8.0]:
		box(parent, Vector3(x, -0.012, 0), Vector3(0.075, 0.008, 24), stripe)
	for z in [-12.0, 0.0, 12.0]:
		box(parent, Vector3(0, -0.012, z), Vector3(16, 0.008, 0.075), stripe)
