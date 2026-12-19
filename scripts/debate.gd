extends Control
# 장부 대질: hear a statement, press it for more, or lay a page of the ledger against it.
# Being wrong costs credit. Credit gone means losing the room, which changes who survives.
const Book := preload("res://scripts/book.gd")
var game: Node
var event: Dictionary = {}
var config: Dictionary = {}
var done_callback: Callable
var credit: int = 4
var stage_index: int = 0
var statement_index: int = 0
var misses_here: int = 0
var finished: bool = false
var queue: Array = []
var after_say: Callable
var name_label: Label
var text_box: RichTextLabel
var counter: Label
var seals: Label
var title_label: Label
var left_face: TextureRect
var right_face: TextureRect
var row: Control
var go_on: Button
var press_button: Button
var present_button: Button
var picker: Panel
var picker_list: VBoxContainer
var picker_detail: RichTextLabel
var stamp: Label
var pressed_marks: Dictionary = {}
var unlocked: Dictionary = {}
var unlocked_keys: Dictionary = {}
var tutorial: bool = false
var tutorial_step: int = 0
var tutorial_turns: int = 0
var tutorial_misses: int = 0
var coach: RichTextLabel
var prev_button: Button
var next_button: Button

func open(owner_game: Node, ev: Dictionary, callback: Callable) -> void:
	game = owner_game
	event = ev
	config = ev.config
	done_callback = callback
	size = Vector2(1280,720)
	UIKit.dim(self,0.8)
	Audio.play_music("tension",1.0)
	Audio.play("gong",-10)
	build()
	credit = int(config.get("credit",4))
	tutorial = config.get("tutorial_coach",[]).size() > 0
	var intro: Array = config.get("intro",[])
	if config.get("audit",false):
		say(intro,start_audit)
	else:
		say(intro,show_stage)
	refresh_seals()

func build() -> void:
	title_label = UIKit.label(self,str(event.title),Vector2(0,26),26,UIKit.GOLD)
	title_label.size.x = 1280
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UIKit.label(self,"걸린 것 — "+str(config.get("stake","")),Vector2(0,62),16,UIKit.MUTED).size.x = 1280
	get_child(-1).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	seals = UIKit.label(self,"",Vector2(0,88),22,Color("c9503a"))
	seals.size.x = 1280
	seals.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	left_face = face(Vector2(70,170))
	left_face.texture = game.hud.portraits.get("강윤")
	right_face = face(Vector2(970,170))
	right_face.texture = game.hud.portraits.get(str(config.get("portrait",config.opponent)))
	right_face.modulate = Color(config.get("portrait_tint","ffffff"))
	UIKit.label(self,"강윤",Vector2(70,416),19,UIKit.TEXT)
	UIKit.label(self,str(config.opponent),Vector2(970,416),19,UIKit.TEXT)
	var board := UIKit.panel(self,Vector2(330,170),Vector2(620,290),true)
	name_label = UIKit.label(board,"",Vector2(28,18),20,Color("8a3a22"))
	counter = UIKit.label(board,"",Vector2(500,20),16,UIKit.INK_SOFT)
	text_box = UIKit.rich(board,Vector2(28,56),Vector2(564,220),23,UIKit.INK)
	row = Control.new()
	row.position = Vector2(200,500)
	add_child(row)
	prev_button = UIKit.button(row,"◀ 앞 진술",Vector2(0,0),Vector2(170,54),turn.bind(-1),18)
	press_button = UIKit.button(row,"캐묻는다",Vector2(190,0),Vector2(240,54),press_statement,20)
	present_button = UIKit.button(row,"장부를 내민다",Vector2(450,0),Vector2(240,54),open_picker,20)
	next_button = UIKit.button(row,"뒤 진술 ▶",Vector2(710,0),Vector2(170,54),turn.bind(1),18)
	go_on = UIKit.button(self,"계속",Vector2(540,500),Vector2(200,54),next_line,20)
	UIKit.label(self,"거짓을 찾아 맞는 기록을 내밀 것  ·  틀리면 신용이 깎인다",Vector2(0,580),15,UIKit.MUTED).size.x = 1280
	get_child(-1).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	build_picker()
	stamp = UIKit.label(self,"대조",Vector2(490,200),110,Color("c7362a"))
	stamp.pivot_offset = Vector2(150,70)
	stamp.modulate.a = 0.0

