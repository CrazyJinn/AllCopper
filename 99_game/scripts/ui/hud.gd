class_name Hud
extends CanvasLayer
## 关卡里的常驻界面：血、护盾、子弹、技能、快捷栏、Boss 血条、提示。

var battle: Battle
var hp_bar: StatBar
var shield_bar: StatBar
var boss_bar: StatBar
var boss_label: Label
var ammo_label: Label
var grenade_label: Label
var room_label: Label
var hint_label: Label
var msg_label: Label
var hotbar_labels: Array[Label] = []
var _msg_left := 0.0


func _init(in_battle: Battle) -> void:
	battle = in_battle
	layer = 5


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var root := Control.new()
	root.name = "Root"
	root.theme = DB.theme
	UI.fill(root)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	hp_bar = StatBar.new(Vector2(300, 22), Color("d9575c"))
	shield_bar = StatBar.new(Vector2(300, 14), Color("6fb3e0"))
	_put(root, UI.label("HP", 20, UI.SOFT), Vector2(24, 18))
	_put(root, hp_bar, Vector2(76, 18))
	_put(root, UI.label("护盾", 20, UI.SOFT), Vector2(24, 48))
	_put(root, shield_bar, Vector2(76, 50))

	ammo_label = UI.label("", 24)
	grenade_label = UI.label("", 22, UI.ACCENT)
	_put(root, ammo_label, Vector2(24, 1006))
	_put(root, grenade_label, Vector2(190, 1008))

	var keys := ["WASD 移动", "左键 射击", "空格 翻滚", "R 换弹", "Q 手雷", "F 拾取", "I/B 背包", "Esc 暂停"]
	_put(root, UI.label("  ".join(keys), 20, UI.SOFT), Vector2(24, 1040))

	for i in 4:
		var key := UI.label(str(i + 1), 20, UI.SOFT)
		key.size = Vector2(150, 24)
		key.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var item := UI.label("", 20)
		item.size = Vector2(150, 30)
		item.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_put(root, key, Vector2(660 + i * 160, 992))
		_put(root, item, Vector2(660 + i * 160, 1018))
		hotbar_labels.append(item)

	# 房间名放右上角。顶部正中是朝上的门和它的去向，放那里会压住。
	room_label = UI.label("", 26, UI.ACCENT)
	room_label.size = Vector2(1856, 34)
	room_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_put(root, room_label, Vector2(0, 18))
	boss_label = UI.label("", 20, UI.BAD)
	boss_label.size = Vector2(1920, 26)
	boss_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_put(root, boss_label, Vector2(0, 60))
	boss_bar = StatBar.new(Vector2(600, 16), Color("c4455a"))
	_put(root, boss_bar, Vector2(660, 102))

	hint_label = UI.label("", 22, UI.TEXT)
	hint_label.size = Vector2(1896, 30)
	hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_put(root, hint_label, Vector2(12, 1012))
	msg_label = UI.label("", 24, UI.ACCENT)
	msg_label.size = Vector2(1920, 32)
	msg_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_put(root, msg_label, Vector2(0, 930))

	battle.player.stats_changed.connect(_refresh)
	_refresh()


func _put(parent: Control, node: Control, at: Vector2) -> void:
	node.position = at
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(node)


func set_room(room_name: String) -> void:
	room_label.text = room_name + ("　首通局" if Game.raid.first else "　刷取局")
	if Game.raid.no_hit:
		room_label.text += "　还没被命中"


func say(text: String) -> void:
	msg_label.text = text
	_msg_left = 2.5


func _process(delta: float) -> void:
	# 一局结算之后这一局的账就清了，常驻界面不再跟着变，让位给结算画面
	if battle.room == null or not Game.in_raid():
		return
	if _msg_left > 0.0:
		_msg_left -= delta
		if _msg_left <= 0.0:
			msg_label.text = ""
	var near := 0
	var first: Pickup = null
	for p in battle.room.pickups():
		if p.global_position.distance_to(battle.player.global_position) <= Battle.PICKUP_RANGE:
			near += 1
			if first == null:
				first = p
	match near:
		0:
			hint_label.text = ""
		1:
			hint_label.text = "F  " + first._name()
		_:
			hint_label.text = "F  拾取 %d 件" % near
	set_room(battle.room.def.name)


func _refresh() -> void:
	var p := battle.player
	hp_bar.set_value(p.hp, p.max_hp)
	shield_bar.set_value(p.shield, float(DB.player.max_shield))
	ammo_label.text = "换弹中…" if p.reloading else "弹匣 %d/%d" % [p.ammo, int(DB.player.mag_size)]
	grenade_label.text = "Q 电磁手雷：就绪" if p.grenade_cd <= 0.0 else "Q 电磁手雷：%.1f 秒" % p.grenade_cd
	for i in 4:
		var id: String = Game.hotbar[i]
		if id == "":
			hotbar_labels[i].text = "—"
		else:
			hotbar_labels[i].text = "%s×%d" % [DB.items[id].name, Game.inv.count_of(id)]
	var boss := battle.room.boss() if battle.room != null else null
	boss_label.visible = boss != null
	boss_bar.visible = boss != null
	if boss != null:
		boss_label.text = boss.def.name
		boss_bar.set_value(boss.hp, float(boss.def.hp))
