class_name Music extends Node
## Music and menu sounds. One node that lives outside the scene, so a tune carries on while the game goes back to the menu.
## Call Music.menu(), Music.chase(night), Music.follow(game) during a chase, Music.win(), Music.lose() and Music.tap("back").
## The tunes are made by tools/music.py. A chase tune is three recordings that play together: drive (drums and bass),
## riff (guitars) and brass (horns and strings). follow() fades the last two with how close you are.
## Sound groups: Master <- Music <- Tune, and Master <- Sound <- Game (the car sounds, faded by the menu) and Taps.

const LEVEL := {menu = -3.0, chase = -3.5, win = -2.0, lose = -2.0}   # dB
const PARTS := ["drive", "riff", "brass"]; const OFF := -60.0
const TAPS := ["tap", "back", "pick", "equip", "unlock", "start", "pause", "resume", "coin"]

static var it: Music
var on := ""; var next := ""          # what plays now, and what follows when a win or lose tune is over
var tune := AudioStreamPlayer.new(); var old := AudioStreamPlayer.new()   # the tune, and the one fading out
var parts := {drive = 0.0, riff = 0.0, brass = 0.0}; var goal := {drive = 1.0, riff = 0.0, brass = 0.0}
var finger := AudioStreamPlayer.new(); var coin := AudioStreamPlayer.new(); var taps := {}
var muffle := AudioEffectLowPassFilter.new(); var fade_out := 1.0; var coin_t := 0.0

## Makes the sound groups. Safe to call again. A group can only feed one that was made before it.
static func groups():
	for b in [["Music", "Master"], ["Sound", "Master"], ["Tune", "Music"], ["Game", "Sound"], ["Taps", "Sound"]]:
		if AudioServer.get_bus_index(b[0]) < 0: AudioServer.add_bus(); AudioServer.set_bus_name(AudioServer.bus_count - 1, b[0]); AudioServer.set_bus_send(AudioServer.bus_count - 1, b[1])
	if ResourceLoader.exists("res://menu/settings.gd"): load("res://menu/settings.gd").apply()   # the player's volume settings

static func me() -> Music:
	if not is_instance_valid(it): it = Music.new(); it.name = "Music"; it._build(); var tree := Engine.get_main_loop() as SceneTree; tree.process_frame.connect(tree.root.add_child.bind(it), CONNECT_ONE_SHOT)   # not call_deferred: a load that waits would run it too early
	return it
func _build():
	groups(); process_mode = PROCESS_MODE_ALWAYS; muffle.cutoff_hz = 20000; AudioServer.add_bus_effect(AudioServer.get_bus_index("Tune"), muffle)
	for p in [tune, old]: p.bus = "Tune"; add_child(p)
	for p in [finger, coin]: p.bus = "Taps"; add_child(p)
	for n in TAPS: taps[n] = load("res://music/%s.wav" % n)
	coin.stream = taps.coin; coin.volume_db = -6.0
	_song("win", false); _song("lose", false)   # now, because a load during a chase makes it stutter
	for t in ["gold", "night"]: for p in PARTS: ResourceLoader.load_threaded_request("res://music/chase_%s_%s.ogg" % [t, p])   # beside the game, so a chase starts without a hitch
static var _got := {}
static func _song(n: String, loop: bool) -> AudioStreamOggVorbis:
	if not _got.has(n):
		var f := "res://music/%s.ogg" % n; _got[n] = ResourceLoader.load_threaded_get(f) if n.begins_with("chase") else load(f); _got[n].loop = loop
	return _got[n]

# ---------------------------------------------------------------- what to play
static func menu():
	var m := me()
	if m.on == "menu": return
	if m.on in ["win", "lose"] and m._playing(): m.next = "menu"; return   # let it finish over the result
	m._start("menu", _song("menu", true), 0.6)
static func chase(night: bool):
	var s := AudioStreamSynchronized.new(); s.stream_count = PARTS.size(); var m := me()
	for k in PARTS.size(): s.set_sync_stream(k, _song("chase_%s_%s" % ["night" if night else "gold", PARTS[k]], true)); s.set_sync_stream_volume(k, 0.0 if k == 0 else OFF)
	m.parts = {drive = 1.0, riff = 0.0, brass = 0.0}; m.goal = m.parts.duplicate(); m._start("chase", s, 0.35)
static func win(): me()._end("win")
static func lose(): me()._end("lose")
func _end(n: String): if on != n: _start(n, _song(n, false), 0.12)
func _playing() -> bool: return tune.playing or not is_inside_tree()
func _start(n: String, s: AudioStream, quick: float):
	on = n; next = ""; var t := old; old = tune; tune = t; fade_out = quick; tune.stream = s; tune.volume_db = LEVEL[n]
	if is_inside_tree(): tune.play()
func _ready(): if on != "" and not tune.playing: tune.play()

## Called every frame of a chase. The guitars come in as you close up, the brass when you are on the suspect's tail,
## when the car is nearly wrecked, or sooner with more stars. If the suspect is getting away, only the drums and bass are left.
static func follow(gap: float, damage: float, stars := 1):
	var m := me(); var keen := 10.0 * (stars - 1)
	m.goal.riff = 1.0 - smoothstep(120.0 + keen, 190.0 + keen, gap); m.goal.brass = clampf(1.0 - smoothstep(38.0 + keen, 85.0 + keen, gap) + smoothstep(0.55, 0.8, damage) * m.goal.riff, 0, 1)

## A menu sound. Only the last one asked for in a frame is heard, so a button's own sound replaces the plain tap.
static func tap(n := "tap"): var m := me(); m.finger.stream = m.taps[n]; if m.is_inside_tree(): m.finger.play()
static func count(dt: float):   # coins ticking up
	var m := me(); m.coin_t -= dt
	if m.coin_t <= 0 and m.is_inside_tree(): m.coin_t = 0.075; m.coin.pitch_scale = randf_range(0.97, 1.03); m.coin.play()

func _process(dt: float):
	if old.playing:
		old.volume_db -= 50.0 * dt / fade_out
		if old.volume_db < -55: old.stop()
	if on == "chase" and not get_tree().paused:
		for k in PARTS.size():
			var n: String = PARTS[k]; parts[n] = move_toward(parts[n], goal[n], dt * (0.9 if goal[n] > parts[n] else 0.35)); tune.stream.set_sync_stream_volume(k, maxf(OFF, linear_to_db(parts[n] + 1e-4)))
	if next != "" and not tune.playing: _start(next, _song(next, true), 0.1)
	var shut := 650.0 if get_tree().paused else 20000.0; muffle.cutoff_hz = exp(lerpf(log(muffle.cutoff_hz), log(shut), 1 - exp(-9 * dt)))   # paused: as if heard through a door
