class_name Settings
## The player's settings, saved on the phone apart from the progress in profile.gd.
## Sound: whoever creates the audio buses "Music" and "Sound" calls apply() once afterwards. A volume row shows only when its bus exists.

const SENSE := [0.8, 0.9, 1.0, 1.2, 1.4]   # steering sensitivity, steps 1 to 5. Below 0.7 the car can't make the bends at top speed
const STEPS := 5

static var path := "user://settings.cfg"
static var assisted := false      # false = free steering. See steering.gd
static var buttons := false       # false = thumb stick, true = left, right and slide buttons. See thumb.gd and pads.gd
static var sensitivity := 3       # 1 to 5
static var music := 4             # 0 = silent, 5 = full
static var sound := 5
static var loaded := false

static func get_level(id: String) -> int: return {sensitivity = sensitivity, music = music, sound = sound}[id]
static func set_level(id: String, n: int):
	match id:
		"sensitivity": sensitivity = clampi(n, 1, STEPS)
		"music": music = clampi(n, 0, STEPS)
		"sound": sound = clampi(n, 0, STEPS)
	save(); apply()
static func sense() -> float: return SENSE[sensitivity - 1]

static func open():
	if loaded: return
	loaded = true; var f := ConfigFile.new()
	if f.load(path) == OK:   # a damaged file falls back to the values above
		assisted = str(f.get_value("s", "steering", "free")) == "assisted"; buttons = str(f.get_value("s", "controls", "thumb")) == "buttons"; sensitivity = clampi(int(f.get_value("s", "sensitivity", 3)), 1, STEPS)
		music = clampi(int(f.get_value("s", "music", 4)), 0, STEPS); sound = clampi(int(f.get_value("s", "sound", 5)), 0, STEPS)
	for a in OS.get_cmdline_user_args(): if a in ["free", "assisted"]: assisted = a == "assisted"   # for trying things out
	apply()

static func save():
	var f := ConfigFile.new()
	for k in [["steering", "assisted" if assisted else "free"], ["controls", "buttons" if buttons else "thumb"], ["sensitivity", sensitivity], ["music", music], ["sound", sound]]: f.set_value("s", k[0], k[1])
	if f.save(path + ".new") == OK: DirAccess.rename_absolute(path + ".new", path)

static func has_bus(n: String) -> bool: return AudioServer.get_bus_index(n) >= 0
static func apply():
	for b in [["Music", music], ["Sound", sound]]:
		if has_bus(b[0]): var i := AudioServer.get_bus_index(b[0]); AudioServer.set_bus_mute(i, b[1] == 0); AudioServer.set_bus_volume_db(i, linear_to_db(pow(b[1] / float(STEPS), 1.6) + 0.0001))

static func reset(): assisted = false; buttons = false; sensitivity = 3; music = 4; sound = 5; loaded = false   # tests only
