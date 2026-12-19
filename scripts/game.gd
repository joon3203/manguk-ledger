extends Node2D
# The campaign's flow: steps, scenes, state, saving. See data/campaign.json for the script.
const Stage := preload("res://scripts/stage.gd")
const Player := preload("res://scripts/player.gd")
const Hud := preload("res://scripts/hud.gd")
const Encounter := preload("res://scripts/encounter.gd")
const Book := preload("res://scripts/book.gd")
const Menus := preload("res://scripts/menus.gd")
const Ledger := preload("res://scripts/ledger_writer.gd")
const Puzzle := preload("res://scripts/puzzle.gd")
const Ending := preload("res://scripts/ending.gd")
const Debate := preload("res://scripts/debate.gd")
const REACH := 96.0
const SAVE_VERSION := 3
const AUTO_SLOT := "auto"
var save_prefix: String = ""

var chapters: Array = []
var name_total: int = 0
var stage: Node2D
var player: CharacterBody2D
var camera: Camera2D
var hud: Control
var book: Control
var menus: Control
var overlay: CanvasLayer
var encounter: Node2D = null
var phase: String = "title"
var chapter: int = 0
var step: int = 0
var event: Dictionary = {}
var scene_key: String = ""
var scene_cfg: Dictionary = {}
var state: Dictionary = {}
var profile: Dictionary = {"unlocked":0,"names":[],"chapter_starts":{},"finished":false}
var targets: Array = []
var focus: Dictionary = {}
var cam_focus: float = -1.0
var shake_amount: float = 0.0
var flow_token: int = 0
var talk_partner: String = ""
var after_text: Callable
var line_queue: Array = []
var choosing_bypass: bool = false
var ambient: Array = []
var skip_cut: bool = false
var hold_clock: float = 0.0
var hit_stop_left: float = 0.0
var cut_base_scale: float = -1.0
var in_cut: bool = false
var normal_time_scale: float = 1.0
var fast_tick: float = 0.0
var cam_y: float = 360.0
var cam_zoom: float = 1.0

func _ready() -> void:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/campaign.json"))
	chapters = parsed.chapters
	ambient = parsed.get("ambient",[])
	for c: Dictionary in chapters:
		for key: String in c.scenes:
			name_total += c.scenes[key].get("extras",[]).filter(func(x: Dictionary) -> bool: return x.has("name")).size()
	stage = Stage.new()
	add_child(stage)
	var floor_body := StaticBody2D.new()
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(6000,160)
	shape.shape = rect
	floor_body.position = Vector2(2400,640)
	floor_body.add_child(shape)
	add_child(floor_body)
	player = Player.new()
	add_child(player)
	player.stepped.connect(on_step_sound)
	player.landed.connect(func() -> void: Audio.play("land",-9,0.08))
	camera = Camera2D.new()
	camera.position = Vector2(640,360)
	add_child(camera)
	camera.make_current()
	var fx_layer := CanvasLayer.new()
	fx_layer.layer = 1
	add_child(fx_layer)
	var fx_rect := ColorRect.new()
	fx_rect.size = Vector2(1280,720)
	fx_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fx := ShaderMaterial.new()
	fx.shader = load("res://scripts/postfx.gdshader")
	fx_rect.material = fx
	fx_layer.add_child(fx_rect)
	stage.fx = fx
	var layer := CanvasLayer.new()
	layer.layer = 2
	add_child(layer)
	hud = Hud.new()
	layer.add_child(hud)
	overlay = CanvasLayer.new()
	overlay.layer = 5
	add_child(overlay)
	book = Book.new()
	book.game = self
	overlay.add_child(book)
	book.hide()
	menus = Menus.new()
	menus.game = self
	overlay.add_child(menus)
	hud.advanced.connect(on_text_advanced)
	hud.chosen.connect(on_choice)
	load_profile()
	reset_state()
	if "--qa" in OS.get_cmdline_user_args():
		var bot: Node = load("res://scripts/qa_bot.gd").new()
		bot.game = self
		add_child(bot)
	go_to_title()

func reset_state() -> void:
	state = {"journal":[],"evidence":[],"decisions":{},"traits":{},"trust":{},"names":[],"seen":[],"group_done":[],"right":0,"total":0,"memory":{},"playtime":0.0,"hits":0,"checks":{},"flags":[],"hub_used":{},"talks":{},"debates":{}}

func go_to_title() -> void:
	flow_token += 1
	get_tree().paused = false
	clear_encounter()
	player.hide()
	player.locked = true
	hud.close_text()
	hud.choice_panel.hide()
	hud.letterbox(false,0.01)
	hud.show_world_hud(false)
	hud.hide_breath()
	hud.set_action_hint("")
	book.hide()
	phase = "title"
	scene_key = ""
	stage.build({"region":"camp","period":"밤","width":1500,"raining":true},1)
	camera.position.x = 640
	stage.scroll(0)
	hud.set_black()
	hud.fade_to(0.0,1.6)
	Audio.play_music("title",1.5)
	Audio.play_ambient("rain")
	menus.open_title()

# --- starting and resuming -------------------------------------------------
func new_game() -> void:
	reset_state()
	profile.chapter_starts = {}
	hud.backlog.clear()
	begin_chapter(0)

func begin_chapter(index: int) -> void:
	chapter = index
	step = 0
	profile.unlocked = maxi(int(profile.unlocked),index)
	profile.chapter_starts[str(index)] = state.duplicate(true)
	save_profile()
	save_slot(AUTO_SLOT)
	play_chapter_card()

