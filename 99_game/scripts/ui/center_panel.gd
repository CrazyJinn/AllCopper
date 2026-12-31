class_name CenterPanel
extends Control
## 居中的一块面板。子类往 body 里塞内容。

var body: VBoxContainer
var panel: PanelContainer
## 按下这些动作就把面板收起来。打开它的那个键也在里面，同一个键开关。
var close_actions: PackedStringArray = PackedStringArray(["pause"])


func _init(title: String, min_size: Vector2 = Vector2(560, 0)) -> void:
	UI.fill(self)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var center := CenterContainer.new()
	UI.fill(center)
	add_child(center)
	panel = UI.panel()
	panel.custom_minimum_size = min_size
	center.add_child(panel)
	body = VBoxContainer.new()
	body.add_theme_constant_override("separation", 12)
	panel.add_child(body)
	if title != "":
		var t := UI.label(title, 30, UI.ACCENT)
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		body.add_child(t)


func _ready() -> void:
	theme = DB.theme


func row(items: Array) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	for item in items:
		h.add_child(item)
	body.add_child(h)
	return h


func add_button(text: String, on_pressed: Callable) -> Button:
	var b := UI.button(text, on_pressed)
	body.add_child(b)
	return b
