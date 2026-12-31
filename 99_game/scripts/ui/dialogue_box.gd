class_name DialogueBox
extends Control
## 对话框。独白布局角色居中；对话布局先说话的在左，另一个在右。点击或按空格继续。

signal finished

const PORTRAITS := {
	"罗兰": Color("4f8fd6"), "老莫": Color("8a7a66"),
	"拾荒少年": Color("6fae6a"), "流浪女医": Color("d9d9e2"),
}

var lines: Array
var index := -1
var _left: ColorRect
var _right: ColorRect
var _left_name: Label
var _right_name: Label
var _name_label: Label
var _text_label: Label


func _init(dialog_lines: Array) -> void:
	lines = dialog_lines
	UI.fill(self)
	mouse_filter = Control.MOUSE_FILTER_STOP


func _ready() -> void:
	theme = DB.theme
	var mono: bool = lines[0].get("layout", "talk") == "mono"
	_left = _portrait(true, Vector2(810, 180) if mono else Vector2(330, 180))
	_right = _portrait(false, Vector2(1290, 180))
	var box := UI.deco(Color(0.07, 0.07, 0.09, 0.94), Vector2(1800, 200))
	box.position = Vector2(60, 820)
	add_child(box)
	_name_label = UI.label("", 24, UI.ACCENT)
	_name_label.position = Vector2(92, 834)
	add_child(_name_label)
	_text_label = UI.label("", 28)
	_text_label.position = Vector2(92, 876)
	_text_label.size = Vector2(1736, 120)
	_text_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_text_label)
	var next := UI.label("点击或按空格继续 ▼", 20, UI.SOFT)
	next.position = Vector2(1620, 984)
	add_child(next)
	_show()


## 立绘位。left 为真放在左边那一位，名牌也记到左边。
func _portrait(left: bool, at: Vector2) -> ColorRect:
	var rect := UI.deco(Color(0, 0, 0, 0), Vector2(300, 600))
	rect.position = at
	add_child(rect)
	var name_label := UI.label("", 22)
	name_label.position = Vector2(0, 570)
	name_label.size = Vector2(300, 28)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rect.add_child(name_label)
	if left:
		_left_name = name_label
	else:
		_right_name = name_label
	return rect


func _show() -> void:
	index += 1
	if index >= lines.size():
		finished.emit()
		return
	var line: Dictionary = lines[index]
	var speaker: String = line.speaker
	var mono: bool = line.get("layout", "talk") == "mono"
	var color: Color = PORTRAITS.get(speaker, Color.GRAY)
	# 先说话的占左边；换了人就换到右边。
	if mono:
		_left.color = color
		_left_name.text = speaker
		_right.color = Color(0, 0, 0, 0)
	elif speaker == lines[0].speaker:
		_left.color = color
		_left_name.text = speaker
	else:
		_right.color = color
		_right_name.text = speaker
	_name_label.text = speaker
	_text_label.text = line.text


func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and (key.keycode == KEY_SPACE or key.keycode == KEY_ENTER):
		get_viewport().set_input_as_handled()
		_show()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		_show()