func replay_chapter(index: int) -> void:
	var snapshot: Variant = profile.chapter_starts.get(str(index))
	if snapshot is Dictionary:
		state = snapshot.duplicate(true)
	else:
		reset_state()
	hud.backlog.clear()
	begin_chapter(index)

func play_chapter_card() -> void:
	var token := bump()
	phase = "card"
	player.hide()
	player.locked = true
	hud.show_world_hud(false)
	hud.close_text()
	hud.set_black()
	scene_key = ""
	var data: Dictionary = chapters[chapter]
	Audio.play_music("",1.0)
	Audio.play_ambient("",1.0)
	Audio.play("gong",-6)
	hud.show_card("제%d화" % (chapter+1),data.title,data.subtitle)
	await wait(3.0)
	if token != flow_token:
		return
	hud.hide_card()
	await wait(0.5)
	if token == flow_token:
		begin_step()

func bump() -> int:
	flow_token += 1
	return flow_token

func wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout

# --- steps -----------------------------------------------------------------
func begin_step() -> void:
	var token := bump()
	var steps: Array = chapters[chapter].steps
	if step >= steps.size():
		finish_chapter()
		return
	event = steps[step]
	if str(event.scene) != scene_key:
		await enter_scene(str(event.scene),token)
		if token != flow_token:
			return
	await run_ops(event.get("ops",[]),token)
	if token != flow_token:
		return
	if str(phase) == "cut":
		phase = "text"
		apply_cut_end()
	skip_cut = false
	dispatch()

func dispatch() -> void:
	targets = []
	focus = {}
	stage.markers.items = []
	hud.prompt_label.text = ""
	match str(event.type):
		"cutscene":
			phase = "text"
			hud.show_world_hud(false)
			hud.letterbox(true)
			await wait(0.3)
			hud.open_cine(pick_text(event))
		"narrate":
			open_step_text()
		"talk":
			if event.get("walk",false):
				start_explore()
			else:
				open_step_text()
		"investigate":
			start_explore()
		"hub":
			if str(event.get("intro","")) != "" and int(state.hub_used.get(event.id,0)) == 0:
				play_lines([{"who":"","text":str(event.intro)}],start_explore)
			else:
				start_explore()
		"choice":
			phase = "choice"
			hud.show_world_hud(false)
			hud.show_choices(pick_text(event),event.options)
		"record":
			phase = "record"
			hud.show_world_hud(false)
			player.trigger("write",1.2)
			var writer: Control = Ledger.new()
			overlay.add_child(writer)
			writer.open(self,event,on_record_done)
		"encounter":
			if event.has("bypass") and not state.flags.has("skip_"+str(event.id)) and condition_met(event.bypass):
				phase = "choice"
				choosing_bypass = true
				hud.show_world_hud(false)
				hud.show_choices(str(event.bypass.prompt),[event.bypass.yes,event.bypass.no])
				return
			phase = "encounter"
			hud.show_world_hud(true)
			hud.set_objective(str(event.get("title","")))
			player.locked = false
			player.show()
			encounter = Encounter.new()
			stage.content.add_child(encounter)
			encounter.finished.connect(on_encounter_done)
			encounter.start(self,event.config)
		"debate":
			phase = "debate"
			hud.show_world_hud(false)
			var debate: Control = Debate.new()
			overlay.add_child(debate)
			debate.open(self,event,on_puzzle_done)
		"puzzle":
			phase = "puzzle"
			hud.show_world_hud(false)
			var puzzle: Control = Puzzle.new()
			overlay.add_child(puzzle)
			puzzle.open(self,event,on_puzzle_done)

func start_explore() -> void:
	phase = "explore"
	player.locked = false
	hud.letterbox(false)
	hud.show_world_hud(true)
	refresh_targets()
	update_tips()

func refresh_targets() -> void:
	targets = []
	if str(event.get("type","")) == "hub":
		targets.append({"step":step,"x":float(event.x),"label":str(event.title),"verb":"look"})
		hud.set_objective("%s  ·  남은 여유 %d" % [str(event.get("objective","둘러본다")),int(event.get("time",2))-int(state.hub_used.get(event.id,0))])
		return
	var steps: Array = chapters[chapter].steps
	var group: Variant = event.get("group")
	var i := step
	while i < steps.size():
		var s: Dictionary = steps[i]
		if not state.group_done.has(s.id):
			targets.append({"step":i,"x":target_x(s),"label":target_label(s),"verb":"talk" if s.type == "talk" else "look"})
		if group == null or i+1 >= steps.size() or steps[i+1].get("group") != group:
			break
		i += 1
	refresh_objective()

func target_x(s: Dictionary) -> float:
	if s.type == "talk":
		var who: Node2D = stage.actor(str(s.get("approach",s.who)))
		if who != null:
			return who.position.x
	return float(s.x)

func target_label(s: Dictionary) -> String:
	if s.type == "hub":
		return str(s.title)
	return str(s.get("approach",s.who)) if s.type == "talk" else str(s.title)

func refresh_objective() -> void:
	if targets.is_empty():
		hud.set_objective("")
		return
	var s: Dictionary = chapters[chapter].steps[targets[0].step]
	var title: String = target_label(s)
	var text := ""
	if s.has("objective"):
		text = str(s.objective)
	elif targets.size() > 1:
		text = "둘러본다 — 남은 곳 %d" % targets.size()
	elif s.type == "talk":
		text = "%s%s 이야기한다" % [title,UIKit.josa(title,"과","와")]
	else:
		text = "%s%s 살핀다" % [title,UIKit.josa(title,"을","를")]
	hud.set_objective(text)

