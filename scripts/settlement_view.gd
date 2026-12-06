extends SubViewportContainer
## Lightweight original 3D models; all positions and dimensions are fictional.
var viewport3d: SubViewport
var scene3d: Node3D
var buildings_node: Node3D
var camera: Camera3D
var angle: float = 0.65
var distance: float = 34.0
var dragging = false
var last_signature = ""
var materials: Dictionary = {}
var unit_box = BoxMesh.new()
signal plot_chosen(plot: int)
var press_at: Vector2
func _ready():
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	viewport3d = SubViewport.new()
	viewport3d.size = Vector2i(720,400)
	viewport3d.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport3d.own_world_3d = true
	add_child(viewport3d)
	scene3d = Node3D.new()
	viewport3d.add_child(scene3d)
	var light = DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-55,-35,0)
	light.light_energy = 1.2
	light.shadow_enabled = true
	light.directional_shadow_max_distance = 70.0
	scene3d.add_child(light)
	var env = WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("263e49")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("b7c8d7")
	env.environment.ambient_light_energy = 0.7
	scene3d.add_child(env)
	box(scene3d, Vector3(0,-0.25,0), Vector3(24,0.5,24), Color("657e53"))
	box(scene3d,Vector3(0,-0.64,0),Vector3(25.5,0.35,25.5),Color("394d43"))
	for i in range(-12,13,4):
		box(scene3d,Vector3(i,0.02,0),Vector3(0.38,0.06,23.5),Color("666b6b"))
		box(scene3d,Vector3(0,0.02,i),Vector3(23.5,0.06,0.38),Color("666b6b"))
	buildings_node = Node3D.new()
	scene3d.add_child(buildings_node)
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.current = true
	scene3d.add_child(camera)
	update_camera()
func box(parent: Node3D, position3d: Vector3, dimensions: Vector3, color: Color):
	var item = MeshInstance3D.new()
	item.mesh = unit_box
	item.scale = dimensions
	item.material_override = surface(color)
	parent.add_child(item)
	item.position = position3d
	return item
func refresh(site: Dictionary, formations: int, conditions: Dictionary = {}, layout: Dictionary = {}, selected: int = -1):
	if not is_instance_valid(buildings_node):
		return
	var signature = JSON.stringify(site) + str(formations) + JSON.stringify(conditions) + JSON.stringify(layout) + str(selected)
	if signature == last_signature:
		return
	last_signature = signature
	for child in buildings_node.get_children():
		buildings_node.remove_child(child)
		child.queue_free()
	var assigned = layout.duplicate()
	if assigned.is_empty():
		var next_plot = 0
		for kind in site:
			for _i in range(mini(int(site[kind]),36-next_plot)):
				assigned[next_plot] = kind
				next_plot += 1
	var used: Dictionary = {}
	for plot in range(36):
		var p = plot_position(plot)
		var occupied = assigned.has(plot)
		var tile_color = Color("e0b65c") if plot == selected else (Color("52644d") if occupied else Color("84986b").lerp(Color("70835e"),float((plot*7)%5)/8.0))
		box(buildings_node,p+Vector3(0,0.025,0),Vector3(3.6,0.05,3.6),tile_color)
		var label = Label3D.new()
		label.text = "%02d" % (plot+1) if not occupied else "%02d · %s" % [plot+1,assigned[plot]]
		label.font_size = 38
		label.pixel_size = 0.009
		label.modulate = Color("f4ecd8")
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.position = p + Vector3(0,0.3,1.65)
		label.outline_size = 8
		buildings_node.add_child(label)
		if not occupied:
			continue
		var kind = str(assigned[plot])
		var i = int(used.get(kind,0))
		used[kind] = i + 1
		if i >= int(site.get(kind,0)):
			box(buildings_node,p+Vector3(0,0.12,0),Vector3(2.7,0.2,2.7),Color("b59c68"))
			continue
		var health = int(conditions.get(kind,100))
		if health == 0:
			for j in range(4):
				box(buildings_node,p+Vector3(-0.9+j*0.6,0.1,0.3*(j%2)),Vector3(0.45,0.2,0.65),Color("665b52"))
		elif kind == "Settlement":
			for j in range(4):
				var height = 0.55+0.16*i
				var q = p+Vector3((j%2)*1.2-0.6,height/2,floori(j/2.0)*1.2-0.6)
				box(buildings_node,q,Vector3(0.85,height,0.85),Color("d1c4a7"))
				roof(q+Vector3(0,height/2,0),0.62,0.3,Color("8b6351"))
				box(buildings_node,q+Vector3(0,0.03,0.44),Vector3(0.26,0.23,0.04),Color("405d68"))
				box(buildings_node,q+Vector3(0.44,0.03,0),Vector3(0.04,0.23,0.26),Color("405d68"))
		elif kind == "Road":
			box(buildings_node,p+Vector3(0,0.085,0),Vector3(3.6,0.09,1.3),Color("343b40"))
			for j in range(3):
				box(buildings_node,p+Vector3(-1.2+j*1.2,0.14,0),Vector3(0.6,0.015,0.06),Color("e2d5a1"))
			for neighbor in [plot-6,plot+6]:
				if assigned.get(neighbor,"") == "Road":
					box(buildings_node,p+Vector3(0,0.085,signi(neighbor-plot)*1.0),Vector3(1.3,0.09,2),Color("343b40"))
		elif kind == "Gold mine":
			box(buildings_node,p+Vector3(0,0.06,0),Vector3(2.7,0.12,2.6),Color("aa9062"))
			for x in [-0.95,-0.25]:
				for z in [-0.4,0.4]:
					box(buildings_node,p+Vector3(x,0.85,z),Vector3(0.12,1.7,0.12),Color("5a5350"))
			box(buildings_node,p+Vector3(-0.6,1.7,0),Vector3(1,0.22,1),Color("7c7770"))
			cylinder(buildings_node,p+Vector3(-0.6,1.95,0),0.36,0.3,Color("c7a85e"))
			box(buildings_node,p+Vector3(0.7,0.25,0.4),Vector3(1.2,0.5,0.9),Color("c7a85e"))
		elif kind == "Oil refinery":
			for j in range(3):
				cylinder(buildings_node,p+Vector3(-0.8+j*0.8,0.65,0),0.31,1.3,Color("b3b9b7"))
				cylinder(buildings_node,p+Vector3(-0.8+j*0.8,1.34,0),0.34,0.08,Color("667d87"))
			box(buildings_node,p+Vector3(0,0.2,0.8),Vector3(2.5,0.4,0.7),Color("687e88"))
		elif kind == "Farm":
			for j in range(5):
				box(buildings_node,p+Vector3(-1+j*0.5,0.09,0),Vector3(0.32,0.18,2.4),Color("9db55a"))
		elif kind == "Factory":
			box(buildings_node,p+Vector3(0,0.65,0),Vector3(2.5,1.3,2.3),Color("a6a6a0"))
			box(buildings_node,p+Vector3(0,1.4,0),Vector3(2.7,0.2,2.5),Color("465b65"))
			cylinder(buildings_node,p+Vector3(0.8,1.4,0.7),0.19,2.8,Color("8c6d58"))
			for j in range(4):
				box(buildings_node,p+Vector3(-0.9+j*0.6,0.85,1.17),Vector3(0.4,0.38,0.03),Color("38535d"))
			box(buildings_node,p+Vector3(-0.65,0.45,-1.17),Vector3(0.9,0.8,0.04),Color("59656a"))
		else:
			box(buildings_node,p+Vector3(0,0.55,0),Vector3(2.1,1.1,2.3),Color("b6b7aa"))
			cylinder(buildings_node,p+Vector3(-0.7,1.3,0),0.24,2.6,Color("8795a2"))
			for j in range(3):
				box(buildings_node,p+Vector3(-0.65+j*0.65,0.25,1.35),Vector3(0.45,0.5,0.35),Color("566c76"))
				cylinder(buildings_node,p+Vector3(-0.65+j*0.65,0.65,1.35),0.12,0.4,Color("957f63"))
		if health > 0 and health < 100:
			box(buildings_node,p+Vector3(0,0.12,1.3),Vector3(2.4,0.24,0.18),Color("d17a58"))
	for i in range(mini(formations,8)):
		var p = Vector3(-11.5,0, -9+i*2.2)
		box(buildings_node,p+Vector3(0,0.2,0),Vector3(0.85,0.4,1.25),Color("52634b"))
		box(buildings_node,p+Vector3(0,0.5,0),Vector3(0.5,0.25,0.65),Color("6e805a"))
		for side in [-1,1]:
			box(buildings_node,p+Vector3(side*0.43,0.13,0),Vector3(0.2,0.26,1.35),Color("303a32"))
		box(buildings_node,p+Vector3(0,0.53,-0.48),Vector3(0.12,0.12,0.8),Color("596d4d"))
