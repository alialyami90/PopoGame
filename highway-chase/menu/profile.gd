class_name Profile
## What the player owns and has done, saved on the phone. Also the catalogue of everything that can be unlocked.
## Anything in the game can ask Profile.has("spikes") or Profile.car.
## Prices and payouts are first guesses. Change them here; nothing else depends on the numbers.

const CARS := [
	{id = "standard", name = "Black and white", price = 0, about = "Twenty years on the road. Each mark on its door is one of your arrests."},
	{id = "sheriff", name = "Sheriff", price = 500, about = "County green, long faded. One door never got its second coat."},
	{id = "trooper", name = "State trooper", price = 1200, about = "Highway blue with a yellow band, and a door off another patrol car."},
	{id = "unmarked", name = "Unmarked", price = 2000, about = "A cheap bronze respray. The old lettering still shows through."},
	{id = "bicentennial", name = "Bicentennial", price = 4000, about = "Painted for the 1976 parade. It has been in a few fights since."}]
const POWERUPS := [
	{id = "pit", name = "PIT maneuver", price = 300, about = "Nudge a rear corner and spin the suspect out."},
	{id = "spikes", name = "Spike strip", price = 600, about = "Lay spikes across the road and burst the suspect's tyres."},
	{id = "backup", name = "Backup car", price = 1200, about = "A second unit rams the suspect three times, then peels off."},
	{id = "helicopter", name = "Helicopter", price = 2500, about = "A sniper fires on the suspect's car from the air."},
	{id = "rammer", name = "Front rammer", price = 0, soon = true, about = "A steel bumper, so you can hit hard and take no damage."},
	{id = "roadblock", name = "Roadblock", price = 0, soon = true, about = "Units close the road ahead of the suspect."}]

const PAY_ARREST := 200     # for a one-star suspect; suspects.gd has the others
const BILL_COINS := 100.0   # dollars of public damage that cost one coin
const PAY_QUICK := 100      # for an arrest inside QUICK seconds
const QUICK := 60.0
const PAY_KM := 20          # paid even when the suspect gets away, so no chase is wasted

static var path := "user://profile.cfg"
static var coins := 0
static var arrests := 0
static var escapes := 0
static var best := 0.0      # fastest arrest in seconds, 0 = none yet
static var car := "standard"
static var owned := {}
static var last := {}       # the chase that just ended, shown once on the menu; not saved
static var loaded := false

static func find(list: Array, id: String) -> Dictionary:
	for e in list: if e.id == id: return e
	return {}

static func has(id: String) -> bool:
	open()
	if owned.has(id): return true
	for list in [CARS, POWERUPS]:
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

static func finish_chase(caught: bool, seconds: float, metres: float, more := {}) -> Dictionary:
	## `more` says who it was and how it went: stars, text, pay, bill, and why it was lost (rules.gd).
	open()
	var pay := int(metres / 1000.0 * PAY_KM); var record := false
	if caught:
		pay += int(more.get("pay", PAY_ARREST)) + (PAY_QUICK if seconds < QUICK else 0); arrests += 1; record = best > 0 and seconds < best
		if best == 0 or seconds < best: best = seconds
	else: escapes += 1
	var fine := mini(pay, int(more.get("bill", 0.0) / BILL_COINS)); pay -= fine
	coins += pay; last = {caught = caught, seconds = seconds, metres = metres, pay = pay, record = record, fine = fine}; last.merge(more.duplicate()); last.pay = pay; save(); return last

static func open():
	if loaded: return
	loaded = true; var f := ConfigFile.new()
	if "everything" in OS.get_cmdline_user_args() or OS.has_feature("everything"):   # for trying things out: all unlocked, and the real save is left alone
		path = "user://everything.cfg"; coins = 9999
		for e in CARS + POWERUPS: if not e.has("soon"): owned[e.id] = true
		return
	if f.load(path) != OK: return
	# a damaged or hand-edited save falls back to safe values instead of breaking the menu
	coins = maxi(0, int(f.get_value("p", "coins", 0))); arrests = maxi(0, int(f.get_value("p", "arrests", 0))); escapes = maxi(0, int(f.get_value("p", "escapes", 0))); best = maxf(0, float(f.get_value("p", "best", 0.0)))
	var o = f.get_value("p", "owned", []); owned = {}
	if o is Array: for id in o: owned[str(id)] = true
	car = str(f.get_value("p", "car", "standard"))
	if find(CARS, car).is_empty() or not has(car): car = "standard"

static func save():
	var f := ConfigFile.new()
	for k in [["coins", coins], ["arrests", arrests], ["escapes", escapes], ["best", best], ["car", car], ["owned", owned.keys()]]: f.set_value("p", k[0], k[1])
	# write beside the old save and swap, so a crash halfway cannot lose it
	if f.save(path + ".new") == OK: DirAccess.rename_absolute(path + ".new", path)

static func reset():  # tests only
	coins = 0; arrests = 0; escapes = 0; best = 0.0; car = "standard"; owned = {}; last = {}; loaded = false
