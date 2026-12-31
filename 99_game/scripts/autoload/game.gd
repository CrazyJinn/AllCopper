extends Node
## 全局状态：存盘、背包、仓库、进行中那一局的临时账。回到集市时自动存盘。

var save_path := "user://save.json"

var inv := Inventory.new()
var stash: Dictionary = {}
var batteries: int = 0
var equipment: String = ""
var upgrades: Dictionary = {"hp": 0, "absorb": 0, "slots": 0}
var cleared: Dictionary = {}
var docs: Array = []
var seen: Dictionary = {}
var raid: Dictionary = {}
var last_result: Dictionary = {}
var hotbar: Array = []


func _ready() -> void:
	refresh_capacity()
	if hotbar.is_empty():
		hotbar = ["first_aid", "biscuit", "", ""]


# ---- 数值 ----

func upgrade_def(id: String) -> Dictionary:
	for u in DB.shop.upgrades:
		if u.id == id:
			return u
	return {}


func max_hp() -> int:
	return int(DB.player.max_hp + upgrades.hp * upgrade_def("hp").per_level)


func shield_absorb() -> float:
	return DB.player.shield_absorb + upgrades.absorb * upgrade_def("absorb").per_level


func capacity() -> int:
	var n: int = DB.player.base_slots + int(upgrades.slots * upgrade_def("slots").per_level)
	if equipment != "":
		n += int(DB.items[equipment].get("capacity", 0))
	return n


func refresh_capacity() -> void:
	inv.capacity = capacity()


func upgrade_cost(id: String) -> int:
	return int(DB.shop.upgrade_base_cost * (int(upgrades[id]) + 1))


## 花电池强化一级。级数满了或电池不够时什么都不做，返回假。
func upgrade(id: String) -> bool:
	if int(upgrades[id]) >= int(upgrade_def(id).max_level) or batteries < upgrade_cost(id):
		return false
	batteries -= upgrade_cost(id)
	upgrades[id] = int(upgrades[id]) + 1
	refresh_capacity()
	return true


# ---- 一局 ----

func start_raid(stage_id: String) -> void:
	refresh_capacity()
	inv.mark_brought()
	raid = {
		"stage": stage_id,
		"first": not cleared.get(stage_id, false),
		"docs": [],
		"batteries": 0,
		"kills": 0,
		"time": 0.0,
		"no_hit": true,
		"reward": 0,
	}
	last_result = {}


func in_raid() -> bool:
	return not raid.is_empty()


## 这一局被命中过，隐藏门的条件从此不成立。
func note_hit() -> void:
	if in_raid():
		raid.no_hit = false


func clear_reward() -> int:
	var r: Dictionary = DB.stage.clear_reward
	if raid.first:
		return int(r.first)
	return randi_range(int(r.farm[0]), int(r.farm[1]))


## 结算。won 为真是通关。返回给结算画面看的账。
func finish_raid(won: bool) -> Dictionary:
	var summary := {
		"won": won, "items": {}, "lost": {}, "docs": [], "lost_docs": [],
		"batteries": 0, "lost_batteries": 0, "kills": 0, "time": 0.0, "first": false,
	}
	if raid.is_empty():
		return summary
	var settled: Dictionary = inv.settle(won)
	summary.kills = raid.kills
	summary.time = raid.time
	summary.first = raid.first
	if won:
		for id in settled.picked:
			stash[id] = int(stash.get(id, 0)) + int(settled.picked[id])
			var doc: String = DB.items[id].get("document", "")
			if doc != "" and not docs.has(doc):
				docs.append(doc)
				summary.docs.append(doc)
		for d in raid.docs:
			if not docs.has(d):
				docs.append(d)
				summary.docs.append(d)
		raid.reward = clear_reward()
		cleared[raid.stage] = true
		batteries += raid.batteries + raid.reward
		summary.batteries = raid.batteries + raid.reward
		summary.items = settled.picked
	else:
		summary.lost = settled.lost
		summary.lost_batteries = raid.batteries
		summary.lost_docs = raid.docs
	last_result = summary
	raid = {}
	return summary


# ---- 存盘 ----

func save() -> void:
	var f := FileAccess.open(save_path, FileAccess.WRITE)
	if f == null:
		push_error("存盘失败：" + error_string(FileAccess.get_open_error()))
		return
	f.store_string(JSON.stringify({
		"backpack": inv.slots, "stash": stash, "batteries": batteries, "equipment": equipment,
		"upgrades": upgrades, "cleared": cleared, "docs": docs, "seen": seen, "hotbar": hotbar,
	}, "\t"))


func has_save() -> bool:
	return FileAccess.file_exists(save_path)


func load_game() -> void:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(save_path))
	if typeof(parsed) != TYPE_DICTIONARY:
		# 读不出来就退回新档，别带着一个空背包往下走
		push_error("存盘读不出来，按新档开始")
		new_game()
		return
	new_game()
	var d: Dictionary = parsed
	inv.slots = _slots(d.get("backpack", []))
	stash = _ints(d.get("stash", {}))
	batteries = int(d.get("batteries", 0))
	equipment = d.get("equipment", "")
	upgrades = _ints(d.get("upgrades", upgrades))
	cleared = d.get("cleared", {})
	docs = []
	for x in d.get("docs", []):
		docs.append(str(x))
	seen = d.get("seen", {})
	hotbar = _hotbar(d.get("hotbar", hotbar))
	refresh_capacity()


func new_game() -> void:
	inv.slots = []
	stash = {}
	batteries = 0
	equipment = ""
	upgrades = {"hp": 0, "absorb": 0, "slots": 0}
	cleared = {}
	docs = []
	seen = {}
	raid = {}
	last_result = {}
	refresh_capacity()
	inv.add("biscuit", 2, true)
	hotbar = ["first_aid", "biscuit", "", ""]


## 快捷栏读回来时补齐到四格，去掉背包里不存在的物品。
func _hotbar(src: Variant) -> Array:
	var out := []
	if typeof(src) == TYPE_ARRAY:
		for x in src:
			out.append(str(x) if DB.items.has(x) else "")
	while out.size() < 4:
		out.append("")
	return out.slice(0, 4)


func _ints(src: Variant) -> Dictionary:
	var out := {}
	if typeof(src) == TYPE_DICTIONARY:
		for k in src:
			out[k] = int(src[k])
	return out


func _slots(src: Variant) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if typeof(src) == TYPE_ARRAY:
		for s in src:
			if typeof(s) == TYPE_DICTIONARY and DB.items.has(s.get("id", "")):
				out.append({"id": s.id, "count": int(s.count), "brought": int(s.count)})
	return out
