extends Control
# The names are read out, the two ledgers are reckoned, and the player keeps a title.
var game: Node
var roll: VBoxContainer
var scroll_y: float = 720.0
var rolling: bool = false
var skip_hint: Label
var reckoned: bool = false

func open(owner_game: Node) -> void:
	game = owner_game
	size = Vector2(1280,720)
	var black := UIKit.dim(self,0.0)
	create_tween().tween_property(black,"color:a",1.0,2.5)
	game.hud.show_world_hud(false)
	Audio.play_ambient("",3.0)
	Audio.play_music("ending",3.0)
	await get_tree().create_timer(2.8).timeout
	build_roll()

func build_roll() -> void:
	roll = VBoxContainer.new()
	roll.position = Vector2(240,720)
	roll.size.x = 800
	roll.add_theme_constant_override("separation",14)
	add_child(roll)
	line("이 장부에 이름이 남은 사람들",26,UIKit.GOLD)
	gap(30)
	for person: Array in [["박주언","열아홉. 평산. 적에게도 어머니가 있는지 물었다."],["오탁","덕암리. 누렁이의 이름을 부르려 했다."],["정무생","상주. 분이에게 조금 늦겠다고 했다."],["이름 모를 군사","마지막으로 어머니를 불렀다."]]:
		line(person[0],30,Color("efdcb4"))
		line(person[1],18,UIKit.MUTED)
		gap(16)
	var flags: Array = game.state.get("flags",[])
	if flags.has("db_ch04_lose"):
		line("배춘",30,Color("efdcb4"))
		line("처결 명부의 열두 이름 가운데 하나. 강윤은 그를 명부에서 빼내지 못했다.",18,UIKit.MUTED)
		gap(16)
	var names: Array = game.state.names
	var torn: bool = flags.has("db_ch10_lose")
	if torn:
		names = names.slice(0,int(names.size()/2.0))
	for n: Dictionary in names:
		line(str(n.name),26,UIKit.TEXT)
		line(str(n.note),17,UIKit.MUTED)
		gap(12)
	if torn:
		gap(20)
		line("감찰이 찢어 간 장의 이름들은 여기 없다.",20,Color("c9503a"))
		line("강윤은 기억나는 만큼 다시 적기 시작했다.",18,UIKit.MUTED)
		gap(16)
	var lived: Array = []
	if flags.has("db_ch04_win"):
		lived.append("배춘 — 처결 명부에서 이름이 빠졌다. 어디선가 살아 있다.")
	if flags.has("db_ch06_win"):
		lived.append("이덕수 — 다리를 지켰다. 다시 대패를 잡았다.")
	if flags.has("db_ch02_win"):
		lived.append("문보 — 죽 한 솥으로 그날을 넘겼다.")
	if flags.has("db_ch03_win"):
		lived.append("개똥어멈 — 씨앗 자루를 지켰다. 다음 봄이 있다.")
	if flags.has("db_ch07_win"):
		lived.append("유정현 — 오른손이 온전하다. 아직 쓸 수 있다.")
	if not lived.is_empty():
		gap(24)
		line("강윤의 기록이 살린 사람들",24,UIKit.GOLD)
		for who: String in lived:
			line(who,18,UIKit.TEXT)
		gap(16)
	gap(40)
	line("강윤",30,Color("efdcb4"))
	line("현재 생존.",20,UIKit.TEXT)
	skip_hint = UIKit.label(self,"%s  넘기기" % Settings.key_label("interact"),Vector2(1120,680),15,UIKit.MUTED)
	rolling = true

func line(text: String, font_size: int, color: Color) -> void:
	var l := UIKit.label(roll,text,Vector2.ZERO,font_size,color)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 800

func gap(height: int) -> void:
	var spacer := Control.new()
	spacer.custom_minimum_size.y = height
	roll.add_child(spacer)

func _process(dt: float) -> void:
	if not rolling:
		return
	roll.position.y -= dt*46.0
	if roll.position.y+roll.size.y < 280.0:
		show_reckoning()

func _unhandled_input(event: InputEvent) -> void:
	if rolling and (event.is_action_pressed("interact") or event.is_action_pressed("jump")):
		show_reckoning()
		get_viewport().set_input_as_handled()

