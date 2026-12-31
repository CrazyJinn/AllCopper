class_name Player
extends CharacterBody2D
## 罗兰。集市里只走路，关卡里能打。

signal died
signal stats_changed

## 挨打之后红一下的时长。
const HURT_FLASH := 0.15

var armed := false
var battle: Battle = null
var max_hp := 0.0
var hp := 0.0
var shield := 0.0
var absorb := 0.0
var ammo := 0
var reloading := false
var reload_left := 0.0
var fire_left := 0.0
var roll_left := 0.0
var roll_cd := 0.0
var roll_dir := Vector2.ZERO
var grenade_cd := 0.0
var since_hurt := 99.0
var poison_left := 0.0
var invulnerable := false
var alive := true
var _held_on_resume: Array[String] = []
var _block: ColorRect
var _hurt := 0.0
var aim := Vector2.RIGHT
var _facing: Node2D


func _init(in_battle: Battle = null) -> void:
	battle = in_battle
	armed = in_battle != null


func _ready() -> void:
	max_hp = float(Game.max_hp())
	hp = max_hp
	shield = float(DB.player.max_shield)
	absorb = Game.shield_absorb()
	ammo = _mag()
	collision_layer = 2
	collision_mask = 1 | 4
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = float(DB.player.radius)
	shape.shape = circle
	add_child(shape)
	_block = UI.deco(Color("4f8fd6"), Vector2(36, 36))
	add_child(_block)
	if armed:
		_facing = Node2D.new()
		add_child(_facing)
		var gun := UI.deco(Color("dbe7f3"), Vector2(22, 6))
		gun.position = Vector2(16, -3)
		_facing.add_child(gun)


func _physics_process(delta: float) -> void:
	if not alive:
		return
	_tick_timers(delta)
	if roll_left > 0.0:
		velocity = roll_dir * float(DB.player.roll_speed)
	else:
		var dir := Input.get_vector("move_left", "move_right", "move_up", "move_down")
		velocity = dir * float(DB.player.move_speed)
	move_and_slide()
	if armed:
		aim = (get_global_mouse_position() - global_position).normalized()
		if aim == Vector2.ZERO:
			aim = Vector2.RIGHT
		_combat_input()
		_facing.rotation = aim.angle()
	_regen(delta)
	_poison(delta)
	if _hurt > 0.0:
		_hurt = maxf(0.0, _hurt - delta)
		_block.modulate = Color.WHITE.lerp(Color(1.0, 0.35, 0.35), _hurt / HURT_FLASH)
	queue_redraw()
	stats_changed.emit()


func _draw() -> void:
	if shield > 0.0:
		var ratio := shield / float(DB.player.max_shield)
		draw_arc(Vector2.ZERO, 27.0, 0.0, TAU, 40, Color(0.55, 0.85, 1.0, 0.25 + 0.45 * ratio), 3.0)


func _tick_timers(delta: float) -> void:
	fire_left = maxf(0.0, fire_left - delta)
	roll_cd = maxf(0.0, roll_cd - delta)
	grenade_cd = maxf(0.0, grenade_cd - delta)
	since_hurt += delta
	if reloading:
		reload_left -= delta
		if reload_left <= 0.0:
			reloading = false
			ammo = _mag()
	if roll_left > 0.0:
		roll_left -= delta
		if roll_left <= 0.0:
			invulnerable = false


func _combat_input() -> void:
	for action in _held_on_resume.duplicate():
		if not Input.is_action_pressed(action):
			_held_on_resume.erase(action)
	if _usable("roll") and Input.is_action_just_pressed("roll"):
		start_roll()
	if _usable("shoot") and Input.is_action_pressed("shoot") and fire_left <= 0.0 and not reloading:
		shoot()
	if _usable("reload") and Input.is_action_just_pressed("reload"):
		start_reload()
	if _usable("grenade") and Input.is_action_just_pressed("grenade") and grenade_cd <= 0.0:
		grenade_cd = float(DB.player.grenade.cooldown)
		battle.throw_grenade(get_global_mouse_position())


## 暂停或对话结束那一刻就按着的战斗键不算数，要松开一次再用。
## 按空格翻完对话会顺势翻滚，点着鼠标放完独白会顺势开枪，都是这么来的。
func _usable(action: String) -> bool:
	return not _held_on_resume.has(action)


func _notification(what: int) -> void:
	if what == NOTIFICATION_UNPAUSED:
		_held_on_resume.clear()
		for action in ["roll", "shoot", "reload", "grenade"]:
			if Input.is_action_pressed(action):
				_held_on_resume.append(action)


func shoot() -> void:
	if ammo <= 0:
		start_reload()
		return
	ammo -= 1
	fire_left = float(DB.player.fire_interval)
	battle.spawn_bullet(global_position + aim * 26.0, aim, true, float(DB.player.damage))


func start_reload() -> void:
	if reloading or ammo == _mag():
		return
	reloading = true
	reload_left = float(DB.player.reload_time)


## 朝移动方向翻滚；站着不动就朝瞄准方向。期间无敌。
func start_roll() -> void:
	if roll_left > 0.0 or roll_cd > 0.0:
		return
	roll_dir = velocity.normalized() if velocity.length() > 1.0 else aim
	roll_left = float(DB.player.roll_duration)
	roll_cd = roll_left + float(DB.player.roll_cooldown)
	invulnerable = true


## 伤害先按吸收率由护盾承受，其余扣 HP。poison 为真时只上毒，毒穿盾直接扣 HP。
func take_damage(amount: float, poison: bool = false) -> void:
	if not alive or invulnerable:
		return
	if poison:
		poison_left = float(DB.player.poison.duration)
		return
	var to_shield := minf(shield, amount * absorb)
	shield -= to_shield
	hp -= amount - to_shield
	since_hurt = 0.0
	_hurt = HURT_FLASH
	Game.note_hit()
	if hp <= 0.0:
		_die()


func heal(amount: float) -> void:
	hp = minf(max_hp, hp + amount)


func is_hurt_by_poison() -> bool:
	return poison_left > 0.0


func _regen(delta: float) -> void:
	if since_hurt >= float(DB.player.shield_regen_delay) and shield < float(DB.player.max_shield):
		shield = minf(float(DB.player.max_shield), shield + float(DB.player.shield_regen) * delta)


func _poison(delta: float) -> void:
	if poison_left <= 0.0:
		return
	poison_left -= delta
	hp -= float(DB.player.poison.dps) * delta
	if hp <= 0.0:
		_die()


func _die() -> void:
	hp = 0.0
	alive = false
	invulnerable = false
	died.emit()


func _mag() -> int:
	return int(DB.player.mag_size)
