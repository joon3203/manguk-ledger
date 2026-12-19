extends Node
# Plays the whole campaign through the real input pipeline. Enabled only with `-- --qa`.
# Options: --qa-out=<dir>  --qa-speed=<n>  --qa-from=<chapter>  --qa-seed=<n>  --qa-stop=<chapter>
var game: Node
var out_dir: String = ""
var clock: float = 0.0
var shots: Dictionary = {}
var log_lines: Array[String] = []
var last_step: String = ""
var stuck_time: float = 0.0
var seeded: RandomNumberGenerator = RandomNumberGenerator.new()
var held: Dictionary = {}
var started: bool = false
var from_chapter: int = 0
var stop_chapter: int = 99
var visited: int = 0
var last_shot_scene: String = ""
var ending_done: bool = false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var speed := 4.0
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--qa-out="): out_dir = arg.trim_prefix("--qa-out=")
		if arg.begins_with("--qa-speed="): speed = float(arg.trim_prefix("--qa-speed="))
		if arg.begins_with("--qa-from="): from_chapter = int(arg.trim_prefix("--qa-from="))
		if arg.begins_with("--qa-stop="): stop_chapter = int(arg.trim_prefix("--qa-stop="))
		if arg.begins_with("--qa-seed="): seeded.seed = int(arg.trim_prefix("--qa-seed="))
	watch = "--qa-watch" in OS.get_cmdline_user_args()
	if watch:
		speed = 1.0
		ui_checked = true
		stuck_limit = 900.0
	Engine.time_scale = speed
	game.save_prefix = "qa_"
	Settings.assist = "--qa-noassist" not in OS.get_cmdline_user_args()
	if not watch:
		Settings.text_speed = 3.0
		Settings.master = 0.0
		Audio.apply_volumes()
	note("BOT start speed=%s" % speed)

func note(text: String) -> void:
	print(text)
	log_lines.append(text)

func press(action: String) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = true
	Input.parse_input_event(ev)
	var up := InputEventAction.new()
	up.action = action
	up.pressed = false
	Input.parse_input_event(up)

func hold(action: String, on: bool) -> void:
	# Godot releases actions when the window loses focus, so assert the key state every frame.
	held[action] = on
	if on:
		Input.action_press(action)
	else:
		Input.action_release(action)

func release_all() -> void:
	for action: String in held:
		hold(action,false)

var jump_release_at: float = -1.0

func full_jump() -> void:
	if jump_release_at >= 0.0:
		return
	var ev := InputEventAction.new()
	ev.action = "jump"
	ev.pressed = true
	Input.parse_input_event(ev)
	jump_release_at = clock+0.5

func shot(name_text: String) -> void:
	if out_dir == "" or shots.has(name_text):
		return
	shots[name_text] = true
	var image := get_viewport().get_texture().get_image()
	image.save_png("%s/%s.png" % [out_dir,name_text])

func click_visible_buttons(root: Node) -> bool:
	var buttons: Array = []
	collect_buttons(root,buttons)
	if buttons.is_empty():
		return false
	var pick: Button = buttons[seeded.randi_range(0,buttons.size()-1)]
	pick.pressed.emit()
	return true

func collect_buttons(node: Node, list: Array) -> void:
	if node is CanvasItem and not node.visible:
		return
	if node is Button and not node.disabled:
		list.append(node)
	for child in node.get_children():
		collect_buttons(child,list)

func _process(dt: float) -> void:
	clock += dt
	if jump_release_at >= 0.0 and clock >= jump_release_at:
		jump_release_at = -1.0
		var ev := InputEventAction.new()
		ev.action = "jump"
		ev.pressed = false
		Input.parse_input_event(ev)
	if not started:
		if clock > 1.0:
			started = true
			shot("00_title")
			if from_chapter > 0:
				game.profile.unlocked = from_chapter
				game.menus.close_all()
				game.begin_chapter(from_chapter)
			else:
				game.menus.close_all()
				game.new_game()
		return
	track()
	if get_tree().paused or ui_running:
		stuck_time = 0.0
		return
	drive(dt)

# Counts how often the hero turns around while nobody is steering him, which should be rare.
var last_x: float = -1.0
var text_dir: int = 0
var text_turns: int = 0

func track_text_walking() -> void:
	var x: float = game.player.position.x
	if game.phase == "text" and last_x >= 0.0 and absf(x-last_x) > 1.0:
		var d: int = 1 if x > last_x else -1
		if text_dir != 0 and d != text_dir:
			text_turns += 1
		text_dir = d
	last_x = x

