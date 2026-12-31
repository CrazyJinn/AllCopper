class_name Market
extends Node2D
## 集市：功能场景。能走动，和三个 NPC 说话，进仓库，从右边的路口上大地图。
## 每次回到这里自动存盘，首通的第三处演出与集齐文献的演出也在这里放。

const SIZE := Vector2(1920, 1080)
const WALL := 40.0
const RANGE := 130.0

var player: Player
var modal: Modal
var hint_label: Label
var wallet_label: Label
var _spots: Array[Dictionary] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ground()
	modal = Modal.new(self)
	add_child(modal)
	player = Player.new()
	player.process_mode = Node.PROCESS_MODE_PAUSABLE
	player.position = Vector2(860, 900)
	add_child(player)
	_build_ui()
	Game.save()
	_arrival_beats()


func _process(_delta: float) -> void:
	wallet_label.text = "纽扣电池　%d" % Game.batteries
	var spot := _nearest()
	hint_label.text = "" if spot.is_empty() or modal.busy else "F  " + spot.hint


func _unhandled_input(event: InputEvent) -> void:
	if modal.busy:
		return
	if event.is_action_pressed("interact"):
		_interact()
	elif event.is_action_pressed("inventory") or event.is_action_pressed("inventory_alt"):
		modal.show_inventory()
	elif event.is_action_pressed("map"):
		Main.goto("world_map")
	elif event.is_action_pressed("docs"):
		modal.open(DocumentsPanel.new(self))


## 背包里的东西放进仓库，放得进多少算多少。
func stash_put(id: String, count: int) -> int:
	var moved := Game.inv.remove(id, count)
	if moved > 0:
		Game.stash[id] = int(Game.stash.get(id, 0)) + moved
	return moved


## 仓库里的东西拿进背包，放得下多少算多少。在集市里拿的都算随身带的。
func stash_take(id: String, count: int) -> int:
	var n := mini(count, int(Game.stash.get(id, 0)))
	var moved := Game.inv.add(id, n, true)
	if moved > 0:
		Game.stash[id] = int(Game.stash.get(id, 0)) - moved
		if Game.stash[id] <= 0:
			Game.stash.erase(id)
	return moved


func _periods() -> Array:
	var out := []
	for id in DB.documents:
		var period: String = DB.documents[id].period
		if not out.has(period):
			out.append(period)
	return out


func _period_done(period: String) -> bool:
	for id in DB.documents:
		if DB.documents[id].period == period and not Game.docs.has(id):
			return false
	return true


func _arrival_beats() -> void:
	var result: Dictionary = Game.last_result
	if result.get("won", false) and result.get("first", false) and not Game.seen.get("leave:east_ruins", false):
		Game.seen["leave:east_ruins"] = true
		await modal.play_lines(DB.texts.beats.leave)
	for period in _periods():
		if _period_done(period) and not Game.seen.get("collection:" + period, false):
			Game.seen["collection:" + period] = true
			await modal.play_lines(DB.texts.beats.collection)
	Game.last_result = {}
	Game.save()


func _interact() -> void:
	var spot := _nearest()
	if spot.is_empty():
		return
	match spot.kind:
		"stash":
			modal.open(StashPanel.new(self))
		"npc":
			_talk(spot.id)


func _talk(id: String) -> void:
	await modal.play_lines(DB.texts.npc[id])
	match id:
		"laomo":
			modal.open(NpcMenuPanel.new(self))
		"medic":
			modal.open(ShopPanel.new(self, "medic"))


func _nearest() -> Dictionary:
	var best := {}
	var best_dist := RANGE
	for spot in _spots:
		# 色块的位置是它的左上角，离得多近要按中心量
		var block: Wall = spot.node
		var d: float = (block.position + block.block_size / 2.0).distance_to(player.global_position)
		if d <= best_dist:
			best = spot
			best_dist = d
	return best


func _add_spot(kind: String, id: String, hint: String, center: Vector2, block_size: Vector2, color: Color, caption: String) -> void:
	var block := Wall.new(Rect2(center - block_size / 2.0, block_size), color)
	add_child(block)
	var l := UI.label(caption, 22)
	l.position = Vector2(-130, block_size.y + 6.0)
	l.size = Vector2(260, 60)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	block.add_child(l)
	_spots.append({"kind": kind, "id": id, "hint": hint, "node": block})


func _build_ground() -> void:
	add_child(UI.deco(Color("302a24"), SIZE))
	var color := Color("5d554b")
	add_child(Wall.new(Rect2(0, 0, SIZE.x, WALL), color))
	add_child(Wall.new(Rect2(0, SIZE.y - WALL, SIZE.x, WALL), color))
	add_child(Wall.new(Rect2(0, WALL, WALL, SIZE.y - WALL * 2.0), color))
	var half := 80.0
	add_child(Wall.new(Rect2(SIZE.x - WALL, WALL, WALL, SIZE.y / 2.0 - half - WALL), color))
	add_child(Wall.new(Rect2(SIZE.x - WALL, SIZE.y / 2.0 + half, WALL, SIZE.y / 2.0 - half - WALL), color))
	var gap := Area2D.new()
	gap.collision_layer = 0
	gap.collision_mask = 2
	var shape := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = Vector2(WALL, half * 2.0)
	shape.shape = box
	shape.position = box.size / 2.0
	gap.add_child(shape)
	gap.position = Vector2(SIZE.x - WALL, SIZE.y / 2.0 - half)
	gap.body_entered.connect(func(body: Node) -> void:
		if body is Player and not modal.busy:
			Main.goto("world_map"), CONNECT_DEFERRED)
	add_child(gap)
	var signpost := UI.label("路口 → 大地图", 22, UI.ACCENT)
	signpost.position = Vector2(SIZE.x - 250, SIZE.y / 2.0 - 20)
	add_child(signpost)

	_add_spot("npc", "laomo", "和老莫说话", Vector2(660, 420), Vector2(72, 96), Color("8a7a66"), "老莫\n商店 · 强化")
	_add_spot("npc", "scavenger_boy", "和拾荒少年说话", Vector2(1010, 640), Vector2(60, 84), Color("6fae6a"), "拾荒少年")
	_add_spot("npc", "medic", "和流浪女医说话", Vector2(1360, 420), Vector2(72, 96), Color("d9d9e2"), "流浪女医\n卖消耗品")
	_add_spot("stash", "stash", "打开仓库", Vector2(430, 780), Vector2(170, 100), Color("a3763d"), "仓库棚")


func _build_ui() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	var root := Control.new()
	root.theme = DB.theme
	UI.fill(root)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)
	wallet_label = UI.label("", 26, UI.ACCENT)
	wallet_label.position = Vector2(24, 20)
	root.add_child(wallet_label)
	var title := UI.label("集市", 26, UI.ACCENT)
	title.size = Vector2(SIZE.x, 34)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.position = Vector2(0, 18)
	root.add_child(title)
	hint_label = UI.label("", 24)
	hint_label.size = Vector2(SIZE.x, 32)
	hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint_label.position = Vector2(0, 940)
	root.add_child(hint_label)
	var keys := UI.label("WASD 走动　F 交互　I/B 背包　J 文献　M 大地图　右边的路口出城", 20, UI.SOFT)
	keys.position = Vector2(24, 1028)
	root.add_child(keys)
