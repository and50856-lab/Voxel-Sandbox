extends Node3D
const H = 18
const K = {"grass":["56b83e",18,"Трава"],"dirt":["825736",16,"Земля"],"stone":["8a8e91",20,"Камень"],"brick":["a84236",14,"Кирпич"],"wood":["6d492a",14,"Дерево"],"leaves":["378e2c",22,"Листва"],"glass":["b6eafa",0,"Стекло"],"door_closed":["8d5a32",12,"Дверь"],"sand":["dcd29a",12,"Песок"],"tnt":["c8281e",14,"Динамит"],"torch":["ffb940",18,"Факел"],"water":["2b86d6",10,"Вода"],"door_open":["8d5a32",12,"Дверь"]}
var world = {}
var nodes = {}
var cam = Camera3D.new()
var pos = Vector3(0.5, 2, 3.5)
var yaw = 0.25
var pitch = -0.08
var vy = 0.0
var ground = true
var joy = Vector2.ZERO
var joy_id = -1
var look_id = -1
var origin = Vector2.ZERO
var pick = 0
var ui = {}

func put(x, y, z, t):
	if x >= -H and x < H and z >= -H and z < H and y >= 0 and y < 16:
		world[Vector3i(x, y, z)] = t

func generate():
	for x in range(-H, H):
		for z in range(-H, H):
			var c = 6.6 + sin(x * 0.9) * 0.55 + cos(z * 0.7) * 0.5
			var u = Vector2((x - 10) * 0.9, z + 9).length()
			put(x, 0, z, "dirt")
			put(x, 1, z, "water" if u < c else ("sand" if u < c + 2.3 else "grass"))
	for a in 5:
		for l in 5:
			var x = a - 6
			var z = l - 5
			put(x, 1, z, "stone")
			for y in range(2, 5):
				if a in [0, 4] or l in [0, 4]:
					if l == 4 and a == 2 and y < 4:
						put(x, y, z, "door_closed")
					elif y == 3 and ((l == 4 and a in [1, 3]) or (l == 0 and a == 2) or (a in [0, 4] and l == 2)):
						put(x, y, z, "glass")
					else:
						put(x, y, z, "brick")
			put(x, 5, z, "wood")
	for p in [[-5, 0], [-3, 0], [-4, -4], [3, 5]]:
		put(p[0], 3, p[1], "torch")
	for a in 4:
		for l in 4:
			var x = a + 4
			var z = l + 3
			put(x, 1, z, "stone")
			for y in range(2, 5):
				if a in [0, 3] or l in [0, 3]:
					if a == 0 and l == 1 and y < 4:
						put(x, y, z, "door_closed")
					elif y == 3 and ((l == 0 and a == 2) or (l == 3 and a == 1) or (a == 3 and l == 2)):
						put(x, y, z, "glass")
					else:
						put(x, y, z, "brick")
			put(x, 5, z, "brick")
	for p in [[-9, 5], [8, -1], [-2, -9], [9, 9]]:
		for y in range(2, 5):
			put(p[0], y, p[1], "wood")
		for x in range(-1, 2):
			for z in range(-1, 2):
				put(p[0] + x, 5, p[1] + z, "leaves")
				if abs(x) + abs(z) <= 1:
					put(p[0] + x, 6, p[1] + z, "leaves")

func material(t):
	var img = Image.create(16, 16, false, Image.FORMAT_RGBA8)
	var base = Color(K[t][0])
	for y in 16:
		for x in 16:
			var h = sin(x * 12.9898 + y * 78.233 + t.length() * 31) * 43758.5453
			var n = (h - floor(h) - 0.5) * 2 * K[t][1] / 255.0
			var c = Color(base.r + n, base.g + n, base.b + n).clamp()
			if t == "brick" and (y % 4 == 0 or x % 8 == int(y / 4) % 2 * 4):
				c = Color("cfc7be")
			if t == "wood" and x % 4 == 2:
				c = c.darkened(0.3)
			if t == "tnt" and y >= 5 and y < 11:
				c = Color("e9e4d8")
			if t == "glass":
				c = Color(0.92, 0.98, 1, 0.9) if x in [0, 1, 14, 15] or y in [0, 1, 14, 15] else Color(base, 0.36)
			if t == "water":
				c.a = 0.72
			img.set_pixel(x, y, c)
	var m = StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.roughness = 0.92
	if t in ["glass", "water"]:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m

