class_name Contact
## How cars touch. Every car is a box of its true size, turned the way the car is turned, seen from above in road
## coordinates: Vector2(metres across, metres along). Mirrors are left out, so they can brush past.

const BOUNCE := 0.22      # how much of the closing speed comes back
const RUB := 0.25         # grip between two bodies sliding along each other

static func angle(c: Car) -> float: return c.yaw + c.wobble
static func nose(c: Car) -> Vector2: var a := angle(c); return Vector2(sin(a), cos(a))   # which way the car points
static func flank(c: Car) -> Vector2: var a := angle(c); return Vector2(cos(a), -sin(a))  # its right-hand side
static func reach(c: Car, n: Vector2) -> float:  # how far the box sticks out from its middle in direction n
	return absf(n.dot(nose(c))) * c.box.y + absf(n.dot(flank(c))) * c.box.x
static func corners(c: Car) -> Array[Vector2]:
	var m := Vector2(c.x, c.s); var f := nose(c) * c.box.y; var r := flank(c) * c.box.x; return [m + f + r, m + f - r, m - f - r, m - f + r]

static func touch(a: Car, b: Car) -> Dictionary:
	## {} when apart. Otherwise depth = how far the boxes overlap, n = direction from a to b, at = where they meet.
	var gap := Vector2(b.x - a.x, b.s - a.s)
	if absf(gap.y) > 8.0 or absf(gap.x) > 8.0: return {}
	var depth := 1e9; var n := Vector2.ZERO
	for ax in [nose(a), flank(a), nose(b), flank(b)]:
		var d: float = reach(a, ax) + reach(b, ax) - absf(gap.dot(ax))
		if d <= 0.0: return {}
		if d < depth - 0.001: depth = d; n = ax if gap.dot(ax) >= 0 else -ax
	# the meeting point is the middle of the corners that are inside, or just about inside, the other box
	var at := Vector2.ZERO; var k := 0
	for p in [[a, b], [b, a]]:
		for c in corners(p[0]):
			var q: Vector2 = c - Vector2(p[1].x, p[1].s)
			if absf(q.dot(nose(p[1]))) < p[1].box.y + 0.08 and absf(q.dot(flank(p[1]))) < p[1].box.x + 0.08: at += c; k += 1
	return {depth = depth, n = n, at = at / k if k else (Vector2(a.x, a.s) + Vector2(b.x, b.s)) * 0.5}

static func part(a: Car, b: Car, hit: Dictionary):  # moves both cars, the lighter one further, until they only just touch
	var w := b.mass / (a.mass + b.mass); var push: Vector2 = hit.n * (hit.depth + 0.01)
	a.x -= push.x * w; a.s -= push.y * w; b.x += push.x * (1.0 - w); b.s += push.y * (1.0 - w)
	var into := wall(a) + wall(b); a.x -= into; b.x -= into  # a car against a barrier cannot give way, so the other one does

static func knock(a: Car, b: Car, hit: Dictionary, va: Vector2, vb: Vector2) -> Dictionary:
	## Velocities after the hit, how fast they were closing, and how hard each car is turned (radians a second).
	var n: Vector2 = hit.n; var rel := vb - va; var closing := -rel.dot(n)
	if closing <= 0.0: return {closing = 0.0, va = va, vb = vb, ta = 0.0, tb = 0.0}
	var j := (1.0 + BOUNCE) * closing / (1.0 / a.mass + 1.0 / b.mass); var t := Vector2(-n.y, n.x); var slide := rel.dot(t)
	var f := clampf(-slide / (1.0 / a.mass + 1.0 / b.mass) * 0.3, -j * RUB, j * RUB); var push := n * j + t * f
	return {closing = closing, va = va - push / a.mass, vb = vb + push / b.mass, ta = _turn(a, hit.at, -push), tb = _turn(b, hit.at, push)}
static func _turn(c: Car, at: Vector2, push: Vector2) -> float:
	var arm := at - Vector2(c.x, c.s); return (arm.y * push.x - arm.x * push.y) / (c.mass * (c.box.x * c.box.x + c.box.y * c.box.y) / 3.0)

static func wall(c: Car) -> float:
	## How far the car is into a barrier: negative on the left, positive on the right, 0 when clear.
	if c.loose: return 0.0  # slide.gd keeps it inside the barriers
	var r := reach(c, Vector2.RIGHT)
	return minf(c.x - r - Highway.WALL_L, 0.0) + maxf(c.x + r - Highway.WALL_R, 0.0)
