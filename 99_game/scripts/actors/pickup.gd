class_name Pickup
extends Node2D
## 地上能按 F 拿的东西：物品、纽扣电池、文献，或隐藏房的宝箱。

var kind := "item"
var id := ""
var count := 1
var battle: Battle = null


func _init(pickup_kind: String, pickup_id: String, pickup_count: int, in_battle: Battle) -> void:
	kind = pickup_kind
	id = pickup_id
	count = pickup_count
	battle = in_battle


func _ready() -> void:
	var color := Color("c9a24a")
	var side := 18.0
	match kind:
		"battery":
			color = Color("e8c268")
			side = 14.0
		"doc":
			color = Color("9fd0e8")
			side = 20.0
		"chest":
			color = Color("8a5a2b")
			side = 52.0
	add_child(UI.block(color, Vector2(side, side), _name()))


func _name() -> String:
	match kind:
		"battery":
			return "纽扣电池×%d" % count
		"doc":
			return "文献"
		"chest":
			return "宝箱"
	var def: Dictionary = DB.items[id]
	return def.name + ("×%d" % count if count > 1 else "")


## 拿走它。返回拿到了什么；空串表示拿不了，留在地上。
func take() -> String:
	match kind:
		"battery":
			Game.raid.batteries += count
			queue_free()
			return "纽扣电池×%d" % count
		"doc":
			Game.raid.docs.append(id)
			queue_free()
			return "文献《%s》" % DB.documents[id].title
		"chest":
			battle.open_chest(self)
			return ""
	var got: int = Game.inv.add(id, count)
	if got <= 0:
		return ""
	if got < count:
		count -= got
	else:
		queue_free()
	return "%s×%d" % [DB.items[id].name, got]