func cube(top, side):
	var mesh = ArrayMesh.new()
	var faces = [[Vector3.UP, Vector3.FORWARD], [Vector3.DOWN, Vector3.BACK], [Vector3.LEFT, Vector3.UP], [Vector3.RIGHT, Vector3.UP], [Vector3.BACK, Vector3.UP], [Vector3.FORWARD, Vector3.UP]]
	for group in [[faces.slice(0, 1), top], [faces.slice(1), side]]:
		var s = SurfaceTool.new()
		s.begin(Mesh.PRIMITIVE_TRIANGLES)
		for f in group[0]:
			var n = f[0]
			var up = f[1]
			var r = up.cross(n)
			var v = [up - r, up + r, r - up, -r - up]
			var uv = [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
			for i in [0, 1, 2, 0, 2, 3]:
				s.set_normal(n)
				s.set_uv(uv[i])
				s.add_vertex((n + v[i]) * 0.5)
		s.commit(mesh)
		mesh.surface_set_material(mesh.get_surface_count() - 1, group[1])
	return mesh

func rebuild():
	for t in K:
		var list = world.keys().filter(func(k): return world[k] == t)
		var mm = nodes[t].multimesh
		mm.instance_count = list.size()
		for i in list.size():
			var b = Basis.from_scale(Vector3(0.15, 0.6, 0.15)) if t == "torch" else Basis()
			mm.set_instance_transform(i, Transform3D(b, Vector3(list[i]) + Vector3(0.5, 0.5, 0.5)))

func _ready():
	generate()
	for t in K:
		var side = material("dirt" if t == "grass" else t)
		var n = MultiMeshInstance3D.new()
		n.multimesh = MultiMesh.new()
		n.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		n.multimesh.mesh = cube(material(t), side)
		add_child(n)
		nodes[t] = n
	rebuild()
	var env = WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("7cc4fa")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color.WHITE
	env.environment.ambient_light_energy = 0.6
	add_child(env)
	var sun = DirectionalLight3D.new()
	add_child(sun)
	sun.look_at_from_position(Vector3(14, 24, 10), Vector3.ZERO)
	cam.fov = 68
	add_child(cam)
	var layer = CanvasLayer.new()
	add_child(layer)
	var size = get_viewport().get_visible_rect().size
	for d in [["jump", "Прыжок", Vector2(200, 130)], ["break", "Ломать", Vector2(420, 130)], ["place", "Ставить", Vector2(200, 260)], ["pick", "Трава", Vector2(420, 260)], ["aim", "+", size / 2 + Vector2(10, 30)]]:
		var b = Label.new()
		b.text = d[1]
		b.position = size - d[2]
		b.size = Vector2(180, 90) if d[0] != "aim" else Vector2(20, 40)
		b.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		b.add_theme_font_size_override("font_size", 32)
		b.add_theme_constant_override("outline_size", 8)
		b.add_theme_color_override("font_outline_color", Color.BLACK)
		layer.add_child(b)
		ui[d[0]] = b

func solid(p):
	for x in range(floori(p.x - 0.3), floori(p.x + 0.3) + 1):
		for y in range(floori(p.y), floori(p.y + 1.79) + 1):
			for z in range(floori(p.z - 0.3), floori(p.z + 0.3) + 1):
				if world.get(Vector3i(x, y, z), "water") not in ["water", "torch", "door_open"]:
					return true
	return abs(p.x) > H - 0.3 or abs(p.z) > H - 0.3

func edit(place):
	var prev = null
	var dir = -cam.global_transform.basis.z
	for i in 200:
		var c = Vector3i((cam.position + dir * i * 0.03).floor())
		if world.get(c, "water") != "water":
			if not place:
				world.erase(c)
			elif prev != null:
				var old = world.get(prev)
				world[prev] = K.keys()[pick]
				if solid(pos):
					if old == null:
						world.erase(prev)
					else:
						world[prev] = old
			rebuild()
			return
		prev = c

func _input(e):
	if e is InputEventScreenTouch:
		if not e.pressed:
			if e.index == joy_id:
				joy_id = -1
				joy = Vector2.ZERO
			if e.index == look_id:
				look_id = -1
			return
		for k in ["jump", "break", "place", "pick"]:
			if ui[k].get_global_rect().has_point(e.position):
				if k == "jump":
					if ground:
						vy = 6.6
						ground = false
				elif k == "pick":
					pick = (pick + 1) % 11
					ui.pick.text = K[K.keys()[pick]][2]
				else:
					edit(k == "place")
				return
		if e.position.x < get_viewport().get_visible_rect().size.x / 2:
			joy_id = e.index
			origin = e.position
		else:
			look_id = e.index
	elif e is InputEventScreenDrag:
		if e.index == joy_id:
			joy = ((e.position - origin) / 80).limit_length(1)
		elif e.index == look_id:
			yaw -= e.relative.x * 0.005
			pitch = clamp(pitch - e.relative.y * 0.005, -1.5, 1.5)

func _process(delta):
	delta = min(delta, 0.05)
	var move = Vector3(joy.x, 0, joy.y).rotated(Vector3.UP, yaw) * 4.3 * delta
	if not solid(pos + Vector3(move.x, 0, 0)):
		pos.x += move.x
	if not solid(pos + Vector3(0, 0, move.z)):
		pos.z += move.z
	vy -= 18 * delta
	var next = pos + Vector3(0, vy * delta, 0)
	if solid(next) or next.y < 1:
		if vy < 0:
			pos.y = floor(pos.y + 0.001)
			ground = true
		vy = 0
	else:
		pos = next
		ground = false
	cam.position = pos + Vector3(0, 1.62, 0)
	cam.rotation = Vector3(pitch, yaw, 0)
