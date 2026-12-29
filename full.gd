extends "res://game.gd"
var D = JSON.parse_string(FileAccess.get_file_as_string("res://data.json"))
var mats = {}
var mobs = []
var hp = 100.0
var time = 0.0
var cool = 0.0
var paused = false
var env
var sun

func tex(i):
	i = int(i)
	if not mats.has(i):
		var d = D.tex[i]
		var w = int(d.w)
		var img = Image.create(w, int(d.h), false, Image.FORMAT_RGBA8)
		var p = d.get("p", [])
		for j in p.size():
			img.set_pixel(j % w, j / w, Color(p[j]))
		var m = StandardMaterial3D.new()
		m.albedo_texture = ImageTexture.create_from_image(img)
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		if img.detect_alpha() != Image.ALPHA_NONE:
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mats[i] = m
	return mats[i]

func material(k):
	return tex(D.blocks[k])

func generate():
	for b in D.world:
		world[Vector3i(b[0], b[1], b[2])] = b[3]

func model(sp):
	var root = Node3D.new()
	var faces = [[Vector3.RIGHT, Vector3.UP], [Vector3.LEFT, Vector3.UP], [Vector3.UP, Vector3.FORWARD], [Vector3.DOWN, Vector3.BACK], [Vector3.BACK, Vector3.UP], [Vector3.FORWARD, Vector3.UP]]
	for q in D.mobs[sp].l:
		var mesh = ArrayMesh.new()
		for f in 6:
			var n = faces[f][0]
			var up = faces[f][1]
			var r = up.cross(n)
			var v = [up - r, up + r, r - up, -r - up]
			var s = SurfaceTool.new()
			s.begin(Mesh.PRIMITIVE_TRIANGLES)
			for i in [0, 1, 2, 0, 2, 3]:
				s.set_normal(n)
				s.set_uv([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)][i])
				s.add_vertex((n + v[i]) * 0.5 * Vector3(q.s[0], q.s[1], q.s[2]))
			s.commit(mesh)
			mesh.surface_set_material(f, tex(q.t[f]))
		var part = MeshInstance3D.new()
		part.mesh = mesh
		part.position = Vector3(q.p[0], q.p[1], q.p[2])
		root.add_child(part)
	return root

func _ready():
	super()
	for c in get_children():
		if c is WorldEnvironment:
			env = c.environment
		if c is DirectionalLight3D:
			sun = c
	for a in [["cow", -2, 2], ["pig", 2, -4], ["sheep", -8, -3], ["sheep", 7, 1], ["zombie", -12, -12], ["villager", -4, 2], ["pillager", 13, 13], ["witch", -13, 11], ["turtle", 13, -9]]:
		if D.mobs.has(a[0]):
			var n = model(a[0])
			n.position = Vector3(a[1], 2, a[2])
			add_child(n)
			mobs.append({"n": n, "sp": a[0], "dir": Vector3.ZERO, "wait": 0.0, "hp": 3})
	for d in [["hp", Vector2(20, 10)], ["menu", Vector2(get_viewport().get_visible_rect().size.x - 200, 10)], ["over", Vector2(200, 300)]]:
		var l = Label.new()
		l.position = d[1]
		l.add_theme_font_size_override("font_size", 32)
		l.add_theme_constant_override("outline_size", 8)
		l.add_theme_color_override("font_outline_color", Color.BLACK)
		ui.jump.get_parent().add_child(l)
		ui[d[0]] = l
	ui.menu.text = "Пауза"

func target():
	var dir = -cam.global_transform.basis.z
	for i in 200:
		var p = cam.position + dir * i * 0.03
		for m in mobs:
			if p.distance_to(m.n.position + Vector3(0, 0.7, 0)) < 0.6:
				return m
		var c = Vector3i(p.floor())
		if world.get(c, "water") != "water":
			return c

func edit(place):
	var hit = target()
	if hit is Dictionary:
		if not place:
			hit.hp -= 1
			if hit.hp <= 0:
				hit.n.queue_free()
				mobs.erase(hit)
	elif hit != null and place and world[hit].begins_with("door"):
		world[hit] = "door_open" if world[hit] == "door_closed" else "door_closed"
		rebuild()
	elif hit != null and not place and world[hit] == "tnt":
		ignite(hit)
	else:
		super(place)

func ignite(c):
	world.erase(c)
	rebuild()
	await get_tree().create_timer(2.5).timeout
	for x in range(-3, 4):
		for y in range(-3, 4):
			for z in range(-3, 4):
				var k = c + Vector3i(x, y, z)
				if Vector3(x, y, z).length() <= 3 and k.y > 0 and world.has(k) and world[k] != "water":
					if world[k] == "tnt":
						ignite(k)
					world.erase(k)
	if pos.distance_to(Vector3(c)) < 5:
		hp -= 50
	for m in mobs.duplicate():
		if m.n.position.distance_to(Vector3(c)) < 4:
			m.n.queue_free()
			mobs.erase(m)
	rebuild()

func _input(e):
	if e is InputEventScreenTouch and e.pressed:
		var w = get_viewport().get_visible_rect().size.x
		if hp <= 0:
			hp = 100.0
			pos = Vector3(0.5, 2, 3.5)
			return
		if paused:
			if e.position.x < w / 2:
				paused = false
			else:
				get_tree().reload_current_scene()
			return
		if e.position.y < 80 and e.position.x > w - 220:
			paused = true
			joy = Vector2.ZERO
			return
	super(e)

func _process(delta):
	ui.over.text = "Вы погибли. Коснитесь, чтобы возродиться" if hp <= 0 else ("ПАУЗА\nСлева: продолжить. Справа: сбросить мир" if paused else "")
	if paused or hp <= 0:
		return
	delta = min(delta, 0.05)
	var wet = world.get(Vector3i(pos.floor()), "") == "water"
	if wet:
		ground = true
	super(delta * 0.6 if wet else delta)
	time += delta
	cool -= delta
	var day = clamp(cos(time * TAU / 240) * 2 + 0.5, 0.08, 1.0)
	env.background_color = Color("0d1428").lerp(Color("7cc4fa"), day)
	env.ambient_light_energy = 0.15 + 0.45 * day
	sun.light_energy = day
	ui.hp.text = "Здоровье: %d   %s" % [hp, "День" if day > 0.5 else "Ночь"]
	for m in mobs:
		var to = pos - m.n.position
		m.wait -= delta
		if m.sp in ["zombie", "pillager", "witch"] and to.length() < 8:
			m.dir = Vector3(to.x, 0, to.z).normalized()
			if to.length() < 1.1 and cool <= 0:
				hp -= 10
				cool = 1.0
		elif m.wait < 0:
			m.wait = randf_range(1, 4)
			m.dir = Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) if randf() < 0.7 else Vector3.ZERO
		var next = m.n.position + m.dir * 1.1 * delta
		if solid(next):
			m.wait = 0.0
		else:
			m.n.position = next
		if not solid(m.n.position - Vector3(0, 0.1, 0)):
			m.n.position.y = max(1.0, m.n.position.y - 4 * delta)
		if m.dir != Vector3.ZERO:
			m.n.rotation.y = atan2(-m.dir.x, -m.dir.z)