func face(pos: Vector2) -> TextureRect:
	var t := TextureRect.new()
	t.position = pos
	t.size = Vector2(240,240)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	add_child(t)
	return t

func build_picker() -> void:
	picker = UIKit.panel(self,Vector2(150,70),Vector2(980,580),true)
	UIKit.label(picker,"어느 기록을 내밀까",Vector2(30,18),24,UIKit.INK)
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(30,62)
	scroll.size = Vector2(430,450)
	picker.add_child(scroll)
	picker_list = VBoxContainer.new()
	picker_list.custom_minimum_size.x = 410
	picker_list.add_theme_constant_override("separation",6)
	scroll.add_child(picker_list)
	picker_detail = UIKit.rich(picker,Vector2(490,70),Vector2(460,430),19,UIKit.INK)
	UIKit.button(picker,"도로 넣는다",Vector2(690,520),Vector2(260,44),close_picker,17)
	picker.hide()

func refresh_seals() -> void:
	if tutorial:
		return
	seals.text = "신용  "+"■ ".repeat(maxi(credit,0))

func stage() -> Dictionary:
	return config.stages[stage_index]

# --- saying things -------------------------------------------------------------
func say(lines: Array, then: Callable) -> void:
	queue = lines.duplicate()
	after_say = then
	row.hide()
	go_on.show()
	counter.text = ""
	next_line()

func next_line() -> void:
	if queue.is_empty():
		go_on.hide()
		var cb := after_say
		after_say = Callable()
		if cb.is_valid():
			cb.call()
		return
	var line: Array = queue.pop_front()
	name_label.text = str(line[0])
	text_box.text = str(line[1])
	go_on.grab_focus()
	Audio.play("page",-16,0.1)
	var speaker: String = str(line[0])
	left_face.modulate.a = 1.0 if speaker == "강윤" or speaker == "" else 0.5
	right_face.modulate.a = 1.0 if speaker != "강윤" else 0.5

# --- testimony -----------------------------------------------------------------
func show_stage() -> void:
	statement_index = 0
	misses_here = 0
	row.show()
	go_on.hide()
	show_statement()
	if tutorial:
		seals.text = "연습이다 — 신용은 깎이지 않는다"
		apply_tutorial()

# The practice round is taught one control at a time, in Doik's voice.
func apply_tutorial() -> void:
	var lines: Array = config.tutorial_coach
	if tutorial_step >= lines.size():
		return
	coach_line(str(lines[tutorial_step]))
	prev_button.disabled = tutorial_step != 0
	next_button.disabled = tutorial_step == 1
	press_button.disabled = tutorial_step != 1
	present_button.disabled = tutorial_step != 2
	for b: Button in [prev_button,next_button,press_button,present_button]:
		b.modulate = Color(1,1,1)
	var lit: Button = [next_button,press_button,present_button][tutorial_step]
	var pulse := create_tween().set_loops(6)
	pulse.tween_property(lit,"modulate",Color(1.5,1.25,0.8),0.35)
	pulse.tween_property(lit,"modulate",Color(1,1,1),0.35)
	lit.grab_focus()

func coach_line(text: String) -> void:
	if coach == null:
		coach = UIKit.rich(self,Vector2(200,464),Vector2(880,34),18,Color("f0d9a8"))
	coach.text = "[center]%s[/center]" % text

func advance_tutorial() -> void:
	tutorial_step += 1
	show_statement()
	apply_tutorial()
	if tutorial_step >= config.tutorial_coach.size():
		tutorial = false

func show_statement() -> void:
	var list: Array = stage_statements()
	var st: Dictionary = list[statement_index]
	name_label.text = str(config.opponent)+"의 진술"
	counter.text = "%d / %d" % [statement_index+1,list.size()]
	text_box.text = str(st.t)
	left_face.modulate.a = 0.5
	right_face.modulate.a = 1.0
	press_button.text = "다시 캐묻는다" if pressed_marks.has(key_of(st)) else "캐묻는다"
	present_button.grab_focus()

