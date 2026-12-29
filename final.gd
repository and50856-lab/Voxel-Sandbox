extends "res://ui.gd"
const SWORD = 108
var swing_t = 0.0
var bob_phase = 0.0
var bob_id = -1
var slider = VSlider.new()
var heart = Label3D.new()
var armor = []
var sword_tex

func icon_of(i):
	if i != SWORD:
		return super(i)
	if sword_tex == null:
		var img = Image.create(16, 16, false, Image.FORMAT_RGBA8)
		for x in range(2, 15):
			var c = Color("d8dee4") if x > 6 else Color("6d492a")
			img.set_pixel(x, 15 - x, c)
			img.set_pixel(x - 1, 15 - x, c.darkened(0.3))
		for x in range(3, 9):
			img.set_pixel(x, x + 4, Color("8a8e91"))
		sword_tex = ImageTexture.create_from_image(img)
	return sword_tex

func select(n):
	super(n)
	if pick == SWORD:
		hand.mesh = BoxMesh.new()
		hand.mesh.size = Vector3(0.25, 2.2, 0.12)

func act(place):
	if pick != SWORD:
		super(place)

func _ready():
	super()
	var w = screen.x
	var layer = ui.jump.get_parent()
	var t = icon(0, Vector2(w / 2 - 210 + 19 % 6 * 72, 220 + 19 / 6 * 72))
	t.texture = icon_of(SWORD)
	t.visible = false
	items.append(t)
	slider.min_value = 0.2
	slider.max_value = 5.0
	slider.step = 0.1
	slider.value = 1.0
	slider.position = Vector2(w - 70, 130)
	slider.size = Vector2(30, 220)
	slider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(slider)
	btn("bob", "1.0x", Vector2.ZERO)
	put_ui("bob", Vector2(w - 100, 362), Vector2(84, 40))
	var names = ["Шлем (скоро)", "Нагрудник (скоро)", "Поножи (скоро)", "Ботинки (скоро)", "Левая рука: щит"]
	for i in 5:
		btn("armor%d" % i, names[i], Vector2.ZERO)
		put_ui("armor%d" % i, Vector2(w / 2 - 520, 200 + i * 70), Vector2(290, 60))
		armor.append(ui["armor%d" % i])
	ui.menu.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heart.text = "♥"
	heart.font_size = 160
	heart.modulate = Color("ff4f7a")
	heart.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	add_child(heart)

func set_bob(y):
	slider.value = lerp(5.0, 0.2, clamp((y - slider.position.y) / slider.size.y, 0.0, 1.0))
	ui.bob.text = "%.1fx" % slider.value

func _input(e):
	if e is InputEventScreenTouch:
		if e.pressed and not paused and hp > 0 and slider.get_global_rect().grow(20).has_point(e.position):
			bob_id = e.index
			set_bob(e.position.y)
			return
		if not e.pressed and e.index == bob_id:
			bob_id = -1
			return
	elif e is InputEventScreenDrag and e.index == bob_id:
		set_bob(e.position.y)
		return
	super(e)

func _process(delta):
	super(delta)
	var active = not paused and hp > 0
	if pick == SWORD and touch_id >= 0 and active:
		var before = swing_t
		swing_t = fmod(swing_t + delta, 0.78)
		if before < 0.39 and swing_t >= 0.39 and target() is Dictionary:
			edit(false)
		hand.rotation.x = -(0.5 - 0.5 * cos(swing_t / 0.78 * TAU)) * 1.4
	else:
		swing_t = 0.0
	if active and joy != Vector2.ZERO and ground:
		bob_phase += delta * 9 * slider.value
		cam.position.y += sin(bob_phase) * 0.05
	heart.visible = held != null
	if held != null:
		heart.position = held.n.position + Vector3(0, 1.8 + sin(time * 4) * 0.1, 0)
	for a in armor:
		a.visible = inv
	slider.visible = not paused
	ui.bob.visible = not paused