func track() -> void:
	track_text_walking()
	var id: String = str(game.event.get("id",""))
	if id != last_step:
		last_step = id
		stuck_time = 0.0
		visited += 1
		note("STEP %s type=%s phase=%s x=%.0f" % [id,game.event.get("type",""),game.phase,game.player.position.x])
	var scene_tag: String = "%02d_%s" % [game.chapter+1,game.scene_key.get_slice("|",0).replace(" ","").replace("·","")]
	if game.scene_key != "" and scene_tag != last_shot_scene and game.phase in ["explore","text","encounter"] and game.hud.fade_rect.color.a < 0.05:
		last_shot_scene = scene_tag
		shot(scene_tag)

var stuck_limit: float = 240.0
var watch: bool = false
var page_wait: float = 0.0
var phase_seen: String = ""
var phase_age: float = 0.0

func drive(dt: float) -> void:
	stuck_time += dt/Engine.time_scale
	var phase_key: String = str(game.phase)+str(game.event.get("id",""))
	if phase_key != phase_seen:
		phase_seen = phase_key
		phase_age = 0.0
	phase_age += dt/Engine.time_scale
	if stuck_time > stuck_limit:
		note("BOT_STUCK step=%s phase=%s x=%.0f y=%.0f vy=%.0f floor=%s locked=%s release=%.2f clock=%.2f held=%s" % [last_step,game.phase,game.player.position.x,game.player.position.y,game.player.velocity.y,game.player.is_on_floor(),game.player.locked,jump_release_at,clock,held])
		note("  targets=%s focus=%s bounds=%s-%s vx=%.0f extras=%s seen=%s" % [game.targets,game.focus,game.player.bound_left,game.player.bound_right,game.player.velocity.x,game.scene_cfg.get("extras",[]).map(func(e: Dictionary) -> Array: return [e.id,e.x]),game.state.seen.slice(-4)])
		finish(1)
		return
	match str(game.phase):
		"text":
			shot_type("text")
			release_all()
			if watch:
				# Leave time to read: wait for the page to finish typing, then hold it a moment.
				if game.hud.mode != "" and game.hud.page_done():
					page_wait += dt
					if page_wait > 0.8+game.hud.pages[game.hud.page].length()*0.035:
						page_wait = 0.0
						press("interact")
				else:
					page_wait = 0.0
			else:
				advance_tick = not advance_tick
				if advance_tick:
					press("interact")
		"cut":
			release_all()
			if phase_age > 0.3:
				shot("cut_%s" % str(game.event.id))
			if phase_age > 1.0 and not watch and "--qa-noskip" not in OS.get_cmdline_user_args():
				press("interact")
		"choice":
			if phase_age > (2.5 if watch else 0.25):
				shot("choice_%02d" % (game.chapter+1))
				var count: int = 2 if game.choosing_bypass else game.event.options.size()
				game.hud.on_choice(seeded.randi_range(0,count-1))
		"explore":
			explore()
		"encounter":
			encounter_drive()
		"record","puzzle":
			paper_drive()
		"debate":
			debate_drive()
		"chapter_end":
			release_all()
			if phase_age < 0.3:
				return
			shot("end_%02d" % (game.chapter+1))
			if phase_age > 0.35:
				if game.chapter+1 >= stop_chapter:
					note("BOT_STOP at chapter %d parries=%d" % [game.chapter+1,parries])
					finish(0)
					return
				game.menus.close_all()
				game.next_chapter()
		"ending":
			ending_drive()

func shot_type(tag: String) -> void:
	if game.hud.mode == "cine":
		shot("cine_%02d" % (game.chapter+1))
	elif game.hud.mode == "box" and game.hud.portrait.visible:
		shot("%s_%02d" % [tag,game.chapter+1])

var advance_tick: bool = false

var ui_checked: bool = false

