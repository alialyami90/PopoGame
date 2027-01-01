extends Node
## Drives a fixed route that makes every car sound in turn, and records what the speakers would play.
## godot --path highway-chase --headless res://test/sound_tour.tscn   (runs in real time, about 50 s)
## Writes user://sound_tour.wav and user://sound_tour.csv. After `--`: `mute=siren` leaves the siren out,
## `solo=Engine` (or Tyres, World) records one group of sounds, `name=x` changes the file name.
var g: Node; var rec := AudioEffectRecord.new(); var log_: FileAccess; var t := 0.0;
const ROUTE := [  # seconds, what, keys held
	[3.0, "cruise", []], [0.35, "gentle lane change", [KEY_RIGHT]], [2.0, "straight", []],
	[0.5, "quick turn left", [KEY_LEFT]], [0.5, "quick turn right", [KEY_RIGHT]], [2.0, "straight", []],
	[0.3, "turn in", [KEY_LEFT]], [0.9, "handbrake slide", [KEY_LEFT, KEY_SPACE]], [0.6, "catch it", [KEY_RIGHT]], [3.0, "straight", []],
	[2.6, "hard braking", [KEY_DOWN]], [12.0, "full throttle through the gears", []],
	[2.6, "into the barrier", [KEY_RIGHT]], [1.0, "away from the barrier", [KEY_LEFT]], [3.0, "straight", []],
	[0.1, "knock", "hit1"], [1.5, "", []], [0.1, "crash", "hit2"], [3.0, "", []]]
func _ready():
	g = load("res://main.tscn").instantiate(); add_child(g); AudioServer.add_bus_effect(0, rec)
	for c in g.traffic: if c.dir > 0: c.s += 5000
	g.sus.s += 60; var out := "sound_tour"
	for a in OS.get_cmdline_user_args():
		if a == "mute=siren": g.audio.snd.siren.stop(); g.audio.snd.yelp.stop()
		elif a.begins_with("solo="): AudioServer.set_bus_solo(AudioServer.get_bus_index(a.trim_prefix("solo=")), true)
		elif a.begins_with("name="): out = a.trim_prefix("name=")
	log_ = FileAccess.open("user://%s.csv" % out, FileAccess.WRITE); log_.store_line("t,v,gear,rpm,load,slip,lat,squeal,acc,step")
	rec.set_recording_active(true); var t0 := Time.get_ticks_msec()
	for r in ROUTE:
		var held: Array = r[2] if r[2] is Array else []
		if r[2] is String: g.audio.bang(0.9, int(r[2].right(1)))
		for k in held: _key(k, true)
		var until: float = t + r[0]
		print("%5.1f s  %s" % [(Time.get_ticks_msec() - t0) / 1000.0, r[1]])
		while t < until:
			await get_tree().process_frame; t += get_process_delta_time(); g.sus.s = maxf(g.sus.s, g.me.s + 40)
			log_.store_line("%.3f,%.2f,%d,%.0f,%.2f,%.3f,%.2f,%.2f,%.1f,%s" % [t, g.me.v, g.audio.gear + 1, g.audio.rpm, g.audio.load_, absf(g.me.yaw - g.phi), g.audio._lat, g.audio.squeal, g.audio._acc, r[1]])
		for k in held: _key(k, false)
	rec.get_recording().save_to_wav("user://%s.wav" % out); log_.close(); get_tree().quit()
func _key(k: int, down: bool): var e := InputEventKey.new(); e.physical_keycode = k; e.pressed = down; Input.parse_input_event(e)
