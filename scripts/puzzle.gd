extends Control
# Paper puzzles: matching issue slips against receipts, and memorising a page you must hand over.
var game: Node
var event: Dictionary = {}
var done_callback: Callable
var config: Dictionary = {}
var root: Panel
var selected: int = -1
var left_buttons: Array[Button] = []
var right_buttons: Array[Button] = []
var solved: Array = []
var result: RichTextLabel
var clock_label: Label
var remaining: float = 0.0
var answers: Dictionary = {}
var rows_done: int = 0
var finish_button: Button
var closing: bool = false

func open(owner_game: Node, ev: Dictionary, callback: Callable) -> void:
	game = owner_game
	event = ev
	done_callback = callback
	config = ev.config
	size = Vector2(1280,720)
	UIKit.dim(self,0.6)
	Audio.play_music("ledger",1.0)
	Audio.play("page",-4)
	root = UIKit.panel(self,Vector2(80,50),Vector2(1120,620),true)
	UIKit.label(root,str(ev.title),Vector2(34,22),26,UIKit.INK)
	var intro := UIKit.rich(root,Vector2(34,66),Vector2(1050,64),18,UIKit.INK_SOFT)
	intro.text = str(config.get("intro",""))
	call("build_"+str(config.kind))

func finish() -> void:
	if closing:
		return
	closing = true
	Audio.play("stamp",-6)
	var tween := create_tween()
	tween.tween_property(self,"modulate:a",0.0,0.35)
	tween.tween_callback(func() -> void:
		Audio.play_music(str(game.scene_cfg.get("music","sorrow")),1.2)
		done_callback.call()
		queue_free())

# --- crosscheck: pair an issue slip with the receipt of the same date --------
func build_crosscheck() -> void:
	UIKit.label(root,str(config.left_title),Vector2(34,134),18,UIKit.INK_SOFT)
	UIKit.label(root,str(config.right_title),Vector2(580,134),18,UIKit.INK_SOFT)
	var left: Array = config.left
	var right: Array = config.right
	for i in range(left.size()):
		var b := UIKit.button(root,str(left[i].text),Vector2(34,166+i*58),Vector2(506,50),pick_left.bind(i),17)
		left_buttons.append(b)
	for i in range(right.size()):
		var b := UIKit.button(root,str(right[i].text),Vector2(580,166+i*58),Vector2(506,50),pick_right.bind(i),17)
		right_buttons.append(b)
	result = UIKit.rich(root,Vector2(34,166+maxi(left.size(),right.size())*58+6),Vector2(1050,110),18,UIKit.INK)
	result.text = "먼저 왼쪽 문서를 고르고, 같은 날짜의 오른쪽 문서를 고른다."
	finish_button = UIKit.button(root,"대조를 마친다",Vector2(820,560),Vector2(266,44),finish,18)
	finish_button.hide()
	left_buttons[0].grab_focus()

func pick_left(index: int) -> void:
	if solved.has(index):
		return
	selected = index
	for i in range(left_buttons.size()):
		if not solved.has(i):
			left_buttons[i].modulate = Color(1.0,0.82,0.55) if i == index else Color.WHITE
	right_buttons[0].grab_focus()

func pick_right(index: int) -> void:
	if selected < 0:
		result.text = "먼저 왼쪽 문서를 고른다."
		return
	var left_item: Dictionary = config.left[selected]
	var right_item: Dictionary = config.right[index]
	if left_item.key != right_item.key:
		Audio.play("ui_back",-6)
		result.text = "[color=#8a4a2c]날짜가 다르다.[/color] 다른 날의 문서를 나란히 놓아서는 아무것도 증명되지 않는다."
		game.state.checks["misses"] = int(game.state.checks.get("misses",0))+1
		return
	Audio.play("discover",-8)
	solved.append(selected)
	left_buttons[selected].disabled = true
	right_buttons[index].disabled = true
	left_buttons[selected].modulate = Color(1,1,1,0.75)
	right_buttons[index].modulate = Color(1,1,1,0.75)
	result.text = str(left_item.found)
	selected = -1
	if solved.size() >= config.left.size():
		result.text = str(left_item.found)+"\n\n"+game.pick_text(event)
		finish_button.show()
		finish_button.grab_focus()
		return
	for i in range(left_buttons.size()):
		if not solved.has(i):
			left_buttons[i].grab_focus()
			break

# --- deduce: put the gathered clues together; the conclusion goes into the ledger ------------
var question_index: int = 0
var deduce_misses: int = 0
var option_buttons: Array[Button] = []
var question_label: RichTextLabel

func build_deduce() -> void:
	question_label = UIKit.rich(root,Vector2(34,134),Vector2(1050,90),24,UIKit.INK)
	result = UIKit.rich(root,Vector2(34,512),Vector2(1050,90),18,UIKit.INK_SOFT)
	show_question()