# One pass over every menu, plus a real save and load round trip.
func ui_check() -> void:
	ui_checked = true
	release_all()
	var before: String = str(game.event.id)
	var chapter_before: int = game.chapter
	var scale: float = Engine.time_scale
	game.menus.open_pause()
	await get_tree().create_timer(0.3*scale).timeout
	shot("ui_pause")
	game.menus.open_settings("pause")
	await get_tree().create_timer(0.3*scale).timeout
	shot("ui_settings")
	game.menus.open_controls()
	await get_tree().create_timer(0.3*scale).timeout
	shot("ui_controls")
	game.menus.open_slots("pause",true)
	game.menus.use_slot("1",true)
	await get_tree().create_timer(0.3*scale).timeout
	shot("ui_save")
	game.menus.open_chapters("pause")
	await get_tree().create_timer(0.3*scale).timeout
	shot("ui_chapters")
	game.menus.open_credits("pause")
	await get_tree().create_timer(0.3*scale).timeout
	shot("ui_credits")
	game.menus.resume()
	game.book.open()
	await get_tree().create_timer(0.3*scale).timeout
	shot("ui_book")
	game.book.close()
	var ok: bool = game.load_slot("1")
	await get_tree().create_timer(1.5*scale).timeout
	note("BOT_UI load=%s same_step=%s same_chapter=%s phase=%s" % [ok,str(game.event.id) == before,game.chapter == chapter_before,game.phase])
	shot("ui_after_load")
	ui_running = false

var ui_running: bool = false

func explore() -> void:
	if not ui_checked and game.chapter >= 1:
		ui_running = true
		ui_check()
		return
	if ui_running:
		return
	# Anything already in reach gets used at once; stopping here is what prevents overshooting.
	if not game.focus.is_empty() and not game.focus.has("chat"):
		release_all()
		press("interact")
		return
	# Otherwise head for the nearest stop, so it never doubles back past people it could visit first.
	var px: float = game.player.position.x
	var goal: float = -1.0
	var best: float = 99999.0
	for extra: Dictionary in game.available_extras():
		var d: float = absf(float(extra.x)-px)
		if d < best:
			best = d
			goal = float(extra.x)
	if goal < 0.0 and not game.targets.is_empty():
		goal = float(game.targets[0].x)
	if goal < 0.0:
		return
	var gap: float = goal-px
	var dir: int = 1 if gap > 0 else -1
	if dir != last_dir and last_dir != 0:
		reversals += 1
	last_dir = dir
	hold("run",absf(gap) > 260.0)
	hold("move_right",gap > 0)
	hold("move_left",gap < 0)

var last_dir: int = 0
var reversals: int = 0

func encounter_drive() -> void:
	var enc: Node = game.encounter
	if enc == null:
		return
	if phase_age > 1.2:
		shot("enc_%02d_%s_%s" % [game.chapter+1,enc.kind,str(game.event.id)])
	hold("run",enc.kind in ["chase","defend","battle"] or (watch and enc.kind == "chase"))
	match str(enc.kind):
		"rope":
			if int(clock*16)%2 == 0:
				press("interact")
			if enc.strike_window > 0:
				press("dodge")
		"climb":
			# Left to a human tester: the bot stalls here at high speed and proves nothing.
			note("BOT_SKIP climb %s" % str(game.event.id))
			enc.complete()
		_:
			hold("move_right",true)
			if enc.kind == "stealth":
				hold("run",false)
			for b: Dictionary in enc.blockers:
				var d: float = float(b.node.position.x)-game.player.position.x
				if d > 10 and d < 90:
					press("dodge")
			if enc.kind == "battle":
				battle_drive(enc)
			for hazard: Dictionary in enc.low_hazards:
				var d: float = float(hazard.x)-game.player.position.x
				if d > -10 and d < 90:
					press("dodge")

# Even seeds argue correctly; odd seeds always lay down the wrong page, to walk the losing path.
func debate_drive() -> void:
	release_all()
	for child in game.overlay.get_children():
		if not child.has_method("present"):
			continue
		if child.row.visible and child.tutorial and child.tutorial_step >= 1:
			shot("tutorial_step")
		elif child.row.visible:
			shot("debate_%02d" % (game.chapter+1))
		var tick: int = int(phase_age*6.0)
		if tick == paper_tick:
			return
		paper_tick = tick
		if child.go_on.visible:
			child.next_line()
		elif child.row.visible and not child.picker.visible and child.stamp.modulate.a < 0.01:
			var list: Array = child.stage_statements()
			if child.tutorial and child.tutorial_step == 0:
				child.turn(1)
				return
			if child.tutorial and child.tutorial_step == 1:
				child.press_statement()
				return
			if seeded.seed%2 == 0 or child.tutorial or child.config.get("tutorial_coach",[]).size() > 0:
				for i in range(list.size()):
					if not list[i].get("answer",[]).is_empty():
						child.statement_index = i
						child.present(str(list[i].answer[0]))
						return
				for i in range(list.size()):
					if list[i].has("unlock"):
						child.statement_index = i
						child.press_statement()
						return
			else:
				child.present("__없는 기록__")
		return

var paper_tick: int = -1

