extends Control
# Everything drawn over the world during play: dialogue, choices, prompts, fades.
signal advanced
signal chosen(index: int)
const PAGE_CHARS := 118
const PORTRAIT_ORDER := ["강윤","손도익","한언석","유서련","유정현","정무생"]
var portraits: Dictionary = {}
var chapter_label: Label
var objective_panel: Panel
var objective_label: Label
var place_label: Label
var prompt_label: Label
var toast_label: Label
var toast_time: float = 0.0
var tip_label: Label
var tip_time: float = 0.0
var breath_row: Label
var alert_label: Label
var alert_time: float = 0.0
var action_hint: Label
var top_bar: ColorRect
var bottom_bar: ColorRect
var fade_rect: ColorRect
var flash_rect: ColorRect
var cine_dim: ColorRect
var cine_text: RichTextLabel
var cine_hint: Label
var box: Panel
var portrait: TextureRect
var name_label: Label
var name_seal: ColorRect
var words: RichTextLabel
var more: Label
var choice_panel: Panel
var choice_prompt: RichTextLabel
var choice_buttons: Array[Button] = []
var backlog_panel: Panel
var backlog_text: RichTextLabel
var backlog: Array[String] = []
var pages: Array[String] = []
var page: int = 0
var reveal: float = 0.0
var mode: String = ""  # "", "box", "cine"
var auto_clock: float = 0.0
var card: Control
var card_title: Label
var card_sub: Label
var card_num: Label
var fade_tween: Tween = null
var close_up_dim: ColorRect
var close_up_rect: TextureRect
var prop_view: Control
var caption_label: Label

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	build_portraits()
	build_world_hud()
	build_cinema()
	build_dialogue()
	build_choices()
	build_backlog()
	build_card()
	build_closeups()
	flash_rect = make_rect(Color(0,0,0,0))
	fade_rect = make_rect(Color(0.02,0.03,0.04,1))
	var ink := ShaderMaterial.new()
	ink.shader = load("res://scripts/ink_fade.gdshader")
	var noise := NoiseTexture2D.new()
	var fast := FastNoiseLite.new()
	fast.frequency = 0.012
	fast.fractal_octaves = 5
	noise.noise = fast
	noise.seamless = true
	noise.normalize = true
	ink.set_shader_parameter("noise",noise)
	fade_rect.material = ink
	# Chapter cards sit above the fade, or they would be hidden behind the black they appear on.
	move_child(card,-1)

func make_rect(color: Color) -> ColorRect:
	var rect := ColorRect.new()
	rect.color = color
	rect.size = Vector2(1280,720)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(rect)
	return rect

func build_portraits() -> void:
	var atlas: Texture2D = load("res://art/portraits_v10.png")
	for i in range(PORTRAIT_ORDER.size()):
		var face := AtlasTexture.new()
		face.atlas = atlas
		face.region = Rect2((i%3)*512,int(i/3.0)*512,512,512)
		portraits[PORTRAIT_ORDER[i]] = face
	portraits["오탁"] = load("res://art/otak_worried.png")
	var cast: Texture2D = load("res://art/cast_v10.png")
	var yeonhwa := AtlasTexture.new()
	yeonhwa.atlas = cast
	yeonhwa.region = Rect2(1165,650,125,125)
	portraits["연화"] = yeonhwa
	var soldier := AtlasTexture.new()
	soldier.atlas = load("res://art/guard.png")
	soldier.region = Rect2(70,8,130,130)
	for who: String in ["군사","서원길","구금소 보초","배급 담당","군량 담당","군관"]:
		portraits[who] = soldier

