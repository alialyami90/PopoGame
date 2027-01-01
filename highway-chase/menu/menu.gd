extends "res://main.gd"
## The game with its menu. It runs the normal chase from main.gd, but first holds the police car parked on
## the shoulder while the menu is up, and comes back here when the chase ends. menu_ui.gd draws the screens.

enum {PARKED, LAUNCH, CHASE, OVER}
const SPOT := 340.0          # where the car is parked: far enough in to have road behind it
const PARK_X := 6.15
const LAUNCH_TIME := 2.1
const LINGER := 2.6          # seconds to see what happened before a lost chase ends
# camera for each screen: point on the car's frame (right, up, ahead), degrees round it, degrees up, distance, view width in degrees, tallest it stands on a screen 720 wide
const VIEWS := {
	home = [Vector3(0.0, 0.80, 0.45), 30.0, 7.0, 10.0, 31.0, 270.0],
	car = [Vector3(0.0, 0.75, 0.0), 38.0, 11.0, 10.4, 34.0, 230.0],
	powerups = [Vector3(0.0, 0.9, 0.4), 158.0, 14.0, 9.2, 36.0, 260.0],
	settings = [Vector3(0.0, 0.80, 0.3), 16.0, 8.0, 10.0, 33.0, 250.0]}

class LongRoad extends Highway:  # keeps road behind the car while the menu camera looks back at it
	var back := 6
	func update(s: float): build(maxi(0, int(s / CHUNK) - back), int(s / CHUNK), int(s / CHUNK) + AHEAD)
	func fill(_s: float): for k in range(maxi(0, int(SPOT / CHUNK) - back), int(SPOT / CHUNK) + AHEAD): _chunk(k)

class QuietLights extends Gfx:  # the police lights stay off while the car is parked, apart from a short show for a new one
	var off := true
	func _strobe(me: Car, sus: Car):
		super(me, sus); beam.visible = L.dark > 0.3 and g.mode == CHASE; for k in 2: cones[k].visible = beam.visible   # the menu cameras stand inside our headlight beams
		if not off: return
		flash_r = 0.0; flash_b = 0.0; me.glow("red", 0); me.glow("blue", 0); puff_mat.set_shader_parameter("flash", 0.0)
		for b in me.bar: b.emission_energy_multiplier = 0.0
		for l in police: l.light_energy = 0.0

static var look_used := -1    # -1 = golden hour, until the player picks another look in a chase

var mode := PARKED; var direct := false; var ui: Control; var screen := "home"
var launch_t := 0.0; var chase_t := 0.0; var start_s := 0.0; var orbit := 0.0; var swing := 0.0; var dragging := false; var view_from: Transform3D; var view_fov := 40.0; var view_t := 1.0
var shown_car := ""; var flash := 0.0; var ended := false; var fill := OmniLight3D.new()

func _init():
	var args := OS.get_cmdline_user_args()
	for a in args: if a == "demo" or a.begins_with("shots="): direct = true   # the old screenshot and autopilot runs skip the menu
	if not direct: road.free(); road = LongRoad.new(); gfx.free(); gfx = QuietLights.new()

func _ready():
	Profile.open(); super()
	wear(Profile.car)
	if direct: mode = CHASE; _begin_count(); Music.chase(LOOKS[look].dark > 0.3); return
	var asked := false
	for a in OS.get_cmdline_user_args(): if a.begins_with("look="): asked = true
	if not asked: set_look(look_used if look_used >= 0 else maxi(0, LOOKS.find_custom(func(l): return l.name == "GOLDEN HOUR")))
	var d := SPOT - me.s; me.s = SPOT; me.x = PARK_X; me.v = 0; me.last_v = 0; me.steer = 0.55
	for c in traffic: c.s += d
	sus.s = me.s + 900; sus.visible = false; _in_chase(false)
	var layer := CanvasLayer.new(); layer.layer = 2; add_child(layer); ui = load("res://menu/menu_ui.gd").new(); ui.game = self; layer.add_child(ui)
	fill.omni_range = 9; fill.light_color = Color("ffe2bd"); fill.light_specular = 0.2; add_child(fill); _hush(-80.0); _camera(0.0); Music.menu()
	var warm := Warmup.new(); add_child(warm); warm.run(self)
