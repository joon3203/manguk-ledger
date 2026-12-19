class_name UIKit
extends RefCounted
# Shared look for every menu: dark lacquer panels, aged brass edges, ink on paper.
const GOLD := Color("e0c28b")
const TEXT := Color("ece2cf")
const MUTED := Color("b3a388")
const INK := Color("33291e")
const INK_SOFT := Color("66543d")
const RED := Color("a9352a")
static var font: Font = null

static func get_font() -> Font:
	if font == null:
		font = load("res://fonts/Korean.otf")
	return font

static func panel_style(bg: Color=Color("10171af2"), border: Color=Color("7d6747"), radius: int=3) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.set_border_width_all(1)
	style.border_width_top = 2
	style.set_corner_radius_all(radius)
	style.shadow_color = Color(0,0,0,0.45)
	style.shadow_size = 10
	return style

static func panel(parent: Node, pos: Vector2, size: Vector2, paper: bool=false) -> Panel:
	var p := Panel.new()
	p.position = pos
	p.size = size
	p.add_theme_stylebox_override("panel",panel_style(Color("d8c49f"),Color("8e7650")) if paper else panel_style())
	parent.add_child(p)
	return p

static func label(parent: Node, text: String, pos: Vector2, font_size: int=20, color: Color=TEXT, width: float=0.0) -> Label:
	var l := Label.new()
	l.text = text
	l.position = pos
	l.add_theme_font_override("font",get_font())
	l.add_theme_font_size_override("font_size",font_size)
	l.add_theme_color_override("font_color",color)
	if width > 0:
		l.size.x = width
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(l)
	return l

static func rich(parent: Node, pos: Vector2, size: Vector2, font_size: int=21, color: Color=TEXT, scroll: bool=false) -> RichTextLabel:
	var r := RichTextLabel.new()
	r.position = pos
	r.size = size
	r.bbcode_enabled = true
	r.scroll_active = scroll
	r.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	r.add_theme_font_override("normal_font",get_font())
	r.add_theme_font_size_override("normal_font_size",font_size)
	r.add_theme_color_override("default_color",color)
	r.add_theme_constant_override("line_separation",7)
	parent.add_child(r)
	return r

static func style_button(b: Button, font_size: int=19, paper: bool=false) -> void:
	b.add_theme_font_override("font",get_font())
	b.add_theme_font_size_override("font_size",font_size)
	var looks := {"normal":Color("2b2a24"),"hover":Color("5c4a31"),"pressed":Color("7a6240"),"focus":Color("5c4a31"),"disabled":Color("1b1c1b")}
	for state: String in looks:
		var style := StyleBoxFlat.new()
		style.bg_color = looks[state]
		style.border_color = GOLD if state in ["focus","hover"] else Color("8c7650")
		style.set_border_width_all(2 if state == "focus" else 1)
		style.content_margin_left = 12
		style.content_margin_right = 12
		b.add_theme_stylebox_override(state,style)
	b.add_theme_color_override("font_color",TEXT)
	b.add_theme_color_override("font_hover_color",Color("fff3d8"))
	b.add_theme_color_override("font_focus_color",Color("fff3d8"))
	b.add_theme_color_override("font_disabled_color",Color("6d675a"))
	if paper:
		b.add_theme_color_override("font_color",Color("f3e7cf"))

# Title-style entry: no box, just the text with a red mark when chosen.
static func menu_entry(parent: Node, text: String, pos: Vector2, callback: Callable) -> Button:
	var b := button(parent,text,pos,Vector2(320,44),callback,23)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	for state: String in ["normal","disabled"]:
		var plain := StyleBoxEmpty.new()
		plain.content_margin_left = 20
		b.add_theme_stylebox_override(state,plain)
	for state: String in ["hover","focus","pressed"]:
		var mark := StyleBoxFlat.new()
		mark.bg_color = Color(1.0,0.86,0.62,0.07)
		mark.border_color = RED
		mark.border_width_left = 5
		mark.content_margin_left = 20
		b.add_theme_stylebox_override(state,mark)
	b.add_theme_color_override("font_color",Color("d9cfbb"))
	return b

static func button(parent: Node, text: String, pos: Vector2, size: Vector2, callback: Callable, font_size: int=19) -> Button:
	var b := Button.new()
	b.text = text
	b.position = pos
	b.size = size
	style_button(b,font_size)
	b.focus_entered.connect(func() -> void: Audio.play("ui_move",-14))
	b.pressed.connect(func() -> void: Audio.play("ui_ok",-8))
	b.pressed.connect(callback)
	parent.add_child(b)
	return b

static func dim(parent: Node, alpha: float=0.72) -> ColorRect:
	var rect := ColorRect.new()
	rect.color = Color(0.02,0.03,0.04,alpha)
	rect.size = Vector2(1280,720)
	parent.add_child(rect)
	return rect

# 은/는, 을/를 and friends depend on whether the last syllable has a final consonant.
static func josa(word: String, with_final: String, without_final: String) -> String:
	if word.is_empty():
		return without_final
	var code := word.unicode_at(word.length()-1)
	if code < 0xAC00 or code > 0xD7A3:
		return without_final
	return with_final if (code-0xAC00)%28 != 0 else without_final
