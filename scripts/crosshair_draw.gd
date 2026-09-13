extends Control
func _draw():
	var c = Vector2(size.x*0.5, size.y*0.5)
	var col = Color(1,1,1,0.92)
	var col2 = Color(1,1,1,0.35)
	# outer lines
	draw_line(c + Vector2(-10,0), c + Vector2(-3,0), col, 1.5)
	draw_line(c + Vector2(3,0), c + Vector2(10,0), col, 1.5)
	draw_line(c + Vector2(0,-10), c + Vector2(0,-3), col, 1.5)
	draw_line(c + Vector2(0,3), c + Vector2(0,10), col, 1.5)
	# center dot
	draw_circle(c, 1.3, col)
	# diag ticks when aiming
	draw_line(c+Vector2(-6,-6), c+Vector2(-4,-4), col2, 1)
	draw_line(c+Vector2(6,-6), c+Vector2(4,-4), col2, 1)
	draw_line(c+Vector2(-6,6), c+Vector2(-4,4), col2, 1)
	draw_line(c+Vector2(6,6), c+Vector2(4,4), col2, 1)
func _process(_d): queue_redraw()
