class_name MainMenu
extends Control
## 主菜单。有存盘才显示继续。

var _start: Button
var _warned := false


func _ready() -> void:
	theme = DB.theme
	UI.fill(self)
	add_child(UI.backdrop())
	var center := CenterContainer.new()
	UI.fill(center)
	add_child(center)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	center.add_child(box)

	var title := UI.label("万物为铜", 84, UI.ACCENT)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var sub := UI.label("原型", 24, UI.DIM)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(sub)
	box.add_child(UI.vspace(36))

	# 按钮做宽一点，是给警告那句长话留的位子，点第一下时菜单不会跳
	_start = UI.button("开始", _on_new, 320)
	box.add_child(_start)
	_start.grab_focus()
	if Game.has_save():
		box.add_child(UI.button("继续", _on_continue))
	box.add_child(UI.button("退出", func() -> void: get_tree().quit()))


## 有存盘时开新档会把它盖掉，所以要点两下：第一下换成警告，第二下才真的开。
func _on_new() -> void:
	if Game.has_save() and not _warned:
		_warned = true
		_start.text = "再点一次：盖掉旧存盘"
		return
	Game.new_game()
	Main.goto("market")


func _on_continue() -> void:
	Game.load_game()
	Main.goto("market")
