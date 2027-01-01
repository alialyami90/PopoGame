extends Control
## Draws the menu screens over the live road scene and handles their buttons. Sizes are written for a screen
## 720 wide (so 89 is a 48 point touch target) and scaled by u. Everything to press sits in the lower half, for one thumb.

const GUTTER := 28.0
const TOUCH := 100.0
var game; var u := 1.0; var left := 0.0; var wide := 720.0
var stage := Control.new(); var head := Control.new(); var purse := Control.new(); var veil := ColorRect.new(); var pause_button: Button; var shade_top := TextureRect.new(); var shade_low := TextureRect.new()
var pick := ""; var coins_shown := 0.0; var paused := false; var setting := false; var leaving := false; var rise := 0.0; var fell := false; var thumbs := {}; var drag_from := 0.0

func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS; set_anchors_and_offsets_preset(PRESET_FULL_RECT); get_tree().quit_on_go_back = false
	for s in [[shade_top, Vector2(0, 0), Vector2(0, 1)], [shade_low, Vector2(0, 1), Vector2(0, 0)]]:
		var g := Gradient.new(); g.set_color(0, Color(0.07, 0.05, 0.05, 0.60)); g.set_color(1, Color(0.07, 0.05, 0.05, 0.0)); var t := GradientTexture2D.new(); t.gradient = g; t.fill_from = s[1]; t.fill_to = s[2]; t.width = 4; t.height = 128; s[0].texture = t; s[0].stretch_mode = TextureRect.STRETCH_SCALE; s[0].expand_mode = TextureRect.EXPAND_IGNORE_SIZE; s[0].mouse_filter = MOUSE_FILTER_IGNORE; add_child(s[0])
	for c in [head, purse, stage]: c.mouse_filter = MOUSE_FILTER_IGNORE; add_child(c)
	head.draw.connect(_draw_head); purse.draw.connect(_draw_purse)
	pause_button = _button(self, Rect2(), "Pause", _paint_pause, pause); pause_button.visible = false
	veil.color = Color(0.04, 0.03, 0.03); veil.mouse_filter = MOUSE_FILTER_IGNORE; add_child(veil); create_tween().tween_property(veil, "color:a", 0.0, 0.45)
	coins_shown = Profile.coins - Profile.last.get("pay", 0); resized.connect(_layout); _layout()

func _top() -> float:
	var t := 20.0 * u
	if OS.has_feature("mobile"): t += DisplayServer.get_display_safe_area().position.y * size.y / maxf(1, get_window().size.y)
	return t
func _bottom() -> float:
	var b := GUTTER * u
	if OS.has_feature("mobile"): b = maxf(b, (get_window().size.y - DisplayServer.get_display_safe_area().end.y) * size.y / maxf(1, get_window().size.y) + 8 * u)
	return b

func _layout():
	if size.x < 1: return
	u = minf(size.x / 720.0, size.y / 1180.0); wide = (720 - GUTTER * 2) * u; left = (size.x - wide) / 2
	for c in [head, purse, stage, veil]: c.size = size
	shade_top.size = Vector2(size.x, size.y * 0.46); shade_low.size = Vector2(size.x, size.y * 0.45); shade_low.position.y = size.y * 0.55
	var b := Rect2(size.x - 112 * u, _top() - 8 * u, 104 * u, 104 * u)
	if game.hud.has_method("pause_box"): b = game.hud.pause_box()
	pause_button.position = b.position; pause_button.size = b.size; build()

# ---------------------------------------------------------------- pieces
func _button(to: Node, r: Rect2, spoken: String, paint: Callable, press: Callable) -> Button:
	var b := Button.new(); b.position = r.position; b.size = r.size; b.accessibility_name = spoken; b.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	for s in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]: b.add_theme_stylebox_override(s, StyleBoxEmpty.new())
	b.draw.connect(func():
		paint.call(b)
		if b.has_focus(true): Signs.ring(b, Rect2(Vector2.ZERO, b.size).grow(5 * u), Signs.CREAM, 28 * u, 4 * u))
	b.pressed.connect(Music.tap)   # press may ask for another sound instead
	if press.is_valid(): b.pressed.connect(press)
	to.add_child(b); return b