func _hush(db: float): AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Game"), db)   # the car sounds, not the music

func _in_chase(on: bool):
	hud.visible = on
	if "thumb" in self: get("thumb").visible = on; get("thumb").release()

# ---------------------------------------------------------------- dressing the car
func wear(id: String):
	if id == shown_car: return
	shown_car = id; me.wear(id, Profile.arrests)

# ---------------------------------------------------------------- from menu to chase and back
func start_chase():
	if mode != PARKED: return
	Music.chase(LOOKS[look].dark > 0.3); mode = LAUNCH; launch_t = 0.0; gfx.set("off", false); wear(Profile.car); me.steer = 0
	# the cut to the new camera hides this: clear the lanes, and bring the suspect up from behind
	var n := 0
	for c in traffic: if c.dir > 0 and c.s < me.s + 150: _respawn(c, me.s + 170 + n * 46); n += 1
	sus.visible = true; sus.s = me.s - 58; sus.x = Highway.LANES[0]; sus.lane = 0; sus.v = 52; sus.vx = 0; sus.yaw = 0; damage = 0; busted = false; report.open()

func _whom() -> Dictionary: var w := Suspects.asked(); return w if not w.is_empty() else super() if direct else Suspects.pick(Profile.arrests, "everything" in OS.get_cmdline_user_args() or OS.has_feature("everything"))
func _begin_count(): chase_t = 0.0; start_s = me.s; if not direct: rules.start()
func finish(caught: bool):
	if ended: return
	if caught: Music.win()
	else: Music.lose()
	ended = true; mode = OVER; Profile.finish_chase(caught, chase_t, me.s - start_s, {stars = wanted.stars, text = wanted.text, pay = wanted.pay, bill = rules.bill, why = rules.over}); _leave()
func abandon():
	if ended: return
	ended = true; Profile.last = {}; _leave()
func _leave():
	look_used = look; get_tree().paused = false; ui.fade_out(func(): get_tree().reload_current_scene())

func _process(d: float):
	var dt: float = minf(d, 0.05)
	if mode == LAUNCH:
		launch_t += dt
		if launch_t >= LAUNCH_TIME:
			mode = CHASE; _in_chase(true); _begin_count(); time = maxf(time, 0.0)
			if road is LongRoad: road.back = 1
	super(d)
	if mode == CHASE:
		if busted: Music.win()   # the moment the chase is decided, before the result comes up
		elif rules.over != "": Music.lose()
		else: Music.follow(sus.s - me.s, damage, wanted.stars)
	if direct: return
	_hush(lerpf(-80.0, 0.0, clampf(launch_t * 2.5, 0, 1) ** 0.3) if mode != PARKED else -80.0)
	if mode == CHASE:
		if not busted and not power.wrecked and rules.over == "": chase_t += dt   # a PIT that ends the chase takes a few seconds to come to rest
		if busted and bust_t > 3.0: finish(true)
		elif rules.over_t > LINGER: finish(false)

# ---------------------------------------------------------------- main.gd, held still while parked
func _drive(dt: float):
	if mode == PARKED: me.v = 0; return
	if mode == LAUNCH:  # pull out into the right lane on its own, then hand over
		var go := clampf((launch_t - 0.75) / (LAUNCH_TIME - 0.75), 0, 1); var old := me.x
		if go > 0: me.v = minf(me.v + 24 * dt, 32)
		me.x = lerpf(PARK_X, Highway.LANES[2], smoothstep(0, 1, go)); me.s += me.v * dt
		me.yaw = lerpf(me.yaw, clampf((me.x - old) / maxf(dt, 0.001) / maxf(me.v, 9), -0.25, 0.25), 1 - exp(-8 * dt)); phi = me.yaw; wheel.turn = 0.0; me.steer = me.yaw; input_steer = 0; sliding = go > 0 and me.v < 17; braking = false; return
	super(dt)
func _suspect(dt: float):
	if mode == PARKED: return
	if mode == LAUNCH: sus.s += sus.v * dt; return
	super(dt)
func _collide(dt: float): if mode == CHASE: super(dt)

