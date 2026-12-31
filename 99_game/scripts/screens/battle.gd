class_name Battle
extends Node2D
## 一局战斗：装当前房间，管刷怪、掉落、快捷栏、结算。

const PICKUP_RANGE := 90.0

var stage_id := ""
var player: Player
var room: Room
var hud: Hud
var modal: Modal
var over := false


func _init(args: Dictionary = {}) -> void:
	stage_id = args.get("stage", DB.stage.id)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if not Game.in_raid():
		Game.start_raid(stage_id)
	modal = Modal.new(self)
	add_child(modal)
	player = Player.new(self)
	player.process_mode = Node.PROCESS_MODE_PAUSABLE
	# 换房间时新房间排在最后画，罗兰得抬到地板之上才不会被盖住
	player.z_index = 5
	player.died.connect(_on_player_died)
	hud = Hud.new(self)
	add_child(hud)
	enter_room(DB.stage.entry, "")


func _process(delta: float) -> void:
	if not over and not get_tree().paused and Game.in_raid():
		Game.raid.time += delta


func _unhandled_input(event: InputEvent) -> void:
	if over or modal.busy:
		return
	if event.is_action_pressed("interact"):
		_interact()
	elif event.is_action_pressed("pause"):
		modal.show_pause()
	elif event.is_action_pressed("inventory") or event.is_action_pressed("inventory_alt"):
		modal.show_inventory()
	else:
		for i in 4:
			if event.is_action_pressed("hotbar_%d" % (i + 1)):
				use_hotbar(i)


func enter_room(id: String, via: String) -> void:
	if is_instance_valid(room):
		room.queue_free()
	room = Room.new(_room_def(id), self)
	room.cleared.connect(_on_room_cleared)
	room.exit_taken.connect(enter_room)
	add_child(room)
	if player.get_parent() == null:
		add_child(player)
		# 进图先放独白的话罗兰还不会动，常驻界面得先照他的初值画一遍
		hud._refresh()
	player.global_position = room.spawn_point(via)
	player.velocity = Vector2.ZERO
	hud.set_room(room.def.name)
	# 首通局的三处演出：进图一处，Boss 房门前一处，撤离后那处在回到集市时放。
	if Game.raid.first:
		if room.def.get("tutorial", false):
			await modal.play_lines(DB.texts.beats.enter)
		elif room.def.kind == "boss":
			await modal.play_lines(DB.texts.beats.boss)


func _on_room_cleared() -> void:
	var kind: String = room.def.kind
	if not Game.raid.first and kind != "hidden":
		if randf() < float(DB.stage.doc_chance[kind]):
			var doc := draw_doc()
			if doc != "":
				if kind == "boss":
					Game.raid.docs.append(doc)
				else:
					drop("doc", doc, 1, room.room_size * Vector2(0.5, 0.5))
					hud.say("墙缝里掉出一份文献")
	if kind == "boss":
		_finish(true)


func _on_player_died() -> void:
	_finish(false)


func _finish(won: bool) -> void:
	if over:
		return
	over = true
	hud.visible = false
	var summary := Game.finish_raid(won)
	# 结算完就存盘。停在结算画面把游戏关了，这一局也不白打。
	Game.save()
	modal.show_result(summary)


## 放弃一局，按死亡处理。
func give_up() -> void:
	_finish(false)


## 按 F 把脚边能拿的都拿了。一样一样捡太磨人。宝箱开了会往外掉东西，掉出来的等下一次再捡。
func _interact() -> void:
	var taken: Array[String] = []
	var full := false
	for pk in room.pickups():
		if pk.global_position.distance_to(player.global_position) > PICKUP_RANGE:
			continue
		if pk.kind == "chest":
			pk.take()
			continue
		var got := pk.take()
		if got == "":
			full = true
		else:
			taken.append(got)
	if not taken.is_empty():
		hud.say("拾取 " + ("、".join(taken) if taken.size() <= 3 else "%d 件东西" % taken.size()))
	elif full:
		hud.say("背包满了")


