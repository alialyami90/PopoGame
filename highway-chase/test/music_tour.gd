extends Node
## Plays the game from the menu to an arrest and then a lost suspect, and records what the speakers would play.
## godot --path highway-chase --headless res://test/music_tour.tscn   (real time, about 100 s; `-- night` for the night tune, `-- solo=Music` or Game or Taps for one group)
## Writes user://music_tour.wav and prints when each part begins.
var m; var rec := AudioEffectRecord.new(); var t0 := 0
func say(s: String): print("%5.1f s  %s" % [(Time.get_ticks_msec() - t0) / 1000.0, s])
func wait(t: float): await get_tree().create_timer(t, true, false, true).timeout
func open(): m = load("res://menu/menu.tscn").instantiate(); add_child(m); if "night" in OS.get_cmdline_user_args(): m.set_look(1)
func again():   # the game reloads its scene at the end of a chase; here that would start the tour over, so swap in a new one first
	while not m.ended: await get_tree().process_frame
	m.queue_free(); await wait(0.1); open()
func gap(to: float, secs: float):   # slide the suspect to this far ahead, and keep the road clear
	var from: float = m.sus.s - m.me.s; var t := 0.0
	while t < secs:
		await get_tree().process_frame; t += get_process_delta_time(); m.sus.s = m.me.s + lerpf(from, to, minf(1, t / 3.0))
		for c in m.traffic: if c.dir > 0 and c.s > m.me.s: c.s += 200
func _ready():
	Profile.path = "user://tour.cfg"; Profile.reset(); Profile.owned = {sheriff = true}; Profile.coins = 900; open(); var out := "music_tour"
	for a in OS.get_cmdline_user_args(): if a.begins_with("solo="): AudioServer.set_bus_mute(AudioServer.get_bus_index("Music" if a != "solo=Music" else "Sound"), true); AudioServer.set_bus_mute(AudioServer.get_bus_index("Taps"), a == "solo=Game"); out += "_" + a.trim_prefix("solo=")
	AudioServer.add_bus_effect(0, rec); rec.set_recording_active(true); t0 = Time.get_ticks_msec(); say("menu"); await wait(8)
	say("taps: open, pick, pick, use, back, open, pick, unlock, back"); m.ui.go("car"); Music.tap(); await wait(0.7); m.ui._choose("trooper"); await wait(0.5); m.ui._choose("sheriff"); await wait(0.6); m.ui._use(); await wait(1.3); m.ui.back(); await wait(0.7); m.ui.go("powerups"); Music.tap(); await wait(0.7); m.ui._choose("pit"); await wait(0.6); m.ui._unlock(); await wait(2.4); m.ui.back(); await wait(1)
	say("start"); m.ui.start(); await wait(3.0); say("chase, far behind"); await gap(150, 6); say("closing in"); await gap(85, 8); say("on the bumper"); await gap(25, 14)
	say("pause"); m.ui.pause(); await wait(2.5); m.ui.resume(); await gap(25, 4); say("caught"); m._hurt(2.0, 0.9); await again(); await wait(8); say("menu again")
	m.ui.start(); await wait(3.0); say("second chase, falling behind"); await gap(210, 8); say("lost"); m.sus.s = m.me.s + 450; await again(); await wait(11.5); say("end")
	var w := rec.get_recording(); w.save_to_wav("user://%s.wav" % out); DirAccess.remove_absolute(Profile.path); get_tree().quit()