func update_tips() -> void:
	if chapter == 0 and step <= 3:
		hud.tip("%s %s 이동   ·   %s 달리기   ·   %s 조사 · 대화   ·   %s 장부   ·   %s 메뉴" % [Settings.key_label("move_left"),Settings.key_label("move_right"),Settings.key_label("run"),Settings.key_label("interact"),Settings.key_label("ledger"),Settings.key_label("pause")],9.0)

func _process(dt: float) -> void:
	if phase in ["title","card"]:
		return
	state.playtime = float(state.playtime)+dt
	follow_camera(dt)
	update_fast_read(dt)
	if phase == "explore":
		update_prompt()
	player.locked = phase not in ["explore","encounter"]

# Holding the button races through text, for anyone replaying or just impatient.
func update_fast_read(dt: float) -> void:
	if phase != "text" or hud.mode == "" or not Input.is_action_pressed("interact"):
		hold_clock = 0.0
		return
	hold_clock += dt/maxf(Engine.time_scale,0.01)
	if hold_clock > 0.45:
		fast_tick += dt/maxf(Engine.time_scale,0.01)
		if fast_tick > 0.07:
			fast_tick = 0.0
			hud.press_advance()

func follow_camera(dt: float) -> void:
	var goal: float = cam_focus if cam_focus >= 0.0 else player.position.x
	var half: float = 640.0/camera.zoom.x
	var limit: float = maxf(stage.width-half,half)
	var centre: float = clampf(goal+player.facing*(40.0 if cam_focus < 0.0 else 0.0),half,limit)
	camera.position.x = lerpf(camera.position.x,centre,minf(dt*4.0,1.0))
	camera.zoom = camera.zoom.lerp(Vector2(cam_zoom,cam_zoom),minf(dt*3.2,1.0))
	camera.position.y = lerpf(camera.position.y,cam_y,minf(dt*3.2,1.0))
	shake_amount = move_toward(shake_amount,0.0,dt*24.0)
	var amount: float = shake_amount if Settings.screen_shake else 0.0
	camera.offset = Vector2(randf_range(-amount,amount),randf_range(-amount,amount))
	stage.scroll(camera.position.x-640.0)

func update_prompt() -> void:
	focus = {}
	var best: float = REACH
	var marks: Array = []
	for t: Dictionary in targets:
		t.x = target_x(chapters[chapter].steps[t.step]) if str(event.type) != "hub" else t.x
		marks.append({"x":t.x,"y":marker_y(t),"size":8.0,"color":Color("f0cf8a")})
		var d: float = absf(player.position.x-t.x)
		if d < best:
			best = d
			focus = t
	for extra: Dictionary in available_extras():
		var is_hub: bool = extra.has("hub_step")
		marks.append({"x":float(extra.x),"y":425.0 if is_hub else 440.0,"size":7.0 if is_hub else 5.0,"color":Color("f0cf8a") if is_hub else Color("c7d6d0")})
		var d: float = absf(player.position.x-float(extra.x))
		if d < best:
			best = d
			focus = {"extra":extra}
	stage.markers.items = marks
	if focus.is_empty():
		var person: String = nearest_chatter()
		if person != "":
			focus = {"chat":person}
	var key: String = Settings.key_label("interact")
	if focus.is_empty():
		hud.prompt_label.text = ""
		var near: float = targets[0].x if not targets.is_empty() else player.position.x
		var arrow: String = "  →" if near > player.position.x else "  ←"
		var base: String = hud.objective_label.text.trim_suffix("  →").trim_suffix("  ←")
		hud.objective_label.text = base+arrow
	elif focus.has("chat"):
		hud.prompt_label.text = "[ %s ]  %s에게 말을 건다" % [key,focus.chat]
	elif focus.has("extra"):
		hud.prompt_label.text = "[ %s ]  %s" % [key,focus.extra.title]
	else:
		var s: Dictionary = chapters[chapter].steps[focus.step]
		hud.prompt_label.text = "[ %s ]  %s" % [key,target_label(s)]

func available_extras() -> Array:
	var out: Array = []
	for extra: Dictionary in scene_cfg.get("extras",[]):
		if state.seen.has(extra.id):
			continue
		if extra.has("hub_step"):
			if event.get("id","") != extra.hub_step or int(state.hub_used.get(extra.hub_step,0)) >= int(event.get("time",2)):
				continue
		out.append(extra)
	return out

func nearest_chatter() -> String:
	var table: Dictionary = chatter_table()
	var best: String = ""
	var best_gap: float = REACH
	for id: String in stage.actors:
		if not table.has(id) or not is_instance_valid(stage.actors[id]):
			continue
		var actor: Node2D = stage.actors[id]
		if not actor.visible or actor.lying:
			continue
		var gap: float = absf(actor.position.x-player.position.x)
		if gap < best_gap:
			best_gap = gap
			best = id
	return best

func chatter_table() -> Dictionary:
	var all: Dictionary = {}
	for row: Dictionary in ambient:
		if chapter+1 >= int(row.from) and chapter+1 <= int(row.to):
			all[row.who] = row.lines
	return all

func read_chatter(who: String) -> void:
	var lines: Array = chatter_table().get(who,[])
	if lines.is_empty():
		return
	var count: int = int(state.talks.get(who+str(chapter),0))
	state.talks[who+str(chapter)] = count+1
	var said: String = str(lines[count%lines.size()])
	face_speaker(who)
	play_lines([{"who":who,"text":said}],func() -> void:
		phase = "explore"
		hud.show_world_hud(true)
		refresh_targets())

