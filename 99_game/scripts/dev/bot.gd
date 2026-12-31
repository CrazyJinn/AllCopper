class_name Bot
extends RefCounted
## 试玩机器人：用真实的走位、瞄准、射击、拾取、过门打完一局，交回这一局的账。
## 手感它试不出来；这一局打不打得通、在哪间房掉多少血、用多久，它说得上话。
## 无头下配 `--fixed-fps 60`，一局一两秒就打完。入口与开关见 main.gd。

const KITE := 300.0
## 离墙留的距离
const EDGE := 80.0
const PICK := 70.0
## 一局超过这么多秒就当卡住了
const LIMIT := 300.0
## 每间房想去的地方，越靠前越优先
const NEXT := {"r1": ["r2"], "r2": ["r3"], "r3": ["hidden", "r4"], "hidden": ["r4"], "r4": ["r5"]}
const MOVES := ["move_left", "move_right", "move_up", "move_down"]

var tree: SceneTree
var window: Window
var battle: Battle
## 不死模式：血永远满的。用来把「打赢、结算、回集市、放演出」这条路走通，不看难度。
var immortal := false
## 会翻滚：怪快够着自己就翻。翻滚是这游戏唯一的无敌手段，会玩的玩家都会用。
var dodge := false
## 翻滚键还要按住几步
var _roll_left := 0
var _rooms: Array[Dictionary] = []
var _mouse_at := Vector2.ZERO
## 背包满了之后就不再捡东西
var _loot_given_up := false
var _options := {}


## 打若干轮，每轮新档先首通、再刷一局。每局打一行账，最后打汇总。
## options 里认这些：
## - runs：轮数
## - immortal：不死；dodge：会翻滚
## - first_only：每轮只打首通
## - first_aid：进图时身上带几支急救针
## - set：对 enemies.json 的临时改动，形如 "bear_boss.hp": "600"，只改内存里的数，不碰文件
## - seed：给了就每局用它加轮号当随机种子，同一份代码打出来一模一样，方便对照
func play_series(in_tree: SceneTree, options: Dictionary) -> void:
	tree = in_tree
	window = tree.root
	_options = options
	immortal = options.get("immortal", false)
	dodge = options.get("dodge", false)
	for path in options.get("set", {}):
		_override(path, str(options.set[path]))
	var modes := ["首通"] if options.get("first_only", false) else ["首通", "刷取"]
	var runs := int(options.get("runs", 5))
	var results := {}
	print(_settings(modes))
	for i in runs:
		for mode in modes:
			if options.has("seed"):
				seed(int(options.seed) * 1000 + i)
			Game.new_game()
			Game.inv.add("first_aid", int(options.get("first_aid", 0)), true)
			if not results.has(mode):
				results[mode] = []
			results[mode].append(await play(mode == "刷取"))
			print(line(mode, i + 1, results[mode][i]))
	for mode in results:
		_print_summary(mode, results[mode])


## 只打一局，不死、会翻滚，从进图走到回集市。自检拿它验证「这一关用真实操作打得通」。
func play_once(in_tree: SceneTree, cleared: bool) -> Dictionary:
	tree = in_tree
	window = tree.root
	immortal = true
	dodge = true
	return await play(cleared)