func _board(r: Rect2, paint: Callable) -> Control:
	var c := Control.new(); c.position = r.position; c.size = r.size; c.mouse_filter = MOUSE_FILTER_STOP; c.draw.connect(paint.bind(c)); stage.add_child(c); return c
func _action(r: Rect2, label: String, press: Callable, on := true, coin := false) -> Button:  # the one yellow sign
	var b := _button(stage, r, label, func(b: Button):
		var q := Rect2(Vector2.ZERO, b.size); var down := b.button_pressed or b.get_draw_mode() == BaseButton.DRAW_PRESSED
		if on: Signs.board(b, q, Signs.YELLOW_DOWN if down else Signs.YELLOW, Signs.INK, u)
		else: Signs.board(b, q, Signs.GREEN_OFF, Color(Signs.CREAM, 0.35), u)
		var c := Signs.INK if on else Color(Signs.CREAM, 0.82); var z := Signs.fit(label, (54.0 if r.size.x > 600 * u else 44.0) * u, q.size.x - (110 if coin else 56) * u); var w := Signs.width(label, z) + (z * 1.05 if coin else 0.0); var x := (q.size.x - w) / 2
		if coin: Signs.coin(b, Vector2(x + z * 0.40, q.size.y / 2), z * 0.42, Signs.INK)
		if coin and on: b.draw_arc(Vector2(x + z * 0.40, q.size.y / 2), z * 0.42, 0, TAU, 32, Signs.INK, 2.5 * u, true)
		Signs.text(b, Vector2(x + (z * 1.05 if coin else 0.0), q.size.y / 2 + z * 0.35), label, z, c), press)
	b.disabled = not on; return b
func _small(r: Rect2, spoken: String, icon: Callable, press: Callable) -> Button:  # a square green sign with a picture
	return _button(stage, r, spoken, func(b: Button): Signs.board(b, Rect2(Vector2.ZERO, b.size), Signs.GREEN_DOWN if b.get_draw_mode() == BaseButton.DRAW_PRESSED else Signs.GREEN, Signs.CREAM, u); icon.call(b), press)
func _back_button(r: Rect2) -> Button: return _small(r, "Back", func(b: Button): Signs.arrow(b, b.size / 2, 30 * u, Signs.CREAM, true), back)
func _settings_button(y: float, h: float): _small(Rect2(left, y, 132 * u, h), "Settings", func(b: Button): Signs.gear(b, b.size / 2, 34 * u, Signs.CREAM), open_settings)
func _thumb(n: String) -> Texture2D:
	if not thumbs.has(n): thumbs[n] = load("res://menu/thumbs/%s.png" % n)
	return thumbs[n]
static func clock(s: float) -> String: return "%d:%02d" % [int(s) / 60, int(s) % 60]
static func commas(n: int) -> String:
	var s := str(n); var o := ""
	for k in s.length(): o += ("," if k > 0 and (s.length() - k) % 3 == 0 else "") + s[k]
	return o

# ---------------------------------------------------------------- screens
func go(n: String):
	pick = {home = "", car = Profile.car, powerups = "pit", settings = ""}[n]; setting = n == "settings"; game.show_screen(n)
	if n == "home": game.wear(Profile.car); Profile.last = {}
	build(); _slide_in()
func _slide_in():
	stage.position.y = 90 * u; stage.modulate.a = 0.0; var t := create_tween().set_parallel(); t.tween_property(stage, "position:y", 0.0, 0.34).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT); t.tween_property(stage, "modulate:a", 1.0, 0.12)
func build():
	for c in stage.get_children(): stage.remove_child(c); c.queue_free()
	head.queue_redraw(); purse.queue_redraw(); purse.visible = game.mode == game.PARKED
	shade_top.visible = game.mode == game.PARKED or paused; shade_low.visible = shade_top.visible; head.visible = shade_top.visible
	if leaving: return
	if setting: _build_settings()
	elif paused: _build_pause()
	elif game.mode == game.PARKED:
		match game.screen:
			"home": _build_home()
			"car": _build_car()
			"powerups": _build_powerups()

