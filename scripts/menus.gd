extends Control
# Title, pause, settings, save slots, chapter select, credits and the chapter-end page.
var game: Node
var page: Control = null
var page_name: String = ""
var back_to: String = ""
var waiting_action: String = ""
var bind_buttons: Dictionary = {}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	size = Vector2(1280,720)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func clear_page() -> void:
	if page != null:
		page.queue_free()
		page = null

func close_all() -> void:
	clear_page()
	page_name = ""

func new_page(name_text: String) -> Control:
	clear_page()
	page_name = name_text
	get_parent().move_child(self,-1)
	page = Control.new()
	page.size = Vector2(1280,720)
	add_child(page)
	return page

func _unhandled_input(event: InputEvent) -> void:
	if waiting_action != "":
		if event is InputEventKey and event.pressed:
			if event.physical_keycode != KEY_ESCAPE:
				Settings.rebind(waiting_action,event.physical_keycode)
			waiting_action = ""
			open_controls()
			get_viewport().set_input_as_handled()
		return
	if page == null or not event.is_action_pressed("pause"):
		return
	get_viewport().set_input_as_handled()
	match page_name:
		"pause": resume()
		"settings","controls","slots","chapters","credits": go_back()
		"confirm": go_back()

func go_back() -> void:
	Audio.play("ui_back",-8)
	match back_to:
		"title": open_title()
		"pause": open_pause()
		"settings": open_settings(previous_settings_back)
		_: close_all()

# --- title -----------------------------------------------------------------
func open_title() -> void:
	var p := new_page("title")
	var shade := TextureRect.new()
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0,0.55,1.0])
	ramp.colors = PackedColorArray([Color(0.01,0.015,0.03,0.9),Color(0.01,0.015,0.03,0.6),Color(0.01,0.015,0.03,0.0)])
	var wash := GradientTexture2D.new()
	wash.gradient = ramp
	wash.width = 760
	wash.height = 8
	shade.texture = wash
	shade.size = Vector2(760,720)
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	p.add_child(shade)
	UIKit.label(p,"亡國의 帳簿",Vector2(90,88),20,Color("c9a877"))
	UIKit.label(p,"망국의 장부",Vector2(84,114),78,Color("f1e2c2"))
	var seal := ColorRect.new()
	seal.color = UIKit.RED
	seal.position = Vector2(92,226)
	seal.size = Vector2(54,5)
	p.add_child(seal)
	UIKit.label(p,"제1부 · 회군",Vector2(160,212),24,Color("d9cfbb"))
	var has_save: bool = not game.read_slot(game.AUTO_SLOT).is_empty()
	var y := 300.0
	var first: Button = null
	if has_save:
		first = UIKit.menu_entry(p,"이어하기",Vector2(72,y),continue_game)
		y += 50.0
	var fresh := UIKit.menu_entry(p,"처음부터",Vector2(72,y),ask_new_game)
	if first == null:
		first = fresh
	y += 50.0
	var chapter_button := UIKit.menu_entry(p,"화 선택",Vector2(72,y),open_chapters.bind("title"))
	chapter_button.disabled = int(game.profile.unlocked) == 0
	y += 50.0
	UIKit.menu_entry(p,"불러오기",Vector2(72,y),open_slots.bind("title",false))
	y += 50.0
	UIKit.menu_entry(p,"설정",Vector2(72,y),open_settings.bind("title"))
	y += 50.0
	UIKit.menu_entry(p,"제작 정보",Vector2(72,y),open_credits.bind("title"))
	y += 50.0
	UIKit.menu_entry(p,"끝내기",Vector2(72,y),func() -> void: get_tree().quit())
	UIKit.label(p,"v%s" % str(ProjectSettings.get_setting("application/config/version")),Vector2(1190,690),14,UIKit.MUTED)
	first.grab_focus()

func continue_game() -> void:
	close_all()
	game.load_slot(game.AUTO_SLOT)

func ask_new_game() -> void:
	if game.read_slot(game.AUTO_SLOT).is_empty():
		start_new()
		return
	var p := new_page("confirm")
	back_to = "title"
	UIKit.dim(p,0.7)
	var box := UIKit.panel(p,Vector2(340,250),Vector2(600,220))
	UIKit.label(box,"처음부터 시작할까요?",Vector2(32,26),24,UIKit.GOLD)
	UIKit.label(box,"자동 저장은 새 기록으로 덮어씁니다. 슬롯에 저장한 기록과 이름록은 남습니다.",Vector2(32,70),17,UIKit.TEXT,536)
	var yes := UIKit.button(box,"시작한다",Vector2(32,156),Vector2(260,44),start_new)
	UIKit.button(box,"돌아간다",Vector2(308,156),Vector2(260,44),go_back)
	yes.grab_focus()