func marker_y(t: Dictionary) -> float:
	var s: Dictionary = chapters[chapter].steps[t.step]
	return 395.0 if s.type == "talk" else 470.0

func _unhandled_input(e: InputEvent) -> void:
	if e.is_echo() or phase == "title":
		return
	if e.is_action_pressed("pause"):
		if phase not in ["card","fade"] and not hud.backlog_panel.visible:
			menus.open_pause()
			get_viewport().set_input_as_handled()
		return
	if e is InputEventKey and e.pressed and e.physical_keycode == KEY_F5 and phase in ["explore","text"]:
		save_slot("quick")
		hud.toast("기록을 저장했습니다.")
		return
	if e is InputEventKey and e.pressed and e.physical_keycode == KEY_F9:
		if load_slot("quick"):
			hud.toast("저장한 곳으로 돌아왔습니다.")
		return
	if e.is_action_pressed("backlog") and phase in ["explore","text"]:
		hud.toggle_backlog()
		return
	if hud.backlog_panel.visible:
		return
	if e.is_action_pressed("ledger") and phase in ["explore"]:
		book.open()
		return
	if phase == "cut" and (e.is_action_pressed("interact") or e.is_action_pressed("jump")):
		skip_cut = true
		return
	if phase == "text" and (e.is_action_pressed("interact") or e.is_action_pressed("jump")):
		hud.press_advance()
		if not e.is_action_pressed("jump"):
			player.jump_buffer = 0.0
		get_viewport().set_input_as_handled()
		return
	if phase == "choice" and e is InputEventKey and e.pressed and e.physical_keycode >= KEY_1 and e.physical_keycode <= KEY_3:
		var index: int = e.physical_keycode-KEY_1
		if index < event.options.size():
			hud.on_choice(index)
		return
	if phase == "explore" and e.is_action_pressed("interact"):
		interact()

func interact() -> void:
	if focus.is_empty():
		return
	stage.markers.items = []
	hud.prompt_label.text = ""
	if focus.has("extra"):
		read_extra(focus.extra)
		return
	if focus.has("chat"):
		read_chatter(focus.chat)
		return
	var index: int = focus.step
	if index != step:
		# Free-order investigation: read this one now, keep the pointer on the group.
		var picked: Dictionary = chapters[chapter].steps[index]
		event = picked
	var s: Dictionary = event
	if s.type == "hub":
		finish_step()
		return
	if s.type == "investigate" and not s.get("noevidence",false):
		collect_evidence(s)
		player.trigger("interact",0.6)
	open_step_text()

func collect_evidence(s: Dictionary) -> void:
	var title: String = str(s.get("evidence",s.title))
	if not state.evidence.any(func(e: Dictionary) -> bool: return e.title == title):
		state.evidence.append({"title":title,"text":pick_text(s),"chapter":chapter,"kind":str(s.get("kind",""))})
		hud.toast("장부에 적었다 — %s" % title)
		Audio.play("discover",-8)

func read_extra(extra: Dictionary) -> void:
	state.seen.append(extra.id)
	# Crouch only for things on the ground; a person gets faced, not bowed to.
	if not stage.actors.has(str(extra.get("id_actor",""))):
		player.trigger("interact",0.5)
	var lines: Array = []
	for line: Variant in extra.get("lines",[]):
		lines.append(line)
	var resume_cb := func() -> void:
		if extra.has("name"):
			remember_name(extra)
		if extra.has("flag"):
			state.flags.append(str(extra.flag))
		if extra.has("trait"):
			state.traits[str(extra["trait"])] = int(state.traits.get(str(extra["trait"]),0))+1
		if extra.has("hub_step"):
			var used: int = int(state.hub_used.get(extra.hub_step,0))+1
			state.hub_used[extra.hub_step] = used
			if used >= int(event.get("time",2)) or available_extras().is_empty():
				var closing: String = str(event.get("closing",""))
				if closing != "":
					play_lines([{"who":"","text":closing}],finish_step)
				else:
					finish_step()
				return
		phase = "explore"
		hud.show_world_hud(true)
		refresh_targets()
	face_speaker(str(extra.get("id_actor","")))
	play_lines(lines,resume_cb)

func remember_name(extra: Dictionary) -> void:
	var name_text: String = extra.name
	if "--qa" in OS.get_cmdline_user_args():
		print("NAME ",name_text," step=",event.get("id",""))
	if not state.names.any(func(n: Dictionary) -> bool: return n.name == name_text):
		state.names.append({"name":name_text,"note":str(extra.get("note","")),"chapter":chapter})
	if not profile.names.has(name_text):
		profile.names.append(name_text)
		save_profile()
	Audio.play("name",-6)
	hud.toast("이름을 적었다 — %s" % name_text,4.0)

func play_lines(lines: Array, callback: Callable) -> void:
	phase = "text"
	line_queue = lines.duplicate()
	if Settings.concise:
		line_queue = line_queue.filter(func(l: Dictionary) -> bool: return not l.get("minor",false))
	after_text = callback
	hud.show_world_hud(false)
	next_line()

func next_line() -> void:
	if line_queue.is_empty():
		hud.close_text()
		var cb := after_text
		after_text = Callable()
		if cb.is_valid():
			cb.call()
		return
	var line: Dictionary = line_queue.pop_front()
	var who: String = str(line.get("who",""))
	stage_for_line(who,str(line.text))
	if bool(line.get("cine",false)):
		hud.open_cine(str(line.text))
		return
	hud.open_box("" if who == "서술" else who,str(line.text),str(line.get("voice","")))

