extends SubViewportContainer
## Lightweight original 3D models; all positions and dimensions are fictional.
var viewport3d: SubViewport
var scene3d: Node3D
var buildings_node: Node3D
var camera: Camera3D
var angle: float = 0.65
var distance: float = 22.0
var dragging = false
var last_signature = ""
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
	scene3d.add_child(light)
	var env = WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("263e49")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("b7c8d7")
	env.environment.ambient_light_energy = 0.7
	scene3d.add_child(env)
	box(scene3d, Vector3(0,-0.25,0), Vector3(16,0.5,16), Color("657e53"))
	for i in range(-4,5,4):
		box(scene3d,Vector3(i,0.02,0),Vector3(0.38,0.06,15.5),Color("666b6b"))
		box(scene3d,Vector3(0,0.02,i),Vector3(15.5,0.06,0.38),Color("666b6b"))
	buildings_node = Node3D.new()
	scene3d.add_child(buildings_node)
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.current = true
	scene3d.add_child(camera)
	update_camera()
func box(parent: Node3D, position3d: Vector3, dimensions: Vector3, color: Color):
	var item = MeshInstance3D.new()
	var mesh = BoxMesh.new()
	mesh.size = dimensions
	item.mesh = mesh
	var material = StandardMaterial3D.new()
	material.albedo_color = color
	item.material_override = material
	parent.add_child(item)
	item.position = position3d
	return item
func refresh(site: Dictionary, formations: int, conditions: Dictionary = {}):
	if not is_instance_valid(buildings_node):
		return
	var signature = JSON.stringify(site) + str(formations) + JSON.stringify(conditions)
	if signature == last_signature:
		return
	last_signature = signature
	for child in buildings_node.get_children():
		buildings_node.remove_child(child)
		child.queue_free()
	var plot = 0
	for kind in site:
		for i in range(mini(int(site[kind]),16-plot)):
			var p = Vector3(-6+4*(plot%4),0,-6+4*floori(plot/4.0))
			var health = int(conditions.get(kind,100))
			if health == 0:
				for j in range(4):
					box(buildings_node,p+Vector3(-0.9+j*0.6,0.1,0.3*(j%2)),Vector3(0.45,0.2,0.65),Color("665b52"))
			elif kind == "Settlement":
				for j in range(4):
					var height = 0.55+0.16*i
					var q = p+Vector3((j%2)*1.2-0.6,height/2,floori(j/2.0)*1.2-0.6)
					box(buildings_node,q,Vector3(0.85,height,0.85),Color("d1c4a7"))
					box(buildings_node,q+Vector3(0,height/2,0),Vector3(0.95,0.14,0.95),Color("8b6351"))
			elif kind == "Gold mine":
				box(buildings_node,p+Vector3(0,0.06,0),Vector3(2.7,0.12,2.6),Color("aa9062"))
				box(buildings_node,p+Vector3(-0.6,0.7,0),Vector3(0.6,1.4,0.6),Color("5a5350"))
				box(buildings_node,p+Vector3(0.7,0.25,0.4),Vector3(1.2,0.5,0.9),Color("c7a85e"))
			elif kind == "Oil refinery":
				for j in range(3):
					box(buildings_node,p+Vector3(-0.8+j*0.8,0.65,0),Vector3(0.55,1.3,0.55),Color("b3b9b7"))
				box(buildings_node,p+Vector3(0,0.2,0.8),Vector3(2.5,0.4,0.7),Color("687e88"))
			elif kind == "Farm":
				for j in range(5):
					box(buildings_node,p+Vector3(-1+j*0.5,0.09,0),Vector3(0.32,0.18,2.4),Color("9db55a"))
			elif kind == "Factory":
				box(buildings_node,p+Vector3(0,0.65,0),Vector3(2.5,1.3,2.3),Color("a6a6a0"))
				box(buildings_node,p+Vector3(0,1.4,0),Vector3(2.7,0.2,2.5),Color("465b65"))
				box(buildings_node,p+Vector3(0.8,1.4,0.7),Vector3(0.35,2.8,0.35),Color("8c6d58"))
			else:
				box(buildings_node,p+Vector3(0,0.55,0),Vector3(2.1,1.1,2.3),Color("b6b7aa"))
				box(buildings_node,p+Vector3(-0.7,1.3,0),Vector3(0.4,2.6,0.4),Color("8795a2"))
			if health > 0 and health < 100:
				box(buildings_node,p+Vector3(0,0.12,1.3),Vector3(2.4,0.24,0.18),Color("d17a58"))
			plot += 1
	for i in range(mini(formations,8)):
		var p = Vector3(-6.7,0, -6+i*1.7)
		box(buildings_node,p+Vector3(0,0.2,0),Vector3(0.85,0.4,1.25),Color("52634b"))
		box(buildings_node,p+Vector3(0,0.5,0),Vector3(0.5,0.25,0.65),Color("6e805a"))
func update_camera():
	if not is_instance_valid(camera):
		return
	camera.position = Vector3(sin(angle)*17,17,cos(angle)*17)
	camera.look_at(Vector3.ZERO,Vector3.UP)
	camera.size = distance
func orbit(amount: float):
	angle += amount
	update_camera()
func zoom_view(factor: float):
	distance = clampf(distance*factor,9,32)
	update_camera()
func _gui_input(event):
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			dragging = event.pressed
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom_view(0.9)
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom_view(1.1)
	elif event is InputEventMouseMotion and dragging:
		orbit(event.relative.x*0.01)
