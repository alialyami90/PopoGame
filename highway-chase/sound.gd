class_name CarAudio extends Node
## All sound in the game. It only reads the cars' movement, so driving code does not need to call it,
## except for bang() on a collision and `scraping` while the car rubs along a barrier.
## The recordings are prepared by tools/sounds.py.

const V8 := [980, 1470, 2070, 3500, 4700, 6050, 6600]; const FLAT4 := [3000, 4200, 5600, 7000]  # engine speed of each recording
const GEARS := [13.0, 22.0, 32.0, 44.0, 62.0]  # road speed (m/s) at 6000 rpm in each gear
const SLIP := [0.05, 0.14]; const LAT := [9.0, 17.0]  # tail angle (radians) and cornering force (m/s2) where the tyres start to squeal, and scream
const OFF := -60.0

var snd := {}; var scraping := false
var rpm := 900.0; var gear := 3; var load_ := 1.0; var squeal := 0.0  # also handy for a rev counter or tyre smoke
var _v8: Array[Node] = []; var _flat4: Array[Node] = []; var _passes := []; var _rng := RandomNumberGenerator.new(); var _muffle := AudioEffectLowPassFilter.new()
var bend := 0.0  # how fast the road turns under the car, set by steering.gd; phi is measured from the road
var _v := -1.0; var _phi := 0.0; var _acc := 0.0; var _lat := 0.0; var _shift := 0.0; var _chirp_cd := 0.0; var _sus_rpm := 4000.0; var _yelp := false; var _siren_t := 0.0; var _t := 0.0

func setup(suspect: Node3D):
	Music.groups()
	for b in ["Engine", "Tyres", "World"]:
		if AudioServer.get_bus_index(b) < 0: AudioServer.add_bus(); AudioServer.set_bus_name(AudioServer.bus_count - 1, b); AudioServer.set_bus_send(AudioServer.bus_count - 1, "Game")
	_muffle.cutoff_hz = 9000; _muffle.resonance = 0.3; _only_effect("Engine", _muffle)
	var lim := AudioEffectHardLimiter.new(); lim.ceiling_db = -1.0; lim.release = 0.15
	if AudioServer.get_bus_effect_count(0) == 0: _only_effect("Master", lim)
	for r in V8: _v8.append(_loop("v8_%d" % r, "Engine"))
	for r in FLAT4: _flat4.append(_loop("flat4_%d" % r, "World", suspect, 11.0, 190.0))
	for n in ["squeal", "skid", "scrape"]: _loop(n, "Tyres")
	for n in ["road", "wind", "siren", "yelp"]: _loop(n, "World")
	for n in ["hit1", "hit1b", "hit1c", "hit2", "hit2b", "hit2c"]: _player(n, "World")
	for k in 6: _player("chirp%d" % (k + 1), "Tyres")
	for k in 4: _passes.append({car = null, p = _loop("pass", "World", self, 7.0, 90.0)})

func _only_effect(bus: String, fx: AudioEffect):
	var i := AudioServer.get_bus_index(bus)
	while AudioServer.get_bus_effect_count(i) > 0: AudioServer.remove_bus_effect(i, 0)
	AudioServer.add_bus_effect(i, fx)
func _player(n: String, bus: String, on: Node = null, size := 0.0, far := 0.0) -> Node:
	var p: Node = AudioStreamPlayer3D.new() if on else AudioStreamPlayer.new()
	p.stream = load("res://sounds/%s.wav" % n); p.bus = bus; p.volume_db = OFF if on else 0.0
	if on: p.unit_size = size; p.max_distance = far; p.attenuation_filter_cutoff_hz = 20500; p.panning_strength = 0.7; on.add_child(p)
	else: add_child(p); snd[n] = p
	return p