func open_step_text() -> void:
	if event.has("lines"):
		if event.get("walk",false):
			face_speaker(str(event.approach))
		var lines_here: Array = event.lines.filter(condition_met)
		if Settings.concise:
			lines_here = lines_here.filter(func(l: Dictionary) -> bool: return not l.get("minor",false))
		if lines_here.is_empty():
			finish_step()
		else:
			play_lines(lines_here,finish_step)
		return
	var who: String = str(event.get("who",event.get("title","")))
	var is_person: bool = event.type in ["talk","narrate"]
	if is_person:
		face_speaker(str(event.get("approach",who)))
	var shown: String = who if is_person else (str(event.title) if event.type == "investigate" else "")
	var lines: Array = [{"who":shown,"text":pick_text(event),"voice":str(event.get("voice",""))}]
	for extra_line: Variant in event.get("after",[]):
		if condition_met(extra_line):
			lines.append(extra_line)
	play_lines(lines,finish_step)

func stage_for_line(who: String, text: String) -> void:
	if who == "":
		StageDirection.perform(self,text)
		return
	var seconds: float = text.length()/46.0+0.3
	StageDirection.pronoun_owner = who
	if who == "강윤":
		player.talk_time = seconds
		var person: Node2D = StageDirection.nearest_person(self)
		if person != null and not scene_cfg.get("observer",false):
			player.facing = signf(person.position.x-player.position.x) if person.position.x != player.position.x else player.facing
		return
	var actor: Node2D = stage.actor(who)
	if actor == null or not actor.visible or actor.lying:
		return
	actor.talk(seconds)
	if scene_cfg.get("observer",false):
		return
	if not actor.moving:
		actor.face_towards(player.position.x)
	player.facing = 1.0 if actor.position.x > player.position.x else -1.0
	# Nobody holds a conversation across a courtyard: the speaker comes over, the hero stays put.
	var gap: float = actor.position.x-player.position.x
	if absf(gap) > 170.0:
		var side: float = signf(gap)
		var to: float = player.position.x+side*(96.0+gather_slot(who,side)*72.0)
		actor.walk_to(clampf(to,60.0,stage.width-60.0),absf(to-actor.position.x)/170.0)

# People who gather on the same side stand in a row instead of on top of each other.
func gather_slot(who: String, side: float) -> int:
	var slot: int = 0
	for id: String in stage.actors:
		if id == who or not is_instance_valid(stage.actors[id]):
			continue
		var other: Node2D = stage.actors[id]
		var offset: float = (other.position.x-player.position.x)*side
		if other.visible and offset > 0.0 and offset < 130.0+slot*72.0:
			slot += 1
	return slot

func face_speaker(who: String) -> void:
	var actor: Node2D = stage.actor(who)
	if actor == null or scene_cfg.get("observer",false):
		return
	actor.face_towards(player.position.x)
	player.facing = 1.0 if actor.position.x > player.position.x else -1.0
	if absf(actor.position.x-player.position.x) < 60.0:
		player.walk_to(actor.position.x-player.facing*78.0)

func condition_met(item: Dictionary) -> bool:
	if item.has("d"):
		var decision: Variant = state.decisions.get(str(item.d))
		if decision == null or int(decision.index) != int(item.i):
			return false
	if item.has("trait") and int(state.traits.get(str(item["trait"]),0)) < int(item.get("min",1)):
		return false
	if item.has("memory") and bool(state.memory.get("perfect",false)) != bool(item.memory):
		return false
	if item.has("names_min") and state.names.size() < int(item.names_min):
		return false
	if item.has("flag") and not state.flags.has(str(item.flag)):
		return false
	if item.has("met") and not state.names.any(func(n: Dictionary) -> bool: return n.name == str(item.met)):
		return false
	return true

func pick_text(s: Dictionary) -> String:
	for variant: Dictionary in s.get("variants",[]):
		if condition_met(variant):
			return str(variant.text)
	return str(s.get("text",""))

func on_text_advanced() -> void:
	if str(event.type) == "cutscene" and line_queue.is_empty() and hud.mode == "cine":
		hud.close_text()
		hud.letterbox(false)
		finish_step()
		return
	next_line()

func finish_step() -> void:
	if event.get("group") != null:
		state.group_done.append(event.id)
		var steps: Array = chapters[chapter].steps
		var group: Variant = event.group
		var first := step
		var left := false
		var i := first
		while i < steps.size() and steps[i].get("group") == group:
			if not state.group_done.has(steps[i].id):
				left = true
			i += 1
		if left:
			event = steps[step]
			phase = "explore"
			hud.show_world_hud(true)
			refresh_targets()
			save_slot(AUTO_SLOT)
			return
		step = i
	else:
		step += 1
	talk_partner = ""
	save_slot(AUTO_SLOT)
	begin_step()

func on_choice(index: int) -> void:
	if choosing_bypass:
		choosing_bypass = false
		if index == 0:
			play_lines([{"who":"","text":str(event.bypass.lines)}],finish_step)
		else:
			state.flags.append("skip_"+str(event.id))
			dispatch()
		return
	var effect: String = event.effects[index]
	state.decisions[event.id] = {"index":index,"action":event.options[index],"effect":effect}
	state.traits[effect] = int(state.traits.get(effect,0))+1
	var line: Dictionary = {"who":"","text":str(event.reactions[index])}
	var lines: Array = [line]
	var follow: Array = event.get("consequence",[])
	if index < follow.size() and str(follow[index]) != "":
		lines.append({"who":"","text":str(follow[index])})
	play_lines(lines,finish_step)

