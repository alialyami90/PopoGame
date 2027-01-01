extends Node
## How hard is each star level? The autopilot, with no power-ups unless you add "powers", chases every kind of suspect under the real rules for losing.
## Run: godot --headless --fixed-fps 60 res://test/stars.tscn -- levels=1,2 runs=4     (run a few side by side to save time)
var levels := [1, 2, 3, 4, 5, 6]; var runs := 4; var powers := false
func _ready():
	if DisplayServer.get_name() == "headless": get_window().size = Vector2i(720, 1280)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("levels="): levels = Array(a.trim_prefix("levels=").split(",")).map(func(n): return int(n))
		elif a == "powers": powers = true; Profile.path = "user://stars_test.cfg"; Profile.loaded = true; for id in Powerups.KIT: Profile.owned[id] = true
		elif a.begins_with("runs="): runs = int(a.trim_prefix("runs="))
	for n in levels:
		var won := 0; var ends := []; var secs := 0.0; var fails := 0
		for k in runs:
			var g = load("res://main.tscn").instantiate(); g.wanted = Suspects.wanted(n); g.demo = true; add_child(g); g.rng.seed = 100 + k * 37; g.time = k * 5.3; g.rules.start(); g.audio.set_process(false); var t0: float = g.time; var far := 0.0
			while not g.busted and g.rules.over == "" and g.time < t0 + 600:
				await get_tree().process_frame; far = maxf(far, g.sus.s - g.me.s)
				if powers: for id in Powerups.KIT: g.power.use(id)
			var t: float = g.time - t0; won += int(g.busted); secs += t; fails += int(g.time >= t0 + 600)
			ends.append("%s %ds health %d%% bill $%d suspect %d%% far %dm" % ["CAUGHT" if g.busted else g.rules.over, t, g.rules.health * 100, g.rules.bill, maxf(0, 1 - g.damage) * 100, far]); g.queue_free(); await get_tree().process_frame; await get_tree().process_frame
		print("%d stars: caught %d of %d, %d s on average" % [n, won, runs, secs / runs]); for e in ends: print("    ", e)
		if fails: print("FAIL a chase never ended")
	get_tree().quit()
