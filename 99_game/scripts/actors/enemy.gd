class_name Enemy
extends CharacterBody2D
## 一只怪。行为由 enemies.json 里的标志拼出来：poison、charge、shoot、dive、berserk、summon。

signal defeated(enemy: Enemy)

const ABSORB := 0.3
const CONTACT_COOLDOWN := 0.6
const FLASH_TIME := 0.12
## 冲刺的速度与时长，按冲刺的类型取。
const RUSH := {"charge": [420.0, 0.45], "dive": [520.0, 0.55]}

var def: Dictionary
var battle: Battle
var player: Player
var hp := 0.0
var shield := 0.0
var attack := 0.0
var speed := 0.0
var attack_cd := 0.5
var contact_cd := 0.0
var state := "chase"
var state_left := 0.0
var rush_dir := Vector2.ZERO
var berserk := false
var summoned := false
var alive := true
var _block: Node2D
var _body: ColorRect
var _flash := 0.0


func _init(enemy_id: String, in_battle: Battle, target: Player) -> void:
	def = DB.enemies[enemy_id]
	battle = in_battle
	player = target
	hp = float(def.hp)
	shield = float(def.shield)
	attack = float(def.attack)
	speed = float(def.speed)


func _ready() -> void:
	collision_layer = 4
	collision_mask = 1 | 2 | 4
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = float(def.size) * 0.8
	shape.shape = circle
	add_child(shape)
	var side := float(def.size) * 2.0
	_block = UI.block(Color(def.color), Vector2(side, side), def.name)
	add_child(_block)
	_body = _block.get_child(0)


func _physics_process(delta: float) -> void:
	if not alive or not player.alive:
		return
	attack_cd -= delta
	contact_cd -= delta
	state_left -= delta
	var to_player := player.global_position - global_position
	var dist := to_player.length()
	match state:
		"chase":
			velocity = to_player.normalized() * speed
			_decide(dist, to_player)
		"windup":
			velocity = Vector2.ZERO
			if state_left <= 0.0:
				_begin("rush")
		"rush":
			velocity = rush_dir * float(RUSH[_rush_kind()][0])
			if state_left <= 0.0:
				_begin("recover")
		"recover":
			velocity = Vector2.ZERO
			if state_left <= 0.0:
				state = "chase"
	move_and_slide()
	_touch(dist)
	if _flash > 0.0:
		_flash = maxf(0.0, _flash - delta)
		_block.modulate = Color.WHITE.lerp(Color(2.5, 2.5, 2.5), _flash / FLASH_TIME)
	queue_redraw()


## 离得近就打一口；野猪拉开距离后蓄力冲撞，更远射尖刺；骨翼鸦盘旋一阵再俯冲。
## 冲撞与俯冲都先蓄力站住，把要冲的方向亮出来。
func _decide(dist: float, to_player: Vector2) -> void:
	if attack_cd > 0.0:
		return
	if dist <= float(def.attack_range):
		player.take_damage(attack, def.get("poison", false))
		attack_cd = float(def.attack_cooldown)
	elif (def.has("charge") and dist > 200.0 and dist < 640.0) or (def.has("dive") and dist > 160.0):
		rush_dir = to_player.normalized()
		_begin("windup")
	elif def.has("shoot") and dist > 240.0:
		battle.spawn_bullet(global_position, to_player.normalized(), false, attack)
		attack_cd = float(def.attack_cooldown)


func _begin(next: String) -> void:
	state = next
	state_left = float(RUSH[_rush_kind()][1]) if next == "rush" else {"windup": 0.6, "recover": 0.5}[next]
	attack_cd = float(def.attack_cooldown)


func _rush_kind() -> String:
	return "charge" if def.has("charge") else "dive"


## 冲刺途中身体撞上罗兰才算碰撞伤害，冲撞那一下更重。
## 平时贴着不算：每只怪的攻击距离都比身体接触远，贴着本来就会按它自己的冷却挨一口，再算一层伤害就翻倍了。
func _touch(dist: float) -> void:
	if state != "rush" or contact_cd > 0.0 or dist > float(def.size) + float(DB.player.radius) + 4.0:
		return
	contact_cd = CONTACT_COOLDOWN
	if def.has("charge"):
		player.take_damage(float(def.get("charge_attack", attack)))
	else:
		player.take_damage(attack)


## 狂暴：更快更疼，身子也涨红，让玩家看得出它变了。
## 红加在色块自己身上，不碰外层节点的 modulate，那是挨打时闪白用的。
func _check_berserk() -> void:
	if not berserk and def.get("berserk", false) and hp < float(def.hp) * 0.25:
		berserk = true
		speed *= 1.5
		attack *= 1.3
		_body.self_modulate = Color(1.0, 0.55, 0.55)


func _check_summon() -> void:
	var summon: Variant = def.get("summon")
	if summon == null or summoned or hp > float(def.hp) * float(summon.at):
		return
	summoned = true
	battle.summon(summon.type, int(summon.count), global_position)


## 与罗兰受一样的伤：先按吸收率扣护盾，其余扣 HP。
func take_damage(amount: float) -> void:
	if not alive:
		return
	var to_shield := minf(shield, amount * ABSORB)
	shield -= to_shield
	hp -= amount - to_shield
	_flash = FLASH_TIME
	_check_berserk()
	_check_summon()
	if hp <= 0.0:
		alive = false
		defeated.emit(self)


## 碎盾伤害：只扣护盾，护盾空了也不伤 HP。
func take_shield_damage(amount: float) -> void:
	if alive:
		shield = maxf(0.0, shield - amount)


func _draw() -> void:
	var half := float(def.size)
	if state == "windup":
		# 亮出这一下要冲多远，一闪一闪的
		var rush: Array = RUSH[_rush_kind()]
		var reach := float(rush[0]) * float(rush[1])
		var blink := 0.14 + 0.14 * absf(sin(state_left * PI / 0.1))
		var warn := Rect2(half, -half, reach, half * 2.0)
		draw_set_transform(Vector2.ZERO, rush_dir.angle(), Vector2.ONE)
		draw_rect(warn, Color(1.0, 0.55, 0.3, blink))
		draw_rect(warn, Color(1.0, 0.65, 0.45, blink + 0.25), false, 2.0)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var ratio := clampf(hp / float(def.hp), 0.0, 1.0)
	draw_rect(Rect2(-half, -half - 14.0, half * 2.0, 6.0), Color(0, 0, 0, 0.6))
	draw_rect(Rect2(-half, -half - 14.0, half * 2.0 * ratio, 6.0), Color(0.86, 0.34, 0.36))
	if shield > 0.0:
		draw_arc(Vector2.ZERO, half + 8.0, 0.0, TAU, 32, Color(0.55, 0.85, 1.0, 0.6), 3.0)
