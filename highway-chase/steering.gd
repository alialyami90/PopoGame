class_name Steering extends RefCounted
## How the police car answers the wheel. Two modes, chosen in the settings:
##   free      the car goes where it points. Nothing follows the road for you, so every bend has to be steered.
##   assisted  the car keeps to the road by itself and steering only moves it across the lanes.
## The feel of free steering is set by the numbers below. Change them here; nothing else depends on them.

const LOCK := 20.0        # how hard the car turns at full lock, sideways m/s2. The sharpest bend needs 9 at 45 m/s (100 mph), 14 at top speed
const SLOW_TURN := 1.0    # the fastest it ever turns, radians a second. Only matters below 20 m/s
const ANSWER := 7.0       # how quickly the nose follows the wheel. Lower feels heavier
const BACK := 2.0         # how much faster the nose comes round when it is steered back towards the road's direction, for quick changes of direction
const GRIP := 8.0         # how quickly the car's path follows its nose. Lower slides more
const STRAIGHTEN := 1.2   # how strongly the tyres pull the nose back to the path after a slide or a knock
const SLIDE_TURN := 1.7   # handbrake: how much faster the nose comes round
const SLIDE_GRIP := 1.5   # handbrake: GRIP while it is held
const SCRAPE := 18.0      # speed lost per second while rubbing along a barrier, m/s2, so leaning on it is no way round a bend
const SCRAPE_TO := 24.0   # and the speed below which a barrier stops slowing the car
const FOLLOW := 0.0       # share of each bend the car takes by itself. 0 = none, 1 = on rails
const KEYS := 0.9         # share of full lock that the arrow keys give, as they can't be pressed halfway
const KEY_PACE := 10.0     # how fast the keys wind the wheel on and off, full locks a second
const CAMERA := 0.85      # how far the camera turns with the car instead of with the road
const WIDEST := 1.1       # the furthest the nose can point away from the road, radians

var turn := 0.0           # how fast the nose is turning, radians a second
var rub := 0.0            # seconds since the last touch of a barrier still count as rubbing

static func most(v: float) -> float: return minf(LOCK / maxf(v, 1.0), SLOW_TURN) * clampf(v / 8.0, 0, 1) * Settings.sense()   # turning speed at full lock

## Turns the car for one step. g is main.gd; it holds the steering input and `phi`, the way the car travels.
func step(g, dt: float, hand: bool):
	g.audio.bend = 0.0 if Settings.assisted else g.road.curvature(g.me.s) * g.me.v
	if Settings.assisted: turn = 0.0; _assisted(g, dt, hand)
	else: _free(g, dt, hand)

func _free(g, dt: float, hand: bool):
	var me: Car = g.me
	var back := 1.0 + (BACK - 1.0) * clampf(-signf(g.input_steer) * me.yaw / 0.12, 0, 1)
	turn = lerpf(turn, g.input_steer * most(me.v) * (SLIDE_TURN if hand else 1.0) * back, 1 - exp(-ANSWER * back * dt))
	rub = 0.3 if g.audio.scraping else rub - dt
	if rub > 0 and me.v > SCRAPE_TO: me.v = maxf(SCRAPE_TO, me.v - SCRAPE * dt)
	# headings are measured from the road, so a road that bends away turns them the other way
	var bend: float = g.road.curvature(me.s) * me.v * cos(g.phi) * (1.0 - FOLLOW)
	me.yaw += (turn - bend - (me.yaw - g.phi) * (0.0 if hand else STRAIGHTEN)) * dt
	g.phi = lerpf(g.phi - bend * dt, me.yaw, 1 - exp(-(SLIDE_GRIP if hand else GRIP) * dt))

func _assisted(g, dt: float, hand: bool):
	# heading swings first, the heavy car's path follows: that lag is the slide
	var me: Car = g.me; var k: float = g.road.curvature(me.s); var out := -k * me.v * 0.22; var auth := clampf(me.v / 12, 0, 1) * (0.62 - 0.0055 * me.v) * Settings.sense()
	me.yaw += (g.input_steer * auth * (2.0 if hand else 1.0) * 1.5 + out - me.yaw * (2.4 if not hand else 0.7)) * dt
	g.phi = lerpf(g.phi, me.yaw, 1 - exp(-(5.2 if not hand else 1.5) * dt)) + out * dt * 0.5

static func limit() -> float: return 0.75 if Settings.assisted else WIDEST

## For the autopilot: the steering that takes the car to x = tx and keeps it there.
static func aim(g, tx: float) -> float:
	if Settings.assisted: return clampf((tx - g.me.x) * 0.16 - g.phi * 3.2, -1, 1)
	var v: float = maxf(g.me.v, 8.0); var go := clampf((tx - g.me.x) * 1.5 / v, -0.25, 0.25)
	return clampf((g.road.curvature(g.me.s + v * 0.15) * v + (go - g.me.yaw) * 3.5) / maxf(most(v), 0.05), -1, 1)

## Where the camera looks, as a heading from the road. In a slide it leans towards the path, so the tail is seen swinging out.
static func view(me: Car, phi: float) -> float: return me.yaw * 0.42 if Settings.assisted else lerpf(phi, me.yaw, 0.4) * CAMERA
