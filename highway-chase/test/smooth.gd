extends Node
## Measures hitches from the menu through the launch and into a chase, with the autopilot driving and every power-up used.
## In a window, without --fixed-fps, it times the real pictures:  godot res://test/smooth.tscn
## Headless it times the scripts only:  godot --headless --fixed-fps 60 res://test/smooth.tscn
## After "--": secs=30 is the length of the chase, trace prints every frame number, for matching with a log of the graphics driver.
var m; var before := 0; var last := 0; var n := 0; var rows := []; var trace := false; var real := false
class First extends Node:
	var o
	func _process(_d): var now := Time.get_ticks_usec(); o.before = now; if o.rows.size(): o.rows[-1][2] = (now - o.last) / 1000.0
class Last extends Node:
	var o
	func _process(_d):
		o.rows.append([o.m.mode, (Time.get_ticks_usec() - o.before) / 1000.0, 0.0, o.m.time]); o.last = o.before; o.n += 1
		if o.trace: printerr("FRAME %d mode=%d t=%.2f" % [o.n, o.m.mode, o.m.time])
func _ready():
	var args := OS.get_cmdline_user_args(); trace = "trace" in args; real = DisplayServer.get_name() != "headless"; var secs := 30.0
	for q in args: if q.begins_with("secs="): secs = float(q.trim_prefix("secs="))
	if not real: get_window().size = Vector2i(720, 1480)
	Profile.path = "user://smooth_test.cfg"; Profile.reset(); Profile.loaded = true; for id in ["pit", "backup", "helicopter", "spikes"]: Profile.owned[id] = true
	var a := First.new(); a.o = self; a.process_priority = -1000; var z := Last.new(); z.o = self; z.process_priority = 1000
	var t0 := Time.get_ticks_msec(); m = load("res://menu/menu.tscn").instantiate(); add_child(m); add_child(a); add_child(z)
	while m.find_children("*", "CanvasLayer", false, false).any(func(c): return "share" in c): await get_tree().process_frame   # the cover while things get ready
	print("menu ready after %.1f s" % ((Time.get_ticks_msec() - t0) / 1000.0)); rows.clear()
	for k in 60: await get_tree().process_frame
	m.start_chase(); m.demo = true; var start: float = m.time; var turn := 0
	while m.time < start + secs and not m.ended:
		await get_tree().process_frame
		if m.mode == m.CHASE and m.time > start + 4 + turn * 2.5 and turn < 4: m.power.use(["spikes", "helicopter", "backup", "pit"][turn]); turn += 1
	for part in [["menu", 0], ["launch", 1], ["chase", 2]]:
		var t: Array = rows.slice(0, -1).filter(func(r): return r[0] == part[1]); if t.is_empty(): continue
		for what in [["scripts", 1], ["picture", 2]]:
			if what[1] == 2 and not real: continue
			var x := t.map(func(r): return r[what[1]]); x.sort(); print("%-7s %s %5d frames  typical %5.1f ms  99%% under %5.1f  worst %6.1f  over 25 ms: %d  over 50 ms: %d" % [part[0], what[0], x.size(), x[x.size() / 2], x[int(x.size() * 0.99)], x[-1], x.filter(func(q): return q > 25).size(), x.filter(func(q): return q > 50).size()])
	if real: for r in rows: if r[0] > 0 and r[2] > 25: print("  slow picture at %.1f s of the chase: %.0f ms (scripts %.1f)" % [r[3] - start, r[2], r[1]])
	DirAccess.remove_absolute(Profile.path); get_tree().quit()
