class_name Profile
## What the player owns and has done, saved on the phone. Also the catalogue of everything that can be unlocked.
## Anything in the game can ask Profile.has("spikes"), Profile.car or Profile.officer.
## Prices and payouts are first guesses. Change them here; nothing else depends on the numbers.

const CARS := [
	{id = "standard", name = "Black and white", price = 0, about = "The classic two-tone every driver looks for in the mirror."},
	{id = "sheriff", name = "Sheriff", price = 500, about = "County green with cream doors and a gold line."},
	{id = "trooper", name = "State trooper", price = 1200, about = "Highway blue with a wide yellow band."},
	{id = "unmarked", name = "Unmarked", price = 2000, about = "Plain bronze and a black roof. They won't see it coming."},
	{id = "bicentennial", name = "Bicentennial", price = 4000, about = "Painted red, white and blue for the 1976 parade."}]
const OFFICERS := [
	{id = "mercer", name = "Mercer", price = 0, about = "Twenty years on the highway and never once late for lunch."},
	{id = "vega", name = "Vega", price = 400, about = "Top of the driving course. Still has the trophy in the trunk."},
	{id = "okafor", name = "Okafor", price = 1000, about = "Plain clothes detective. The jacket is not regulation."},
	{id = "boone", name = "Boone", price = 1800, about = "County sheriff. Knows every mile of this road by name."}]
const POWERUPS := [
	{id = "pit", name = "PIT maneuver", price = 300, about = "Nudge a rear corner and spin the suspect out."},
	{id = "spikes", name = "Spike strip", price = 600, about = "Lay spikes across the road and burst the suspect's tires."},
	{id = "backup", name = "Backup car", price = 1200, about = "A second unit rams the suspect three times, then peels off."},
	{id = "helicopter", name = "Helicopter", price = 2500, about = "Air support drops in and knocks the suspect about."},
	{id = "rammer", name = "Front rammer", price = 0, soon = true, about = "A steel bumper, so you can hit hard and take no damage."},
	{id = "roadblock", name = "Roadblock", price = 0, soon = true, about = "Units close the road ahead of the suspect."}]

const PAY_ARREST := 200
const PAY_QUICK := 100      # for an arrest inside QUICK seconds
const QUICK := 60.0
const PAY_KM := 20          # paid even when the suspect gets away, so no chase is wasted

static var path := "user://profile.cfg"
static var coins := 0
static var arrests := 0
static var escapes := 0
static var best := 0.0      # fastest arrest in seconds, 0 = none yet
static var car := "standard"
static var officer := "mercer"
static var owned := {}
static var last := {}       # the chase that just ended, shown once on the menu; not saved
static var loaded := false

static func find(list: Array, id: String) -> Dictionary:
	for e in list: if e.id == id: return e
	return {}

static func has(id: String) -> bool:
	open()
	if owned.has(id): return true
	for list in [CARS, OFFICERS, POWERUPS]:
		var e := find(list, id)
		if not e.is_empty(): return e.price == 0 and not e.has("soon")
	return false

static func can_buy(e: Dictionary) -> bool: return not e.has("soon") and not has(e.id) and coins >= e.price

static func buy(e: Dictionary) -> bool:
	if not can_buy(e): return false
	coins -= e.price; owned[e.id] = true; save(); return true

static func count(list: Array) -> int:
	return list.reduce(func(n, e): return n + (1 if has(e.id) else 0), 0)

static func obtainable(list: Array) -> int: return list.filter(func(e): return not e.has("soon")).size()

static func finish_chase(caught: bool, seconds: float, metres: float) -> Dictionary:
	open()
	var pay := int(metres / 1000.0 * PAY_KM); var record := false
	if caught:
		pay += PAY_ARREST + (PAY_QUICK if seconds < QUICK else 0); arrests += 1; record = best > 0 and seconds < best
		if best == 0 or seconds < best: best = seconds
	else: escapes += 1
	coins += pay; last = {caught = caught, seconds = seconds, metres = metres, pay = pay, record = record}; save(); return last

static func open():
	if loaded: return
	loaded = true; var f := ConfigFile.new()
	if f.load(path) != OK: return
	# a damaged or hand-edited save falls back to safe values instead of breaking the menu
	coins = maxi(0, int(f.get_value("p", "coins", 0))); arrests = maxi(0, int(f.get_value("p", "arrests", 0))); escapes = maxi(0, int(f.get_value("p", "escapes", 0))); best = maxf(0, float(f.get_value("p", "best", 0.0)))
	var o = f.get_value("p", "owned", []); owned = {}
	if o is Array: for id in o: owned[str(id)] = true
	car = str(f.get_value("p", "car", "standard")); officer = str(f.get_value("p", "officer", "mercer"))
	if find(CARS, car).is_empty() or not has(car): car = "standard"
	if find(OFFICERS, officer).is_empty() or not has(officer): officer = "mercer"

static func save():
	var f := ConfigFile.new()
	for k in [["coins", coins], ["arrests", arrests], ["escapes", escapes], ["best", best], ["car", car], ["officer", officer], ["owned", owned.keys()]]: f.set_value("p", k[0], k[1])
	# write beside the old save and swap, so a crash halfway cannot lose it
	if f.save(path + ".new") == OK: DirAccess.rename_absolute(path + ".new", path)

static func reset():  # tests only
	coins = 0; arrests = 0; escapes = 0; best = 0.0; car = "standard"; officer = "mercer"; owned = {}; last = {}; loaded = false
