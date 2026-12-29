extends "res://extra.gd"
const SP = ["cow", "pig", "sheep", "zombie", "villager", "pillager", "turtle", "witch"]
const MENU = ["title", "resume", "reset", "fps", "day", "night"]
var touch_id = -1
var start = Vector2.ZERO
var moved = false
var held_time = 0.0
var next_hold = 0.45
var show_fps = false
var shade

func icon_of(i):
	if i < 100:
		return material(K.keys()[i]).albedo_texture
	return tex(D.mobs[SP[i - 100]].l[1].t[5]).albedo_texture

func select(n):
	slot = n
	pick = hot[n]
	hand.mesh = null
	if pick < 100:
		var m = material(K.keys()[pick])
		hand.mesh = cube(m, m)
	for i in 9:
		slots[i].texture = icon_of(hot[i])
		slots[i].modulate.a = 1.0 if i == n else 0.55

func put_ui(id, p, s, color = Color(0, 0, 0, 0.58)):
	var c = ui[id]
	c.position = p
	c.size = s
	c.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	c.add_theme_font_size_override("font_size", 26)
	var box_style = StyleBoxFlat.new()
	box_style.bg_color = color
	box_style.set_corner_radius_all(20)
	c.add_theme_stylebox_override("normal", box_style)

func _ready():
	super()
	var w = screen.x
	var h = screen.y
	for id in ["break", "place", "pick"]:
		ui[id].visible = false
	ui.aim.position = screen / 2 - Vector2(10, 20)
	ui.menu.text = "II"
	ui.inv.text = "🎒"
	put_ui("menu", Vector2(w - 104, 20), Vector2(84, 84))
	put_ui("inv", Vector2(w / 2 - 380, h - 80), Vector2(72, 64))
	put_ui("jump", Vector2(w - 170, h - 90), Vector2(150, 66))
	put_ui("run", Vector2(w - 330, h - 90), Vector2(150, 66))
	for i in 9:
		slots[i].position = Vector2(w / 2 - 300 + i * 64, h - 76)
	for i in 8:
		var n = 11 + i
		var t = icon(0, Vector2(w / 2 - 210 + n % 6 * 72, 220 + n / 6 * 72))
		t.texture = icon_of(100 + i)
		t.visible = false
		items.append(t)
	pad.size = Vector2(184, 184)
	knob.size = Vector2(72, 72)
	shade = ColorRect.new()
	shade.color = Color(0, 0, 0, 0.6)
	shade.size = screen
	ui.jump.get_parent().add_child(shade)
	var rows = [["title", "ПАУЗА", 80], ["resume", "Продолжить", 170], ["reset", "Сбросить мир", 250], ["fps", "Счётчик FPS: выкл", 330], ["day", "День", 410], ["night", "Ночь", 490], ["dead", "Вы погибли", 220], ["respawn", "Возродиться", 340], ["meter", "", 20]]
	for r in rows:
		btn(r[0], r[1], Vector2.ZERO)
		put_ui(r[0], Vector2(w / 2 - 210, r[2]), Vector2(420, 66))
	put_ui("reset", ui.reset.position, ui.reset.size, Color(0.7, 0.16, 0.16, 0.9))
	put_ui("respawn", ui.respawn.position, ui.respawn.size, Color("2563eb"))
	put_ui("meter", Vector2(w / 2 - 80, 8), Vector2(160, 40))

func act(place):
	swing = 0.26
	var t = target()
	if place and t is Vector3i and world[t] == "tnt":
		ignite(t)
	elif place and pick >= 100:
		var dir = -cam.global_transform.basis.z
		var prev = null
		for i in 200:
			var c = Vector3i((cam.position + dir * i * 0.03).floor())
			if world.get(c, "water") != "water":
				break
			prev = c
		if t != null and prev != null and mobs.size() < 40:
			var sp = SP[pick - 100]
			var n = model(sp)
			n.position = Vector3(prev) + Vector3(0.5, 0, 0.5)
			add_child(n)
			mobs.append({"n": n, "sp": sp, "dir": Vector3.ZERO, "wait": 0.0, "hp": 5})
	elif t != null:
		edit(place)