func build_world_hud() -> void:
	chapter_label = UIKit.label(self,"",Vector2(36,26),16,Color("d8c8a8"))
	chapter_label.add_theme_color_override("font_outline_color",Color(0,0,0,0.8))
	chapter_label.add_theme_constant_override("outline_size",4)
	objective_panel = Panel.new()
	objective_panel.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	objective_panel.position = Vector2(780,22)
	objective_panel.size = Vector2(470,40)
	add_child(objective_panel)
	objective_label = UIKit.label(objective_panel,"",Vector2(0,6),18,UIKit.TEXT,470)
	objective_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	objective_label.add_theme_color_override("font_outline_color",Color(0,0,0,0.85))
	objective_label.add_theme_constant_override("outline_size",5)
	place_label = UIKit.label(self,"",Vector2(0,92),22,UIKit.GOLD)
	place_label.size.x = 1280
	place_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	place_label.add_theme_color_override("font_outline_color",Color(0,0,0,0.85))
	place_label.add_theme_constant_override("outline_size",5)
	place_label.modulate.a = 0.0
	prompt_label = UIKit.label(self,"",Vector2(0,596),21,Color("f7dda6"))
	prompt_label.size.x = 1280
	prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt_label.add_theme_color_override("font_outline_color",Color(0,0,0,0.9))
	prompt_label.add_theme_constant_override("outline_size",5)
	toast_label = UIKit.label(self,"",Vector2(0,640),18,Color("efd7a5"))
	toast_label.size.x = 1280
	toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_label.add_theme_color_override("font_outline_color",Color(0,0,0,0.9))
	toast_label.add_theme_constant_override("outline_size",5)
	tip_label = UIKit.label(self,"",Vector2(36,672),16,Color("d7cbb2"))
	tip_label.add_theme_color_override("font_outline_color",Color(0,0,0,0.9))
	tip_label.add_theme_constant_override("outline_size",4)
	breath_row = UIKit.label(self,"",Vector2(36,54),22,Color("e4d0a0"))
	breath_row.add_theme_color_override("font_outline_color",Color(0,0,0,0.9))
	breath_row.add_theme_constant_override("outline_size",4)
	alert_label = UIKit.label(self,"",Vector2(36,170),28,Color("ff8a68"))
	alert_label.add_theme_color_override("font_outline_color",Color(0,0,0,0.9))
	alert_label.add_theme_constant_override("outline_size",6)
	action_hint = UIKit.label(self,"",Vector2(0,640),17,Color("efe4cc"))
	action_hint.size.x = 1280
	action_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	action_hint.add_theme_color_override("font_outline_color",Color(0,0,0,0.9))
	action_hint.add_theme_constant_override("outline_size",4)
	action_hint.position.y = 680

func build_cinema() -> void:
	cine_dim = make_rect(Color(0.01,0.02,0.03,0.0))
	top_bar = make_rect(Color.BLACK)
	top_bar.size = Vector2(1280,74)
	top_bar.position.y = -74
	bottom_bar = make_rect(Color.BLACK)
	bottom_bar.size = Vector2(1280,74)
	bottom_bar.position.y = 720
	cine_text = UIKit.rich(self,Vector2(170,478),Vector2(940,150),24,Color("efe6d4"))
	cine_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cine_text.hide()
	cine_hint = UIKit.label(self,"▼",Vector2(1120,620),18,UIKit.GOLD)
	cine_hint.hide()

func build_dialogue() -> void:
	box = Panel.new()
	box.position = Vector2(0,528)
	box.size = Vector2(1280,192)
	var wash := StyleBoxTexture.new()
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0,0.22,1.0])
	ramp.colors = PackedColorArray([Color(0.02,0.025,0.03,0.0),Color(0.02,0.025,0.03,0.86),Color(0.015,0.02,0.025,0.97)])
	var wash_tex := GradientTexture2D.new()
	wash_tex.gradient = ramp
	wash_tex.fill_from = Vector2(0,0)
	wash_tex.fill_to = Vector2(0,1)
	wash_tex.width = 8
	wash_tex.height = 192
	wash.texture = wash_tex
	box.add_theme_stylebox_override("panel",wash)
	add_child(box)
	box.gui_input.connect(on_box_input)
	portrait = TextureRect.new()
	portrait.position = Vector2(56,26)
	portrait.size = Vector2(152,152)
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(portrait)
	name_seal = ColorRect.new()
	name_seal.color = UIKit.RED
	name_seal.size = Vector2(5,24)
	box.add_child(name_seal)
	name_label = UIKit.label(box,"",Vector2(238,30),22,Color("e6c78b"))
	words = UIKit.rich(box,Vector2(238,66),Vector2(960,110),21)
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	more = UIKit.label(box,"▼",Vector2(1208,160),18,UIKit.GOLD)
	box.hide()

func build_choices() -> void:
	choice_panel = UIKit.panel(self,Vector2(250,250),Vector2(780,300))
	UIKit.label(choice_panel,"어떻게 할 것인가",Vector2(26,16),15,UIKit.MUTED)
	choice_prompt = UIKit.rich(choice_panel,Vector2(26,44),Vector2(728,62),20)
	for i in range(3):
		var b := UIKit.button(choice_panel,"",Vector2(24,112+i*60),Vector2(732,52),on_choice.bind(i),18)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		choice_buttons.append(b)
	choice_panel.hide()