func _build_home():
	var h := 138 * u; var y := size.y - _bottom() - h; var row := TOUCH * u; var ph := row * 2 + 28 * u; var py := y - 20 * u - ph
	_board(Rect2(left, py, wide, ph), func(c: Control):
		Signs.board(c, Rect2(Vector2.ZERO, c.size), Signs.GREEN, Signs.CREAM, u)
		c.draw_rect(Rect2(30 * u, 14 * u + row - u, c.size.x - 60 * u, 2 * u), Color(Signs.CREAM, 0.28)))
	# the stats hang on top as the small tab an exit number gets
	var facts := []
	if Profile.arrests + Profile.escapes == 0: facts = [["", "No arrests yet"]]
	else:
		facts.append([str(Profile.arrests), "arrest" if Profile.arrests == 1 else "arrests"])
		if Profile.best > 0: facts.append([clock(Profile.best), "fastest"])
		if Profile.escapes > 0: facts.append([str(Profile.escapes), "got away"])
	var zb := 42 * u; var zs := 29 * u; var tw := 26 * u
	for f in facts: tw += (Signs.width(f[0], zb, Signs.number_font) + 9 * u if f[0] != "" else 0.0) + Signs.width(f[1], zs, Signs.text_font) + 30 * u
	var tab := _board(Rect2(left + 18 * u, py - 62 * u, tw, 66 * u), func(c: Control):
		Signs.plate(c, Rect2(Vector2.ZERO, c.size + Vector2(0, 8 * u)), Signs.GREEN, 18 * u); Signs.ring(c, Rect2(Vector2.ZERO, c.size + Vector2(0, 12 * u)).grow(-6 * u), Signs.CREAM, 13 * u, 3 * u); var x := 28 * u
		for f in facts:
			if f[0] != "": Signs.text(c, Vector2(x, 48 * u), f[0], zb, Signs.CREAM, Signs.number_font); x += Signs.width(f[0], zb, Signs.number_font) + 9 * u
			Signs.text(c, Vector2(x, 47 * u), f[1], zs, Signs.CREAM, Signs.text_font); x += Signs.width(f[1], zs, Signs.text_font) + 30 * u)
	stage.move_child(tab, 0)
	var rows := [["Car", Profile.find(Profile.CARS, Profile.car).name, "car", Profile.CARS], ["Power-ups", "%d of %d" % [Profile.count(Profile.POWERUPS), Profile.obtainable(Profile.POWERUPS)], "powerups", Profile.POWERUPS]]
	for k in rows.size():
		var r: Array = rows[k]; var news: bool = r[3].any(func(e): return Profile.can_buy(e))
		_button(stage, Rect2(left + 12 * u, py + 14 * u + row * k, wide - 24 * u, row), "%s, %s%s" % [r[0], r[1], ", something new to unlock" if news else ""], func(b: Button):
			if b.get_draw_mode() == BaseButton.DRAW_PRESSED: Signs.plate(b, Rect2(Vector2.ZERO, b.size).grow(-4 * u), Signs.GREEN_DOWN, 14 * u)
			var mid := b.size.y / 2; Signs.text(b, Vector2(24 * u, mid + 17 * u), r[0], 49 * u, Signs.CREAM); var x := b.size.x - 28 * u; Signs.arrow(b, Vector2(x - 12 * u, mid), 17 * u, Signs.CREAM); x -= 48 * u
			Signs.text(b, Vector2(x - 380 * u, mid + 11 * u), r[1], 33 * u, Color(Signs.CREAM, 0.88), Signs.text_font, HORIZONTAL_ALIGNMENT_RIGHT, 380 * u)
			if news: b.draw_circle(Vector2(24 * u + Signs.width(r[0], 49 * u) + 20 * u, mid - 12 * u), 8 * u, Signs.YELLOW, true, -1, true), go.bind(r[2]))
	_settings_button(y, h)
	_action(Rect2(left + 148 * u, y, wide - 148 * u, h), "Start chase" if Profile.last.is_empty() else "Next chase", start).grab_focus(true)

