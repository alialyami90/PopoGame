class_name Slide extends RefCounted
## A car that has lost its grip, worked out from the forces on its front and rear tyres.
## Used for the suspect after a PIT. `beaten` decides how it ends: a beaten driver locks the brakes and the car
## spins until it stops; otherwise the driver steers into the slide, swings back once and regains control.
## Yaw is positive to the right, like everywhere else in road coordinates.

const FRONT := 1.5; const REAR := 1.32         # axles, metres from the centre of mass
const INERTIA := 2.1                           # yaw inertia divided by mass
const GRIP := 10.3                             # the most the tyres can push, m/s2
const PUSH := 0.3                              # seconds the police car leans on the rear corner
const LEFT := -6.85; const RIGHT := 8.62       # barrier faces

var beaten := false; var side := 1.0           # side = which way the tail is pushed
var t := 0.0; var turn := 0.0; var steer := 0.0
var skid := [0.0, 0.0]                         # how hard the front and rear tyres are scrubbing, 0 to 1
var ax := 0.0; var ay := 0.0                   # felt by the body, forwards and to the right
var wall := 0.0                                # speed of a barrier hit during the last step, 0 if none
var done := false

static func grip_at(x: float) -> float: return sin(1.12 * atan(1.6 * x))  # builds up fast, then lets go a little

func step(c: Car, dt: float):
	wall = 0.0; var n := maxi(1, ceili(dt * 240.0 - 0.01)); var h := dt / n
	for k in n: _step(c, h)
	t += dt; c.steer = clampf(steer / 0.45, -1.3, 1.3)
	if beaten: done = Vector2(c.v, c.vx).length() < 0.7 and t > 1.0
	else: done = t > 1.2 and (absf(c.yaw) < 0.05 and absf(turn) < 0.15) or t > 5.0
	if done: turn = 0.0; if beaten: c.v = 0.0; c.vx = 0.0

func _step(c: Car, h: float):
	t += 0.0; var cy := cos(c.yaw); var sy := sin(c.yaw); var fwd := c.v * cy + c.vx * sy; var lat := -c.v * sy + c.vx * cy
	var brake := clampf((t - 0.35) / 0.3, 0, 1) * 0.75 if beaten else 0.0; var f := 0.0; var r := 0.0; var twist := 0.0
	for a in 2:
		var arm := FRONT if a == 0 else -REAR; var share := (REAR if a == 0 else FRONT) / (FRONT + REAR); var st := steer if a == 0 else 0.0
		var side_v := lat + arm * turn; var roll_v := fwd * cos(st) + side_v * sin(st); var slip_v := -fwd * sin(st) + side_v * cos(st)
		var angle := atan2(slip_v, absf(roll_v) + 0.5); var p := Vector2(-brake * clampf(roll_v / 1.5, -1, 1), -grip_at(angle / 0.13)).limit_length(1.0)   # one tyre has one amount of grip for both
		skid[a] = maxf(smoothstep(0.10, 0.30, absf(angle)), brake) * clampf(Vector2(fwd, side_v).length() / 6.0, 0, 1)
		p = p.rotated(st) * GRIP * share; f += p.x; r += p.y; twist += arm * p.y
	ax = f; ay = r
	var fs := f * cy - r * sy; var fx := f * sy + r * cy
	if t < PUSH: var push := (19.0 if beaten else 13.0) * side; fx += push; turn -= push * REAR / INERTIA * h
	if not beaten: fs -= 7.0 * absf(sy)                                     # off the throttle while it is sideways
	var calm := 0.7 if beaten else 0.7 + 3.0 * smoothstep(0.8, 1.2, absf(c.yaw)) + 2.0 * smoothstep(2.2, 3.5, t)
	turn += (twist / INERTIA - calm * turn) * h
	if not beaten: turn -= c.yaw * 9.0 * smoothstep(0.8, 1.2, absf(c.yaw)) * h   # never goes all the way round
	c.v = maxf(0.0, c.v + fs * h); c.vx += fx * h; c.yaw += turn * h; c.x += c.vx * h; c.s += c.v * h
	var want := 0.0
	if beaten: want = 0.35 * side if t > 0.3 else 0.0
	elif t > 0.28: want = clampf(-1.3 * (c.yaw - atan2(c.vx, maxf(c.v, 1.0))) - 0.03 * c.vx - 0.02 * c.x, -0.75, 0.75)   # points the front wheels where the car is going
	steer = move_toward(steer, want, 4.5 * h)
	var reach := absf(sin(c.yaw)) * c.half + absf(cos(c.yaw)) * 1.0; var out := 0.0
	if c.x < LEFT + reach: out = LEFT + reach - c.x
	elif c.x > RIGHT - reach: out = RIGHT - reach - c.x
	if out != 0.0:
		c.x += out
		if c.vx * out < 0:
			var hit := absf(c.vx); wall = maxf(wall, hit); c.vx *= -0.3; c.v = maxf(0.0, c.v - hit * 0.5)
			var end := signf(sin(c.yaw)) * signf(-out)                       # which end touched: 1 the nose, -1 the tail
			turn += signf(out) * end * minf(hit * 0.22, 1.2)