func start_new() -> void:
	var p := new_page("notice")
	UIKit.dim(p,1.0)
	var note := UIKit.rich(p,Vector2(240,240),Vector2(800,220),21)
	note.text = "[center]이 작품은 1388년의 역사적 사건을 바탕으로 쓴 허구입니다.\n인물 대부분과 대사, 비밀 군량 장부는 창작입니다.\n\n[color=#b3a388]전쟁, 죽음, 처형, 굶주림을 다룹니다.[/color][/center]"
	await get_tree().create_timer(3.6).timeout
	close_all()
	game.new_game()

# --- pause -----------------------------------------------------------------
func open_pause() -> void:
	get_tree().paused = true
	var p := new_page("pause")
	UIKit.dim(p,0.62)
	UIKit.label(p,"잠시 멈춤",Vector2(490,126),34,Color("efdcb4"))
	UIKit.label(p,"제%d화 · %s" % [game.chapter+1,game.chapters[game.chapter].title],Vector2(490,178),18,UIKit.MUTED)
	var first := UIKit.button(p,"계속하기",Vector2(490,222),Vector2(300,46),resume)
	UIKit.button(p,"장부 보기",Vector2(490,276),Vector2(300,46),open_book_from_pause)
	UIKit.button(p,"저장",Vector2(490,330),Vector2(300,46),open_slots.bind("pause",true))
	UIKit.button(p,"불러오기",Vector2(490,384),Vector2(300,46),open_slots.bind("pause",false))
	UIKit.button(p,"설정",Vector2(490,438),Vector2(300,46),open_settings.bind("pause"))
	UIKit.button(p,"타이틀로",Vector2(490,492),Vector2(300,46),quit_to_title)
	UIKit.label(p,"자동 저장은 장면이 바뀔 때마다 이루어집니다.",Vector2(490,552),14,UIKit.MUTED)
	first.grab_focus()

func resume() -> void:
	close_all()
	get_tree().paused = false

func open_book_from_pause() -> void:
	close_all()
	game.book.open()

func quit_to_title() -> void:
	game.save_slot(game.AUTO_SLOT)
	close_all()
	game.go_to_title()

# --- save slots ------------------------------------------------------------
func open_slots(back: String, saving: bool) -> void:
	back_to = back
	var p := new_page("slots")
	UIKit.dim(p,0.72)
	var box := UIKit.panel(p,Vector2(240,110),Vector2(800,500))
	UIKit.label(box,"저장" if saving else "불러오기",Vector2(32,22),28,UIKit.GOLD)
	var slots: Array = ["1","2","3"]
	if not saving:
		slots = [game.AUTO_SLOT,"quick","1","2","3"]
	var y := 80.0
	var first: Button = null
	for slot: String in slots:
		var data: Dictionary = game.read_slot(slot)
		var title: String = {"auto":"자동 저장","quick":"빠른 저장"}.get(slot,"장부 %s" % slot)
		var text := "%s  ·  비어 있음" % title
		if not data.is_empty():
			var c: int = int(data.chapter)
			text = "%s  ·  제%d화 %s  ·  %s" % [title,c+1,game.chapters[c].title,str(data.get("saved_at","")).left(16)]
		var b := UIKit.button(box,text,Vector2(32,y),Vector2(736,50),use_slot.bind(slot,saving),17)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.disabled = data.is_empty() and not saving
		if first == null and not b.disabled:
			first = b
		y += 60.0
	var back_button := UIKit.button(box,"돌아간다",Vector2(32,436),Vector2(220,44),go_back)
	if first == null:
		first = back_button
	first.grab_focus()

func use_slot(slot: String, saving: bool) -> void:
	if saving:
		if game.save_slot(slot):
			Audio.play("stamp",-8)
		open_slots(back_to,true)
	else:
		close_all()
		game.load_slot(slot)