func _state(e: Dictionary) -> String: return "soon" if e.has("soon") else "owned" if Profile.has(e.id) else "locked"
func _build_car():
	var h := 122 * u; var y := size.y - _bottom() - h; var list := Profile.CARS; var chip := Vector2((wide - 36 * u) / list.size(), 122 * u); var e := Profile.find(list, pick); var ph := chip.y + 186 * u; var py := y - 20 * u - ph
	_board(Rect2(left, py, wide, ph), func(c: Control):
		Signs.board(c, Rect2(Vector2.ZERO, c.size), Signs.GREEN, Signs.CREAM, u); _words(c, chip.y + 28 * u, e))
	for k in list.size():
		var it: Dictionary = list[k]; var mine := Profile.has(it.id)
		_button(stage, Rect2(left + 18 * u + chip.x * k, py + 20 * u, chip.x, chip.y), it.name + ("" if mine else ", locked"), func(b: Button):
			var q := Rect2(Vector2.ZERO, b.size).grow(-5 * u); var on: bool = it.id == pick
			Signs.plate(b, q, Signs.CREAM if on else Signs.GREEN_DOWN, 14 * u); var t := _thumb("car_" + it.id); var w := q.size.x - 4 * u; var th := w * t.get_height() / t.get_width()
			b.draw_texture_rect(t, Rect2(q.position.x + (q.size.x - w) / 2, q.position.y + (q.size.y - th) / 2, w, th), false, Color.WHITE if mine or on else Color(0.72, 0.74, 0.72))
			if not mine: Signs.lock(b, q.position + Vector2(q.size.x - 21 * u, 24 * u), 13 * u, Signs.INK if on else Signs.CREAM)
			elif it.id == Profile.car: Signs.tick(b, q.position + Vector2(q.size.x - 22 * u, 21 * u), 12 * u, Signs.GREEN if on else Signs.CREAM), _choose.bind(it.id))
	var used: bool = pick == Profile.car
	_buy_row(y, h, e, ("In use" if used else "Drive this car"), not used)
func _words(c: Control, y: float, e: Dictionary):
	var m := 32 * u; var st := _state(e); Signs.text(c, Vector2(m, y + 42 * u), e.name, 46 * u, Signs.CREAM)
	c.draw_multiline_string(Signs.text_font, Vector2(m, y + 84 * u), e.about, HORIZONTAL_ALIGNMENT_LEFT, c.size.x - m * 2, int(28 * u), 2, Color(Signs.CREAM, 0.92))
	if st == "locked" and not Profile.can_buy(e): Signs.text(c, Vector2(m, y + 41 * u), "%s coins to go" % commas(e.price - Profile.coins), 28 * u, Signs.YELLOW, Signs.text_font, HORIZONTAL_ALIGNMENT_RIGHT, c.size.x - m * 2)
func _buy_row(y: float, h: float, e: Dictionary, owned_label: String, owned_on: bool):
	_back_button(Rect2(left, y, 132 * u, h)); var r := Rect2(left + 148 * u, y, wide - 148 * u, h); var st := _state(e)
	if st == "soon": _action(r, "Coming later", Callable(), false)
	elif st == "owned": _action(r, owned_label, _use, owned_on)
	elif Profile.can_buy(e): _action(r, "Unlock for " + commas(e.price), _unlock, true, true)
	else: _action(r, commas(e.price), Callable(), false, true)