func build_backlog() -> void:
	backlog_panel = UIKit.panel(self,Vector2(150,60),Vector2(980,600))
	UIKit.label(backlog_panel,"지난 대화",Vector2(28,18),22,UIKit.GOLD)
	backlog_text = UIKit.rich(backlog_panel,Vector2(28,60),Vector2(924,520),19,UIKit.TEXT,true)
	backlog_panel.hide()

func build_card() -> void:
	card = Control.new()
	card.size = Vector2(1280,720)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(card)
	var rule := ColorRect.new()
	rule.color = UIKit.RED
	rule.position = Vector2(610,372)
	rule.size = Vector2(60,3)
	card.add_child(rule)
	card_num = UIKit.label(card,"",Vector2(0,250),22,UIKit.MUTED)
	card_title = UIKit.label(card,"",Vector2(0,290),56,Color("efdcb4"))
	card_sub = UIKit.label(card,"",Vector2(0,392),20,UIKit.MUTED)
	for l: Label in [card_num,card_title,card_sub]:
		l.size.x = 1280
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	card.modulate.a = 0.0

# --- cinema: a large still of a face, a held object, a line of type -------------
func build_closeups() -> void:
	close_up_dim = make_rect(Color(0.02,0.02,0.03,0.0))
	move_child(close_up_dim,top_bar.get_index())
	close_up_rect = TextureRect.new()
	close_up_rect.size = Vector2(720,720)
	close_up_rect.position = Vector2(280,0)
	close_up_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	close_up_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	close_up_rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	close_up_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	close_up_rect.modulate.a = 0.0
	close_up_rect.pivot_offset = Vector2(360,300)
	add_child(close_up_rect)
	move_child(close_up_rect,top_bar.get_index())
	prop_view = Prop.new()
	prop_view.size = Vector2(1280,720)
	prop_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prop_view.modulate.a = 0.0
	add_child(prop_view)
	move_child(prop_view,top_bar.get_index())
	caption_label = UIKit.label(self,"",Vector2(0,664),20,Color("efe6d4"))
	caption_label.size.x = 1280
	caption_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption_label.modulate.a = 0.0

func close_up(who: String) -> void:
	if not portraits.has(who):
		return
	close_up_rect.texture = portraits[who]
	close_up_rect.scale = Vector2(1.0,1.0)
	var tween := create_tween().set_parallel(true)
	tween.tween_property(close_up_rect,"modulate:a",1.0,0.6)
	tween.tween_property(close_up_dim,"color:a",0.72,0.6)
	tween.tween_property(close_up_rect,"scale",Vector2(1.09,1.09),7.0)

func close_up_off() -> void:
	if close_up_rect != null and close_up_rect.modulate.a > 0.0:
		var tween := create_tween().set_parallel(true)
		tween.tween_property(close_up_rect,"modulate:a",0.0,0.5)
		tween.tween_property(close_up_dim,"color:a",0.0,0.5)

func show_prop(kind: String, text: String="") -> void:
	prop_view.kind = kind
	prop_view.label_text = text
	prop_view.queue_redraw()
	create_tween().tween_property(prop_view,"modulate:a",1.0,0.5)

func hide_prop() -> void:
	create_tween().tween_property(prop_view,"modulate:a",0.0,0.4)

func show_caption(text: String) -> void:
	caption_label.text = text
	create_tween().tween_property(caption_label,"modulate:a",1.0,0.4)

func hide_caption() -> void:
	create_tween().tween_property(caption_label,"modulate:a",0.0,0.4)

