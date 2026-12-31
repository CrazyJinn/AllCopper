class_name Door
extends Wall
## 门。关着时挡路；开了以后不挡，罗兰走进门洞就算过了这道门。

signal passed(target: String, direction: String)

var target := ""
var direction := ""
var opened := false


func _init(rect: Rect2, target_room: String, dir: String) -> void:
	super(rect, Color("b5484d"))
	target = target_room
	direction = dir


func open() -> void:
	if opened:
		return
	opened = true
	for child in get_children():
		if child is CollisionShape2D:
			child.queue_free()
		elif child is ColorRect:
			child.color = Color("6fbf73")
	var area := Area2D.new()
	area.collision_layer = 0
	area.collision_mask = 2
	var shape := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = block_size
	shape.shape = box
	shape.position = block_size / 2.0
	area.add_child(shape)
	add_child(area)
	# 过门要盖下一间房的墙，得等物理刷新结束
	area.body_entered.connect(_on_body, CONNECT_DEFERRED)


func _on_body(body: Node) -> void:
	if body is Player:
		passed.emit(target, direction)
