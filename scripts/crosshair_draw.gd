extends Control

# Reactive crosshair — state is fed by ui.gd each frame (see ui._feed_crosshair)
const FX = preload("res://scripts/fx.gd")

var spread_ratio := 0.0   # 0..1 — bloom radius follows weapon spread
var heat_ratio := 0.0     # 0..1 — heat ring fill
var aim_blend := 0.0      # 0..1 — ADS tightens the ticks, reveals corner marks
var locked := false       # raycast is on an enemy
var hit_timer := 0.0      # >0 while a hit marker shows
var crit_timer := 0.0     # >0 while a gold weakspot crit marker shows
var kill_timer := 0.0     # >0 while a kill marker shows
var dmg_angle := -999.0   # radians, front = 0; -999 = no direction blip
var dmg_timer := 0.0
var weapon_type := "repeater" # "repeater" | "spinfusor" | "railgun"

func _process(delta: float) -> void:
	hit_timer = max(0.0, hit_timer - delta)
	crit_timer = max(0.0, crit_timer - delta)
	kill_timer = max(0.0, kill_timer - delta)
	dmg_timer = max(0.0, dmg_timer - delta)
	queue_redraw()

func _draw() -> void:
	var c := Vector2(size.x * 0.5, size.y * 0.5)
	# heat tints the reticle white -> cyan -> amber -> red
	var col := Color(1, 1, 1, 0.92)
	if heat_ratio > 0.001:
		col = col.lerp(FX.heat_color(heat_ratio * 6.0, 6.0), clampf(heat_ratio * 0.9, 0.0, 0.9))
	if locked:
		col = col.lerp(Color(0.35, 1, 0.85, 1.0), 0.75)
	var gap := FX.crosshair_gap(spread_ratio)
	var tick := 7.0 - aim_blend * 2.0
	if weapon_type == "spinfusor":
		# Disc-launcher circular reticle + horizontal lead ticks
		var ring_r: float = clampf(gap + 3.5, 7.5, 16.0)
		draw_arc(c, ring_r, 0.0, TAU, 28, Color(0, 0, 0, 0.5 * col.a), 3.0)
		draw_arc(c, ring_r, 0.0, TAU, 28, col, 1.5)
		var hdirs: Array[Vector2] = [Vector2.LEFT, Vector2.RIGHT]
		for dir in hdirs:
			var a: Vector2 = c + dir * (ring_r + 2.0)
			var b: Vector2 = c + dir * (ring_r + 6.5)
			draw_line(a, b, Color(0, 0, 0, 0.55 * col.a), 3.0)
			draw_line(a, b, col, 1.6)
	elif weapon_type == "railgun":
		# Precision sniper lance ticks + center diamond
		var rgap: float = maxf(3.5, gap * 0.65)
		var rtick: float = 10.0 - aim_blend * 1.5
		var rdirs: Array[Vector2] = [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]
		for dir in rdirs:
			var a: Vector2 = c + dir * rgap
			var b: Vector2 = c + dir * (rgap + rtick)
			draw_line(a, b, Color(0, 0, 0, 0.55 * col.a), 2.8)
			draw_line(a, b, col, 1.4)
		var d: float = 3.5
		var pts: Array[Vector2] = [c + Vector2(0, -d), c + Vector2(d, 0), c + Vector2(0, d), c + Vector2(-d, 0)]
		for i in 4:
			draw_line(pts[i], pts[(i + 1) % 4], col, 1.2)
	else:
		# 4 main ticks with a dark outline so they read on any terrain
		var dirs: Array[Vector2] = [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]
		for dir in dirs:
			var a := c + dir * gap
			var b := c + dir * (gap + tick)
			draw_line(a, b, Color(0, 0, 0, 0.55 * col.a), 3.0)
			draw_line(a, b, col, 1.6)
	# corner diagonals fade in while aiming (ADS)
	if aim_blend > 0.01:
		var d_col := Color(col.r, col.g, col.b, col.a * 0.55 * aim_blend)
		for sx in [-1.0, 1.0]:
			for sy in [-1.0, 1.0]:
				var o := Vector2(sx, sy)
				draw_line(c + o * 7.0, c + o * 5.0, d_col, 1.2)
	# center dot
	draw_circle(c, 1.6 if locked else 1.2, col)
	# heat ring — radial progress, fills clockwise from the top
	if heat_ratio > 0.01:
		draw_arc(c, 13.0, -PI / 2.0, -PI / 2.0 + TAU * clampf(heat_ratio, 0.0, 1.0), 28,
			FX.heat_color(heat_ratio * 6.0, 6.0), 1.6)
	# hit marker — white X ticks snapping outward (gold when crit)
	if hit_timer > 0.0 or crit_timer > 0.0:
		var is_crit := crit_timer > 0.0
		var k := (crit_timer / 0.24) if is_crit else (hit_timer / 0.18)
		var h_col := Color(1.0, 0.88, 0.22, k) if is_crit else Color(1, 1, 1, k)
		var r0 := 4.5 if is_crit else 5.0
		var r1 := r0 + (7.5 if is_crit else 5.0) * k
		for sx in [-1.0, 1.0]:
			for sy in [-1.0, 1.0]:
				var o := Vector2(sx, sy).normalized()
				draw_line(c + o * r0, c + o * r1, Color(0, 0, 0, 0.55 * k), 3.6 if is_crit else 3.2)
				draw_line(c + o * r0, c + o * r1, h_col, 2.2 if is_crit else 1.8)
	# kill marker — bigger red X + expanding ring
	if kill_timer > 0.0:
		var kk := kill_timer / 0.35
		var k_col := Color(1, 0.35, 0.25, kk)
		var r0b := 5.0 + (1.0 - kk) * 6.0
		var r1b := 12.0 + (1.0 - kk) * 10.0
		for sx in [-1.0, 1.0]:
			for sy in [-1.0, 1.0]:
				var o := Vector2(sx, sy).normalized()
				draw_line(c + o * r0b, c + o * r1b, Color(0, 0, 0, 0.5 * kk), 4.4)
				draw_line(c + o * r0b, c + o * r1b, k_col, 2.6)
		draw_arc(c, 15.0 + (1.0 - kk) * 8.0, 0.0, TAU, 32, k_col, 1.6)
	# damage direction blip — red arc on the rim pointing at the attacker
	if dmg_timer > 0.0 and dmg_angle > -900.0:
		var da := clampf(dmg_timer, 0.0, 1.0)
		var ang := -PI / 2.0 + dmg_angle
		draw_arc(c, 15.0, ang - 0.5, ang + 0.5, 16, Color(1, 0.22, 0.22, 0.9 * da), 4.0)
