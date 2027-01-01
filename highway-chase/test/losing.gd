extends Node
## Starts real chases from the menu and loses them in each of the four ways, then wins one. Checks the report, the rules and what the menu says after.
## Run: godot --headless --fixed-fps 60 res://test/losing.tscn    (add "-- pics" with a window for pictures in user://, and "look=1" for night)
var m; var fails := 0; var pics := false
func ok(n: String, c: bool, v = ""): print(("PASS " if c else "FAIL ") + n + "  " + str(v)); fails += 0 if c else 1
func wait(t: float): for k in int(t * 60): await get_tree().process_frame
func until(f: Callable, limit: float) -> bool:
	for k in int(limit * 60):
		if f.call(): return true
		await get_tree().process_frame
	return f.call()
func pic(n: String):
	if not pics: return
	RenderingServer.render_loop_enabled = true   # needs --fixed-fps; drawing is off the rest of the time
	for k in 4: await get_tree().process_frame
	await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png("user://losing_%s.png" % n); RenderingServer.render_loop_enabled = false
func begin(w: Dictionary):   # a fresh game with this suspect, out on the road and the report read
	if m: m.queue_free(); await get_tree().process_frame
	m = load("res://menu/menu.tscn").instantiate(); m.wanted = w; add_child(m); await wait(0.5); m.ui.start(); await until(func(): return m.mode == m.CHASE, 4)
func ends(why: String) -> bool:   # the game reloads its scene at the end, which would restart this test, so catch it just before
	m.ui.leaving = true; var t: float = 0.0
	while not m.ended and t < 8.0: await get_tree().process_frame; t += 1.0 / 60
	m.queue_free(); var done: bool = m.ended; m = null; return done and Profile.last.get("why", "-") == why and not Profile.last.caught
func after(n: String):   # the menu as it looks after this chase
	if not pics: return
	if m: m.queue_free()
	m = load("res://menu/menu.tscn").instantiate(); add_child(m); await wait(1.2); await pic(n); Profile.last = {}
func _ready():
	if DisplayServer.get_name() == "headless": get_window().size = Vector2i(720, 1480)
	pics = "pics" in OS.get_cmdline_user_args(); if pics: RenderingServer.render_loop_enabled = false
	Profile.path = "user://losing_test.cfg"; DirAccess.remove_absolute(Profile.path); Profile.reset(); Profile.loaded = true
	# the draw: only one star at first, all six later, no report twice in a row
	var seen := {}; for k in 40: seen[Suspects.pick(0).stars] = true
	ok("a new player only meets one-star suspects", seen.keys() == [1], seen.keys()); seen = {}; var jokes := 0; var last := ""; var twice := 0
	for k in 600: var w := Suspects.pick(20); seen[w.stars] = true; jokes += int(w.joke); twice += int(w.text == last); last = w.text
	ok("an old hand meets all six", seen.size() == 6, seen.keys()); ok("jokes are rare", jokes > 8 and jokes < 60, jokes); ok("no report twice in a row", twice == 0, twice)
	# the report
	await begin(Suspects.wanted(4, "Suspect robbed a downtown bank.")); ok("the report shows as the chase starts", m.report.showing() and m.sus.kind == "suspect"); await wait(0.6); await pic("report"); await until(func(): return not m.report.visible, 8); ok("and goes away again", not m.report.visible); ok("nothing is lost yet", m.rules.on and m.rules.health > 0.5 and m.rules.over == "", m.rules.health); await wait(0.5); await pic("meters")
	# one: wrecked
	m.demo = true; m.rules.bill = 3400; m.rules.health = 0.12; m.rules.hit(3.0); await wait(0.3); await pic("weak"); m.rules.hit(10.0); ok("no health left is a loss", m.rules.over == "wrecked", m.rules.health); var v: float = m.me.v; await wait(1.5); ok("the wreck slows down", m.me.v < v - 6, [v, m.me.v]); await pic("wrecked"); ok("wrecked: the chase ends", await ends("wrecked"), Profile.last); await after("after_wrecked")
	# two: out of sight, with a warning and a way back
	await begin(Suspects.wanted(5)); m.demo = true; m.sus.s = m.me.s + 300; await wait(2.0); ok("far behind: warned first", m.rules.losing() > 0.2 and m.rules.over == "", m.rules.losing()); m.report.close(); await wait(0.5); await pic("losing_them")
	m.sus.s = m.me.s + 90; await wait(2.0); ok("catching up calms it", m.rules.losing() == 0.0 and m.rules.over == ""); await until(func(): m.sus.s = m.me.s + 300; return m.rules.over != "", 9); ok("out of sight too long is a loss", await ends("away"))
	# three: the state line
	await begin(Suspects.wanted(6)); m.demo = true; m.rules.line = m.sus.s + 420; m.rules.line = Border.clear_spot(m.rules.line); m.border.lay(m.rules.line); m.report.close(); m.border.lay(m.me.s + Rules.MILE / 2 + 75); await wait(0.6); await pic("half_mile"); m.border.lay(m.rules.line); await until(func(): return m.rules.line - m.me.s < 75 and m.rules.over == "", 14); await pic("line"); ok("crossing the line is a loss", await ends("border")); await after("after_border")
	# four: the bill
	await begin(Suspects.wanted(1)); m.rules.bill = m.wanted.budget - 300.0; m.rules.hit(1.0); ok("a bill over the limit is a loss", m.rules.over == "bill", m.rules.bill); ok("bill: the chase ends", await ends("bill")); ok("a lost chase never costs coins", Profile.last.pay >= 0 and Profile.coins >= 0, Profile.last.pay); await after("after_bill")
	# and winning still works, pays by stars, and takes the damage off
	await begin(Suspects.joke()); await wait(1.0); await pic("joke"); var c0 := Profile.coins; m.rules.bill = 5000.0; m._hurt(5.0, 0.3); ok("a stopped suspect cannot be lost", m.busted and m.rules.over == ""); m.rules.hit(99.0); ok("crashes after the arrest don't count", m.rules.health > 0.5); m.ui.leaving = true; await until(func(): return m.ended, 8); m.queue_free(); m = null; ok("six stars pay more, minus the damage", Profile.last.caught and Profile.coins - c0 > 900 and Profile.last.fine == 50, Profile.last); await after("after_win")
	print("FAILS: %d" % fails); get_tree().quit(fails)