## 打一局。cleared 为真按刷取局进。返回这一局的账。
func play(cleared: bool) -> Dictionary:
	Game.cleared["east_ruins"] = cleared
	_rooms = []
	_loot_given_up = false
	_roll_left = 0
	Main.goto("battle", {"stage": DB.stage.id})
	await _frames(3)
	battle = Main.current()
	var p := battle.player
	var current := ""
	var entered := 0.0
	var entry_hp := 0.0
	while not battle.over and Game.raid.time < LIMIT:
		var id: String = battle.room.def.id
		if id != current:
			if current != "":
				_rooms.append({"id": current, "time": Game.raid.time - entered, "lost": entry_hp - p.hp})
			current = id
			entered = Game.raid.time
			entry_hp = p.hp
		_step()
		await tree.physics_frame
		if immortal and p.alive:
			p.hp = p.max_hp
			p.poison_left = 0.0
	_release_all()
	var total: float = Game.raid.time if not battle.over else float(Game.last_result.get("time", 0.0))
	_rooms.append({"id": current, "time": total - entered, "lost": entry_hp - p.hp})
	var last: Dictionary = Game.last_result
	var why := ""
	if not battle.over:
		why = "卡住时：怪 %d 只，地上 %d 件，背包 %d/%d 格，%s" % [
			battle.room.enemies.size(), battle.room.pickups().size(), Game.inv.slots.size(), Game.inv.capacity,
			"背包满了不捡了" if _loot_given_up else "还在捡"]
	# 先把账记完再回城：回城会把这一屏连同罗兰一起换掉，之后就读不到他们了
	var result := {
		"won": last.get("won", false), "stuck": not battle.over, "room": current, "why": why,
		"time": total, "kills": last.get("kills", 0),
		"hp": int(maxf(p.hp, 0.0)), "hp_max": int(p.max_hp),
		"batteries": int(last.get("batteries", 0)), "items": last.get("items", {}),
		"rooms": _rooms.duplicate(true), "home": false,
	}
	if last.get("won", false):
		result.home = await _go_home()
	return result


## 把 enemies.json 里的一个数临时改掉，只改内存里的，不碰文件。path 形如 bear_boss.summon.count。
func _override(path: String, value: String) -> void:
	var keys := path.split(".")
	if keys.size() < 2 or not DB.enemies.has(keys[0]):
		push_error("机器人改不到这个数：" + path)
		return
	var target: Dictionary = DB.enemies[keys[0]]
	for i in range(1, keys.size() - 1):
		if not target.has(keys[i]):
			push_error("机器人改不到这个数：" + path)
			return
		target = target[keys[i]]
	target[keys[keys.size() - 1]] = float(value)


func _settings(modes: Array) -> String:
	var parts: Array[String] = []
	if immortal:
		parts.append("不死")
	if dodge:
		parts.append("会翻滚")
	if int(_options.get("first_aid", 0)) > 0:
		parts.append("带 %d 支急救针" % int(_options.first_aid))
	if _options.has("seed"):
		parts.append("随机种子 %d" % int(_options.seed))
	for path in _options.get("set", {}):
		parts.append("改了 %s=%s" % [path, _options.set[path]])
	if modes.size() == 1:
		parts.append("只打首通")
	return "== 机器人：%s，%d 轮 ==" % ["、".join(parts) if not parts.is_empty() else "什么都不会", int(_options.get("runs", 5))]


func _find_button(root: Node, text: String) -> Button:
	if root == null:
		return null
	if root is Button and root.text == text:
		return root
	for child in root.get_children():
		var hit := _find_button(child, text)
		if hit != null:
			return hit
	return null


## 把鼠标挪到一个按钮上，按一下左键再松开。
func _click(button: Button) -> void:
	await _frames(2)
	_aim_at(button.get_global_rect().get_center())
	var down := InputEventMouseButton.new()
	down.button_index = MOUSE_BUTTON_LEFT
	down.pressed = true
	down.position = _mouse_at
	down.global_position = _mouse_at
	Input.parse_input_event(down)
	Input.flush_buffered_events()
	await _frames(2)
	var up: InputEventMouseButton = down.duplicate()
	up.pressed = false
	Input.parse_input_event(up)
	Input.flush_buffered_events()


## 打赢了就点「回集市」，把回城后的演出按掉。返回是不是顺顺当当到了能走动的集市。
func _go_home() -> bool:
	await _frames(3)
	var button := _find_button(Main.current(), "回集市")
	if button == null:
		return false
	await _click(button)
	await _frames(3)
	var top: Node = Main.current()
	if not (top is Market):
		return false
	var market: Market = top
	for i in 300:
		if not market.modal.busy:
			break
		_tap(KEY_SPACE)
		await _frames(2)
	return not market.modal.busy and not tree.paused and Game.cleared.get("east_ruins", false)


