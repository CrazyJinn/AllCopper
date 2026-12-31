class_name Wall
extends StaticBody2D
## 一段墙。子弹与怪都撞它。

var block_size := Vector2.ZERO


func _init(rect: Rect2, color: Color) -> void:
	block_size = rect.size
	position = rect.position
	collision_layer = 1
	collision_mask = 0
	var shape := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = rect.size
	shape.shape = box
	shape.position = rect.size / 2.0
	add_child(shape)
	add_child(UI.deco(color, rect.size))