func on_record_done(record: Dictionary) -> void:
	state.journal = state.journal.filter(func(r: Dictionary) -> bool: return r.id != record.id)
	state.journal.append(record)
	state.right = int(state.right)+int(record.right)
	state.total = int(state.total)+int(record.total)
	finish_step()

func on_puzzle_done() -> void:
	finish_step()

func on_encounter_done() -> void:
	clear_encounter()
	player.locked = true
	hud.set_objective("")
	Audio.play_music(str(scene_cfg.get("music","sorrow")),1.2)
	if str(event.get("text","")) != "":
		open_step_text()
	else:
		finish_step()

func clear_encounter() -> void:
	if encounter != null:
		encounter.queue_free()
		encounter = null
	player.speed_limit = 0.0

# --- scenes ----------------------------------------------------------------
func enter_scene(key: String, token: int, position_override: float=-1.0) -> void:
	var previous_phase := phase
	phase = "fade"
	hud.close_text()
	hud.show_world_hud(false)
	player.locked = true
	await hud.fade_to(1.0,0.45).finished
	if token != flow_token:
		return
	load_scene_now(key,position_override)
	hud.fade_to(0.0,0.6)
	var caption: String = str(scene_cfg.get("place",""))
	if caption != "":
		hud.show_place("%s  ·  %s" % [caption,str(scene_cfg.get("period",""))])
	hud.chapter_label.text = "제%d화  ·  %s" % [chapter+1,chapters[chapter].title]
	phase = previous_phase if previous_phase != "fade" else "text"
	await wait(0.65)

func load_scene_now(key: String, position_override: float=-1.0) -> void:
	scene_key = key
	scene_cfg = chapters[chapter].scenes[key]
	clear_encounter()
	stage.build(scene_cfg,chapter+1)
	var width: float = stage.width
	player.bound_left = 50.0
	player.bound_right = width-50.0
	player.show()
	player.visible = not scene_cfg.get("observer",false)
	var start_x: float = position_override if position_override >= 0.0 else float(scene_cfg.get("start",180))
	# People arrive somewhere: he walks in from just off his mark rather than appearing on it.
	var fresh_entry: bool = position_override < 0.0 and not scene_cfg.get("observer",false)
	player.teleport(maxf(start_x-130.0,player.bound_left) if fresh_entry else start_x)
	player.facing = float(scene_cfg.get("start_face",1))
	if fresh_entry:
		player.walk_to(start_x)
	cam_focus = float(scene_cfg.get("focus",-1))
	in_cut = false
	cam_zoom = 1.0
	cam_y = 360.0
	camera.zoom = Vector2.ONE
	camera.position.y = 360.0
	hud.close_up_off()
	camera.position.x = clampf(cam_focus if cam_focus >= 0 else start_x,640.0,maxf(width-640.0,640.0))
	stage.scroll(camera.position.x-640.0)
	camera.reset_smoothing()
	var follower: String = str(scene_cfg.get("follow",""))
	if follower != "" and stage.actor(follower) != null:
		var actor: Node2D = stage.actor(follower)
		actor.position.x = start_x-80.0
		actor.follow_target = player
	Audio.play_music(str(scene_cfg.get("music","sorrow")),2.0)
	var ambient: String = str(scene_cfg.get("ambient",Stage.AMBIENTS.get(stage.region,"wind")))
	player.set_rim(stage.rim_color())
	if stage.raining or stage.period == "비 내리는 낮":
		ambient = "rain"
	Audio.play_ambient(ambient)
	replay_prior_ops()

# When resuming mid-scene, re-apply staging of the steps already played there.
func replay_prior_ops() -> void:
	var steps: Array = chapters[chapter].steps
	for i in range(step):
		if str(steps[i].scene) == scene_key:
			apply_ops_instant(steps[i].get("ops",[]))

func apply_ops_instant(ops: Array) -> void:
	for op: Array in ops:
		var who: Node2D = stage.actor(str(op[1])) if op.size() > 1 else null
		match str(op[0]):
			"move":
				if who != null: who.position.x = float(op[2])
			"show":
				if who != null:
					who.visible = true
					if op.size() > 2: who.position.x = float(op[2])
			"hide":
				if who != null: who.visible = false
			"fall","lie":
				if who != null: who.set_dead(float(op[2]) if op.size() > 2 else 1.0)
			"blood":
				stage.add_blood(float(op[1]),float(op[2]) if op.size() > 2 else 1.0)
			"face":
				if who != null: who.face(float(op[2]))
			"hero_x":
				player.position.x = float(op[1])

func apply_cut_end() -> void:
	# A skipped cutscene must not leave props, bars or the zoom behind.
	# Skipping only hurries this shot's pauses: every action still lands, and the shot's text follows.
	if cut_base_scale > 0.0 and skip_cut:
		Engine.time_scale = cut_base_scale
		cut_base_scale = -1.0

func cut_wait(seconds: float, token: int) -> void:
	var left: float = seconds
	while left > 0.0 and not skip_cut and token == flow_token:
		await get_tree().process_frame
		left -= get_process_delta_time()

func reset_cinema() -> void:
	cam_zoom = 1.0
	cam_y = 360.0
	cam_focus = float(scene_cfg.get("focus",-1))
	hud.letterbox(false)
	hud.close_up_off()