## 每个物理步开头做一次决定：有怪就边绕边打，没怪先捡东西，捡完走门。
func _step() -> void:
	var p := battle.player
	# 翻滚键多按几步再松。按下与松开挤在相邻两步里，游戏认不出「刚按下」
	if _roll_left > 0:
		_roll_left -= 1
		if _roll_left == 0:
			Input.action_release("roll")
	if battle.modal.busy:
		_release_all()
		_tap(KEY_SPACE)
		return
	# 血少了就吃身上有的：急救针回满，饼干回三十点
	if p.hp < p.max_hp * 0.35 and Game.inv.count_of("first_aid") > 0:
		_tap(KEY_1)
	elif p.hp < p.max_hp * 0.5 and Game.inv.count_of("biscuit") > 0:
		_tap(KEY_2)
	var target := _nearest_enemy()
	if target != null:
		_aim(p, target)
		Input.action_press("shoot")
		_steer(_flee(p, target))
		# 怪快够着自己了就朝跑的方向翻一个，翻滚期间无敌
		if dodge and p.roll_cd <= 0.0 and p.global_position.distance_to(target.global_position) < float(target.def.attack_range) + 90.0:
			Input.action_press("roll")
			_roll_left = 3
		return
	Input.action_release("shoot")
	var loot := _nearest_pickup()
	if loot != null and not _loot_given_up:
		_steer(loot.global_position - p.global_position)
		if p.global_position.distance_to(loot.global_position) <= PICK:
			var before := battle.room.pickups().size()
			_tap(KEY_F)
			# 按了 F 地上东西没少，是背包满了。人这时候会腾格子，机器人直接不捡了往前走
			_loot_given_up = battle.room.pickups().size() == before
		return
	var door := _next_door()
	_steer(door.position + door.block_size / 2.0 - p.global_position if door != null else Vector2.ZERO)


## 边打边绕着房间中心兜圈，怪越近退得越急。要走到的地方关在墙里面，贴墙就顺着墙滑。
func _flee(p: Player, target: Enemy) -> Vector2:
	var size := battle.room.room_size
	var pos := p.global_position
	var away := (pos - target.global_position).normalized()
	var push := clampf(1.0 - (pos.distance_to(target.global_position) - 100.0) / KITE, 0.0, 1.0)
	var v := away * push + (size / 2.0 - pos).orthogonal().normalized() * (1.0 - push * 0.6)
	var low := Room.WALL + EDGE
	var next := (pos + v * 100.0).clamp(Vector2(low, low), size - Vector2(low, low))
	return next - pos


## 瞄到怪要去的地方，不是它现在站的地方。
func _aim(p: Player, target: Enemy) -> void:
	var d := p.global_position.distance_to(target.global_position)
	_aim_at(target.global_position + target.velocity * (d / float(DB.player.bullet_speed)))


func _nearest_enemy() -> Enemy:
	var best: Enemy = null
	var best_dist := INF
	for e in battle.room.enemies:
		var d := e.global_position.distance_to(battle.player.global_position)
		if d < best_dist:
			best = e
			best_dist = d
	return best


func _nearest_pickup() -> Pickup:
	var best: Pickup = null
	var best_dist := INF
	for pk in battle.room.pickups():
		var d := pk.global_position.distance_to(battle.player.global_position)
		if d < best_dist:
			best = pk
			best_dist = d
	return best


func _next_door() -> Door:
	for id in NEXT.get(battle.room.def.id, []):
		for door in battle.room._doors:
			if door.opened and door.target == id:
				return door
	return null


