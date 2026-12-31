extends Node
## 搭界面的零碎帮手。全是色块加系统字体，不放图片。

const BG := Color("17171d")
const PANEL := Color("26262f")
const PANEL_EDGE := Color("4a4a5a")
const ACCENT := Color("e8c268")
const TEXT := Color("ececec")
const DIM := Color("9494a2")
const SOFT := Color("c2c2cc")
const OK := Color("7bc47f")
const BAD := Color("d9575c")


func label(text: String, font_size: int = 22, color: Color = TEXT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	return l


func button(text: String, on_pressed: Callable, min_width: float = 220.0) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(min_width, 44)
	b.pressed.connect(on_pressed)
	return b


func panel() -> PanelContainer:
	var p := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = PANEL
	style.border_color = PANEL_EDGE
	style.set_border_width_all(2)
	style.set_corner_radius_all(6)
	style.set_content_margin_all(24)
	p.add_theme_stylebox_override("panel", style)
	return p


## 让一块界面铺满它的上一级。只设锚点不归零偏移的话，尺寸其实没撑开。
func fill(control: Control) -> Control:
	control.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return control


func backdrop() -> ColorRect:
	var r := deco(BG)
	fill(r)
	return r


## 一块只管显示的色块，鼠标从它身上穿过去。画面上不打算让人点的东西都用它：
## 色块默认会拦下鼠标，垫在按钮或对话框底下时会把点击吞掉。
func deco(color: Color, size: Vector2 = Vector2.ZERO) -> ColorRect:
	var r := ColorRect.new()
	r.color = color
	r.size = size
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


## 把 node 的第 keep 个之后的子节点全部摘下来，这一帧结束时再释放。
## 按钮的回调里也能调：正在发信号的节点当场释放会被 Godot 拒绝，摘下来不会。
func clear(node: Node, keep: int = 0) -> void:
	var children := node.get_children()
	for i in range(children.size() - 1, keep - 1, -1):
		node.remove_child(children[i])
		children[i].queue_free()


func vspace(px: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, px)
	return c


## 一块色块，顶上写一行字。占位的角色、NPC、设施都画成它。
func block(color: Color, block_size: Vector2, caption: String = "") -> Node2D:
	var root := Node2D.new()
	var rect := deco(color, block_size)
	rect.position = -block_size / 2.0
	root.add_child(rect)
	if caption != "":
		var l := label(caption, 18)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.position = Vector2(-block_size.x / 2.0, block_size.y / 2.0 + 4)
		l.size = Vector2(block_size.x, 24)
		root.add_child(l)
	return root