func run_ops(ops: Array, token: int) -> void:
	var is_cut: bool = in_cut or ops.any(func(op: Array) -> bool: return str(op[0]) == "bars" and bool(op[1]))
	if is_cut and not ops.is_empty():
		phase = "cut"
		skip_cut = false
		hud.show_world_hud(false)
	for op: Array in ops:
		var kind: String = op[0]
		var who: Node2D = stage.actor(str(op[1])) if op.size() > 1 and op[1] is String else null
		match kind:
			"move":
				if who != null:
					who.walk_to(float(op[2]),float(op[3]))
					if op.size() > 4 and op[4]:
						await cut_wait(float(op[3]),token)
			"show":
				if who != null:
					who.visible = true
					if op.size() > 2: who.position.x = float(op[2])
			"hide":
				if who != null: who.visible = false
			"fall":
				if who != null:
					who.fall(float(op[2]) if op.size() > 2 else 1.0)
					Audio.play("thud",-3)
			"lie":
				if who != null: who.set_dead(float(op[2]) if op.size() > 2 else 1.0)
			"face":
				if who != null: who.face(float(op[2]))
			"wait":
				if is_cut:
					await cut_wait(float(op[1]),token)
				else:
					await wait(float(op[1]))
			"bars":
				in_cut = bool(op[1])
				hud.letterbox(bool(op[1]))
				if not bool(op[1]):
					clear_marchers()
					cam_zoom = 1.0
					cam_y = 360.0
					cam_focus = float(scene_cfg.get("focus",-1))
					hud.close_up_off()
			"pan":
				var from_x: float = cam_focus if cam_focus >= 0.0 else camera.position.x
				var pan := create_tween()
				pan.tween_method(func(v: float) -> void: cam_focus = v,from_x,float(op[1]),float(op[2]))
			"hero_hide":
				player.hide()
			"hero_show":
				player.visible = not scene_cfg.get("observer",false)
			"zoom":
				cam_zoom = float(op[1])
				cam_y = float(op[2]) if op.size() > 2 else 360.0
			"cam_free":
				cam_focus = float(scene_cfg.get("focus",-1))
			"closeup":
				hud.close_up(str(op[1]))
			"closeup_off":
				hud.close_up_off()
			"prop":
				hud.show_prop(str(op[1]),str(op[2]) if op.size() > 2 else "")
			"prop_off":
				hud.hide_prop()
			"caption":
				hud.show_caption(str(op[1]))
			"caption_off":
				hud.hide_caption()
			"title":
				hud.show_card("",str(op[1]),str(op[2]) if op.size() > 2 else "")
			"title_off":
				hud.hide_card()
			"march":
				march(op)
			"walk_ahead":
				if who != null:
					var room_right: float = stage.width-90.0-who.position.x
					var room_left: float = who.position.x-90.0
					var dir: float = 1.0 if (room_right >= 300.0 and player.position.x <= who.position.x) or room_right > room_left else -1.0
					var to: float = who.position.x+dir*minf(300.0,maxf(room_left,room_right))
					who.walk_to(to,absf(to-who.position.x)/120.0)
			"blood":
				stage.add_blood(float(op[1]),float(op[2]) if op.size() > 2 else 1.0)
			"bleed":
				stage.bleed(float(op[1]),float(op[2]),float(op[3]))
			"rope":
				stage.rope_from = str(op[1])
				stage.rope_to = str(op[2]) if op.size() > 2 else ""
			"rope_off":
				stage.rope_from = ""
			"tremble":
				if who != null: who.shake_body()
			"shoved":
				if who != null: who.shoved(float(op[2]))
			"slowmo":
				if cut_base_scale <= 0.0:
					cut_base_scale = Engine.time_scale
				Engine.time_scale = cut_base_scale*float(op[1])
			"slowmo_off":
				if cut_base_scale > 0.0:
					Engine.time_scale = cut_base_scale
					cut_base_scale = -1.0
			"ambience_only":
				Audio.play_music("",0.3)
			"hero_run":
				player.walk_to(float(op[1]),true)
			"hero_walk":
				player.walk_to(float(op[1]))
			"kneel":
				if who != null: who.kneel_target = float(op[2])
			"lean":
				if who != null: who.pose_lean(float(op[2]),float(op[3]))
			"lunge":
				if who != null: who.lunge(float(op[2]),float(op[3]))
			"walk_off":
				if who != null: who.walk_off(float(op[2]),float(op[3]))
			"shake":
				shake(float(op[1]))
			"flash":
				flash(Color(op[1]))
			"sfx":
				Audio.play(str(op[1]),float(op[2]) if op.size() > 2 else 0.0)
			"music":
				Audio.play_music(str(op[1]))
			"cam":
				cam_focus = float(op[1])
				camera.position.x = clampf(cam_focus,640.0/camera.zoom.x,maxf(stage.width-640.0/camera.zoom.x,640.0))
			"hero":
				player.trigger(str(op[1]),float(op[2]))
			"hero_x":
				player.position.x = float(op[1])
			"hero_face":
				player.facing = float(op[1])
		if token != flow_token:
			return

# A column of men crossing the frame; they tidy themselves away afterwards.
func march(op: Array) -> void:
	var count: int = int(op[1])
	var from_x: float = float(op[2])
	var to_x: float = float(op[3])
	var seconds: float = float(op[4])
	var kind: String = str(op[5]) if op.size() > 5 else "guard"
	var tint: String = str(op[6]) if op.size() > 6 else "b0a898"
	var dir: float = signf(to_x-from_x)
	for i in range(count):
		var actor: Node2D = stage.add_actor({"id":"march%d_%d" % [stage.actors.size(),i],"kind":"jeong" if i%3 == 2 else kind,"x":from_x-dir*i*72.0,"tint":tint})
		actor.face(dir)
		var tween := actor.create_tween()
		tween.tween_property(actor,"position:x",to_x-dir*i*72.0,seconds)
		tween.tween_callback(func() -> void:
			stage.actors.erase(actor.get_meta("id"))
			actor.queue_free())