func pad_center():
	return Vector2(120, screen.y - 120)

func _input(e):
	if e is InputEventScreenDrag:
		if e.index == joy_id:
			joy = ((e.position - pad_center()) / 64).limit_length(1)
		elif e.index == touch_id:
			moved = moved or e.position.distance_to(start) > 18
			yaw -= e.relative.x * 0.0028
			pitch = clamp(pitch - e.relative.y * 0.0028, -PI * 0.46, PI * 0.46)
		return
	if not e is InputEventScreenTouch:
		return
	var p = e.position
	if not e.pressed:
		if e.index == joy_id:
			joy_id = -1
			joy = Vector2.ZERO
		if e.index == touch_id:
			if not moved and held_time < 0.26 and not paused and hp > 0:
				act(true)
			touch_id = -1
		return
	if hp <= 0:
		if hit(ui.respawn, p):
			hp = 100.0
			pos = Vector3(0.5, 2, 3.5)
		return
	if paused:
		if hit(ui.resume, p):
			paused = false
		elif hit(ui.reset, p):
			get_tree().reload_current_scene()
		elif hit(ui.fps, p):
			show_fps = not show_fps
			ui.fps.text = "Счётчик FPS: вкл" if show_fps else "Счётчик FPS: выкл"
		elif hit(ui.day, p):
			time = 400.0
		elif hit(ui.night, p):
			time = 180.0
		return
	for i in 9:
		if hit(slots[i], p):
			select(i)
			return
	if hit(ui.inv, p):
		inv = not inv
		for t in items:
			t.visible = inv
	elif inv:
		for i in items.size():
			if hit(items[i], p):
				hot[slot] = i if i < 11 else 100 + i - 11
				select(slot)
	elif hit(ui.menu, p):
		paused = true
		joy = Vector2.ZERO
		joy_id = -1
		touch_id = -1
	elif hit(ui.jump, p):
		if ground:
			vy = 6.6
			ground = false
	elif hit(ui.run, p):
		run = not run
		put_ui("run", ui.run.position, ui.run.size, Color("2563eb") if run else Color(0, 0, 0, 0.58))
		ui.run.text = "Бег"
	elif hit(ui.rl, p) or hit(ui.rr, p):
		yaw += PI / 8 if hit(ui.rl, p) else -PI / 8
	elif hit(ui.grab, p):
		if held != null:
			held = null
		else:
			for m in mobs:
				if pos.distance_to(m.n.position) < 3:
					held = m
					break
	elif p.distance_to(pad_center()) < 130:
		joy_id = e.index
		origin = pad_center()
	elif touch_id < 0:
		touch_id = e.index
		start = p
		moved = false
		held_time = 0.0
		next_hold = 0.45

func _process(delta):
	super(delta)
	if touch_id >= 0 and not moved and not paused and hp > 0:
		held_time += delta
		if held_time >= next_hold:
			act(false)
			next_hold += 0.38
	for id in MENU:
		ui[id].visible = paused
	ui.dead.visible = hp <= 0
	ui.respawn.visible = hp <= 0
	shade.visible = paused or hp <= 0
	ui.over.visible = false
	ui.meter.visible = show_fps
	ui.meter.text = "%d FPS" % Engine.get_frames_per_second()
	pad.position = pad_center() - pad.size / 2
	knob.position = pad_center() + joy * 64 - knob.size / 2
	var near = mobs.any(func(m): return pos.distance_to(m.n.position) < 3)
	var w = screen.x
	var away = Vector2(-999, -999)
	ui.grab.text = "Отпустить" if held != null else "Захватить"
	put_ui("grab", Vector2(w - 230, screen.y - 170) if held != null or near else away, Vector2(210, 66), Color(0, 0, 0, 0.58) if held != null else Color("2563eb"))
	put_ui("rl", Vector2(60, screen.y / 2) if held != null else away, Vector2(90, 90))
	put_ui("rr", Vector2(w - 150, screen.y / 2) if held != null else away, Vector2(90, 90))
	ui.status.visible = held != null
