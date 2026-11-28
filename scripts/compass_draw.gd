extends Control

# Tactical Frontier Compass (0.12.0) — top-center HUD radar tape fed by ui.gd.
# Pure 2D _draw(), headless-safe. Shows cardinals + shrines, gates, enemies, and Overlord boss.

var heading_rad := 0.0      # player yaw in radians (0 = -Z North)
var blips: Array = []       # Array of {rel: float (-PI..PI), col: Color, kind: String, dist: float}
var anim_t := 0.0

const FOV_SPAN := PI * 0.92 # visible compass arc (~165 deg)

const CARDINALS := [
	{"ang": 0.0, "label": "N"},
	{"ang": PI * 0.25, "label": "NE"},
	{"ang": PI * 0.5, "label": "E"},
	{"ang": PI * 0.75, "label": "SE"},
	{"ang": PI, "label": "S"},
	{"ang": -PI * 0.75, "label": "SW"},
	{"ang": -PI * 0.5, "label": "W"},
	{"ang": -PI * 0.25, "label": "NW"},
]

func _process(delta: float) -> void:
	anim_t += delta
	queue_redraw()

func _draw() -> void:
	var w := size.x
	var h := size.y
	if w < 10.0 or h < 10.0:
		return
	var cx := w * 0.5
	var half_span := FOV_SPAN * 0.5
	# Translucent backdrop + cyan top accent line
	draw_rect(Rect2(0, 0, w, h), Color(0.03, 0.05, 0.09, 0.62), true)
	draw_line(Vector2(0, h - 1.0), Vector2(w, h - 1.0), Color(0.18, 0.72, 0.95, 0.45), 1.5)
	# Center heading caret
	draw_line(Vector2(cx, 0.0), Vector2(cx, 7.0), Color(0.4, 1.0, 0.85, 0.95), 2.0)

	var font := ThemeDB.fallback_font
	# Cardinal ticks & labels
	for c in CARDINALS:
		var rel: float = wrapf(float(c["ang"]) - heading_rad, -PI, PI)
		if absf(rel) > half_span:
			continue
		var nx: float = rel / half_span
		var px: float = cx + nx * (w * 0.46)
		var edge_fade: float = clampf(1.0 - pow(absf(nx), 2.6), 0.0, 1.0)
		var lbl: String = str(c["label"])
		var major := lbl.length() == 1
		var col := Color(0.85, 0.95, 1.0, (0.9 if major else 0.52) * edge_fade)
		draw_line(Vector2(px, h - (7.0 if major else 4.0)), Vector2(px, h - 1.0), col, 1.4 if major else 1.0)
		if font:
			var fsz := 11 if major else 9
			var tw := font.get_string_size(lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz).x
			draw_string(font, Vector2(px - tw * 0.5, 16.0), lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz, col)

	# World entity blips
	for b in blips:
		var rel: float = float(b.get("rel", 0.0))
		var kind: String = str(b.get("kind", "enemy"))
		var col: Color = b.get("col", Color(1.0, 0.35, 0.35))
		var clamped_rel: float = clampf(rel, -half_span, half_span)
		var off_edge := absf(rel) > half_span
		if off_edge and kind != "boss":
			continue
		var nx: float = clamped_rel / half_span
		var px: float = cx + nx * (w * 0.46)
		var py: float = h * 0.68
		var alpha: float = 1.0 if kind == "boss" else clampf(1.0 - pow(absf(nx), 3.0), 0.25, 1.0)
		var dc := Color(col.r, col.g, col.b, alpha)
		if kind == "boss":
			var pulse: float = 1.0 + 0.25 * sin(anim_t * 8.0)
			var r := 6.5 * pulse
			var pts := PackedVector2Array([
				Vector2(px, py - r),
				Vector2(px + r, py),
				Vector2(px, py + r),
				Vector2(px - r, py),
			])
			draw_colored_polygon(pts, dc)
			draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]), Color(1, 0.95, 0.6, alpha), 1.6)
		elif kind == "shrine":
			var r := 4.4
			var pts := PackedVector2Array([
				Vector2(px, py - r),
				Vector2(px + r, py),
				Vector2(px, py + r),
				Vector2(px - r, py),
			])
			draw_colored_polygon(pts, dc)
		elif kind == "gate":
			draw_arc(Vector2(px, py), 4.2, 0.0, TAU, 14, dc, 1.8)
		else:
			var r := 3.8
			var pts := PackedVector2Array([
				Vector2(px, py + r),
				Vector2(px - r, py - r * 0.7),
				Vector2(px + r, py - r * 0.7),
			])
			draw_colored_polygon(pts, dc)
