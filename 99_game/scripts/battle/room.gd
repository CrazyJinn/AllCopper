class_name Room
extends Node2D
## 一个单屏房间：地板、墙、门、怪、宝箱。清场后开门。

signal cleared
signal exit_taken(to: String, dir: String)

const WALL := 40.0
const DOOR := 140.0

var def: Dictionary
var battle: Battle
var room_size := Vector2.ZERO
var enemies: Array[Enemy] = []
var is_cleared := false
var _doors: Array[Door] = []


func _init(room_def: Dictionary, in_battle: Battle) -> void:
	def = room_def
	battle = in_battle


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	room_size = Vector2(DB.stage.room_size[0], DB.stage.room_size[1])
	add_child(UI.deco(Color("2b2a33"), room_size))
	_build_walls()
	if def.get("chest", false):
		var chest := Pickup.new("chest", "", 1, battle)
		chest.position = room_size * Vector2(0.5, 0.42)
		add_child(chest)
	var i := 0
	for id in _roster():
		_add_enemy(id, _spawn_point(i))
		i += 1
	if enemies.is_empty():
		_set_cleared()


## 这一局的刷怪名单。首通局照表；刷取局的普通房随机抽两种、四到六只。
func _roster() -> Array:
	if Game.raid.first or def.kind != "normal":
		return def.first
	var plan: Dictionary = DB.stage.farm_normal
	var kinds: Array = plan.pool.duplicate()
	kinds.shuffle()
	var chosen: Array = kinds.slice(0, int(plan.kinds))
	var out := []
	for n in randi_range(int(plan.count[0]), int(plan.count[1])):
		out.append(chosen.pick_random())
	return out


func _spawn_point(i: int) -> Vector2:
	var col := i % 3
	var row := int(i / 3.0)
	return Vector2(room_size.x * 0.62 + col * 170.0, room_size.y * 0.5 + (row - 0.5) * 260.0)


func _add_enemy(id: String, at: Vector2) -> void:
	var e := Enemy.new(id, battle, battle.player)
	e.position = at
	e.defeated.connect(_on_enemy_defeated)
	add_child(e)
	enemies.append(e)


func _on_enemy_defeated(e: Enemy) -> void:
	battle.on_enemy_defeated(e)
	enemies.erase(e)
	if enemies.is_empty() and not is_cleared:
		_set_cleared()


## 房间里的头目，没有就返回空。
func boss() -> Enemy:
	for e in enemies:
		if e.def.role == "boss":
			return e
	return null


## 从 via 这个方向的门走进来时，罗兰站在哪。
func spawn_point(via: String) -> Vector2:
	if via == "up":
		return Vector2(room_size.x / 2.0, room_size.y - WALL - 70.0)
	return Vector2(WALL + 70.0, room_size.y / 2.0)


func pickups() -> Array[Pickup]:
	var out: Array[Pickup] = []
	for child in get_children():
		if child is Pickup and not child.is_queued_for_deletion():
			out.append(child)
	return out


func _set_cleared() -> void:
	is_cleared = true
	for door in _doors:
		if door.get_meta("require", "") == "no_hit" and not Game.raid.no_hit:
			continue
		door.open()
	cleared.emit()


func _exit(dir: String) -> Dictionary:
	for e in def.exits:
		if e.dir == dir:
			return e
	return {}


func _build_walls() -> void:
	var w := room_size.x
	var h := room_size.y
	var half := DOOR / 2.0
	var color := Color("55535f")
	# 上、下
	for side in [["up", 0.0], ["down", h - WALL]]:
		var y: float = side[1]
		if _exit(side[0]).is_empty():
			_wall(Rect2(0, y, w, WALL), color)
		else:
			_wall(Rect2(0, y, w / 2.0 - half, WALL), color)
			_wall(Rect2(w / 2.0 + half, y, w / 2.0 - half, WALL), color)
	# 左、右
	for side in [["left", 0.0], ["right", w - WALL]]:
		var x: float = side[1]
		if _exit(side[0]).is_empty():
			_wall(Rect2(x, WALL, WALL, h - WALL * 2.0), color)
		else:
			_wall(Rect2(x, WALL, WALL, h / 2.0 - half - WALL), color)
			_wall(Rect2(x, h / 2.0 + half, WALL, h - WALL - (h / 2.0 + half)), color)
	for e in def.exits:
		var rect := _door_rect(e.dir)
		var door := Door.new(rect, e.to, e.dir)
		door.set_meta("require", e.get("require", ""))
		door.passed.connect(func(to: String, dir: String) -> void: exit_taken.emit(to, dir))
		add_child(door)
		_doors.append(door)
		_label_door(door, e)


func _door_rect(dir: String) -> Rect2:
	var w := room_size.x
	var h := room_size.y
	var half := DOOR / 2.0
	match dir:
		"up":
			return Rect2(w / 2.0 - half, 0, DOOR, WALL)
		"down":
			return Rect2(w / 2.0 - half, h - WALL, DOOR, WALL)
		"left":
			return Rect2(0, h / 2.0 - half, WALL, DOOR)
	return Rect2(w - WALL, h / 2.0 - half, WALL, DOOR)


func _label_door(door: Door, exit: Dictionary) -> void:
	var target_name := "？？？"
	for r in DB.stage.rooms:
		if r.id == exit.to:
			target_name = r.name
	var text := "→ " + target_name
	if exit.get("require", "") == "no_hit":
		text = "隐藏的洞"
	var l := UI.label(text, 20, UI.DIM if door.get_meta("require", "") == "no_hit" else UI.SOFT)
	match exit.dir:
		"up":
			l.position = Vector2(-40, WALL + 10)
		"down":
			l.position = Vector2(-40, -WALL - 38)
		"left":
			l.position = Vector2(WALL + 10, -16)
		_:
			l.position = Vector2(-WALL - 160, -16)
	door.add_child(l)


func _wall(rect: Rect2, color: Color) -> void:
	add_child(Wall.new(rect, color))
