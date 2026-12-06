extends Control
signal changed
signal notice(message: String)
var game
var texture: Texture2D = preload("res://assets/relief.jpg")
var shapes: Array = []
var selected: int = -1
var unit: int = -1
var zoom: float = 1.0
var center: Vector2 = Vector2(450,210)
var dragging: bool = false
var down: Vector2
var last: Vector2
var drag_unit: int = -1
var dragged: bool = false
var touch_points: Dictionary = {}
var pinch: bool = false
var political: bool = true
var display_mode: int = 0
var replay_index = -1
var compare_replay = false
var label_font = ThemeDB.fallback_font
func setup(campaign):
	game = campaign
	replay_index = -1
	shapes.clear()
	unit = -1
	drag_unit = -1
	dragging = false
	dragged = false
	pinch = false
	touch_points.clear()
	selected = game.home
	for s in game.world.sectors:
		var parts: Array = []
		for raw in s.polys:
			var p = PackedVector2Array()
			for xy in raw:
				p.append(Vector2(float(xy[0]),float(xy[1])))
			parts.append(p)
		shapes.append(parts)
	focus_home()
func fit_scale() -> float:
	return maxf(0.01,minf(size.x/900.0,size.y/450.0))
func scale_factor() -> float:
	return fit_scale()*zoom
func screen(p: Vector2) -> Vector2:
	return (p-center)*scale_factor()+size*0.5
func map_pos(p: Vector2) -> Vector2:
	return (p-size*0.5)/scale_factor()+center
func position_of(id: int) -> Vector2:
	var xy = game.world.sectors[id].xy
	return Vector2(float(xy[0]),float(xy[1]))
func focus_home():
	if game.home >= 0:
		center = position_of(game.home)
		zoom = 5.0
	queue_redraw()
func focus_world():
	center = Vector2(450,210)
	zoom = 1.0
	queue_redraw()
func zoom_at(p: Vector2, factor: float):
	var anchor = map_pos(p)
	zoom = clampf(zoom*factor,0.8,45.0)
	center = anchor-(p-size*0.5)/scale_factor()
	queue_redraw()
func sector_at(p: Vector2) -> int:
	var point = map_pos(p)
	for i in range(shapes.size()-1,-1,-1):
		for poly in shapes[i]:
			if Geometry2D.is_point_in_polygon(point,poly):
				return i
	return -1
func unit_at(p: Vector2) -> int:
	for id in game.units:
		if screen(position_of(int(game.units[id].sector))).distance_to(p) <= 22:
			return int(id)
	return -1