func _build_powerups():
	var h := 122 * u; var y := size.y - _bottom() - h; var cell := Vector2((wide - 36 * u) / 3, 196 * u); var e := Profile.find(Profile.POWERUPS, pick); var ph := cell.y * 2 + 186 * u; var py := y - 20 * u - ph
	_board(Rect2(left, py, wide, ph), func(c: Control): Signs.board(c, Rect2(Vector2.ZERO, c.size), Signs.GREEN, Signs.CREAM, u); _words(c, cell.y * 2 + 28 * u, e))
	for k in Profile.POWERUPS.size():
		var it: Dictionary = Profile.POWERUPS[k]; var st := _state(it)
		_button(stage, Rect2(left + 18 * u + cell.x * (k % 3), py + 18 * u + cell.y * (k / 3), cell.x, cell.y), it.name + {owned = "", locked = ", locked", soon = ", coming later"}[st], func(b: Button):
			var p := Vector2(b.size.x / 2, 84 * u); Signs.diamond(b, p, 74 * u, it.id, st, it.id == pick); var c := Color(Signs.CREAM, 1.0 if it.id == pick or st == "owned" else 0.8)
			var z := 26 * u; var t: String = it.name; var w := Signs.width(t, z, Signs.text_font); var x := (b.size.x - w) / 2
			Signs.text(b, Vector2(x, 188 * u), t, z, c, Signs.sign_font if it.id == pick else Signs.text_font)
			if st == "locked": Signs.lock(b, p + Vector2(62 * u, -54 * u), 15 * u, Signs.CREAM), _choose.bind(it.id))
	_buy_row(y, h, e, "Ready to use", false)

func _build_pause():
	var h := 138 * u; var y := size.y - _bottom() - h
	_settings_button(y, h)
	_action(Rect2(left + 148 * u, y, wide - 148 * u, h), "Keep chasing", resume).grab_focus(true)
	_button(stage, Rect2(left, y - 20 * u - h, wide, h), "Give up this chase, no coins for it", func(b: Button):
		Signs.board(b, Rect2(Vector2.ZERO, b.size), Signs.GREEN_DOWN if b.get_draw_mode() == BaseButton.DRAW_PRESSED else Signs.GREEN, Signs.CREAM, u); var mid := b.size.y / 2
		Signs.text(b, Vector2(36 * u, mid + 16 * u), "Give up", 46 * u, Signs.CREAM); Signs.text(b, Vector2(36 * u, mid + 11 * u), "Pays no coins", 31 * u, Color(Signs.CREAM, 0.88), Signs.text_font, HORIZONTAL_ALIGNMENT_RIGHT, b.size.x - 72 * u), give_up)

func _volumes() -> Array: return [["Music", "music"], ["Sound", "sound"]].filter(func(v): return Settings.has_bus(v[0]))
func _settings_height() -> float: return 330.0 + 104.0 * (1 + _volumes().size()) + 14.0
func _pair(y: float, labels: Array, spoken: String, second: bool, press: Callable):  # two plates, cream for the one in use
	var sw := 186 * u
	for k in 2:
		var on := (k == 1) == second; var label: String = labels[k]
		_button(stage, Rect2(left + wide - 20 * u - sw * (2 - k), y, sw, TOUCH * u), label + spoken + (", in use" if on else ""), func(b: Button):
			Signs.plate(b, Rect2(Vector2.ZERO, b.size).grow_individual(-4 * u, -12 * u, -4 * u, -12 * u), Signs.CREAM if on else Signs.GREEN_DOWN, 14 * u)
			Signs.text(b, Vector2(0, b.size.y / 2 + 12 * u), label, 35 * u, Signs.INK if on else Signs.CREAM, null, HORIZONTAL_ALIGNMENT_CENTER, b.size.x), press.bind(k == 1))
