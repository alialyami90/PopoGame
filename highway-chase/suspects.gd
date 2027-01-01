class_name Suspects
## Who the player chases: six star levels, the car each one drives, how hard it is to stop, and the police report.
## Every difficulty number of a chase is in LEVELS. rules.gd, which decides when the player has lost, reads its limits from here too.

const LEVELS := [   # 1 star first
	# car, name        the model, and what the report calls it
	# pace, swing      slowest speed it aims for in m/s, and how much faster it gets in its bold moments (the police car tops out at 55)
	# ease             how much it slows down when the player drops behind: high = always gives you another chance
	# flee             how much faster it goes for a moment after you hit it, so you can't stay on its bumper
	# harm, mass       damage it takes when you ram it (1 = normal; power-ups lose half as much to a tough car), and how hard it is to push about
	# every, dodge     seconds between lane changes, and between swerves when you are on its bumper (0 = never)
	# nervous, ram     brakes for no reason; swings into the police car when alongside
	# border           metres to the state line (a mile is 1609)
	# sight            metres ahead at which you start to lose it
	# budget           dollars of public damage before dispatch calls it off: the worse the suspect, the more they put up with
	# pay              coins for the arrest
	{car = "hatch", name = "Rusty hatchback", pace = 36.0, swing = 6.0, ease = 9.0, flee = 2.0, harm = 0.65, mass = 0.85, every = 4.0, dodge = 0.0, nervous = true, ram = false, border = 4828.0, sight = 260.0, budget = 8000, pay = 200},
	{car = "family", name = "Two-tone sedan", pace = 38.5, swing = 6.5, ease = 9.0, flee = 4.0, harm = 0.65, mass = 1.0, every = 3.4, dodge = 2.6, nervous = false, ram = false, border = 4828.0, sight = 250.0, budget = 9000, pay = 250},
	{car = "outlaw", name = "Black pickup", pace = 40.0, swing = 7.0, ease = 8.0, flee = 4.0, harm = 0.6, mass = 1.7, every = 3.0, dodge = 2.0, nervous = false, ram = false, border = 6437.0, sight = 240.0, budget = 10000, pay = 350},
	{car = "suspect", name = "Orange muscle car", pace = 41.5, swing = 7.0, ease = 7.0, flee = 7.0, harm = 0.6, mass = 1.0, every = 2.2, dodge = 1.3, nervous = false, ram = false, border = 6437.0, sight = 230.0, budget = 11000, pay = 500},
	{car = "sport", name = "Yellow sports car", pace = 43.5, swing = 6.5, ease = 5.5, flee = 9.0, harm = 0.5, mass = 0.95, every = 1.7, dodge = 0.9, nervous = false, ram = false, border = 8047.0, sight = 220.0, budget = 12000, pay = 700},
	{car = "armored", name = "Armored supercar", pace = 44.5, swing = 6.0, ease = 5.0, flee = 8.0, harm = 0.46, mass = 2.0, every = 2.0, dodge = 1.3, nervous = false, ram = true, border = 8047.0, sight = 210.0, budget = 14000, pay = 1000}]
const UNLOCK := [0, 1, 3, 6, 10, 15]   # arrests before each star level turns up
const JOKE := 0.05                     # share of chases that are a joke, once the player has made a few arrests

static var recent := []                # reports already heard, oldest first, so they don't repeat soon

static func wanted(stars: int, text := "") -> Dictionary:
	var w: Dictionary = LEVELS[clampi(stars, 1, 6) - 1].duplicate(); w.stars = clampi(stars, 1, 6); w.joke = false
	w.text = text if text != "" else _fresh(REPORTS[w.stars - 1]); return w