func key_of(st: Dictionary) -> String:
	return "%d_%s" % [stage_index,str(st.t).left(10)]

# Pressing can draw out a further statement, kept per stage.
func stage_statements() -> Array:
	var list: Array = stage().statements.duplicate()
	for extra: Dictionary in unlocked.get(stage_index,[]):
		list.append(extra)
	return list

func turn(delta: int) -> void:
	if tutorial and tutorial_step == 0:
		tutorial_turns += 1
		if tutorial_turns >= 2:
			advance_tutorial()
	var count: int = stage_statements().size()
	statement_index = posmod(statement_index+delta,count)
	Audio.play("page",-14,0.1)
	show_statement()

func press_statement() -> void:
	if tutorial and tutorial_step == 1 and not stage_statements()[statement_index].has("unlock"):
		statement_index = 1
		show_statement()
		apply_tutorial()
	var st: Dictionary = stage_statements()[statement_index]
	pressed_marks[key_of(st)] = true
	var had_unlock: bool = st.has("unlock") and not unlocked_keys.has(key_of(st))
	if had_unlock:
		unlocked_keys[key_of(st)] = true
		if not unlocked.has(stage_index):
			unlocked[stage_index] = []
		unlocked[stage_index].append(st.unlock)
	say(st.get("press",[["강윤","그 말을 다시 해 보시오."],[config.opponent,"이미 말한 대로요."]]),func() -> void:
		row.show()
		if had_unlock:
			statement_index = stage_statements().size()-1
			Audio.play("discover",-8)
			game.hud.toast("새 진술이 나왔다")
			if tutorial and tutorial_step == 1:
				advance_tutorial()
				return
		show_statement())

# --- presenting ----------------------------------------------------------------
func items() -> Array:
	var out: Array = []
	for e: Dictionary in game.state.evidence:
		out.append({"title":e.title,"text":e.text})
	for extra: Dictionary in config.get("items",[]):
		if game.condition_met(extra):
			out.append({"title":extra.title,"text":extra.text,"bonus":extra.has("flag") or extra.has("met")})
	return out

func open_picker() -> void:
	for child in picker_list.get_children():
		child.queue_free()
	var first: Button = null
	var list: Array = items()
	list.reverse()
	for item: Dictionary in list:
		var b := UIKit.button(picker_list,("★ " if item.get("bonus",false) else "")+str(item.title),Vector2.ZERO,Vector2.ZERO,present.bind(str(item.title)),16)
		b.custom_minimum_size = Vector2(400,38)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.focus_entered.connect(func() -> void: picker_detail.text = "[color=#8a4a2c]%s[/color]\n\n%s" % [item.title,item.text])
		b.mouse_entered.connect(func() -> void: picker_detail.text = "[color=#8a4a2c]%s[/color]\n\n%s" % [item.title,item.text])
		if first == null:
			first = b
	picker.show()
	Audio.play("page",-6)
	if first != null:
		first.grab_focus.call_deferred()

func close_picker() -> void:
	picker.hide()
	present_button.grab_focus()

func present(title: String) -> void:
	picker.hide()
	var st: Dictionary = stage_statements()[statement_index]
	if st.get("answer",[]).has(title):
		correct(st)
	elif tutorial:
		say([["손도익",str(config.tutorial_wrong[mini(tutorial_misses,config.tutorial_wrong.size()-1)])]],func() -> void:
			tutorial_misses += 1
			row.show()
			show_statement())
	else:
		wrong()