func _steer(to: Vector2) -> void:
	var want: Array[String] = []
	if to.x > 12.0:
		want.append("move_right")
	elif to.x < -12.0:
		want.append("move_left")
	if to.y > 12.0:
		want.append("move_down")
	elif to.y < -12.0:
		want.append("move_up")
	for action in MOVES:
		if want.has(action):
			Input.action_press(action)
		else:
			Input.action_release(action)


func _release_all() -> void:
	Input.action_release("shoot")
	Input.action_release("roll")
	_roll_left = 0
	for action in MOVES:
		Input.action_release(action)


func _tap(keycode: Key) -> void:
	var down := InputEventKey.new()
	down.keycode = keycode
	down.physical_keycode = keycode
	down.pressed = true
	Input.parse_input_event(down)
	Input.flush_buffered_events()
	var up: InputEventKey = down.duplicate()
	up.pressed = false
	Input.parse_input_event(up)
	Input.flush_buffered_events()


## 把鼠标挪到视口的某个位置。事件之外还要挪真实指针：开了窗口时瞄准读的是它。
func _aim_at(at: Vector2) -> void:
	_mouse_at = window.get_final_transform() * at
	Input.warp_mouse(_mouse_at)
	var ev := InputEventMouseMotion.new()
	ev.position = _mouse_at
	ev.global_position = _mouse_at
	Input.parse_input_event(ev)
	Input.flush_buffered_events()


func _frames(count: int) -> void:
	for i in count:
		await tree.physics_frame


## 一局打成一行字。
func line(mode: String, n: int, r: Dictionary) -> String:
	var head := "%s局 %2d  %s  用时 %5.1f 秒  击杀 %2d  剩 %d/%d HP" % [
		mode, n, "通关" if r.won else ("卡住在 " + r.room if r.stuck else "死在 " + r.room),
		r.time, r.kills, r.hp, r.hp_max]
	var parts: Array[String] = []
	if r.won:
		parts.append("回城顺畅" if r.home else "回城出了问题")
	for room in r.rooms:
		parts.append("%s %.1f秒 掉%d" % [room.id, room.time, int(room.lost)])
	return head + "　[" + "，".join(parts) + "]" + ("" if r.why == "" else "　" + r.why)


func _print_summary(mode: String, runs: Array) -> void:
	var wins := 0
	var stuck := 0
	var home_ok := 0
	var time_sum := 0.0
	var hp_sum := 0
	var kills := 0
	var batteries := 0
	var essence := 0
	var per_room := {}
	for r in runs:
		wins += 1 if r.won else 0
		stuck += 1 if r.stuck else 0
		home_ok += 1 if r.won and r.home else 0
		time_sum += r.time
		hp_sum += r.hp
		kills += r.kills
		batteries += r.batteries
		essence += int(r.items.get("essence", 0))
		for room in r.rooms:
			if not per_room.has(room.id):
				per_room[room.id] = {"n": 0, "time": 0.0, "lost": 0.0, "worst": 0.0}
			var s: Dictionary = per_room[room.id]
			s.n += 1
			s.time += room.time
			s.lost += room.lost
			s.worst = maxf(s.worst, room.lost)
	print("== %s局 %d 局：通关 %d（其中回城顺畅 %d），卡住 %d，平均用时 %.1f 秒，平均剩 %d/%d HP，平均击杀 %.1f，平均带回纽扣电池 %.1f、精粹 %.1f ==" % [
		mode, runs.size(), wins, home_ok, stuck, time_sum / runs.size(), hp_sum / runs.size(), runs[0].hp_max,
		float(kills) / runs.size(), float(batteries) / runs.size(), float(essence) / runs.size()])
	for id in ["r1", "r2", "r3", "hidden", "r4", "r5"]:
		if per_room.has(id):
			var s: Dictionary = per_room[id]
			print("   %-7s 到过 %2d 局  平均 %.1f 秒  平均掉 %.0f HP  最多掉 %.0f" % [id, s.n, s.time / s.n, s.lost / s.n, s.worst])