static func joke() -> Dictionary: var w := wanted(6, _fresh(JOKES)); w.joke = true; return w
static func pick(arrests: int, any := false) -> Dictionary:
	## The next suspect. New levels arrive as arrests add up, and the newest ones come up most. `any` opens all six at once.
	if (any or arrests >= 3) and randf() < JOKE: return joke()
	var open: int = 6 if any else UNLOCK.filter(func(n): return arrests >= n).size(); var draw := []
	for k in open: for n in (1 if any else 1 + 2 * int(k >= open - 2) + int(k == open - 1)): draw.append(k + 1)
	return wanted(draw.pick_random())
static func asked() -> Dictionary:     # for trying one out: "-- star=5" or "-- joke"; empty when not asked for
	for a in OS.get_cmdline_user_args():
		if a.begins_with("star="): return wanted(int(a.trim_prefix("star=")))
		if a == "joke": return joke()
	return {}
static func _fresh(list: Array) -> String:
	var left := list.filter(func(t): return not t in recent)
	var t: String = left.pick_random() if not left.is_empty() else recent[recent.find_custom(func(r): return r in list)]   # all heard: the one from longest ago
	recent.erase(t); recent.append(t); return t

const REPORTS := [   # what a suspect of each star level is wanted for
	["Suspect drove off without paying for a full tank of gas.",
		"Suspect ran a red light and refused to pull over.",
		"Suspect skipped out on a restaurant bill.",
		"Suspect was caught shoplifting and fled the store.",
		"Suspect is driving with a suspended license.",
		"Suspect spray-painted the front of city hall.",
		"Suspect sideswiped a parked car and kept going."],
	["Suspect snatched a purse outside the mall.",
		"Suspect is driving a car reported stolen this morning.",
		"Suspect broke into a whole row of parked cars.",
		"Suspect burgled a house while the family was on vacation.",
		"Suspect sold fake concert tickets and ran with the cash.",
		"Suspect stole the packages from every porch on the street.",
		"Suspect fled a traffic stop with a trunk full of stolen phones."],
	["Suspect robbed a gas station.",
		"Suspect held up a convenience store at closing time.",
		"Suspect broke into a pharmacy and emptied the shelves.",
		"Suspect crashed through a police checkpoint.",
		"Suspect set fire to an empty warehouse.",
		"Suspect is smuggling stolen goods across the state line.",
		"Suspect hijacked a delivery truck in broad daylight."],
	["Suspect robbed a downtown bank.",
		"Suspect hit a jewelry store and left with the diamonds.",
		"Suspect held up an armored truck.",
		"Suspect attacked an officer and fled the scene.",
		"Suspect runs a car theft ring and is driving the best one.",
		"Suspect has a trunk full of illegal weapons.",
		"Suspect escaped from the courthouse in the middle of the trial."],
	["Suspect is wanted for murder.",
		"Suspect is wanted for kidnapping. The victim is safe.",
		"Suspect broke out of a maximum security prison.",
		"Suspect led a bank crew and got away with a million in cash.",
		"Suspect stole a priceless painting from the national museum.",
		"Suspect is the getaway driver for a major crime family.",
		"Suspect shot their way out of a police raid."],
	["Suspect is the head of the city's biggest crime family.",
		"Suspect is wanted for murders in three states.",
		"Suspect robbed five banks in one day.",
		"Suspect planted a bomb at city hall. It has been disarmed.",
		"Suspect is a hired killer wanted in ten countries.",
		"Suspect stole military weapons from an army base.",
		"Suspect broke a crime boss out of prison."]]
const JOKES := [     # a ridiculous crime that still gets six stars, and the suspect really does drive like it
	"Suspect stole a kid's balloon. The kid is devastated.",
	"Suspect took the last donut at the station. This one is personal.",
	"Suspect put pineapple on the chief's pizza.",
	"Suspect returned a library book eleven years late.",
	"Suspect hit reply all. To the entire department.",
	"Suspect took 12 items through the 10-item checkout.",
	"Suspect told the whole theater how the movie ends.",
	"Suspect petted a police dog without asking. The dog has declined to comment."]