func _build_settings():
	var h := 122 * u; var y := size.y - _bottom() - h; var ph := _settings_height() * u; var py := y - 20 * u - ph; var m := 32 * u; var steps := _volumes(); steps.push_front(["Sensitivity", "sensitivity"])
	_board(Rect2(left, py, wide, ph), func(c: Control):
		Signs.board(c, Rect2(Vector2.ZERO, c.size), Signs.GREEN, Signs.CREAM, u); Signs.text(c, Vector2(m, 76 * u), "Controls", 42 * u, Signs.CREAM); Signs.text(c, Vector2(m, 180 * u), "Steering", 42 * u, Signs.CREAM); c.draw_rect(Rect2(30 * u, 121 * u, c.size.x - 60 * u, 2 * u), Color(Signs.CREAM, 0.28))
		c.draw_multiline_string(Signs.text_font, Vector2(m, 262 * u), "The car keeps to the road by itself. You only change lanes." if Settings.assisted else "The car goes where you point it. Steer through every bend.", HORIZONTAL_ALIGNMENT_LEFT, c.size.x - m * 2, int(28 * u), 2, Color(Signs.CREAM, 0.92))
		for k in steps.size():
			var top := (330 + 104 * k) * u; c.draw_rect(Rect2(30 * u, top - u, c.size.x - 60 * u, 2 * u), Color(Signs.CREAM, 0.28)); Signs.text(c, Vector2(m, top + 67 * u), steps[k][0], 42 * u, Signs.CREAM)
			for q in Settings.STEPS: Signs.plate(c, Rect2(c.size.x - (232 - q * 24) * u, top + 34 * u, 16 * u, 36 * u), Signs.YELLOW if q < Settings.get_level(steps[k][1]) else Signs.GREEN_DOWN, 4 * u))
	_pair(py + 14 * u, ["Thumb", "Buttons"], " controls", Settings.buttons, _set_buttons); _pair(py + 122 * u, ["Free", "Assisted"], " steering", Settings.assisted, _set_steering)
	for k in steps.size():
		for d in [-1, 1]:
			var id: String = steps[k][1]; var can: bool = Settings.get_level(id) + d == clampi(Settings.get_level(id) + d, 1 if id == "sensitivity" else 0, Settings.STEPS)
			var b := _button(stage, Rect2(left + wide - (340 if d < 0 else 112) * u, py + (332 + 104 * k) * u, 100 * u, TOUCH * u), steps[k][0] + (" up" if d > 0 else " down"), func(b: Button):
				var c := b.size / 2; var ink := Color(Signs.CREAM, 1.0 if can else 0.35); Signs.plate(b, Rect2(c - Vector2(38, 38) * u, Vector2(76, 76) * u), Signs.GREEN_OFF if b.get_draw_mode() == BaseButton.DRAW_PRESSED else Signs.GREEN_DOWN, 14 * u)
				b.draw_rect(Rect2(c.x - 16 * u, c.y - 3.5 * u, 32 * u, 7 * u), ink)
				if d > 0: b.draw_rect(Rect2(c.x - 3.5 * u, c.y - 16 * u, 7 * u, 32 * u), ink), _step.bind(id, d))
			b.disabled = not can
	_action(Rect2(left, y, wide, h), "Done", back)

# ---------------------------------------------------------------- top of the screen
func gap(n: String) -> Vector2:  # the open part of the screen between the heading and the signs, as shares of its height
	var h := maxf(1, size.y); var low: float = size.y - _bottom() - {home = 138 + 20 + TOUCH * 2 + 28 + 62, car = 122 + 20 + 122 + 186, powerups = 122 + 20 + 196 * 2 + 186, settings = 122 + 20 + _settings_height()}[n] * u
	return Vector2((_top() + 110 * u if n != "home" else _top() + 74 * u + _title_size() * 1.62 + (40 if Profile.last.is_empty() else 134) * u) / h, low / h)