func show_question() -> void:
	for b: Button in option_buttons:
		b.queue_free()
	option_buttons.clear()
	var q: Dictionary = config.questions[question_index]
	question_label.text = "[color=#8a4a2c]%d / %d[/color]  %s" % [question_index+1,config.questions.size(),q.q]
	var y := 230.0
	var shuffled: Array = q.options.duplicate()
	shuffled.shuffle()
	for option: String in shuffled:
		var b := UIKit.button(root,option,Vector2(34,y),Vector2(1050,50),pick_answer.bind(option),18)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		option_buttons.append(b)
		y += 60.0
	option_buttons[0].grab_focus()

func pick_answer(option: String) -> void:
	# A second click during the closing fade must not run past the last question.
	if question_index >= config.questions.size():
		return
	var q: Dictionary = config.questions[question_index]
	if option != q.answer:
		deduce_misses += 1
		Audio.play("ui_back",-4)
		game.shake(3.0)
		result.text = "[color=#8a4a2c]앞뒤가 맞지 않는다.[/color] "+str(q.get("hint",""))
		return
	Audio.play("write",-6,0.1)
	result.text = str(q.get("note",""))
	question_index += 1
	if question_index < config.questions.size():
		show_question()
		return
	var title: String = str(config.conclusion)
	if not game.state.evidence.any(func(e: Dictionary) -> bool: return e.title == title):
		game.state.evidence.append({"title":title,"text":str(config.conclusion_text),"chapter":game.chapter,"kind":"추리"})
	game.state.checks[str(event.id)] = deduce_misses
	game.hud.toast("장부에 적었다 — %s" % title)
	Audio.play("discover",-6)
	finish()

# --- memory_see: the page is about to be taken -------------------------------
func build_memory_see() -> void:
	var y := 170.0
	for row: Array in config.rows:
		UIKit.label(root,str(row[0]),Vector2(250,y),36,UIKit.INK)
		UIKit.label(root,"곁에",Vector2(490,y+12),20,UIKit.INK_SOFT)
		UIKit.label(root,str(row[1]),Vector2(580,y),36,UIKit.RED)
		y += 86.0
	remaining = float(config.get("seconds",7))
	var bonus: Dictionary = config.get("bonus",{})
	if not bonus.is_empty() and game.condition_met(bonus):
		remaining = float(bonus.seconds)
	clock_label = UIKit.label(root,"",Vector2(34,560),20,UIKit.INK_SOFT)
	finish_button = UIKit.button(root,"다 외웠다",Vector2(820,560),Vector2(266,44),finish,18)
	finish_button.grab_focus()

func _process(dt: float) -> void:
	if str(config.get("kind","")) != "memory_see" or remaining <= 0:
		return
	remaining -= dt
	clock_label.text = "발소리가 가까워진다…  %d" % ceili(maxf(remaining,0.0))
	if remaining <= 0:
		finish()

# --- memory_recall: write down what you think you saw ------------------------
func build_memory_recall() -> void:
	var y := 150.0
	var first: Button = null
	for r in range(config.rows.size()):
		var row: Array = config.rows[r]
		UIKit.label(root,"%s 곁에" % str(row[0]),Vector2(80,y+8),26,UIKit.INK)
		var x := 340.0
		for option: String in row[2]:
			var b := UIKit.button(root,option,Vector2(x,y),Vector2(150,48),answer.bind(r,option),20)
			b.set_meta("row",r)
			b.set_meta("value",option)
			left_buttons.append(b)
			x += 166.0
			if first == null:
				first = b
		y += 84.0
	result = UIKit.rich(root,Vector2(80,430),Vector2(960,100),18,UIKit.INK_SOFT)
	result.text = "맨 위에 적는다 — [color=#8a4a2c]기억에 의한 복원, 원문 대조 필요.[/color]"
	finish_button = UIKit.button(root,"이대로 적는다",Vector2(820,560),Vector2(266,44),finish_recall,18)
	finish_button.disabled = true
	first.grab_focus()

func answer(row: int, value: String) -> void:
	answers[row] = value
	Audio.play("write",-10,0.1)
	for b: Button in left_buttons:
		if int(b.get_meta("row")) == row:
			b.modulate = Color(1.0,0.82,0.55) if b.get_meta("value") == value else Color(1,1,1,0.65)
	finish_button.disabled = answers.size() < config.rows.size()
	if not finish_button.disabled:
		finish_button.grab_focus()

func finish_recall() -> void:
	var right := 0
	var written: Array = []
	for r in range(config.rows.size()):
		var row: Array = config.rows[r]
		written.append([row[0],answers[r]])
		if answers[r] == row[1]:
			right += 1
	game.state.memory = {"perfect":right == config.rows.size(),"right":right,"written":written}
	finish()
