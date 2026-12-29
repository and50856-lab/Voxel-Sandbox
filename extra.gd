extends "res://hud.gd"
const BAD = ["zombie", "pillager", "witch"]
var fx = []
var shots = []
var shoot = 3.0
var spawn = 8.0
var walk = 0.0
var orb_sun
var orb_moon

func box(size, color):
	var m = MeshInstance3D.new()
	m.mesh = BoxMesh.new()
	m.mesh.size = Vector3.ONE * size
	var mat = StandardMaterial3D.new()
	mat.albedo_color = Color(color)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.disable_fog = true
	m.material_override = mat
	add_child(m)
	return m

func spawn_mob(sp, far):
	for i in 40:
		var p = Vector3(randi_range(-H + 1, H - 2) + 0.5, 2, randi_range(-H + 1, H - 2) + 0.5)
		if p.distance_to(pos) > far and not solid(p):
			var n = model(sp)
			n.position = p
			add_child(n)
			mobs.append({"n": n, "sp": sp, "dir": Vector3.ZERO, "wait": 0.0, "hp": 5})
			return

func _ready():
	super()
	for m in mobs:
		m.n.queue_free()
	mobs.clear()
	var list = ["cow", "pig", "sheep", "zombie", "villager", "villager", "pillager", "witch", "turtle", "turtle"]
	for i in randi_range(2, 3):
		list.append(["cow", "pig", "sheep"].pick_random())
	if randf() < 0.5:
		list.append("zombie")
	for sp in list:
		spawn_mob(sp, 12 if sp in BAD else 4)
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_density = 0.022
	orb_sun = box(2.4, "ffe46b")
	orb_moon = box(1.8, "dce8ff")
	var style = StyleBoxFlat.new()
	style.bg_color = Color(0, 0, 0, 0.35)
	style.set_corner_radius_all(24)
	for k in ["jump", "break", "place", "run", "grab", "inv", "menu", "rl", "rr"]:
		ui[k].add_theme_stylebox_override("normal", style)
		ui[k].vertical_alignment = VERTICAL_ALIGNMENT_CENTER

func burst(p, color, count):
	for i in count:
		var b = box(0.09, color)
		b.position = p
		fx.append({"n": b, "v": Vector3(randf_range(-2, 2), randf_range(0, 3), randf_range(-2, 2)), "life": randf_range(0.5, 0.9)})

func edit(place):
	var t = target()
	if t is Dictionary and not place:
		burst(t.n.position + Vector3.UP, "c0392b", 8)
		if t.hp <= 1:
			mobs.erase(t)
			var tween = create_tween()
			tween.tween_property(t.n, "rotation:z", PI / 2, 0.5)
			tween.tween_callback(t.n.queue_free)
			return
	var old = world.get(t, "") if t is Vector3i else ""
	super(place)
	if old != "" and not place and not world.has(t):
		burst(Vector3(t) + Vector3.ONE * 0.5, K[old][0], 12)

func ignite(c):
	super(c)
	await get_tree().create_timer(2.5).timeout
	burst(Vector3(c) + Vector3.ONE * 0.5, "ffb940", 40)

func _process(delta):
	super(delta)
	if paused or hp <= 0:
		return
	delta = min(delta, 0.05)
	var phase = fmod(time + 150.0, 450.0)
	var is_day = phase < 300.0
	var day = clamp(min(phase, 300.0 - phase) / 30.0, 0.0, 1.0) if is_day else 0.0
	var sky = Color("0d1528").lerp(Color("7cc4fa"), day)
	if is_day:
		sky = sky.lerp(Color("e67e45"), sin(day * PI) * 0.7)
	env.background_color = sky
	env.fog_light_color = sky
	env.ambient_light_energy = 0.15 + 0.45 * day
	sun.light_energy = max(0.08, day)
	var a = phase / 300.0 * PI if is_day else PI + (phase - 300.0) / 150.0 * PI
	var orbit = Vector3(cos(a) * 30, sin(a) * 30, -10)
	orb_sun.position = pos + orbit
	orb_moon.position = pos - orbit
	ui.hp.text = "Здоровье: %d   %s" % [hp, "День" if is_day else "Ночь"]
	spawn -= delta
	if not is_day and spawn < 0 and mobs.size() < 25:
		spawn = 8.0
		var r = randf()
		spawn_mob("zombie" if r < 0.68 else ("pillager" if r < 0.9 else "witch"), 15)
	walk += delta * 8
	shoot -= delta
	for m in mobs:
		var leg = 0
		for part in m.n.get_children():
			if part.position.y < 0.4:
				leg += 1
				part.rotation.x = sin(walk + leg * PI) * 0.4 if m.dir != Vector3.ZERO else 0.0
		if shoot < 0 and m.sp in ["witch", "pillager"] and pos.distance_to(m.n.position) < 10:
			var from = m.n.position + Vector3.UP * 1.2
			var d = pos - m.n.position
			var f = max(0.5, Vector2(d.x, d.z).length() / 10.0)
			var b = box(0.18, "8e44ad" if m.sp == "witch" else "777777")
			b.position = from
			shots.append({"n": b, "v": Vector3(d.x / f, (pos.y + 0.9 - from.y + 7 * f * f) / f, d.z / f), "life": 3.0})
	if shoot < 0:
		shoot = 3.0
	for s in shots.duplicate():
		s.v.y -= 14 * delta
		s.n.position += s.v * delta
		s.life -= delta
		var q = s.n.position
		var struck = Vector2(q.x - pos.x, q.z - pos.z).length() < 0.7 and q.y > pos.y - 0.2 and q.y < pos.y + 2
		if struck:
			hp -= 8
		if struck or s.life < 0 or world.get(Vector3i(q.floor()), "water") != "water":
			s.n.queue_free()
			shots.erase(s)
	for p in fx.duplicate():
		p.v.y -= 5 * delta
		p.n.position += p.v * delta
		p.life -= delta
		if p.life <= 0:
			p.n.queue_free()
			fx.erase(p)