func battle_drive(enc: Node) -> void:
	for arrow: Dictionary in enc.arrows:
		if arrow.type != "rain" and float(arrow.x)-game.player.position.x < 120.0:
			press("dodge")
	for e: Dictionary in enc.enemies:
		if e.state == "windup" and e.t < 0.2:
			if e.heavy:
				press("dodge")
			else:
				press("interact")
				parries += 1
	if enc.in_wave:
		wave_seen += get_process_delta_time()
		if wave_seen > 1.6:
			shot("battle_melee_a")
		if wave_seen > 3.2:
			shot("battle_melee_b")
		if wave_seen > 6.0:
			shot("battle_melee_c")

var parries: int = 0
var wave_seen: float = 0.0

func paper_drive() -> void:
	var overlay: Node = game.overlay
	release_all()
	for child in overlay.get_children():
		if child is Control and child != game.book and child != game.menus:
			if phase_age > 0.5:
				shot("paper_%02d_%s_%s" % [game.chapter+1,game.phase,str(game.event.id)])
			var tick_rate: float = 1.2 if watch else 10.0
			if phase_age > 0.55 and int(phase_age*tick_rate) != paper_tick:
				paper_tick = int(phase_age*tick_rate)
				if child.has_method("set_tag"):
					ledger_step(child)
				else:
					puzzle_step(child)
			return

func ledger_step(writer: Node) -> void:
	for i in range(writer.tags.size()):
		if writer.tags[i] == "":
			writer.set_tag(i,["seen","heard","unknown"][seeded.randi_range(0,2)])
			return
	writer.write_down()

func puzzle_step(puzzle: Node) -> void:
	match str(puzzle.config.kind):
		"crosscheck":
			if puzzle.finish_button.visible:
				puzzle.finish()
				return
			for i in range(puzzle.config.left.size()):
				if puzzle.solved.has(i):
					continue
				puzzle.pick_left(i)
				var key: String = puzzle.config.left[i].key
				for j in range(puzzle.config.right.size()):
					if puzzle.config.right[j].key == key:
						puzzle.pick_right(j)
						return
		"deduce":
			if puzzle.question_index < puzzle.config.questions.size():
				puzzle.pick_answer(str(puzzle.config.questions[puzzle.question_index].answer))
		"memory_see":
			if puzzle.remaining < 4.0:
				puzzle.finish_button.pressed.emit()
		"memory_recall":
			for r in range(puzzle.config.rows.size()):
				if not puzzle.answers.has(r):
					var options: Array = puzzle.config.rows[r][2]
					puzzle.answer(r,options[seeded.randi_range(0,options.size()-1)])
					return
			puzzle.finish_recall()

func ending_drive() -> void:
	if ending_done:
		return
	for child in game.overlay.get_children():
		if child.has_method("show_reckoning"):
			if child.rolling:
				shot("ending_roll")
				if child.roll.position.y < 300.0:
					child.show_reckoning()
			elif child.reckoned:
				ending_done = true
				await get_tree().create_timer(1.0*Engine.time_scale).timeout
				shot("ending_reckoning")
				game.book.open()
				await get_tree().create_timer(0.4*Engine.time_scale).timeout
				shot("book_records")
				game.book.show_tab("evidence")
				await get_tree().create_timer(0.2*Engine.time_scale).timeout
				shot("book_evidence")
				game.book.show_tab("names")
				await get_tree().create_timer(0.2*Engine.time_scale).timeout
				shot("book_names")
				game.book.close()
				var missed: Array = []
				for c: Dictionary in game.chapters:
					for key: String in c.scenes:
						for e: Dictionary in c.scenes[key].get("extras",[]):
							if e.has("name") and not game.state.names.any(func(n: Dictionary) -> bool: return n.name == e.name):
								missed.append("%s(%s)" % [e.name,key])
				note("BOT_MISSED %s" % str(missed))
				note("BOT_REVERSALS %d text_turns=%d" % [reversals,text_turns])
				note("BOT_DONE visited=%d journal=%d evidence=%d names=%d/%d decisions=%d right=%d/%d" % [visited,game.state.journal.size(),game.state.evidence.size(),game.state.names.size(),game.name_total,game.state.decisions.size(),game.state.right,game.state.total])
				finish(0)
			return

func finish(code: int) -> void:
	release_all()
	if out_dir != "":
		var file := FileAccess.open(out_dir+"/bot.log",FileAccess.WRITE)
		if file != null:
			file.store_string("\n".join(log_lines))
	Engine.time_scale = 1.0
	get_tree().quit(code)
