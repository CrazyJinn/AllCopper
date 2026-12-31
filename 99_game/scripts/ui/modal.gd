class_name Modal
extends CanvasLayer
## 盖在整个画面上的一层。对话框、暂停、背包、结算都从这里弹出，弹出时游戏暂停。

var host: Node
var busy := false:
	set(v):
		busy = v
		if is_inside_tree():
			get_tree().paused = v
var _holder: Control
var _shade: ColorRect
var _current: Control = null


func _init(host_node: Node) -> void:
	host = host_node
	layer = 10


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_holder = Control.new()
	_holder.theme = DB.theme
	UI.fill(_holder)
	_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_holder)
	# 弹出东西时垫一层暗底，把注意力收到面板上
	_shade = ColorRect.new()
	_shade.color = Color(0, 0, 0, 0.45)
	UI.fill(_shade)
	_shade.mouse_filter = Control.MOUSE_FILTER_STOP
	_shade.visible = false
	_holder.add_child(_shade)


func open(panel_node: Control) -> void:
	close()
	_current = panel_node
	_holder.add_child(panel_node)
	_shade.visible = true
	busy = true


func close() -> void:
	_shade.visible = false
	if _current != null:
		# 只摘下来，这一帧结束时再释放。关面板多半是面板自己的按钮或信号触发的，当场释放会被 Godot 拒绝。
		_holder.remove_child(_current)
		_current.queue_free()
		_current = null
	busy = false


## 放一段对话，放完才返回。
func play_lines(lines: Array) -> void:
	if lines.is_empty():
		return
	var box := DialogueBox.new(lines)
	open(box)
	await box.finished
	close()


func show_pause() -> void:
	open(PausePanel.new(host))


func show_inventory() -> void:
	open(InventoryPanel.new(host))


func show_result(summary: Dictionary) -> void:
	open(ResultPanel.new(summary))


func _unhandled_input(event: InputEvent) -> void:
	if not busy or _current == null or not _current.has_method("request_close"):
		return
	var actions: PackedStringArray = _current.get("close_actions")
	for action in actions:
		if event.is_action_pressed(action):
			get_viewport().set_input_as_handled()
			_current.request_close()
			return
