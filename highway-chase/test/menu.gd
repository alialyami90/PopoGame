extends Node
## Walks through the real menu with fake taps and checks the results, on a throwaway save.
## Run: godot --headless --fixed-fps 60 res://test/menu.tscn    (add "-- pics" with a window for pictures in user://)
var m; var fails := 0; var pics := false
func ok(n: String, c: bool, v = ""): print(("PASS " if c else "FAIL ") + n + "  " + str(v)); fails += 0 if c else 1
func wait(t: float): for k in int(t * 60): await get_tree().process_frame
func find(text: String) -> Button:
	for b in m.ui.find_children("*", "Button", true, false): if (b.accessibility_name == text or b.accessibility_name.begins_with(text + (" " if text in ["Unlock", "Spike", "PIT"] else ","))) and b.is_visible_in_tree(): return b
	return null
func tap(text: String, after := 0.5) -> bool:
	var b := find(text); if b == null: return false
	var p := b.get_global_rect().get_center()
	for down in [true, false]: var e := InputEventScreenTouch.new(); e.position = get_viewport().get_screen_transform() * p; e.pressed = down; Input.parse_input_event(e); await wait(0.05)
	await wait(after); return true
func pic(n: String):
	if not pics: return
	RenderingServer.render_loop_enabled = true   # needs --fixed-fps; drawing is off the rest of the time
	for k in 4: await get_tree().process_frame
	await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png("user://menu_%s.png" % n); RenderingServer.render_loop_enabled = false
func small_buttons() -> Array:
	return m.ui.find_children("*", "Button", true, false).filter(func(b): return b.is_visible_in_tree() and (b.size.x < 89 * m.ui.u or b.size.y < 89 * m.ui.u)).map(func(b): return b.accessibility_name)