class Prop extends Control:
	var kind: String = ""
	var label_text: String = ""
	func _draw() -> void:
		draw_rect(Rect2(0,0,1280,720),Color(0.02,0.02,0.03,0.82))
		var c := Vector2(640,350)
		match kind:
			"wood_face":
				draw_circle(c,132,Color("7c5a35"))
				draw_circle(c+Vector2(-6,-8),118,Color("9b7545"))
				for i in range(9):
					draw_arc(c+Vector2(10,20),40.0+i*11.0,0.4,2.6,18,Color("86623a"),2)
				draw_circle(c+Vector2(-48,-42),15,Color("2d1e10"))
				draw_circle(c+Vector2(46,-20),12,Color("2d1e10"))
				draw_arc(c+Vector2(-2,26),58,0.35,2.55,20,Color("2d1e10"),8)
			"tag":
				draw_rect(Rect2(c.x-82,c.y-190,164,380),Color("5d4528"))
				draw_rect(Rect2(c.x-70,c.y-178,140,356),Color("856440"))
				draw_circle(c+Vector2(0,-152),11,Color("20150b"))
				var font: Font = UIKit.get_font()
				var y := -80.0
				for ch: String in label_text:
					draw_string(font,c+Vector2(-30,y),ch,HORIZONTAL_ALIGNMENT_LEFT,-1,60,Color("2a1c0e"))
					y += 88.0
			"page":
				draw_rect(Rect2(c.x-300,c.y-210,600,420),Color("d8c49f"))
				draw_rect(Rect2(c.x-296,c.y-206,592,412),Color("cdb88f"),false,2)
				UIKit.get_font()
				draw_string(UIKit.get_font(),c+Vector2(-250,-110),label_text,HORIZONTAL_ALIGNMENT_LEFT,520,34,Color("2a1c0e"))

# --- animated helpers ------------------------------------------------------
func fade_to(alpha: float, duration: float) -> Tween:
	# Only one fade at a time: an old one still running would fight the new one.
	if fade_tween != null and fade_tween.is_valid():
		fade_tween.kill()
	fade_tween = create_tween()
	fade_tween.tween_property(fade_rect,"color:a",alpha,duration)
	return fade_tween

func set_black() -> void:
	if fade_tween != null and fade_tween.is_valid():
		fade_tween.kill()
	fade_rect.color.a = 1.0

func flash(color: Color) -> void:
	flash_rect.color = color
	create_tween().tween_property(flash_rect,"color:a",0.0,0.28)

func letterbox(on: bool, duration: float=0.5) -> void:
	var tween := create_tween().set_parallel(true)
	tween.tween_property(top_bar,"position:y",0.0 if on else -74.0,duration)
	tween.tween_property(bottom_bar,"position:y",646.0 if on else 720.0,duration)
	tween.tween_property(cine_dim,"color:a",0.32 if on else 0.0,duration)

func show_place(text: String) -> void:
	place_label.text = text
	var tween := create_tween()
	tween.tween_property(place_label,"modulate:a",1.0,0.5)
	tween.tween_interval(2.2)
	tween.tween_property(place_label,"modulate:a",0.0,0.8)

func show_card(num: String, title: String, sub: String) -> void:
	card_num.text = num
	card_title.text = title
	card_sub.text = sub
	create_tween().tween_property(card,"modulate:a",1.0,0.7)

func hide_card() -> void:
	create_tween().tween_property(card,"modulate:a",0.0,0.5)

func toast(text: String, seconds: float=3.2) -> void:
	toast_label.text = text
	toast_time = seconds

func tip(text: String, seconds: float=7.0) -> void:
	tip_label.text = text
	tip_time = seconds

func alert_left(text: String) -> void:
	alert_label.text = text
	alert_time = 1.1

func set_action_hint(text: String) -> void:
	action_hint.text = text

func show_breath(value: int, maximum: int, visible_row: bool) -> void:
	breath_row.visible = visible_row
	breath_row.text = "숨  "+"●".repeat(maxi(value,0))+"○".repeat(maxi(maximum-value,0))

func hide_breath() -> void:
	breath_row.hide()

func show_world_hud(on: bool) -> void:
	chapter_label.visible = on
	objective_panel.visible = on and objective_label.text != ""
	prompt_label.visible = on
	if not on:
		prompt_label.text = ""

func set_objective(text: String) -> void:
	objective_label.text = text
	objective_panel.visible = text != "" and chapter_label.visible

# --- dialogue --------------------------------------------------------------
static func paginate(text: String) -> Array[String]:
	var result: Array[String] = []
	var rest := text.strip_edges()
	while rest.length() > PAGE_CHARS:
		var cut := -1
		for mark: String in [". ","? ","! ","… ","” "]:
			cut = maxi(cut,rest.rfind(mark,PAGE_CHARS))
		if cut < 40:
			cut = rest.rfind(" ",PAGE_CHARS)
			if cut < 40:
				cut = PAGE_CHARS
		else:
			cut += 1
		result.append(rest.left(cut).strip_edges())
		rest = rest.substr(cut).strip_edges()
	result.append(rest)
	return result