# --- chapters --------------------------------------------------------------
func open_chapters(back: String) -> void:
	back_to = back
	var p := new_page("chapters")
	UIKit.dim(p,0.72)
	var box := UIKit.panel(p,Vector2(200,80),Vector2(880,560))
	UIKit.label(box,"화 선택",Vector2(32,20),28,UIKit.GOLD)
	UIKit.label(box,"그 화가 시작될 때의 장부로 돌아갑니다. 어느 회차에서든 적은 이름은 이름록 집계에 남습니다.",Vector2(32,66),15,UIKit.MUTED,816)
	var first: Button = null
	for i in range(game.chapters.size()):
		var unlocked: bool = i <= int(game.profile.unlocked) and (i == 0 or game.profile.chapter_starts.has(str(i)))
		var b := UIKit.button(box,"%d화 · %s" % [i+1,game.chapters[i].title] if unlocked else "%d화 · ······" % (i+1),Vector2(32+(i%2)*416,104+int(i/2.0)*72),Vector2(400,60),pick_chapter.bind(i),17)
		b.disabled = not unlocked
		if first == null and unlocked:
			first = b
	var back_button := UIKit.button(box,"돌아간다",Vector2(32,498),Vector2(220,44),go_back)
	(first if first != null else back_button).grab_focus()

func pick_chapter(index: int) -> void:
	close_all()
	game.replay_chapter(index)

# --- settings --------------------------------------------------------------
var previous_settings_back: String = "title"

func open_settings(back: String) -> void:
	back_to = back
	previous_settings_back = back
	var p := new_page("settings")
	UIKit.dim(p,0.72)
	var box := UIKit.panel(p,Vector2(240,60),Vector2(800,600))
	UIKit.label(box,"설정",Vector2(32,20),28,UIKit.GOLD)
	var y := 66.0
	var first: Control = slider_row(box,"전체 음량",y,Settings.master,func(v: float) -> void:
		Settings.master = v
		Audio.apply_volumes())
	y += 48.0
	slider_row(box,"음악",y,Settings.music,func(v: float) -> void:
		Settings.music = v
		Audio.apply_volumes())
	y += 48.0
	slider_row(box,"효과음",y,Settings.sfx,func(v: float) -> void:
		Settings.sfx = v
		Audio.apply_volumes()
		Audio.play("ui_move",-6))
	y += 48.0
	slider_row(box,"글자 속도",y,inverse_lerp(0.5,3.0,Settings.text_speed),func(v: float) -> void: Settings.text_speed = lerpf(0.5,3.0,v))
	y += 44.0
	toggle_row(box,"전체 화면",y,Settings.fullscreen,func(on: bool) -> void:
		Settings.fullscreen = on
		Settings.apply_display())
	y += 40.0
	toggle_row(box,"대사 자동 넘김",y,Settings.auto_advance,func(on: bool) -> void: Settings.auto_advance = on)
	y += 40.0
	toggle_row(box,"화면 흔들림",y,Settings.screen_shake,func(on: bool) -> void: Settings.screen_shake = on)
	y += 40.0
	toggle_row(box,"편의 모드 — 액션 구간에서 숨이 줄지 않고 들키지 않습니다",y,Settings.assist,func(on: bool) -> void: Settings.assist = on)
	y += 40.0
	toggle_row(box,"간추린 이야기 — 침묵 묘사를 줄입니다. 끄면 원작 문장을 모두 봅니다",y,Settings.concise,func(on: bool) -> void: Settings.concise = on)
	y += 40.0
	toggle_row(box,"유혈 표현",y,Settings.gore,func(on: bool) -> void: Settings.gore = on)
	y += 46.0
	UIKit.button(box,"조작 키 바꾸기",Vector2(32,y),Vector2(300,44),open_controls)
	UIKit.button(box,"돌아간다",Vector2(468,y),Vector2(300,44),close_settings)
	first.grab_focus()

func close_settings() -> void:
	Settings.save_settings()
	go_back()

func slider_row(parent: Control, text: String, y: float, value: float, callback: Callable) -> HSlider:
	UIKit.label(parent,text,Vector2(32,y+6),18)
	var slider := HSlider.new()
	slider.position = Vector2(300,y+8)
	slider.size = Vector2(468,24)
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.05
	slider.value = value
	slider.value_changed.connect(callback)
	parent.add_child(slider)
	return slider

func toggle_row(parent: Control, text: String, y: float, value: bool, callback: Callable) -> CheckButton:
	var check := CheckButton.new()
	check.text = text
	check.position = Vector2(26,y)
	check.size = Vector2(748,40)
	check.button_pressed = value
	check.add_theme_font_override("font",UIKit.get_font())
	check.add_theme_font_size_override("font_size",18)
	check.toggled.connect(callback)
	parent.add_child(check)
	return check

