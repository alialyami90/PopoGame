class_name Rules extends RefCounted
## The four ways to lose a chase: the police car is wrecked, the suspect gets out of sight, the suspect crosses the
## state line, or the public damage costs too much. The limits for each star level are in suspects.gd.
## main.gd reports what happens (hit, rammed, scrape) and calls tick() every frame. Nothing counts until start().

const COUNT := 6.0         # seconds to get back within sight before the suspect is gone
const GONE := 400.0        # metres ahead at which it is gone at once
const WRECK := {car = 0.030, hard = 0.008, suspect = 0.005, ram = 0.09, wall = 0.008, scrape = 0.012}   # share of the police car's health each thing costs; hard and wall are per m/s, scrape per second
const BILL := {car = 400.0, hard = 110.0, wall = 60.0}        # dollars; hard and wall are per m/s
const MILE := 1609.34

var g; var on := false
var health := 1.0; var bill := 0.0; var left := 0.0           # left = metres the suspect still has to the state line
var line := 1e9                                               # where the state line is
var out_t := 0.0                                              # seconds out of sight
var over := ""; var over_t := 0.0                             # why the chase was lost: wrecked, away, border or bill
var ached := 0.0; var billed := 0.0                           # fade after a loss of health or a new cost, for the display
var _said := {}

func _init(game): g = game
func start(): on = true; health = 1.0; bill = 0.0; out_t = 0.0; over = ""; over_t = 0.0; _said = {}; line = Border.clear_spot(g.me.s + g.wanted.border); g.border.lay(line); left = line - g.sus.s

func hit(hard: float):     # the police car ran into traffic
	_hurt(WRECK.car + hard * WRECK.hard); _charge(BILL.car + hard * BILL.hard)
func blow(f: float): _hurt(f * WRECK.suspect)                 # hitting the suspect costs a little too
func rammed(): _hurt(WRECK.ram)
func wall(imp: float): _hurt(imp * WRECK.wall); _charge(imp * BILL.wall)
func scrape(dt: float): _hurt(WRECK.scrape * dt)
func _live() -> bool: return on and over == "" and not g.busted and not g.power.wrecked
func _hurt(d: float):
	if not _live(): return
	health = maxf(0.0, health - d); ached = 1.0; g.me.mat.set_shader_parameter("hurt", (1.0 - health) * 0.8)
	if health <= 0.0: lose("wrecked")
	elif health < 0.3: _once("weak", "YOUR CAR IS FAILING")
func _charge(d: float):
	if not _live(): return
	bill += roundf(d / 10.0) * 10.0; billed = 1.0
	if bill >= g.wanted.budget: lose("bill")
	elif bill > g.wanted.budget * 0.7: _once("bill", "TOO MUCH DAMAGE")
func _once(id: String, t: String): if not _said.has(id): _said[id] = true; g._say(t, 2.2)

func tick(dt: float):
	ached = maxf(0.0, ached - dt * 1.5); billed = maxf(0.0, billed - dt * 1.2)
	if on and health < 0.4 and randf() < dt * lerpf(26.0, 6.0, health / 0.4): g.gfx.puff(g.me, Vector3(randf_range(-0.4, 0.4), 0.95, -1.7), Color(0.28, 0.27, 0.26, 0.5), 1.4, 1.2, 0.62, 1.8)   # steam and smoke from the bonnet
	if over != "": over_t += dt; return
	if not _live(): out_t = 0.0; return
	var gap: float = g.sus.s - g.me.s; left = line - g.sus.s
	out_t = out_t + dt if gap > g.wanted.sight else maxf(0.0, out_t - dt * 3.0)
	if out_t >= COUNT or gap > GONE: lose("away")
	elif left <= 0.0: lose("border")
	elif left < MILE / 4: _once("quarter", "1/4 MILE TO THE STATE LINE")
	elif left < MILE: _once("mile", "1 MILE TO THE STATE LINE")

func lose(why: String):
	over = why; over_t = 0.0; g._say({wrecked = "YOUR CAR IS WRECKED", away = "YOU LOST THE SUSPECT", border = "THEY CROSSED THE STATE LINE", bill = "DISPATCH CALLED IT OFF"}[why], 4.0)
func pace(acc: float) -> float:   # a lost chase: a wreck rolls to a stop, otherwise the siren goes off duty and the car eases down
	if over == "": return acc
	return minf(acc, -7.0 if over == "wrecked" else -4.0)
func losing() -> float: return 0.0 if over != "" else clampf(out_t / COUNT, 0, 1)   # how close the suspect is to getting away, for the display