func clear_marchers() -> void:
	for id: String in stage.actors.keys():
		if id.begins_with("march"):
			if is_instance_valid(stage.actors[id]):
				stage.actors[id].queue_free()
			stage.actors.erase(id)

func shake(amount: float) -> void:
	shake_amount = maxf(shake_amount,amount)

func flash(color: Color) -> void:
	hud.flash(color)

# A blink of frozen time sells the weight of a blow. Overlapping blows just extend it,
# and the normal speed is remembered once, so it can never stick in slow motion.
func hit_stop(seconds: float) -> void:
	if hit_stop_left <= 0.0:
		normal_time_scale = Engine.time_scale
		Engine.time_scale = normal_time_scale*0.08
	hit_stop_left = maxf(hit_stop_left,seconds)
	while hit_stop_left > 0.0:
		await get_tree().process_frame
		hit_stop_left -= get_process_delta_time()/maxf(Engine.time_scale,0.001)
	Engine.time_scale = normal_time_scale

func fade_call(callback: Callable) -> void:
	var tween: Tween = hud.fade_to(1.0,0.35)
	tween.tween_callback(callback)
	tween.tween_property(hud.fade_rect,"color:a",0.0,0.45)

func on_step_sound(_run: bool) -> void:
	var surface: String = Stage.SURFACES.get(stage.region,"dirt")
	if surface == "mat":
		surface = "dirt"
	Audio.play("step_"+surface,-15,0.12)

# --- chapter end -----------------------------------------------------------
func finish_chapter() -> void:
	bump()
	save_slot(AUTO_SLOT)
	if chapter >= chapters.size()-1:
		phase = "ending"
		profile.finished = true
		save_profile()
		var ending: Control = Ending.new()
		overlay.add_child(ending)
		ending.open(self)
		return
	phase = "chapter_end"
	profile.unlocked = maxi(int(profile.unlocked),chapter+1)
	save_profile()
	hud.show_world_hud(false)
	hud.close_text()
	menus.open_chapter_end(chapter)

func next_chapter() -> void:
	begin_chapter(chapter+1)

# --- save / load -----------------------------------------------------------
func slot_path(slot: String) -> String:
	return "user://%ssave_%s.json" % [save_prefix,slot]

func save_slot(slot: String) -> bool:
	if chapters.is_empty() or phase == "title":
		return false
	var data := {
		"version":SAVE_VERSION,"chapter":chapter,"step_id":str(event.get("id","")) if step < chapters[chapter].steps.size() else "","finished":step >= chapters[chapter].steps.size(),
		"state":state,"x":player.position.x,"scene":scene_key,"saved_at":Time.get_datetime_string_from_system(false,true),
	}
	var path := slot_path(slot)
	var file := FileAccess.open(path+".tmp",FileAccess.WRITE)
	if file == null:
		hud.toast("저장하지 못했습니다. 저장 공간을 확인해 주십시오.")
		return false
	file.store_string(JSON.stringify(data))
	file.close()
	if FileAccess.file_exists(path):
		DirAccess.copy_absolute(path,path+".bak")
	if DirAccess.rename_absolute(path+".tmp",path) != OK:
		hud.toast("저장 파일을 교체하지 못했습니다.")
		return false
	return true

func read_slot(slot: String) -> Dictionary:
	for path: String in [slot_path(slot),slot_path(slot)+".bak"]:
		if not FileAccess.file_exists(path):
			continue
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if parsed is Dictionary and int(parsed.get("version",0)) == SAVE_VERSION and parsed.get("state") is Dictionary:
			return parsed
	return {}

func load_slot(slot: String) -> bool:
	var data: Dictionary = read_slot(slot)
	if data.is_empty():
		hud.toast("불러올 기록이 없습니다.")
		return false
	reset_state()
	state.merge(data.state,true)
	chapter = clampi(int(data.chapter),0,chapters.size()-1)
	step = 0
	var steps: Array = chapters[chapter].steps
	if bool(data.get("finished",false)):
		step = steps.size()
	else:
		for i in range(steps.size()):
			if steps[i].id == data.get("step_id",""):
				step = i
				break
	get_tree().paused = false
	clear_encounter()
	menus.close_all()
	book.hide()
	hud.close_text()
	hud.choice_panel.hide()
	hud.letterbox(false,0.01)
	hud.backlog.clear()
	if step >= steps.size():
		finish_chapter()
		return true
	var token := bump()
	resume_at(token,float(data.get("x",-1)))
	return true

func resume_at(token: int, x: float) -> void:
	phase = "fade"
	hud.set_black()
	event = chapters[chapter].steps[step]
	load_scene_now(str(event.scene),x if event.type in ["talk","investigate"] else -1.0)
	hud.chapter_label.text = "제%d화  ·  %s" % [chapter+1,chapters[chapter].title]
	hud.fade_to(0.0,0.6)
	await wait(0.4)
	if token == flow_token:
		dispatch()

func load_profile() -> void:
	if not FileAccess.file_exists("user://profile.json"):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://profile.json"))
	if parsed is Dictionary:
		profile.merge(parsed,true)

func save_profile() -> void:
	var file := FileAccess.open("user://%sprofile.json" % save_prefix,FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(profile))
