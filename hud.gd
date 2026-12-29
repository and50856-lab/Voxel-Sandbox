extends "res://full.gd"
const NAMES = {"cow":"Корова","pig":"Свинья","sheep":"Овца","zombie":"Зомби","villager":"Житель","pillager":"Разбойник","turtle":"Черепаха","witch":"Ведьма"}
var hot = [0, 1, 2, 3, 4, 5, 6, 7, 8]
var slot = 0
var slots = []
var items = []
var inv = false
var run = false
var held = null
var swing = 0.0
var hand = MeshInstance3D.new()
var pad
var knob
var screen

func btn(id, text, p, s = Vector2(180, 80)):
	var l = Label.new()
	l.text = text
	l.position = p
	l.size = s
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 32)
	l.add_theme_constant_override("outline_size", 8)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	ui.jump.get_parent().add_child(l)
	ui[id] = l

func icon(i, p):
	var t = TextureRect.new()
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	t.texture = material(K.keys()[i]).albedo_texture
	t.position = p
	t.size = Vector2(56, 56)
	ui.jump.get_parent().add_child(t)
	return t

func circle(d):
	var p = Panel.new()
	var s = StyleBoxFlat.new()
	s.bg_color = Color(1, 1, 1, 0.25)
	s.set_corner_radius_all(d / 2)
	p.add_theme_stylebox_override("panel", s)
	p.size = Vector2(d, d)
	ui.jump.get_parent().add_child(p)
	return p

func select(n):
	slot = n
	pick = hot[n]
	var m = material(K.keys()[pick])
	hand.mesh = cube(m, m)
	for i in 9:
		slots[i].texture = material(K.keys()[hot[i]]).albedo_texture
		slots[i].modulate.a = 1.0 if i == n else 0.55

func _ready():
	super()
	screen = get_viewport().get_visible_rect().size
	ui.pick.position = Vector2(-999, -999)
	for i in 9:
		slots.append(icon(i, Vector2(screen.x / 2 - 270 + i * 60, 10)))
	for i in 11:
		var t = icon(i, Vector2(screen.x / 2 - 210 + i % 6 * 72, 220 + i / 6 * 72))
		t.visible = false
		items.append(t)
	btn("inv", "Инвентарь", Vector2(20, 80))
	btn("rl", "<<", Vector2(screen.x - 260, 80), Vector2(100, 70))
	btn("rr", ">>", Vector2(screen.x - 140, 80), Vector2(100, 70))
	btn("run", "Бег", screen - Vector2(200, 370))
	btn("grab", "Захватить", screen - Vector2(420, 370))
	btn("status", "", Vector2(screen.x / 2 - 200, 80), Vector2(400, 50))
	pad = circle(160)
	knob = circle(70)
	cam.add_child(hand)
	hand.position = Vector3(0.38, -0.3, -0.6)
	hand.scale = Vector3.ONE * 0.16
	var shield = MeshInstance3D.new()
	shield.mesh = BoxMesh.new()
	shield.mesh.size = Vector3(0.18, 0.26, 0.03)
	var wood = StandardMaterial3D.new()
	wood.albedo_color = Color("6d492a")
	shield.material_override = wood
	shield.position = Vector3(-0.45, -0.3, -0.6)
	cam.add_child(shield)
	select(0)

func hit(c, p):
	return c.get_global_rect().has_point(p)

func _input(e):
	if e is InputEventScreenTouch and e.pressed and not paused and hp > 0:
		var p = e.position
		for i in 9:
			if hit(slots[i], p):
				select(i)
				return
		if hit(ui.inv, p):
			inv = not inv
			for t in items:
				t.visible = inv
			return
		if inv:
			for i in 11:
				if hit(items[i], p):
					hot[slot] = i
					select(slot)
			return
		if hit(ui.run, p):
			run = not run
			ui.run.text = "Бег: вкл" if run else "Бег"
			return
		if hit(ui.rl, p) or hit(ui.rr, p):
			yaw += PI / 8 if hit(ui.rl, p) else -PI / 8
			return
		if hit(ui.grab, p):
			if held != null:
				ui.status.text = NAMES[held.sp] + ": отпущен"
				held = null
			else:
				for m in mobs:
					if pos.distance_to(m.n.position) < 3:
						held = m
						break
			ui.grab.text = "Захватить" if held == null else "Отпустить"
			return
		if hit(ui["break"], p) or hit(ui.place, p):
			swing = 0.26
	super(e)

func _process(delta):
	super(delta)
	var center = origin if joy_id >= 0 else Vector2(160, screen.y - 160)
	pad.position = center - pad.size / 2
	knob.position = center + joy * 80 - knob.size / 2
	if paused or hp <= 0:
		return
	if run:
		var move = Vector3(joy.x, 0, joy.y).rotated(Vector3.UP, yaw) * 2.6 * delta
		if not solid(pos + Vector3(move.x, 0, 0)):
			pos.x += move.x
		if not solid(pos + Vector3(0, 0, move.z)):
			pos.z += move.z
	swing = max(0.0, swing - delta)
	hand.rotation = Vector3(-sin(swing / 0.26 * PI), 0.6, 0)
	if held != null and not mobs.has(held):
		held = null
		ui.grab.text = "Захватить"
	if held != null:
		held.n.position = pos + Vector3(0, 0, -1.6).rotated(Vector3.UP, yaw)
		cool = 1.0
		ui.status.text = NAMES[held.sp] + ": поглажен"
		return
	ui.status.text = "Свободно"
	for m in mobs:
		if pos.distance_to(m.n.position) < 3:
			ui.status.text = NAMES[m.sp] + " рядом"
