extends Control
# The personal ledger: records, evidence, the names kept, and historical notes.
var game: Node
var tabs: Dictionary = {}
var current: String = "records"
var record_index: int = 0
var left_title: Label
var body: RichTextLabel
var side: RichTextLabel
var prev_button: Button
var next_button: Button

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	size = Vector2(1280,720)
	UIKit.dim(self,0.6)
	var paper := UIKit.panel(self,Vector2(110,60),Vector2(1060,600),true)
	var binding := Paper.new()
	binding.page_size = Vector2(1060,600)
	paper.add_child(binding)
	left_title = UIKit.label(paper,"",Vector2(34,76),24,UIKit.INK)
	var names := {"records":"기록","evidence":"증거","names":"이름록","notes":"사료"}
	var x := 30.0
	for key: String in names:
		tabs[key] = UIKit.button(paper,names[key],Vector2(x,18),Vector2(112,42),show_tab.bind(key),16)
		x += 118.0
	side = UIKit.rich(paper,Vector2(34,118),Vector2(470,410),18,Color("4a3b2a"),true)
	body = UIKit.rich(paper,Vector2(556,40),Vector2(470,490),19,UIKit.INK,true)
	prev_button = UIKit.button(paper,"← 앞 장",Vector2(34,540),Vector2(150,42),turn.bind(-1),17)
	next_button = UIKit.button(paper,"뒷 장 →",Vector2(196,540),Vector2(150,42),turn.bind(1),17)
	UIKit.button(paper,"장부를 덮는다",Vector2(790,540),Vector2(236,42),close,17)

func open() -> void:
	get_tree().paused = true
	get_parent().move_child(self,-1)
	Audio.play("page",-4)
	record_index = maxi(0,game.state.journal.size()-1)
	show()
	show_tab(current)

func close() -> void:
	hide()
	Audio.play("page",-8)
	get_tree().paused = false

func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ledger") or event.is_action_pressed("pause"):
		close()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("move_left"):
		turn(-1)
	elif event.is_action_pressed("move_right"):
		turn(1)

func turn(delta: int) -> void:
	var count: int = game.state.journal.size()
	record_index = clampi(record_index+delta,0,maxi(0,count-1))
	Audio.play("page",-12,0.1)
	if current != "records":
		show_tab("records")
	else:
		render_records()

func show_tab(key: String) -> void:
	current = key
	prev_button.visible = key == "records"
	next_button.visible = key == "records"
	for tab: String in tabs:
		tabs[tab].modulate = Color.WHITE if tab == key else Color(0.75,0.75,0.75)
	call("render_"+key)
	body.scroll_to_line(0)
	side.scroll_to_line(0)
	tabs[key].grab_focus()

static func tag_name(tag: String) -> String:
	return {"seen":"본 것","heard":"들은 것","unknown":"모르는 것"}.get(tag,"")

func render_records() -> void:
	var journal: Array = game.state.journal
	left_title.text = "공식 장부"
	if journal.is_empty():
		side.text = "아직 아무것도 적지 않았다."
		body.text = "[color=#66543d]개인 장부는 아직 비어 있다.[/color]"
		return
	var r: Dictionary = journal[record_index]
	side.text = "[color=#66543d]제%d화 · %s[/color]\n\n%s" % [int(r.chapter)+1,r.title,r.official]
	var text := "[color=#66543d]나의 기록  %d / %d[/color]\n\n" % [record_index+1,journal.size()]
	for line: Dictionary in r.lines:
		text += "[color=#8a4a2c]〔%s〕[/color] %s\n\n" % [tag_name(str(line.tag)),line.t]
	body.text = text

func render_evidence() -> void:
	left_title.text = "모은 증거  %d" % game.state.evidence.size()
	var text := ""
	var last := -1
	for e: Dictionary in game.state.evidence:
		if int(e.chapter) != last:
			last = int(e.chapter)
			text += "[color=#66543d]— 제%d화 —[/color]\n" % (last+1)
		text += "%s\n" % e.title
	side.text = text if text != "" else "아직 모은 것이 없다."
	var body_text := ""
	for e: Dictionary in game.state.evidence.slice(-12):
		body_text += "[color=#8a4a2c]%s[/color]\n%s\n\n" % [e.title,e.text]
	body.text = body_text

func render_names() -> void:
	var found: Array = game.state.names
	left_title.text = "이름록  %d / %d" % [found.size(),game.name_total]
	side.text = "공식 장부에 남지 않은 사람들.\n\n이 이름들은 놓쳐도 이야기가 멈추지 않는다. 그러나 적지 않으면 아무도 기억하지 않는다.\n\n[color=#66543d]지금까지 어느 회차에서든 적은 이름: %d[/color]" % game.profile.names.size()
	var text := ""
	for n: Dictionary in found:
		text += "[color=#8a4a2c]%s[/color] — 제%d화\n%s\n\n" % [n.name,int(n.chapter)+1,n.note]
	body.text = text if text != "" else "[color=#66543d]아직 아무 이름도 적지 않았다. 길에서 사람들에게 말을 걸어 보자.[/color]"

func render_notes() -> void:
	left_title.text = "사료와 주석"
	side.text = "이 작품은 역사적 사건을 바탕으로 쓴 허구입니다. 1388년 요동 정벌과 위화도 회군, 최영의 패배는 역사이며, 인물 대부분과 대사, 비밀 군량 장부는 창작입니다."
	var text := ""
	for i in range(game.chapter+1):
		text += "[color=#66543d]제%d화 · %s[/color]\n" % [i+1,game.chapters[i].title]
		for note: String in game.chapters[i].get("archive",[]):
			text += "%s\n\n" % note
	body.text = text

class Paper extends Node2D:
	var page_size: Vector2
	func _draw() -> void:
		var rng := RandomNumberGenerator.new()
		rng.seed = 1388
		for i in range(1400):
			var p := Vector2(rng.randf_range(8,page_size.x-8),rng.randf_range(8,page_size.y-8))
			draw_line(p,p+Vector2(rng.randf_range(1,5),0),Color(0.28,0.18,0.09,0.035),1)
		var mid: float = page_size.x/2.0+6.0
		for i in range(18):
			draw_rect(Rect2(mid+i,12,1,page_size.y-24),Color(0.25,0.16,0.08,0.16*(1.0-float(i)/18)))
			draw_rect(Rect2(mid-i,12,1,page_size.y-24),Color(0.25,0.16,0.08,0.08*(1.0-float(i)/18)))
		for y in range(60,int(page_size.y),90):
			draw_arc(Vector2(mid,y),9,0,PI,12,Color("796346"),2)