func _draw():
	if game == null:
		return
	draw_rect(Rect2(Vector2.ZERO,size),Color("172d39"))
	draw_texture_rect(texture,Rect2(screen(Vector2(0,-15)),Vector2(900,450)*scale_factor()),false)
	var frame = game.replay[replay_index] if replay_index >= 0 else {}
	var prior_frame = game.replay[replay_index - 1] if replay_index > 0 and compare_replay else {}
	for i in range(shapes.size()):
		var control = int(frame.control[i]) if not frame.is_empty() else game.controller(i)
		var original = int(frame.owners[i]) if not frame.is_empty() else int(game.owner[i])
		var changed_control = not prior_frame.is_empty() and (int(prior_frame.control[i]) != control or int(prior_frame.owners[i]) != original)
		var color = Color.from_hsv(fmod(float(control)*0.618,1.0),0.35,0.74,0.37)
		if control == game.nation:
			color = Color(0.28,0.72,0.47,0.48)
		if control != original:
			color = color.lerp(Color(0.92,0.53,0.21,0.68), 0.5)
		if display_mode == 2 and replay_index < 0:
			var site = game.buildings.get(str(i),{})
			var level = 0.0
			for kind in ["Factory","Gold mine","Oil refinery","Power station","Farm"]:
				level += game.output_level(i,kind) if site.has(kind) else 0.0
			color = Color("253e40").lerp(Color("e2bb61"),minf(level/10.0,1.0))
			color.a = 0.72
		if display_mode == 3 and replay_index < 0:
			color = Color(0.19,0.29,0.32,0.45) if control != game.nation else Color(0.24,0.63,0.43,0.55)
			if game.wars.has(control):
				color = Color(0.8,0.25,0.22,0.65)
		if changed_control:
			color = Color(0.95,0.69,0.25,0.73)
		for poly in shapes[i]:
			var points = PackedVector2Array()
			var bounds = Rect2(screen(poly[0]),Vector2.ZERO)
			for p in poly:
				var q = screen(p)
				points.append(q)
				bounds = bounds.expand(q)
			if not bounds.intersects(Rect2(Vector2.ZERO,size)):
				continue
			if political or replay_index >= 0:
				draw_colored_polygon(points,color)
			points.append(points[0])
			draw_polyline(points,Color("e3c783") if i == selected else Color(0.09,0.16,0.15,0.62),2.5 if i == selected else 0.8,true)
	if zoom >= 3.0:
		var labels: Array[Rect2] = []
		for c in game.world.places:
			var p = screen(Vector2(float(c[1]),float(c[2])))
			if not Rect2(Vector2(0,0),size).has_point(p):
				continue
			var t = str(c[0]); var bounds = Rect2(p+Vector2(4,-13),Vector2(t.length()*7+5,16))
			var overlaps = false
			for previous in labels:
				if previous.intersects(bounds):
					overlaps = true
					break
			if overlaps:
				continue
			labels.append(bounds)
			draw_circle(p,2.5,Color("eee1bf"))
			draw_string(label_font,p+Vector2(5,0),t,HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color("f1ead7"))
	else:
		for n in game.world.nations:
			var p = screen(Vector2(float(n.xy[0]),float(n.xy[1])))
			if str(n.iso) in ["CAN","USA","BRA","RUS","CHN","AUS","IND","ZAF","DZA"]:
				draw_string(label_font,p,str(n.n).to_upper(),HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color("f2e7ca"))
	if replay_index >= 0:
		return
	# Map-level development markers: no world-scale 3D meshes.
	for sid in game.buildings:
		var p = screen(position_of(int(sid)))
		if not Rect2(Vector2.ZERO,size).grow(30).has_point(p):
			continue
		var site = game.buildings[sid]
		if site.has("Settlement"):
			var level = int(site["Settlement"])
			var town_color = Color("d7c9a1") if game.condition(int(sid),"Settlement") > 0 else Color("775e55")
			for i in range(level):
				var offset = Vector2((i%3)*4-6,-18-floori(i/3.0)*5)
				draw_rect(Rect2(p+offset,Vector2(3,4+i%2)),town_color)
		if zoom >= 3.0 and display_mode != 3:
			var slot = 0
			for kind in ["Gold mine","Oil refinery","Farm","Factory","Power station","Road"]:
				if not site.has(kind):
					continue
				var q = p+Vector2(16+slot*16,15)
				var c = Color("d6b55d") if kind == "Gold mine" else (Color("8fb7c5") if kind == "Oil refinery" else Color("a5bf93"))
				var health = game.condition(int(sid),kind)
				draw_circle(q,7,Color("23383a"))
				draw_arc(q,7,0,TAU,16,c if health == 100 else Color("db8069"),1.6,true)
				var glyph = {"Gold mine":"G","Oil refinery":"O","Farm":"F","Factory":"I","Power station":"P","Road":"R"}[kind]
				draw_string(label_font,q+Vector2(-4,4),glyph if health > 0 else "×",HORIZONTAL_ALIGNMENT_LEFT,-1,11,c)
				slot += 1
	for id in game.orders:
		if game.units.has(id):
			var route = game.order_route(int(id), int(game.orders[id]))
			for hop in range(1, route.size()):
				draw_order(screen(position_of(route[hop - 1])), screen(position_of(route[hop])), Color("96d4ed"))
	if dragging and dragged and drag_unit >= 0 and game.units.has(drag_unit):
		draw_order(screen(position_of(int(game.units[drag_unit].sector))),last,Color("e8c67d"))
	if display_mode == 3:
		for sector in game.rival_guard:
			var p = screen(position_of(int(sector)))
			if not Rect2(Vector2.ZERO,size).has_point(p):
				continue
			draw_rect(Rect2(p-Vector2(15,11),Vector2(30,22)),Color("713f3d"))
			draw_string(label_font,p+Vector2(-10,5),str(game.rival_guard[sector]),HORIZONTAL_ALIGNMENT_LEFT,-1,13,Color.WHITE)
	var stacks: Dictionary = {}
	for id in game.units:
		var sector = int(game.units[id].sector)
		if not stacks.has(sector):
			stacks[sector] = []
		stacks[sector].append(id)
	for sector in stacks:
		var ids = stacks[sector]
		var id = unit if unit in ids else int(ids[0])
		var p = screen(position_of(int(sector)))
		if not Rect2(Vector2.ZERO,size).grow(30).has_point(p):
			continue
		var rect = Rect2(p-Vector2(22,14),Vector2(44,28))
		if ids.size() > 1:
			draw_rect(Rect2(rect.position+Vector2(4,-4),rect.size),Color("758c7b"))
		draw_rect(rect,Color("203f35"))
		draw_rect(rect,Color("ffda89") if unit in ids else Color("a4c7ac"),false,2)
		var groups = game.units[id].get("groups",{})
		if int(groups.get("Mobile",0)) > 0:
			draw_rect(Rect2(p+Vector2(-15,-6),Vector2(15,12)),Color("b4cbb2"),false,1.5)
			draw_arc(p+Vector2(-7.5,0),4.0,0,TAU,12,Color("b4cbb2"),1.2,true)
		else:
			draw_line(p+Vector2(-15,-5),p+Vector2(-1,5),Color("b4cbb2"),1.5,true)
			draw_line(p+Vector2(-15,5),p+Vector2(-1,-5),Color("b4cbb2"),1.5,true)
		draw_string(label_font,p+Vector2(3,5),str(ids.size()) if ids.size()>1 else "%02d" % id,HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color.WHITE)
	if display_mode >= 2:
		var legend = "INDUSTRY  ·  dark: low output capacity / gold: developed" if display_mode == 2 else "MILITARY  ·  green: controlled / red: hostile / counter: formation stack"
		draw_rect(Rect2(Vector2(8,8),Vector2(minf(size.x-16,470),28)),Color(0.05,0.1,0.13,0.9))
		draw_string(label_font,Vector2(15,26),legend,HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color("f0e5ca"))