func _loop(n: String, bus: String, on: Node = null, size := 0.0, far := 0.0) -> Node:
	var p := _player(n, bus, on, size, far); var st: AudioStreamWAV = p.stream
	st.loop_mode = AudioStreamWAV.LOOP_FORWARD; st.loop_end = roundi(st.get_length() * st.mix_rate)
	p.volume_db = OFF; p.play(_rng.randf() * st.get_length() * 0.9); return p

func _to(p: Node, db: float, dt: float, rate := 14.0): p.volume_db = linear_to_db(lerpf(db_to_linear(p.volume_db), db_to_linear(db), 1 - exp(-rate * dt)) + 1e-6)

## Blend the two recordings nearest to this engine speed and pitch them to match it.
func _engine(set_: Array[Node], speeds: Array, at: float, db: float, dt: float, doppler := 1.0):
	for k in set_.size():
		var w := 1.0; var l := log(at)
		if k > 0 and at < speeds[k]: w = clampf(inverse_lerp(log(speeds[k - 1]), log(speeds[k]), l), 0, 1)
		elif k < speeds.size() - 1 and at > speeds[k]: w = clampf(1.0 - inverse_lerp(log(speeds[k]), log(speeds[k + 1]), l), 0, 1)
		_to(set_[k], maxf(OFF, db + linear_to_db(sqrt(w) + 1e-6)), dt, 30.0); set_[k].pitch_scale = clampf(at / speeds[k] * doppler, 0.2, 3.0)

func update(dt: float, me: Car, phi: float, braking: bool, sus: Car, traffic: Array[Car], siren_on: bool):
	if dt <= 0: return
	if _v < 0: _v = me.v; _phi = phi; rpm = me.v * 6000.0 / GEARS[gear]
	_t += dt; _acc = lerpf(_acc, clampf((me.v - _v) / dt, -25, 25), 1 - exp(-12 * dt)); _v = me.v
	_my_engine(dt, me, phi); _tyres(dt, me, phi, braking); _others(dt, me, sus, traffic)
	snd.road.pitch_scale = 0.72 + me.v * 0.0085; _to(snd.road, lerpf(-34, -9, sqrt(clampf(me.v / 55, 0, 1))), dt)
	snd.wind.pitch_scale = 0.8 + me.v * 0.006; _to(snd.wind, lerpf(-44, -13, clampf(me.v / 55, 0, 1)), dt)
	# the long wail on the open road, the fast yelp when right behind the suspect
	_siren_t += dt; var near := absf(sus.s - me.s) < (45.0 if _yelp else 28.0)
	if near != _yelp and _siren_t > 4.0: _yelp = near; _siren_t = 0.0
	_to(snd.siren, -14.0 if siren_on and not _yelp else OFF, dt, 9); _to(snd.yelp, -16.0 if siren_on and _yelp else OFF, dt, 9)

func _my_engine(dt: float, me: Car, phi: float):
	_shift = maxf(0, _shift - dt); var ratio := func(g: int) -> float: return 6000.0 / GEARS[g]
	if _shift <= 0:
		if gear < 4 and me.v * ratio.call(gear) > 5700: gear += 1; _shift = 0.30
		elif gear > 0 and me.v * ratio.call(gear - 1) < 4600: gear -= 1; _shift = 0.24
	# a slipping automatic gearbox lets the engine rev above road speed when it pulls hard or the tail is out
	var pull := clampf(inverse_lerp(-4.0, -0.5, _acc), 0, 1); var spin := clampf(absf(me.yaw - phi) - 0.06, 0, 0.4) * 1800 * pull
	var want := maxf(lerpf(900, 2300, pull * clampf(me.v / 4, 0, 1)), me.v * ratio.call(gear)) + spin + clampf(_acc, 0, 10) * 22
	rpm = clampf(lerpf(rpm, want, 1 - exp(-(9.0 if _shift > 0 else 16.0) * dt)), 850, 6500)
	load_ = lerpf(load_, pull * (0.35 if _shift > 0.08 else 1.0), 1 - exp(-16 * dt))
	_muffle.cutoff_hz = lerpf(1300, 11000, load_ * load_)
	var live := rpm * (1.0 + 0.005 * sin(_t * 7.3) * sin(_t * 3.1))  # no real engine holds its speed perfectly
	_engine(_v8, V8, live, lerpf(-11, -3, clampf(rpm / 5500, 0, 1)) + lerpf(-5, 0, load_), dt)

