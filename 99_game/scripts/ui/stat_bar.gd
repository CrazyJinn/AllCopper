class_name StatBar
extends Control
## 一条色块量的条。

var value := 1.0:
	set(v):
		value = v
		queue_redraw()
var max_value := 1.0:
	set(v):
		max_value = v
		queue_redraw()
var color := Color.GREEN


func _init(bar_size: Vector2 = Vector2(280, 20), bar_color: Color = Color.GREEN) -> void:
	custom_minimum_size = bar_size
	size = bar_size
	color = bar_color


func set_value(v: float, m: float) -> void:
	max_value = m
	value = v


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.55))
	var ratio := clampf(value / max_value, 0.0, 1.0) if max_value > 0.0 else 0.0
	draw_rect(Rect2(Vector2.ZERO, Vector2(size.x * ratio, size.y)), color)
	draw_rect(Rect2(Vector2.ZERO, size), Color(1, 1, 1, 0.25), false, 1.0)