func use_hotbar(i: int) -> void:
	var id: String = Game.hotbar[i]
	if id == "" or Game.inv.count_of(id) <= 0:
		hud.say("快捷栏%d是空的" % (i + 1))
		return
	Game.inv.remove(id, 1)
	var def: Dictionary = DB.items[id]
	if def.get("heal_full", false):
		player.heal(player.max_hp)
	else:
		player.heal(float(def.heal))
	hud.say("用了 " + def.name)


func spawn_bullet(at: Vector2, dir: Vector2, mine: bool, damage: float) -> void:
	var b := Bullet.new(dir, mine, damage)
	room.add_child(b)
	b.global_position = at


## 电磁手雷落在鼠标处，范围内的怪吃碎盾伤害。
func throw_grenade(target: Vector2) -> void:
	var radius := float(DB.player.grenade.radius)
	for e in room.enemies:
		if e.global_position.distance_to(target) <= radius:
			e.take_shield_damage(float(DB.player.grenade.shield_damage))
	var flash := Flash.new(radius)
	room.add_child(flash)
	flash.global_position = target


func summon(type: String, count: int, near: Vector2) -> void:
	for i in count:
		room._add_enemy(type, near + Vector2(80.0 * (i - 1), 90.0))
	hud.say("%s 召唤出了同伴" % DB.enemies[type].name)


func on_enemy_defeated(e: Enemy) -> void:
	Game.raid.kills += 1
	var boss: bool = e.def.role == "boss"
	for item_id in e.def.drops:
		var span: Array = e.def.drops[item_id]
		var count := randi_range(int(span[0]), int(span[1]))
		if boss:
			# 头目一死这一局就结算，地上的东西来不及捡，直接给。背包放不下的进仓库。
			var left := count - Game.inv.add(item_id, count)
			if left > 0:
				Game.stash[item_id] = int(Game.stash.get(item_id, 0)) + left
		else:
			drop("item", item_id, count, e.global_position)
	if e.def.role == "normal":
		var extra: Dictionary = DB.stage.normal_extra
		if randf() < float(extra.chance):
			drop("item", extra.pool.pick_random(), 1, e.global_position + Vector2(0, 46))
	e.queue_free()


func drop(kind: String, id: String, count: int, at: Vector2) -> void:
	var p := Pickup.new(kind, id, count, self)
	room.add_child(p)
	p.global_position = at + Vector2(randf_range(-30, 30), randf_range(-30, 30))
	p.global_position = p.global_position.clamp(Vector2(70, 70), room.room_size - Vector2(70, 70))


## 从这一关的文献池里抽一篇还没收集、这一局也没捡到的文献。池子空了返回空串。
func draw_doc() -> String:
	var candidates := []
	for d in DB.stage.doc_pool:
		if not Game.docs.has(d) and not Game.raid.docs.has(d):
			candidates.append(d)
	if candidates.is_empty():
		return ""
	return candidates.pick_random()


## 隐藏房的宝箱。首通局里那篇文献是泡水笔记本；刷取局里再从池子里给一篇。
func open_chest(chest: Pickup) -> void:
	var plan: Dictionary = DB.stage.chest
	var at := chest.global_position
	chest.queue_free()
	for item_id in plan.items:
		var already: bool = DB.items[item_id].has("document") and Game.docs.has(DB.items[item_id].document)
		if not already:
			drop("item", item_id, 1, at + Vector2(-50, 60))
	Game.raid.batteries += int(plan.batteries)
	hud.say("宝箱里有纽扣电池×%d" % int(plan.batteries))
	var doc := draw_doc()
	if doc != "" and (not Game.raid.first or Game.docs.has(DB.items.notebook.document)):
		drop("doc", doc, 1, at + Vector2(50, 60))


func _room_def(id: String) -> Dictionary:
	for r in DB.stage.rooms:
		if r.id == id:
			return r
	push_error("关卡里没有房间 " + id)
	return DB.stage.rooms[0]