func _tyres(dt: float, me: Car, phi: float, braking: bool):
	_chirp_cd -= dt; var turn := absf((phi - _phi) / dt + bend) * me.v; _phi = phi
	_lat = lerpf(_lat, minf(turn, 25), 1 - exp(-14 * dt))  # sideways acceleration, m/s2
	var slip := absf(me.yaw - phi); var go := clampf((me.v - 5) / 10, 0, 1); var old := squeal
	squeal = maxf(smoothstep(SLIP[0], SLIP[1], slip), smoothstep(LAT[0], LAT[1], _lat)) * go
	var lock := clampf(maxf(smoothstep(0.14, 0.34, slip), 0.55 if braking and _acc < -8 else 0.0), 0, 1) * go
	# tyres talk louder and higher the harder they work
	_to(snd.squeal, linear_to_db(squeal * (1 - 0.6 * lock) + 0.001) - 5, dt, 16); snd.squeal.pitch_scale = lerpf(0.86, 1.06, squeal) * lerpf(0.94, 1.04, clampf(me.v / 50, 0, 1))
	_to(snd.skid, linear_to_db(lock + 0.001) - 5, dt, 18); snd.skid.pitch_scale = lerpf(0.82, 1.02, clampf(me.v / 45, 0, 1)) + 0.03 * sin(_t * 5)
	if squeal > 0.3 and old <= 0.3 and _chirp_cd <= 0:
		_chirp_cd = 0.45; var p: AudioStreamPlayer = snd["chirp%d" % _rng.randi_range(1, 6)]; p.pitch_scale = _rng.randf_range(0.9, 1.08); p.volume_db = -5; p.play()
	_to(snd.scrape, -6.0 if scraping else OFF, dt, 20); snd.scrape.pitch_scale = 0.75 + me.v * 0.007

func _doppler(me: Car, c: Car) -> float:
	var ds := c.s - me.s; var dx := c.x - me.x; var away := (c.v * c.dir - me.v) * ds / sqrt(ds * ds + dx * dx + 9); return 340.0 / (340.0 + away)
func _others(dt: float, me: Car, sus: Car, traffic: Array[Car]):
	_sus_rpm = lerpf(_sus_rpm, clampf(3000 + fmod(sus.v, 14.0) * 90 + sus.v * 50, 2400, 7200) if sus.v > 3 else 2000.0, 1 - exp(-5 * dt))
	_engine(_flat4, FLAT4, _sus_rpm, -3.0 if sus.v > 3 else -16.0, dt, _doppler(me, sus))
	for q in _passes:
		if q.car and absf(q.car.s - me.s) > 85: q.car = null
		if not q.car:
			for c in traffic: if absf(c.s - me.s) < 80 and not _passes.any(func(o): return o.car == c): q.car = c; break
		if q.car:
			var c: Car = q.car; q.p.global_position = c.global_position; q.p.pitch_scale = _doppler(me, c) * (0.8 if c.kind == "truck" else 1.0)
			_to(q.p, lerpf(-14, 3, clampf(absf(c.v * c.dir - me.v) / 50, 0, 1)), dt, 8)  # a car level with us makes no whoosh
		else: _to(q.p, OFF, dt, 8)

## A collision. f is how hard (0 to 1), n is 1 for a knock or 2 for a crash into the suspect.
func bang(f: float, n: int):
	var p: AudioStreamPlayer = snd["hit%d%s" % [n, ["", "b", "c"][_rng.randi_range(0, 2)]]]
	p.volume_db = -13 + 12 * clampf(f, 0, 1); p.pitch_scale = _rng.randf_range(0.9, 1.1); p.play()
