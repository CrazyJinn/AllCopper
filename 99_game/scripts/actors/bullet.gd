class_name Bullet
extends Area2D
## 一发子弹。from_player 为真是罗兰的，否则是怪物的尖刺。

var from_player := true
var direction := Vector2.RIGHT
var speed := 900.0
var damage := 10.0
var life := 2.0


func _init(dir: Vector2, mine: bool, dmg: float) -> void:
	direction = dir.normalized()
	from_player = mine
	damage = dmg
	speed = float(DB.player.bullet_speed) if mine else 520.0


func _ready() -> void:
	collision_layer = 8 if from_player else 16
	collision_mask = (1 | 4) if from_player else (1 | 2)
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 6.0
	shape.shape = circle
	add_child(shape)
	var rect := UI.deco(Color("f3e9b0") if from_player else Color("c7727a"), Vector2(12, 4) if from_player else Vector2(10, 10))
	rect.position = -rect.size / 2.0
	add_child(rect)
	# 物理回调里不能改物理体，所以等这一帧的物理刷新结束再处理
	body_entered.connect(_on_body, CONNECT_DEFERRED)


func _physics_process(delta: float) -> void:
	position += direction * speed * delta
	life -= delta
	if life <= 0.0:
		queue_free()


func _on_body(body: Node) -> void:
	if body is Enemy:
		if from_player:
			body.take_damage(damage)
			queue_free()
	elif body is Player:
		if not from_player:
			body.take_damage(damage)
			queue_free()
	elif body is Wall:
		queue_free()