func update_camera():
	if not is_instance_valid(camera):
		return
	camera.position = Vector3(sin(angle)*26,26,cos(angle)*26)
	camera.look_at(Vector3.ZERO,Vector3.UP)
	camera.size = distance
func orbit(amount: float):
	angle += amount
	update_camera()
func zoom_view(factor: float):
	distance = clampf(distance*factor,10,46)
	update_camera()
func plot_position(plot: int) -> Vector3:
	return Vector3(-10+4*(plot%6),0,-10+4*floori(plot/6.0))

func _gui_input(event):
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			dragging = event.pressed
			if event.pressed:
				press_at = event.position
			elif press_at.distance_to(event.position) < 8 and is_instance_valid(camera) and size.x > 0 and size.y > 0:
				var point = event.position * Vector2(viewport3d.size) / size
				var origin = camera.project_ray_origin(point)
				var direction = camera.project_ray_normal(point)
				var hit = Plane(Vector3.UP, 0.0).intersects_ray(origin, direction)
				if hit != null and absf(hit.x) < 12 and absf(hit.z) < 12:
					var col = clampi(floori((hit.x+12)/4),0,5)
					var row = clampi(floori((hit.z+12)/4),0,5)
					plot_chosen.emit(row*6+col)
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom_view(0.9)
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom_view(1.1)
	elif event is InputEventMouseMotion and dragging:
		orbit(event.relative.x*0.01)

func cylinder(parent: Node3D, point: Vector3, radius: float, height: float, color: Color):
	var item = MeshInstance3D.new()
	var mesh = CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 12
	item.mesh = mesh
	item.material_override = surface(color)
	parent.add_child(item)
	item.position = point

func surface(color: Color) -> StandardMaterial3D:
	if not materials.has(color):
		var material = StandardMaterial3D.new()
		material.albedo_color = color
		material.roughness = 0.86
		materials[color] = material
	return materials[color]

func roof(point: Vector3, radius: float, height: float, color: Color):
	var mesh = CylinderMesh.new()
	mesh.top_radius = 0.0
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 4
	mesh.rings = 1
	var item = MeshInstance3D.new()
	item.mesh = mesh
	item.material_override = surface(color)
	buildings_node.add_child(item)
	item.position = point + Vector3(0,height/2,0)
	item.rotation.y = PI/4.0