func _title_size() -> float: return (176.0 if size.y > 1420 * u or Profile.last.is_empty() and size.y > 1260 * u else 132.0) * u
func _draw_head():
	var x := left; var y := _top() + 74 * u; var big := _title_size()
	if setting: Signs.text(head, Vector2(x, _top() + 68 * u), "SETTINGS", 92 * u, Signs.CREAM, Signs.title_font, HORIZONTAL_ALIGNMENT_LEFT, -1, 0.4); return
	if paused: Signs.text(head, Vector2(x, y + 130 * u), "PAUSED", big, Signs.CREAM, Signs.title_font, HORIZONTAL_ALIGNMENT_LEFT, -1, 0.4); return
	if game.screen != "home":
		var n: Array = {car = ["CAR", Profile.CARS], powerups = ["POWER-UPS", Profile.POWERUPS]}[game.screen]
		Signs.text(head, Vector2(x, _top() + 68 * u), n[0], 92 * u, Signs.CREAM, Signs.title_font, HORIZONTAL_ALIGNMENT_LEFT, -1, 0.4); Signs.text(head, Vector2(x + 2 * u, _top() + 110 * u), "%d of %d unlocked" % [Profile.count(n[1]), Profile.obtainable(n[1])], 29 * u, Signs.CREAM, Signs.text_font, HORIZONTAL_ALIGNMENT_LEFT, -1, 0.5); return
	var l: Dictionary = Profile.last; var lines: Array = ["HIGHWAY", "CHASE"] if l.is_empty() else ["SUSPECT", "STOPPED"] if l.caught else {wrecked = ["CAR", "WRECKED"], bill = ["CHASE", "CALLED OFF"]}.get(l.get("why", ""), ["SUSPECT", "GOT AWAY"])
	for s in lines: big = minf(big, Signs.fit(s, big, wide, Signs.title_font))
	for k in 2: Signs.text(head, Vector2(x - 4 * u, y + big * (0.72 + 0.80 * k)), lines[k], big, Signs.CREAM, Signs.title_font, HORIZONTAL_ALIGNMENT_LEFT, -1, 0.4)
	var yy := y + big * 1.62; var end := x + Signs.width(lines[1], big, Signs.title_font) * 0.98
	for k in 3: var a := yy + k * 13 * u; var q := end - k * 4 * u; head.draw_colored_polygon(PackedVector2Array([Vector2(0, a), Vector2(q, a), Vector2(q - 3 * u, a + 10 * u), Vector2(0, a + 10 * u)]), [Signs.RUST, Color("e28a35"), Signs.YELLOW][k])
	if l.is_empty(): return
	var how: String = "Stopped in %s after %.1f miles" if l.caught else {wrecked = "Your car gave out after %s and %.1f miles", border = "Over the state line after %s and %.1f miles", bill = "Too much public damage in %s and %.1f miles"}.get(l.get("why", ""), "You lost them after %s and %.1f miles")
	var say: String = how % [clock(l.seconds), l.metres / Rules.MILE]
	Signs.text(head, Vector2(x, yy + 82 * u), say, Signs.fit(say, 33 * u, wide, Signs.text_font), Signs.CREAM, Signs.text_font, HORIZONTAL_ALIGNMENT_LEFT, -1, 0.5)
	var got: String = commas(l.pay) + " coins" + (" and your fastest arrest yet" if l.record else " after $%s of damage" % commas(int(l.bill)) if l.get("fine", 0) > 0 else " earned")
	if l.pay > 0: Signs.text(head, Vector2(x, yy + 124 * u), got, Signs.fit(got, 33 * u, wide - 214 * u), Signs.YELLOW, Signs.sign_font, HORIZONTAL_ALIGNMENT_LEFT, -1, 0.5)
	if l.has("stars"): for k in 6: Report.star(head, Vector2(left + wide - (5.5 - k) * 32 * u, yy + 113 * u), 13 * u, Signs.YELLOW if k < l.stars else Color(Signs.CREAM, 0.45), k < l.stars)
func _draw_purse():
	var t := commas(int(round(coins_shown))); var z := 52 * u; var w := Signs.width(t, z, Signs.number_font); var x := left + wide - w; var y := _top() + 52 * u
	Signs.text(purse, Vector2(x, y), t, z, Signs.CREAM, Signs.number_font, HORIZONTAL_ALIGNMENT_LEFT, -1, 0.5); Signs.coin(purse, Vector2(x - 32 * u, y - z * 0.34), 21 * u)
	var gain := Profile.coins - int(round(coins_shown))
	if gain > 0: Signs.text(purse, Vector2(left, y + 40 * u), "+" + commas(gain), 38 * u, Signs.YELLOW, Signs.number_font, HORIZONTAL_ALIGNMENT_RIGHT, wide, 0.5)
