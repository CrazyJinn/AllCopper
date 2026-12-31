class_name Flash
extends Node2D
## 一个亮一下就消失的圈。手雷落点用。

var radius := 150.0
var life := 0.35


func _init(flash_radius: float) -> void:
	radius = flash_radius


func _process(delta: float) -> void:
	life -= delta
	if life <= 0.0:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var t := life / 0.35
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 48, Color(0.93, 0.91, 0.69, t), 5.0)
	draw_circle(Vector2.ZERO, radius * (1.0 - t) * 0.6, Color(0.93, 0.91, 0.69, t * 0.5))