func open_controls() -> void:
	back_to = "settings"
	var p := new_page("controls")
	UIKit.dim(p,0.72)
	var box := UIKit.panel(p,Vector2(240,50),Vector2(800,620))
	UIKit.label(box,"조작 키",Vector2(32,18),28,UIKit.GOLD)
	var hint := "바꿀 항목을 고른 뒤 새 키를 누르십시오. Esc는 취소입니다." if waiting_action == "" else "새 키를 누르십시오…"
	UIKit.label(box,hint,Vector2(32,62),15,UIKit.MUTED)
	var y := 96.0
	var first: Button = null
	for action: String in Settings.ACTIONS:
		var b := UIKit.button(box,"%s  ·  %s" % [Settings.ACTIONS[action][0],Settings.key_label(action)],Vector2(32,y),Vector2(736,38),begin_rebind.bind(action),17)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		if first == null:
			first = b
		y += 44.0
	UIKit.button(box,"기본값으로",Vector2(32,y+8),Vector2(240,40),func() -> void:
		Settings.reset_bindings()
		open_controls(),17)
	UIKit.button(box,"돌아간다",Vector2(528,y+8),Vector2(240,40),go_back,17)
	first.grab_focus()

func begin_rebind(action: String) -> void:
	waiting_action = action
	open_controls()

# --- credits ---------------------------------------------------------------
func open_credits(back: String) -> void:
	back_to = back
	var p := new_page("credits")
	UIKit.dim(p,0.85)
	var text := UIKit.rich(p,Vector2(240,90),Vector2(800,520),19,UIKit.TEXT,true)
	text.text = FileAccess.get_file_as_string("res://data/credits.txt")
	var b := UIKit.button(p,"돌아간다",Vector2(530,630),Vector2(220,44),go_back)
	b.grab_focus()

# --- chapter end -----------------------------------------------------------
func open_chapter_end(index: int) -> void:
	var p := new_page("chapter_end")
	var data: Dictionary = game.chapters[index]
	UIKit.dim(p,0.82)
	Audio.play_music("ledger",1.5)
	UIKit.label(p,"제%d화 끝" % (index+1),Vector2(140,70),20,UIKit.MUTED)
	UIKit.label(p,str(data.title),Vector2(140,100),42,Color("efdcb4"))
	var foot := UIKit.rich(p,Vector2(140,170),Vector2(1000,60),22,UIKit.TEXT)
	foot.text = "[i]%s[/i]" % str(data.foot)
	var st: Dictionary = game.state
	var evidence_here: int = st.evidence.filter(func(e: Dictionary) -> bool: return int(e.chapter) == index).size()
	var names_here: int = st.names.filter(func(n: Dictionary) -> bool: return int(n.chapter) == index).size()
	var names_total: int = 0
	for key: String in data.scenes:
		names_total += data.scenes[key].get("extras",[]).filter(func(x: Dictionary) -> bool: return x.has("name")).size()
	var summary := UIKit.rich(p,Vector2(140,246),Vector2(480,240),19)
	var recorded := ""
	for r: Dictionary in st.journal:
		if int(r.chapter) == index:
			recorded = "출처를 바르게 나눈 줄  %d / %d" % [int(r.right),int(r.total)]
	summary.text = "모은 증거  %d\n적은 이름  %d / %d\n%s" % [evidence_here,names_here,names_total,recorded]
	for key: String in st.get("debates",{}):
		if key.begins_with("ch%02d" % (index+1)):
			summary.text += "\n대질  %s" % ("이겼다 — 남은 신용 %d" % int(st.debates[key].credit) if st.debates[key].won else "밀려났다")
	if names_here < names_total:
		summary.text += "\n\n[color=#b3a388]길에서 말을 걸지 못한 사람이 있습니다. 화 선택으로 돌아와 다시 찾을 수 있습니다.[/color]"
	var notes: Array = data.get("archive",[])
	var note := UIKit.rich(p,Vector2(660,246),Vector2(480,260),17,UIKit.MUTED)
	note.text = "[color=#e0c28b]사료 주석[/color]\n"+str(notes[0] if not notes.is_empty() else "")
	var go := UIKit.button(p,"다음 화 — %s" % str(game.chapters[index+1].title),Vector2(140,560),Vector2(480,50),func() -> void:
		close_all()
		game.next_chapter())
	UIKit.button(p,"장부 보기",Vector2(640,560),Vector2(220,50),func() -> void: game.book.open())
	UIKit.button(p,"타이틀로",Vector2(880,560),Vector2(220,50),func() -> void:
		close_all()
		game.go_to_title())
	go.grab_focus()