func _paint_pause(b: Button):
	var c := b.size / 2; b.draw_circle(c, 38 * u, Color(Signs.INK, 0.75 if b.get_draw_mode() == BaseButton.DRAW_PRESSED else 0.5), true, -1, true)
	for s in [-1.0, 1.0]: b.draw_rect(Rect2(c.x + s * 10 * u - 5 * u, c.y - 16 * u, 10 * u, 32 * u), Signs.CREAM)

# ---------------------------------------------------------------- actions
func _choose(id: String):
	pick = id; Music.tap("pick")
	if game.screen == "car": game.wear(id)
	build()
func _use():
	if game.screen == "car": Profile.car = pick; game.flash = 1.1; Music.tap("equip")
	Profile.save(); build()
func _unlock():
	var list: Array = {car = Profile.CARS, powerups = Profile.POWERUPS}[game.screen]
	if not Profile.buy(Profile.find(list, pick)): return
	if game.screen != "powerups": _use()   # a new car goes straight into use
	else: game.flash = 1.1; build()
	Music.tap("unlock")
func open_settings():
	if paused: setting = true; build(); _slide_in()
	else: go("settings")
func _set_steering(assisted: bool): Settings.assisted = assisted; Settings.save(); Music.tap("pick"); build()
func _set_buttons(yes: bool): Settings.buttons = yes; Settings.save(); Music.tap("pick"); build()
func _step(id: String, d: int): Settings.set_level(id, Settings.get_level(id) + d); build()
func start():
	if leaving or game.mode != game.PARKED: return
	Music.tap("start"); leaving = true; for c in stage.get_children(): if c is Button: c.disabled = true
	var t := create_tween().set_parallel().set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_IN)
	t.tween_property(stage, "position:y", size.y * 0.6, 0.26); t.tween_property(head, "position:x", -size.x, 0.26); t.tween_property(purse, "modulate:a", 0.0, 0.16)
	for s in [shade_top, shade_low]: t.tween_property(s, "modulate:a", 0.0, 0.26)
	t.chain().tween_callback(func(): stage.position.y = 0; head.position.x = 0; leaving = false; game.start_chase(); build(); for s in [shade_top, shade_low]: s.modulate.a = 1.0)
func pause():
	if paused or game.mode != game.CHASE: return
	Music.tap("pause"); paused = true; game._in_chase(false); get_tree().paused = true; build(); _slide_in()
func resume(): Music.tap("resume"); paused = false; get_tree().paused = false; game._in_chase(true); build()
func give_up(): paused = false; game.abandon()
func back():  # the Android back button, Esc and the back sign
	if leaving: return
	Music.tap("back")
	if setting and paused: setting = false; build(); _slide_in()
	elif paused: resume()
	elif game.mode == game.CHASE: pause()
	elif game.mode == game.PARKED and game.screen != "home": go("home")
	elif game.mode == game.PARKED and OS.has_feature("android"): get_tree().quit()
func fade_out(then: Callable):
	leaving = true; veil.mouse_filter = MOUSE_FILTER_STOP; build(); var t := create_tween(); t.tween_property(veil, "color:a", 1.0, 0.35); t.tween_callback(then)

func _unhandled_input(e: InputEvent):
	if e.is_action_pressed("ui_cancel"): back(); get_viewport().set_input_as_handled()
func _gui_input(e: InputEvent):  # drag on the scene to turn the car
	if game.mode != game.PARKED: return
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT: game.dragging = e.pressed and game.screen == "car"; game.swing = 0.0 if e.pressed else game.swing
	elif e is InputEventMouseMotion and game.dragging: var a: float = -e.relative.x / u * 0.35; game.orbit += a; game.swing = lerpf(game.swing, a * 60, 0.4)

func _process(dt: float):
	mouse_filter = MOUSE_FILTER_STOP if game.mode == game.PARKED or paused else MOUSE_FILTER_IGNORE
	pause_button.visible = game.mode == game.CHASE and not paused and not leaving
	if absf(coins_shown - Profile.coins) > 0.5 and veil.color.a < 0.3: coins_shown = move_toward(coins_shown, Profile.coins, dt * maxf(120, absf(coins_shown - Profile.coins) * 3)); purse.queue_redraw(); Music.count(dt)
