class_name Inventory
extends RefCounted
## 格子背包。一格放一种物品，brought 记这一格里进图时就带在身上的数量。

var capacity: int = 12
var slots: Array[Dictionary] = []


func stack_limit(id: String) -> int:
	return int(DB.items[id].get("stack", 1))


## 还能再放几件这种物品。
func room_for(id: String) -> int:
	var limit := stack_limit(id)
	var room := (capacity - slots.size()) * limit
	for s in slots:
		if s.id == id:
			room += limit - s.count
	return room


## 能放多少放多少，返回放下的数量。
func add(id: String, count: int, brought: bool = false) -> int:
	var limit := stack_limit(id)
	var left := count
	for s in slots:
		if left <= 0:
			break
		if s.id == id and s.count < limit:
			var n := mini(limit - s.count, left)
			s.count += n
			left -= n
	while left > 0 and slots.size() < capacity:
		var n := mini(limit, left)
		slots.append({"id": id, "count": n, "brought": n if brought else 0})
		left -= n
	return count - left


func count_of(id: String) -> int:
	var total := 0
	for s in slots:
		if s.id == id:
			total += s.count
	return total


## 先从本局拾取里拿，再动随身带来的。返回拿走的数量。
func remove(id: String, count: int) -> int:
	var left := count
	for s in slots:
		if left <= 0:
			break
		if s.id != id:
			continue
		var n := mini(s.count - s.brought, left)
		s.count -= n
		left -= n
		var m := mini(s.brought, left)
		s.count -= m
		s.brought -= m
		left -= m
	_prune()
	return count - left


func mark_brought() -> void:
	for s in slots:
		s.brought = s.count


## 进图前状态的文字账。
func brought_ids() -> Dictionary:
	var out := {}
	for s in slots:
		out[s.id] = out.get(s.id, 0) + s.brought
	return out


## 结算：本局拾取要么算 picked，要么算 lost。背包回到进图前状态，用掉的不退。
func settle(cleared: bool) -> Dictionary:
	var picked := {}
	var lost := {}
	for s in slots:
		var n: int = s.count - s.brought
		if n <= 0:
			continue
		var target := picked if cleared else lost
		target[s.id] = int(target.get(s.id, 0)) + n
		s.count = s.brought
	_prune()
	return {"picked": picked, "lost": lost}


func _prune() -> void:
	for i in range(slots.size() - 1, -1, -1):
		if slots[i].count <= 0:
			slots.remove_at(i)