func draw_order(a: Vector2,b: Vector2,c: Color):
	if a.distance_to(b)<1.0:
		return
	draw_line(a,b,c,3.5,true)
	var direction = (b-a).normalized()
	var side = direction.orthogonal()
	draw_colored_polygon(PackedVector2Array([b,b-direction*12+side*6,b-direction*12-side*6]),c)
func begin(p: Vector2):
	dragging = true
	dragged = false
	down = p
	last = p
	drag_unit = unit_at(p) if replay_index < 0 else -1
func move(p: Vector2):
	if not dragging:
		return
	if down.distance_to(p)>7:
		dragged = true
	if dragged and drag_unit < 0:
		center -= (p-last)/scale_factor()
	last = p
	queue_redraw()
func finish(p: Vector2):
	if not dragging:
		return
	if dragged and drag_unit >= 0:
		unit = drag_unit
		var target = sector_at(p)
		queue_destination(target)
	elif not dragged:
		var hit = unit_at(p) if replay_index < 0 else -1
		if hit >= 0:
			var sector = int(game.units[hit].sector)
			var ids: Array = []
			for id in game.units:
				if int(game.units[id].sector) == sector:
					ids.append(int(id))
			unit = int(ids[(ids.find(unit)+1)%ids.size()]) if unit in ids else hit
			selected = sector
		else:
			var target = sector_at(p)
			if target >= 0:
				selected = target
				if unit >= 0 and replay_index < 0:
					queue_destination(target)
	dragging = false
	drag_unit = -1
	changed.emit()
	queue_redraw()
func queue_destination(target: int):
	if not game.queue_move(unit, target):
		notice.emit("No controlled route to this destination. Foreign sectors require an active conflict.")
	elif game.orders.has(unit):
		var route = game.order_route(unit, target)
		if game.controller(target) == game.nation:
			notice.emit("Transfer queued · %d daily turns to arrival." % (route.size() - 1))
		else:
			notice.emit("Contest queued · %d daily turns to reach the sector." % (route.size() - 1))
	else:
		notice.emit("Transfer cleared.")
func _gui_input(event):
	if game == null:
		return
	if (event is InputEventMouseButton or event is InputEventMouseMotion) and event.device == -1:
		accept_event()
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			touch_points[event.index] = event.position
			if touch_points.size() == 1 and not pinch:
				begin(event.position)
			else:
				pinch = true
				dragging = false
		else:
			if not pinch:
				finish(event.position)
			touch_points.erase(event.index)
			if touch_points.is_empty():
				pinch = false
		accept_event()
	elif event is InputEventScreenDrag:
		if touch_points.has(event.index):
			var old = touch_points.values()
			# Capture scalar distance before replacing the touch position.
			var distance = old[0].distance_to(old[1]) if old.size() >= 2 else 0.0
			touch_points[event.index] = event.position
			var points = touch_points.values()
			if points.size() >= 2 and distance > 0.1:
				zoom_at((points[0]+points[1])*0.5,points[0].distance_to(points[1])/distance)
			elif not pinch:
				move(event.position)
		accept_event()
	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
			zoom_at(event.position,1.2)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			zoom_at(event.position,1.0/1.2)
		elif event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				begin(event.position)
			else:
				finish(event.position)
		elif event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			unit = -1
			changed.emit()
			queue_redraw()
		accept_event()
	elif event is InputEventMouseMotion and dragging:
		move(event.position)
		accept_event()