func open_box(who: String, text: String, voice: String="") -> void:
	mode = "box"
	pages = paginate(text)
	page = 0
	cine_text.hide()
	cine_hint.hide()
	box.show()
	portrait.visible = portraits.has(who)
	if portrait.visible:
		portrait.texture = portraits[who]
	var left: float = 238.0 if portrait.visible else 120.0
	name_label.position.x = left+14.0
	name_seal.position = Vector2(left,33)
	name_seal.visible = who != ""
	words.position.x = left
	words.size.x = 1200.0-left
	name_label.text = who+("  ·  마음속" if voice == "thought" else "")
	name_label.visible = who != ""
	words.position.y = 66.0 if who != "" else 56.0
	var ink := Color("c9d2d6") if voice == "thought" else (Color("d9d3c4") if who == "" else UIKit.TEXT)
	words.add_theme_color_override("default_color",ink)
	backlog.append("[color=#dcbc7f]%s[/color]  %s" % [who,text] if who != "" else text)
	if backlog.size() > 240:
		backlog.pop_front()
	show_page()

func open_cine(text: String) -> void:
	mode = "cine"
	pages = paginate(text)
	page = 0
	box.hide()
	cine_text.show()
	backlog.append("[color=#a89a80]%s[/color]" % text)
	show_page()

func target_label() -> RichTextLabel:
	return cine_text if mode == "cine" else words

func show_page() -> void:
	var r := target_label()
	r.text = pages[page]
	r.visible_characters = 0
	reveal = 0.0
	auto_clock = 0.0
	more.hide()
	cine_hint.hide()

func close_text() -> void:
	mode = ""
	box.hide()
	cine_text.hide()
	cine_hint.hide()

func page_done() -> bool:
	var r := target_label()
	return r.visible_characters < 0 or r.visible_characters >= r.get_total_character_count()

# Returns true while there is more to read.
func press_advance() -> void:
	if mode == "":
		return
	if not page_done():
		target_label().visible_characters = -1
		reveal = 99999.0
		return
	page += 1
	if page < pages.size():
		Audio.play("page",-16,0.1)
		show_page()
		return
	advanced.emit()

func on_box_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		press_advance()

func _process(dt: float) -> void:
	if mode != "":
		var r := target_label()
		if r.visible_characters >= 0:
			reveal += dt*46.0*Settings.text_speed
			r.visible_characters = int(reveal)
			if r.visible_characters >= r.get_total_character_count():
				r.visible_characters = -1
		var done := page_done()
		more.visible = mode == "box" and done and fmod(Time.get_ticks_msec()/500.0,2.0) < 1.4
		cine_hint.visible = mode == "cine" and done and fmod(Time.get_ticks_msec()/500.0,2.0) < 1.4
		if done and Settings.auto_advance:
			auto_clock += dt
			if auto_clock > 1.2+pages[page].length()*0.035:
				press_advance()
	toast_time = maxf(0.0,toast_time-dt)
	toast_label.visible = toast_time > 0
	tip_time = maxf(0.0,tip_time-dt)
	tip_label.visible = tip_time > 0
	alert_time = maxf(0.0,alert_time-dt)
	alert_label.visible = alert_time > 0

func _unhandled_input(event: InputEvent) -> void:
	if backlog_panel.visible and (event.is_action_pressed("backlog") or event.is_action_pressed("pause") or event.is_action_pressed("interact")):
		backlog_panel.hide()
		get_viewport().set_input_as_handled()
	elif mode != "" and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		press_advance()

func toggle_backlog() -> void:
	backlog_panel.visible = not backlog_panel.visible
	if backlog_panel.visible:
		backlog_text.text = "\n\n".join(backlog.slice(-80))
		backlog_text.scroll_to_line(backlog_text.get_line_count())

# --- choices ---------------------------------------------------------------
func show_choices(prompt: String, options: Array) -> void:
	choice_prompt.text = prompt
	for i in range(choice_buttons.size()):
		choice_buttons[i].visible = i < options.size()
		if i < options.size():
			choice_buttons[i].text = "%d   %s" % [i+1,str(options[i])]
	choice_panel.show()
	choice_buttons[0].grab_focus()

func on_choice(index: int) -> void:
	choice_panel.hide()
	chosen.emit(index)
