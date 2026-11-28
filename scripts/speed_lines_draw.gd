extends Control

# Radial speed lines around the screen perimeter (0.9.0) — fed by ui.gd each frame.
# Pure 2D _draw(), zero 3D overhead, headless-safe.

var intensity := 0.0        # 0..1 — fades in above ~20 m/s
var is_skiing := false
var is_jetting := false
var phase := 0.0

const LINE_COUNT := 28

func _process(delta: float) -> void:
	phase += delta * (14.0 + intensity * 18.0)
	if intensity > 0.01:
		queue_redraw()
	elif is_visible_in_tree():
		queue_redraw()

func _draw() -> void:
	if intensity <= 0.01:
		return
	var c := size * 0.5
	var max_r := c.length()
	if max_r < 1.0:
		return
	var tint := Color(0.45, 0.95, 1.0)
	if is_jetting:
		tint = Color(0.35, 0.82, 1.0)
	elif is_skiing:
		tint = Color(0.55, 1.0, 0.85)
	for i in LINE_COUNT:
		var fi := float(i)
		var base_ang := (fi / float(LINE_COUNT)) * TAU
		var jitter := sin(fi * 17.3 + floor(phase * 0.5) * 3.1) * 0.045
		var ang := base_ang + jitter
		var pulse := 0.55 + 0.45 * sin(phase + fi * 2.37)
		var alpha := intensity * (0.14 + 0.24 * pulse)
		if alpha <= 0.01:
			continue
		var dir := Vector2(cos(ang), sin(ang))
		var inner_frac := lerpf(0.76, 0.56, intensity) + 0.06 * sin(fi * 9.1 + phase * 0.7)
		var p0 := c + dir * (max_r * inner_frac)
		var p1 := c + dir * (max_r * 1.04)
		var width := lerpf(1.0, 2.4, intensity * pulse)
		draw_line(p0, p1, Color(tint.r, tint.g, tint.b, alpha), width)
