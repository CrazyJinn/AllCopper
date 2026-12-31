extends Node
## 数据入口：读 data/ 下的 JSON，建主题，登记输入动作。

var player: Dictionary
var enemies: Dictionary = {}
var items: Dictionary = {}
var shop: Dictionary
var documents: Dictionary = {}
var stage: Dictionary
var texts: Dictionary
var theme: Theme


func _enter_tree() -> void:
	player = _read("player")
	for e in _read("enemies"):
		enemies[e.id] = e
	for i in _read("items"):
		items[i.id] = i
	shop = _read("shop")
	for d in _read("documents"):
		documents[d.id] = d
	stage = _read("stage")
	texts = _read("texts")
	theme = _build_theme()
	_register_actions()


func _read(file: String) -> Variant:
	var text := FileAccess.get_file_as_string("res://data/%s.json" % file)
	var parsed: Variant = JSON.parse_string(text)
	if parsed == null:
		push_error("读不到 data/%s.json" % file)
	return parsed


func _build_theme() -> Theme:
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Microsoft YaHei", "Noto Sans CJK SC", "sans-serif"])
	var t := Theme.new()
	t.default_font = font
	t.default_font_size = 22
	return t


func _register_actions() -> void:
	var keys := {
		"move_left": KEY_A, "move_right": KEY_D, "move_up": KEY_W, "move_down": KEY_S,
		"roll": KEY_SPACE, "reload": KEY_R, "grenade": KEY_Q,
		"interact": KEY_F, "inventory": KEY_I, "inventory_alt": KEY_B,
		"map": KEY_M, "docs": KEY_J, "pause": KEY_ESCAPE,
		"hotbar_1": KEY_1, "hotbar_2": KEY_2, "hotbar_3": KEY_3, "hotbar_4": KEY_4,
	}
	for action in keys:
		_add_key(action, keys[action])
	if not InputMap.has_action("shoot"):
		InputMap.add_action("shoot")
		var mouse := InputEventMouseButton.new()
		mouse.button_index = MOUSE_BUTTON_LEFT
		InputMap.action_add_event("shoot", mouse)


func _add_key(action: String, keycode: Key) -> void:
	if InputMap.has_action(action):
		return
	InputMap.add_action(action)
	var ev := InputEventKey.new()
	ev.physical_keycode = keycode
	InputMap.action_add_event(action, ev)