func correct(st: Dictionary) -> void:
	Audio.play("stamp",0)
	Audio.play("gong",-12)
	game.shake(10.0)
	stamp.modulate.a = 1.0
	stamp.scale = Vector2(2.2,2.2)
	stamp.rotation = -0.12
	var tween := create_tween()
	tween.tween_property(stamp,"scale",Vector2.ONE,0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_interval(0.6)
	tween.tween_property(stamp,"modulate:a",0.0,0.25)
	recoil(right_face,1.0)
	await get_tree().create_timer(0.85).timeout
	stage_index += 1
	var then: Callable = show_stage if stage_index < config.stages.size() else win
	say(st.hit,then)

func recoil(face_rect: TextureRect, direction: float) -> void:
	var home: float = face_rect.position.x
	var tween := create_tween()
	tween.tween_property(face_rect,"position:x",home+direction*38.0,0.06)
	for i in range(4):
		tween.tween_property(face_rect,"position:x",home+direction*(16.0-i*4.0)*(1.0 if i%2 == 0 else -1.0),0.05)
	tween.tween_property(face_rect,"position:x",home,0.08)

func wrong() -> void:
	recoil(left_face,-1.0)
	credit -= 1
	misses_here += 1
	refresh_seals()
	Audio.play("hit",-4)
	game.shake(8.0)
	game.flash(Color(0.6,0.08,0.04,0.3))
	var lines: Array = [[config.opponent,str(config.get("scorn","그 종이가 이 말과 무슨 상관이오?"))]]
	if credit <= 0:
		say(lines,lose)
		return
	if misses_here >= 2 and stage().has("hint"):
		lines.append(["강윤",str(stage().hint)])
	say(lines,func() -> void:
		row.show()
		show_statement())

# --- audit: the ledger itself is put on trial ----------------------------------
func start_audit() -> void:
	var attacks: Array = []
	for record: Dictionary in game.state.journal:
		for line: Dictionary in record.lines:
			if line.tag != line["true"]:
				attacks.append(line)
	var total: int = int(game.state.total)
	var accuracy: float = float(game.state.right)/maxf(total,1)
	credit = 2+int(round(accuracy*3.0))
	if game.state.flags.has("db_ch09_win"):
		credit += 1
	refresh_seals()
	var lines: Array = [[config.opponent,"그 품속의 작은 책을 펼치시오. 업무 장부가 아니라면 더 보아야겠소."]]
	if attacks.is_empty():
		credit += 1
		lines.append([config.opponent,"…본 것과 들은 것을 나눠 적었군. 흠잡을 줄이 없소. 드문 일이오."])
		refresh_seals()
		say(lines,show_stage)
		return
	attacks.shuffle()
	for line: Dictionary in attacks.slice(0,3):
		var tag: String = Book.tag_name(str(line.tag))
		lines.append([config.opponent,"「%s」 이것을 ‘%s’이라 적었군. 정말 그렇소? 내가 대조한 바로는 아니오." % [line.t,tag]])
		lines.append(["","공들여 적은 줄이 칼이 되어 돌아왔다. 신용이 깎였다."])
	var hits: int = mini(attacks.size(),3)
	queue.clear()
	say(lines,func() -> void:
		credit = maxi(credit-hits,1)
		refresh_seals()
		Audio.play("hit",-6)
		game.shake(6.0)
		show_stage())

# --- endings -------------------------------------------------------------------
func win() -> void:
	game.state.flags.append(str(config.flag_win))
	game.state.debates[event.id] = {"won":true,"credit":credit}
	Audio.play("name",-6)
	say(config.win,finish)

func lose() -> void:
	game.state.flags.append(str(config.flag_lose))
	game.state.debates[event.id] = {"won":false,"credit":0}
	Audio.play("fail",-4)
	say(config.lose,finish)

func finish() -> void:
	if finished:
		return
	finished = true
	var tween := create_tween()
	tween.tween_property(self,"modulate:a",0.0,0.4)
	tween.tween_callback(func() -> void:
		Audio.play_music(str(game.scene_cfg.get("music","sorrow")),1.2)
		done_callback.call()
		queue_free())

func _unhandled_input(ev: InputEvent) -> void:
	if ev.is_echo():
		return
	if ev.is_action_pressed("interact"):
		var focus: Control = get_viewport().gui_get_focus_owner()
		if focus is Button and is_ancestor_of(focus):
			focus.pressed.emit()
			get_viewport().set_input_as_handled()
	elif picker.visible and ev.is_action_pressed("pause"):
		close_picker()
		get_viewport().set_input_as_handled()
	elif row.visible and not picker.visible:
		if ev.is_action_pressed("move_left"):
			turn(-1)
		elif ev.is_action_pressed("move_right"):
			turn(1)