func _input(e: InputEvent):
	if mode == CHASE: super(e)
	elif e is InputEventKey and mode == PARKED and e.pressed and not e.echo and e.physical_keycode == KEY_L: set_look(look + 1); look_used = look

# ---------------------------------------------------------------- camera
func show_screen(n: String):
	if n == screen: return
	view_from = cam.transform; view_fov = cam.fov; view_t = 0.0; screen = n; orbit = 0.0; swing = 0.0
func _view(n: String) -> Array:  # [transform, vertical field of view]
	var v: Array = VIEWS[n]; var size := get_viewport().get_visible_rect().size; var shape := clampf(size.aspect(), 0.4, 0.8)
	var gap: Vector2 = ui.gap(n) if ui else Vector2(0.3, 0.6); var room: float = (gap.y - gap.x) * size.y / (ui.u if ui else 1.0); var far: float = v[3] * clampf(v[5] / maxf(room, 1), 1.0, 1.45)   # step back when a short screen leaves little room
	var high: float = 1.0 - gap.x - gap.y   # keep the car in the middle of what the signs leave open
	var wide: float = tan(deg_to_rad(v[4]) / 2) / shape; var t := road.frame(me.s, me.x)
	var az := deg_to_rad(180.0 + v[1] + orbit + sin(time * 0.22) * 2.5); var up := deg_to_rad(v[2])
	var aim: Vector3 = t * Vector3(v[0].x, v[0].y, -v[0].z); var from: Vector3 = t.basis * (Vector3(sin(az) * cos(up), sin(up), cos(az) * cos(up)) * far)
	var b := Transform3D(Basis(), from).looking_at(Vector3.ZERO, Vector3.UP)
	var p: Vector3 = aim + from - b.basis.y * (high * far * wide); p.y = maxf(p.y, t.origin.y + 0.35)
	return [Transform3D(b.basis, p), rad_to_deg(2 * atan(wide))]
func _camera(dt: float):
	super(dt)
	if mode == CHASE or mode == OVER: fill.visible = false; return
	fill.visible = mode == PARKED
	if mode == PARKED:
		flash = maxf(0, flash - dt); if gfx is QuietLights: gfx.off = flash <= 0
		if not dragging: swing *= exp(-3 * dt); orbit += swing * dt
		var v := _view(screen); view_t = minf(1, view_t + dt / 0.75); var k := 1 - pow(1 - view_t, 4)
		cam.transform = (view_from.interpolate_with(v[0], k) if view_t < 1 else v[0]); cam.fov = lerpf(view_fov, v[1], k) if view_t < 1 else v[1]
		fill.position = cam.position + Vector3.UP * 0.6; fill.omni_range = 16.0; fill.light_energy = 0.55 + 2.4 * LOOKS[look].dark; return   # so the car reads at night too
	# launch: a low shot up the road as the suspect flies past, then swing round behind the police car
	var chase := cam.transform; var chase_fov := cam.fov; var a := clampf((launch_t - 0.95) / (LAUNCH_TIME - 0.95), 0, 1); a = a * a * (3 - 2 * a)
	var here := me.transform.origin; var rel := chase.origin - here; var h := road.heading(me.s)
	var ang := lerpf(PI + deg_to_rad(20), TAU, a)
	var back := Vector2(rel.x, rel.z).length(); var r := lerpf(8.0, back, a); var off := Vector3(sin(ang), 0, cos(ang)).rotated(Vector3.UP, -h) * r
	var pos := here + off + Vector3.UP * lerpf(0.95, rel.y, a); var wide_shot: Vector3 = here - me.transform.basis.x * 0.5; var aim := wide_shot.lerp(chase.origin - chase.basis.z * 16, a * a * a) + Vector3.UP * (1 - a) * 1.2
	var mine := Transform3D(Basis(), pos).looking_at(aim, Vector3.UP); var land := smoothstep(0.75, 1.0, a)
	cam.transform = mine.interpolate_with(chase, land); cam.fov = lerpf(70.0, chase_fov, a)

func _notification(what: int):
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and ui: ui.back()
	elif what == NOTIFICATION_APPLICATION_PAUSED and mode == CHASE and ui: ui.pause()