func open(): m = load("res://menu/menu.tscn").instantiate(); add_child(m); await wait(0.9)
func _ready():
	if DisplayServer.get_name() == "headless": get_window().size = Vector2i(720, 1480)
	pics = "pics" in OS.get_cmdline_user_args(); if pics: RenderingServer.render_loop_enabled = false
	Profile.path = "user://menu_test.cfg"; DirAccess.remove_absolute(Profile.path); Profile.reset(); Settings.path = "user://menu_test_settings.cfg"; DirAccess.remove_absolute(Settings.path); Settings.reset(); await open()
	ok("car waits with the menu up", m.me.v == 0 and not m.hud.visible and m.mode == m.PARKED); ok("starter car is owned", Profile.has("standard") and not Profile.has("pit")); ok("home targets are big enough", small_buttons().is_empty(), small_buttons()); await pic("1_first")
	ok("menu music plays, car sounds are off", Music.it.on == "menu" and Music.it.tune.playing and AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Game")) < -70 and AudioServer.get_bus_volume_db(0) == 0)
	await tap("Settings"); ok("both volumes can be set", find("Music up") != null and find("Sound down") != null); ok("settings open, free steering is on", m.screen == "settings" and find("Free steering") != null and not Settings.assisted); ok("settings targets are big enough", small_buttons().is_empty(), small_buttons()); await wait(0.6); await pic("1_settings"); await tap("Assisted steering"); ok("assisted can be chosen", Settings.assisted); await tap("Buttons controls"); ok("buttons can be chosen", Settings.buttons); await pic("1_settings_assisted"); await tap("Thumb controls"); ok("and the thumb again", not Settings.buttons)
	await tap("Free steering"); await tap("Sensitivity up"); ok("sensitivity goes up", Settings.sensitivity == 4); for k in 4: await tap("Sensitivity down", 0.1)
	ok("and stops at the lowest", Settings.sensitivity == 1 and find("Sensitivity down").disabled); Settings.sensitivity = 3; await tap("Music down"); ok("the music gets quieter, the rest does not", AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Music")) < -6 and AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Sound")) > -0.1); await tap("Music up"); await tap("Done"); ok("done goes home", m.screen == "home")
	await tap("Car"); ok("car screen opens", m.screen == "car"); ok("a button makes a sound", Music.it.finger.stream == Music.it.taps.tap); await tap("Sheriff"); ok("choosing sounds different", Music.it.finger.stream == Music.it.taps.pick); await wait(0.5); ok("locked car is only previewed", m.shown_car == "sheriff" and Profile.car == "standard"); ok("cannot buy without coins", find("500").disabled); ok("car targets are big enough", small_buttons().is_empty(), small_buttons()); await pic("2_car_locked")
	await tap("Back"); ok("leaving puts the old car back", m.shown_car == "standard" and m.screen == "home")
	Profile.coins = 2000; Profile.arrests = 12; Profile.best = 48.0; Profile.escapes = 3; m.ui.coins_shown = 2000; await tap("Car"); await tap("Sheriff"); await pic("3_car_buy"); await tap("Unlock"); ok("unlock pays and uses the car", Profile.coins == 1500 and Profile.car == "sheriff", Profile.coins); ok("unlock has its own sound", Music.it.finger.stream == Music.it.taps.unlock); await wait(0.6); await tap("Back")
	await tap("Power-ups"); ok("power-up targets are big enough", small_buttons().is_empty(), small_buttons()); await tap("PIT"); await tap("Unlock"); ok("power-up unlocked", Profile.has("pit") and Profile.coins == 1200, Profile.coins); await tap("Spike"); await wait(0.6); await pic("5_powerups"); await tap("Front rammer"); ok("coming later cannot be bought", find("Coming later").disabled and not Profile.has("rammer")); await tap("Back"); await wait(0.5); await pic("6_home")
	Profile.loaded = false; Profile.owned = {}; Profile.coins = 0; Profile.open(); ok("progress is saved", Profile.coins == 1200 and Profile.has("pit") and Profile.car == "sheriff", Profile.owned.keys())
	await tap("Start chase", 0.4); ok("suspect comes past", m.mode == m.LAUNCH and m.sus.visible); await wait(0.25); await pic("7_launch_a"); await wait(0.6); await pic("7_launch_b"); await wait(0.5); await pic("7_launch_c"); await wait(0.7)
	ok("chase begins on the road", m.mode == m.CHASE and m.hud.visible and m.me.v > 20 and absf(m.me.x - 3.7) < 0.6, [m.me.v, m.me.x]); ok("suspect is ahead", m.sus.s - m.me.s > 20 and m.sus.s - m.me.s < 110, m.sus.s - m.me.s); await wait(1); await pic("8_chase")
	ok("chase music plays, car sounds are on", Music.it.on == "chase" and Music.it.tune.playing and AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Game")) > -1); m.sus.s = m.me.s + 30; await wait(1.5); ok("the brass comes in close to the suspect", Music.it.parts.brass > 0.5, Music.it.parts)
	var b = m.power.buttons; ok("only unlocked power-ups show in the chase", b.ids().size() == 1 and b.ids()[0] == "pit", b.ids()); ok("its button is clear of pause", b.centre(0).y - 42 > m.hud.pause_box().end.y)
	var e := InputEventScreenTouch.new(); e.position = get_viewport().get_screen_transform() * b.centre(0); e.pressed = true; Input.parse_input_event(e); await wait(0.1); e = e.duplicate(); e.pressed = false; Input.parse_input_event(e); await wait(0.1)
	ok("it works from the menu's chase", m.power.armed > 0, m.power.armed); await pic("8_power")
	await tap("Pause", 0.3); var s0: float = m.me.s; await wait(0.5); ok("pause stops the chase", m.me.s == s0 and get_tree().paused); await pic("9_pause"); await tap("Settings"); ok("settings open over a paused chase", find("Free steering") != null and get_tree().paused); await pic("9_settings"); await tap("Buttons controls"); await tap("Done"); ok("and go back to the pause screen", find("Keep chasing") != null and get_tree().paused); await tap("Keep chasing", 0.5); ok("resume carries on", m.me.s > s0 and not get_tree().paused); ok("with the buttons on screen, clear of the power-ups", m.thumb.pads.visible and m.thumb.pads.box("slide").position.y > b.centre(3).y + b.R, m.thumb.pads.box("slide")); await pic("9_buttons"); Settings.buttons = false
	m.demo = true; var t := 0.0
	while not m.ended and t < 400:
		await get_tree().process_frame; t += 1.0 / 60
		if m.sus.s - m.me.s > 150: m.sus.s = m.me.s + 60   # the autopilot sometimes gets stuck in traffic; this test is about the ending
	ok("an arrest ends the chase", m.ended and Profile.arrests == 13, Profile.last); var pay: int = Profile.last.get("pay", 0); ok("the arrest pays", pay >= 200 and Profile.coins == 1200 + pay, pay); ok("winning has its music, and the menu follows it", Music.it.on == "win")
	# the real game reloads the scene here; the test swaps in a new one the same way
	m.queue_free(); await wait(0.1); await open(); await pic("10_stopped"); ok("result is shown, then next chase", find("Next chase") != null); ok("menu music comes back", Music.it.on == "menu" or Music.it.next == "menu", [Music.it.on, Music.it.next])
	m.start_chase(); await wait(2.6); m.power.wrecked = true; m.sus.s = m.me.s + 500; await wait(0.3); ok("a suspect spun out by a PIT has not got away", not m.ended); m.power.wrecked = false; await wait(0.3); ok("the lose tune starts at once", Music.it.on == "lose" and not m.ended); await wait(2.5); ok("a lost suspect ends the chase", Profile.escapes == 4 and Profile.last.caught == false, Profile.last); ok("losing has its music", Music.it.on == "lose"); m.queue_free(); await wait(0.1); await open(); await pic("11_away")
	DirAccess.remove_absolute(Settings.path); DirAccess.remove_absolute(Profile.path); print("FAILS: %d" % fails); get_tree().quit(fails)