static func ledger_title(state: Dictionary) -> Array:
	var final: Dictionary = state.decisions.get("ch10_012",{})
	var effect: String = str(final.get("effect","integrity"))
	var total: int = int(state.total)
	var accuracy: float = float(state.right)/maxf(total,1)
	if effect == "memory":
		return ["사람을 적은 장부","숫자 뒤에 습관과 소망을 남겼다. 훗날 이 장부를 펴는 사람은 죄보다 얼굴을 먼저 보게 될 것이다."]
	if effect == "zeal":
		if accuracy >= 0.75:
			return ["끝까지 파고든 장부","감춘 것을 드러내는 데 모든 것을 걸었고, 출처 또한 흐트러지지 않았다. 이 장부는 위험하고, 그래서 쉽게 버려지지 않을 것이다."]
		return ["불타는 장부","감춘 것을 드러내려 했으나 들은 말과 본 것이 뒤섞였다. 적들은 그 틈부터 찌를 것이다."]
	if accuracy >= 0.75:
		return ["틀릴 수 있음을 적은 장부","본 것과 들은 것, 모르는 것을 나누었다. 이 장부는 가장 믿을 만한 증언이 될 것이다."]
	return ["흔들리며 적은 장부","나누려 애썼으나 경계가 흐려진 곳이 있다. 그럼에도 이 사람들이 살아 있었다는 사실은 남았다."]

func companion_lines() -> String:
	var st: Dictionary = game.state
	var out := ""
	var doik: int = int(st.traits.get("doik_trust",0))+int(st.traits.get("loyalty",0))
	if doik >= 2:
		out += "손도익 — 다른 부대로 떠나면서도, 강윤의 작은 장부에 자기 이름을 직접 적어 두고 갔다.\n"
	else:
		out += "손도익 — 다른 부대로 떠났다. 작별은 짧았고, 창끝에 묶은 천만 오래 보였다.\n"
	var seo: Dictionary = st.decisions.get("ch10_005",{})
	match str(seo.get("effect","")):
		"compassion": out += "유서련 — 아버지 곁에 남기로 했다. 강윤은 그 선택을 기록하지 않았다.\n"
		"zeal": out += "유서련 — 조사에 남았다. 다만 강윤에게 전처럼 먼저 말을 걸지는 않았다.\n"
		_: out += "유서련 — 스스로 정한 만큼만, 스스로 정한 날까지 함께 대조하기로 했다.\n"
	if st.get("flags",[]).has("db_ch10_win"):
		out += "작은 장부 — 감찰의 손을 지나 온전히 남았다.\n"
	elif st.get("flags",[]).has("db_ch10_lose"):
		out += "작은 장부 — 절반이 찢겨 나갔다. 남은 절반으로 다시 시작한다.\n"
	var keepsake: Dictionary = st.decisions.get("ch01_006",{})
	if str(keepsake.get("effect","")) == "care":
		out += "박주언의 군적패 — 아직 강윤의 품에 있다. 평산에 닿을 날을 기다린다.\n"
	var flags: Array = st.get("flags",[])
	if flags.has("juon_letter"):
		out += "어머니 전 — 박주언이 배운 네 글자를 강윤은 언젠가 평산으로 가져가려 한다.\n"
	if flags.has("grave_mark"):
		out += "돌의 금 — 군영 바깥 언덕에는 정무생을 찾을 사람만 알아볼 표시가 남아 있다.\n"
	if flags.has("seo_help") or flags.has("seo_news"):
		out += "찬물과 두 줄의 안부 — 서련은 그 일을 말하지 않았지만 잊지도 않았다.\n"
	return out

func show_reckoning() -> void:
	rolling = false
	reckoned = true
	if roll != null:
		roll.queue_free()
	if skip_hint != null:
		skip_hint.queue_free()
	var st: Dictionary = game.state
	var title: Array = ledger_title(st)
	var panel := Control.new()
	panel.size = Vector2(1280,720)
	add_child(panel)
	UIKit.label(panel,"제1부 끝",Vector2(120,54),20,UIKit.MUTED)
	UIKit.label(panel,str(title[0]),Vector2(120,84),44,Color("efdcb4"))
	var verdict := UIKit.rich(panel,Vector2(120,156),Vector2(1040,70),20)
	verdict.text = str(title[1])
	var minutes: int = int(float(st.playtime)/60.0)
	var stats := UIKit.rich(panel,Vector2(120,240),Vector2(460,250),19)
	stats.text = "출처를 바르게 나눈 기록  %d / %d\n모은 증거  %d\n적은 이름  %d / %d\n남긴 선택  %d\n이긴 대질  %d / 10\n걸린 시간  %d시간 %d분" % [int(st.right),int(st.total),st.evidence.size(),st.names.size(),game.name_total,st.decisions.size(),st.get("debates",{}).values().filter(func(d: Dictionary) -> bool: return d.won).size(),int(minutes/60.0),minutes%60]
	var people := UIKit.rich(panel,Vector2(620,240),Vector2(540,270),18,UIKit.TEXT)
	people.text = companion_lines()
	var book_button := UIKit.button(panel,"마지막 장부 읽기",Vector2(120,590),Vector2(320,50),func() -> void: game.book.open())
	UIKit.button(panel,"제작 정보",Vector2(460,590),Vector2(220,50),open_credits)
	UIKit.button(panel,"타이틀로",Vector2(700,590),Vector2(320,50),to_title)
	book_button.grab_focus()

func open_credits() -> void:
	game.menus.open_credits("")

func to_title() -> void:
	queue_free()
	game.go_to_title()
