extends Node2D
# Action set pieces. Each kind plays differently but shares breath, checkpoints and retry.
# The story never branches on these; failing only returns the player to the last checkpoint.
signal finished
const FLOOR := 560.0
var game: Node
var player: CharacterBody2D
var stage: Node2D
var config: Dictionary = {}
var kind: String = ""
var breath: int = 4
var max_breath: int = 4
var fails: int = 0
var checkpoint_x: float = 0.0
var goal_x: float = 0.0
var active: bool = false
var resetting: bool = false
var clock: float = 0.0
var bodies: Array[Node] = []
var obstacles: Array = []
var low_hazards: Array = []
var blockers: Array = []
var enemies: Array = []
var waves: Array = []
var wave_index: int = 0
var in_wave: bool = false
var parry_time: float = 0.0
var sparks: Array = []
var ally_clock: float = 0.0
var ally_busy: float = 0.0
var combo: int = 0
var flood_x: float = -9999.0
var slashes: Array = []
var combo_show: float = 0.0
var pursuers: Array = []
var horses: Array = []
var arrows: Array = []
var pending: Array = []
var covers: Array = []
var volley_clock: float = 1.2
var volley_index: int = 0
var guards: Array = []
var detection: float = 0.0
var ally: Node2D = null
var rope_progress: float = 0.0
var strike_clock: float = 2.2
var strike_window: float = 0.0
var platforms: Array = []
var slip_timer: Dictionary = {}
var font: Font

func start(owner_game: Node, cfg: Dictionary) -> void:
	game = owner_game
	player = game.player
	stage = game.stage
	config = cfg
	kind = cfg.get("kind","chase")
	font = load("res://fonts/Korean.otf")
	breath = 4
	max_breath = 4
	goal_x = float(cfg.get("goal",stage.width-160.0))
	checkpoint_x = float(cfg.get("start",180.0))
	player.teleport(checkpoint_x)
	player.facing = 1.0
	call("setup_"+kind)
	game.hud.show_breath(breath,max_breath,kind not in ["stealth","escort","climb"])
	game.hud.set_action_hint(str(cfg.get("hint","")))
	active = true
	Audio.play_music(str(cfg.get("music","action")),0.8)

func _exit_tree() -> void:
	player.speed_limit = 0.0
	player.bound_left = 50.0
	player.bound_right = stage.width-50.0
	if game != null and game.hud != null:
		game.hud.hide_breath()
		game.hud.set_action_hint("")

func _physics_process(dt: float) -> void:
	if not active or resetting:
		queue_redraw()
		return
	clock += dt
	call("tick_"+kind,dt)
	for cp: float in config.get("checkpoints",[]):
		if player.position.x > cp and cp > checkpoint_x:
			checkpoint_x = cp
			game.hud.toast("여기까지는 왔다.")
	queue_redraw()

func complete() -> void:
	if not active:
		return
	active = false
	finished.emit()

# --- shared ----------------------------------------------------------------
func hit(push: float=-260.0, words: String="") -> void:
	if player.invulnerable > 0 or resetting:
		return
	Audio.play("hit",-2,0.05)
	game.shake(9.0)
	game.flash(Color(0.6,0.1,0.05,0.28))
	if kind == "battle":
		spray(player.position+Vector2(0,-70),signf(push),10)
		combo = 0
	if words != "":
		game.hud.toast(words)
	if Settings.assist:
		player.hurt(push)
		return
	player.hurt(push)
	breath -= 1
	game.hud.show_breath(breath,max_breath,true)
	if breath <= 0:
		fail("숨이 끊어질 것 같았다. 다시.")

func fail(words: String) -> void:
	if resetting:
		return
	resetting = true
	fails += 1
	Audio.play("fail",-4)
	game.hud.toast(words)
	game.fade_call(reset_to_checkpoint)

func reset_to_checkpoint() -> void:
	# Each retry grants one more breath, so nobody gets stuck on a story beat.
	max_breath = mini(4+fails,8)
	breath = max_breath
	game.hud.show_breath(breath,max_breath,kind not in ["stealth","escort","climb"])
	player.teleport(checkpoint_x)
	player.facing = 1.0
	arrows.clear()
	pending.clear()
	detection = 0.0
	if has_method("reset_"+kind):
		call("reset_"+kind)
	resetting = false

func add_box(x: float, y: float, w: float, h: float, one_way: bool=false) -> StaticBody2D:
	var body := StaticBody2D.new()
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(w,h)
	shape.shape = rect
	shape.one_way_collision = one_way
	body.position = Vector2(x,y)
	body.add_child(shape)
	add_child(body)
	bodies.append(body)
	return body

func spawn(actor_kind: String, x: float, tint: String="ffffff") -> Node2D:
	return stage.add_actor({"id":"enc_%d" % stage.actors.size(),"kind":actor_kind,"x":x,"tint":tint})

# --- chase -----------------------------------------------------------------
func setup_chase() -> void:
	for item: Dictionary in config.get("obstacles",[]):
		var x: float = item.x
		if item.type == "low":
			low_hazards.append({"x":x})
		else:
			var soldier: Node2D = spawn("guard",x,str(item.get("tint","8a8f9c")))
			soldier.face(-1.0)
			blockers.append({"node":soldier,"x":x,"passed":false})
	for spec: Dictionary in config.get("pursuers",[]):
		var actor: Node2D = spawn(spec.get("kind","guard"),checkpoint_x-float(spec.gap),spec.get("tint","ffffff"))
		actor.moving = true
		actor.face(1.0)
		pursuers.append({"node":actor,"gap":float(spec.gap),"speed":float(spec.speed)})
	flood_x = checkpoint_x-float(config.get("flood",0))
	for x: float in config.get("horses",[]):
		horses.append({"trigger":x,"state":0,"x":0.0,"t":0.0,"node":null})

func reset_chase() -> void:
	flood_x = checkpoint_x-float(config.get("flood",0))
	for p: Dictionary in pursuers:
		p.node.position.x = checkpoint_x-p.gap
	for b: Dictionary in blockers:
		if b.x > checkpoint_x:
			b.passed = false
			b.node.position.x = b.x
			b.node.face(-1.0)
			b.node.lean = 0.0
	for h: Dictionary in horses:
		if h.trigger > checkpoint_x:
			h.state = 0
			if h.node != null:
				h.node.visible = false

func tick_chase(dt: float) -> void:
	if config.has("flood"):
		flood_x += float(config.get("flood_speed",205))*dt
		if player.position.x < flood_x+12.0:
			hit(320.0,"물살이 발목을 잡아챘다.")
			flood_x = player.position.x-340.0
	for p: Dictionary in pursuers:
		var node: Node2D = p.node
		node.position.x += p.speed*dt
		if player.position.x-node.position.x > 720.0:
			node.position.x = player.position.x-720.0
		if absf(node.position.x-player.position.x) < 34.0 and player.position.y > 500.0:
			hit(300.0,"붙잡힐 뻔했다.")
			node.position.x = player.position.x-360.0
	for hazard: Dictionary in low_hazards:
		if absf(hazard.x-player.position.x) < 26.0 and not player.is_crouching() and not player.is_dodging():
			hit(-180.0,"낮게 지나가야 한다.")
	for b: Dictionary in blockers:
		var node: Node2D = b.node
		var gap: float = node.position.x-player.position.x
		if not b.passed and gap < 170.0 and gap > 0.0 and node.lean == 0.0:
			node.pose_lean(-0.18,0.2)
		if not b.passed and absf(gap) < 40.0:
			b.passed = true
			if player.is_dodging():
				Audio.play("dodge",-6)
			else:
				node.pose_lean(0.2,0.1)
				node.lunge(30.0,0.1)
				hit(-240.0,"팔 밑으로 굴러서 지나가라.")
				b.passed = false
		if gap < -70.0 and b.passed and node.facing < 0:
			node.face(1.0)
			node.pose_lean(0.0,0.2)
	for h: Dictionary in horses:
		tick_horse(h,dt)
	if player.position.x >= goal_x:
		complete()

func tick_horse(h: Dictionary, dt: float) -> void:
	match h.state:
		0:
			if player.position.x > h.trigger:
				h.state = 1
				h.t = 1.15
				Audio.play("horse",-2)
				game.hud.alert_left("말발굽 소리 — 구르기!")
		1:
			h.t -= dt
			if h.t <= 0:
				h.state = 2
				h.x = player.position.x-720.0
				if h.node == null:
					h.node = make_horse()
				h.node.visible = true
		2:
			h.x += 860.0*dt
			h.node.position.x = h.x
			if absf(h.x-player.position.x) < 56.0:
				hit(320.0,"말이 어깨를 쳤다.")
			if h.x > player.position.x+800.0:
				h.state = 3
				h.node.visible = false

func make_horse() -> Node2D:
	# Rider and mount as dark moving shapes; it is night and they pass in a blink.
	var mount: Node2D = spawn("cow",0,"20201f")
	mount.sprite.scale = Vector2(mount.base_scale*1.25,mount.base_scale*1.1)
	mount.moving = true
	mount.face(1.0)
	var rider: Node2D = load("res://scripts/actor.gd").new()
	mount.add_child(rider)
	rider.setup("guard",Color("151515"),0.8)
	rider.face(1.0)
	rider.position = Vector2(-6,-78)
	return mount

# --- defend: running a gate under arrow fire -------------------------------
func setup_defend() -> void:
	covers = config.get("covers",[])
	ally = spawn("doik",checkpoint_x-90.0)
	ally.follow_target = player
	ally.follow_gap = 110.0
	ally.follow_speed = 280.0
	volley_clock = 1.0

func reset_defend() -> void:
	ally.position.x = checkpoint_x-90.0
	volley_clock = 1.2

func tick_defend(dt: float) -> void:
	volley_clock -= dt
	if volley_clock <= 0:
		queue_volley()
		volley_clock = randf_range(1.5,2.1)-minf(player.position.x/goal_x*0.5,0.5)
	for shot: Dictionary in pending:
		shot.t -= dt
	for i in range(pending.size()-1,-1,-1):
		if pending[i].t <= 0:
			launch(pending[i])
			pending.remove_at(i)
	for i in range(arrows.size()-1,-1,-1):
		var arrow: Dictionary = arrows[i]
		if arrow.type == "rain":
			arrow.t -= dt
			if arrow.t <= 0:
				if absf(player.position.x-arrow.x) < 70.0 and not under_cover():
					hit(-120.0,"화살비는 멈춰서 맞는 것이 아니다.")
				arrows.remove_at(i)
			continue
		var before: float = arrow.x
		arrow.x -= 680.0*dt
		var blocked := false
		for cover: float in covers:
			if before >= cover+18.0 and arrow.x < cover+18.0 and player.position.x < cover+6.0 and player.position.x > cover-150.0:
				blocked = true
				Audio.play("arrow_hit",-8,0.1)
		if blocked:
			arrows.remove_at(i)
			continue
		if before >= player.position.x-14.0 and arrow.x <= player.position.x+14.0:
			var safe: bool = player.is_dodging() or player.is_crouching()
			if not safe:
				hit(-200.0,"화살이 오면 몸을 낮춰라")
		if arrow.x < player.position.x-720.0:
			arrows.remove_at(i)
	if player.position.x >= goal_x and not in_wave:
		complete()

func under_cover() -> bool:
	for cover: float in covers:
		if absf(player.position.x-(cover-40.0)) < 70.0:
			return true
	return false

func queue_volley() -> void:
	volley_index += 1
	var type: String = ["high","rain","high","high","rain"][volley_index%5]
	if type == "rain":
		var x: float = player.position.x+randf_range(120,260)
		pending.append({"t":0.05,"type":"rain","x":x})
	else:
		pending.append({"t":0.62,"type":type,"x":player.position.x+700.0,"warn":true})

func launch(shot: Dictionary) -> void:
	Audio.play("arrow",-6,0.1)
	if shot.type == "rain":
		arrows.append({"type":"rain","x":shot.x,"t":1.0})
	else:
		arrows.append({"type":shot.type,"x":player.position.x+700.0})

# --- battle: a clerk with a dead man's shield, beside a friend with a spear ----------
# Strikes can be turned aside with a well-timed block; heavy thrusts (red) must be rolled away from.
# Gang Yun never kills: he opens the guard and Doik finishes it.
func setup_battle() -> void:
	covers = config.get("covers",[])
	waves = config.get("waves",[])
	ally = spawn("doik",checkpoint_x-90.0)
	ally.follow_target = player
	ally.follow_gap = 110.0
	ally.follow_speed = 280.0
	volley_clock = 1.0

func reset_battle() -> void:
	ally.position.x = player.position.x-90.0
	ally.follow_target = player
	for e: Dictionary in enemies:
		if is_instance_valid(e.node):
			stage.actors.erase(e.node.get_meta("id"))
			e.node.queue_free()
	enemies.clear()
	in_wave = false
	player.bound_left = 50.0
	player.bound_right = stage.width-50.0
	for w: Dictionary in waves:
		if float(w.x) > checkpoint_x:
			w["done"] = false
	wave_index = 0
	while wave_index < waves.size() and waves[wave_index].get("done",false):
		wave_index += 1
	volley_clock = 1.2

func tick_battle(dt: float) -> void:
	parry_time = maxf(0.0,parry_time-dt)
	tick_sparks(dt)
	if in_wave:
		tick_wave(dt)
		return
	if wave_index < waves.size() and player.position.x >= float(waves[wave_index].x):
		start_wave(waves[wave_index])
		return
	tick_defend(dt)

func start_wave(wave: Dictionary) -> void:
	in_wave = true
	arrows.clear()
	pending.clear()
	var x: float = float(wave.x)
	checkpoint_x = x-40.0
	player.bound_left = x-300.0
	player.bound_right = x+300.0
	game.hud.toast(str(wave.get("say","막아라!")))
	Audio.play("alert",-5)
	game.shake(4.0)
	var heavy_left: int = int(wave.get("heavy",0))
	for i in range(int(wave.count)):
		var from_left: bool = wave.get("flank",false) and i == 0
		var sx: float = x-420.0 if from_left else x+420.0+i*90.0
		var node: Node2D = spawn("guard",sx,"a8a090" if heavy_left <= 0 else "c07a60")
		node.face(1.0 if from_left else -1.0)
		node.moving = true
		var boss: bool = wave.get("boss",false) and i == 0
		if boss:
			node.base_scale = 1.12
			node.sprite.modulate = Color("e8b08a")
		enemies.append({"node":node,"state":"approach","t":randf_range(0.4,1.4),"heavy":heavy_left > 0 or boss,"hp":2 if boss else 1,"boss":boss})
		heavy_left -= 1
	ally_clock = 2.5
	ally.follow_target = null

func tick_wave(dt: float) -> void:
	var px: float = player.position.x
	var alive: int = 0
	for e: Dictionary in enemies:
		var node: Node2D = e.node
		if e.state == "dead":
			continue
		alive += 1
		var gap: float = px-node.position.x
		match str(e.state):
			"approach":
				node.face(signf(gap))
				if absf(gap) > 84.0:
					node.moving = true
					node.position.x += signf(gap)*130.0*dt
				else:
					node.moving = false
					e.t -= dt
					if e.t <= 0.0:
						e.state = "windup"
						e.t = 0.72 if e.heavy else 0.58
						node.pose_lean(-0.3,0.3)
						Audio.play("alert",-13)
			"windup":
				node.face(signf(gap))
				e.t -= dt
				if e.t <= 0.0:
					strike(e)
			"recover":
				e.t -= dt
				if e.t <= 0.0:
					node.pose_lean(0.0,0.2)
					e.state = "approach"
					e.t = randf_range(0.8,1.9)
			"stagger":
				e.t -= dt
				if e.t <= 0.0:
					node.pose_lean(0.0,0.2)
					e.state = "approach"
					e.t = 0.6
	tick_ally(dt)
	if alive == 0:
		end_wave()

func strike(e: Dictionary) -> void:
	var node: Node2D = e.node
	node.pose_lean(0.34,0.06)
	node.lunge(46.0,0.09)
	Audio.play("dodge",-7)
	slashes.append({"from":node.position+Vector2(node.facing*20.0,-72),"dir":node.facing,"t":0.14,"heavy":e.heavy})
	var gap: float = absf(player.position.x-node.position.x)
	if gap > 130.0 or player.is_dodging():
		e.state = "recover"
		e.t = 0.7
		return
	if parry_time > 0.0 and not e.heavy:
		parried(e)
		return
	e.state = "recover"
	e.t = 0.9
	hit(-210.0*signf(node.position.x-player.position.x),"붉은 찌르기는 막을 수 없다 — 굴러라" if e.heavy else "찌르기가 닿기 직전에 막아라")

func parried(e: Dictionary) -> void:
	var node: Node2D = e.node
	Audio.play("arrow_hit",0,0.08)
	Audio.play("hit",-9,0.1)
	game.shake(7.0)
	game.hit_stop(0.075)
	add_sparks(Vector2((player.position.x+node.position.x)/2.0,FLOOR-74.0),Color("ffd98a"),14)
	node.pose_lean(-0.34,0.1)
	node.shoved(signf(node.position.x-player.position.x)*30.0)
	e.state = "stagger"
	e.t = 2.4
	player.trigger("fear",0.22)
	ally_clock = minf(ally_clock,0.25)
	combo += 1
	combo_show = 1.4
	# A steady hand steadies the breath.
	if combo%3 == 0 and breath < max_breath:
		breath += 1
		game.hud.show_breath(breath,max_breath,true)
		game.hud.toast("막기가 몸에 붙었다. 숨이 돌아온다.")

func tick_ally(dt: float) -> void:
	# Doik goes for whoever the player has opened up, or whoever has stood longest.
	ally_busy = maxf(0.0,ally_busy-dt)
	if ally_busy > 0.0:
		return
	ally_clock -= dt
	var victim: Variant = null
	for e: Dictionary in enemies:
		if e.state == "stagger":
			victim = e
			break
	if victim == null and ally_clock > -6.0:
		return
	if victim == null:
		for e: Dictionary in enemies:
			if e.state != "dead":
				victim = e
				break
	if victim == null:
		return
	ally_clock = 2.5
	ally_busy = 1.1
	var node: Node2D = victim.node
	var side: float = signf(ally.position.x-node.position.x)
	if side == 0.0:
		side = -1.0
	var tween := create_tween()
	ally.face(-side)
	ally.moving = true
	tween.tween_property(ally,"position:x",node.position.x+side*92.0,0.28).set_trans(Tween.TRANS_QUAD)
	tween.tween_callback(func() -> void:
		ally.moving = false
		ally.pose_lean(0.32,0.06)
		ally.lunge(26.0,0.08)
		kill(victim)
		await get_tree().create_timer(0.35,false).timeout
		if is_instance_valid(ally):
			ally.pose_lean(0.0,0.3))

func spray(at: Vector2, dir: float, count: int) -> void:
	if not Settings.gore:
		add_sparks(at,Color("d8d0c0"),int(count/3.0))
		return
	for i in range(count):
		sparks.append({"p":at+Vector2(randf_range(-6,6),randf_range(-14,14)),"v":Vector2(dir*randf_range(60,340),randf_range(-260,60)),"t":randf_range(0.3,0.75),"c":Color(randf_range(0.42,0.62),0.04,0.03),"blood":true})

func kill(e: Dictionary) -> void:
	if e.state == "dead":
		return
	var node: Node2D = e.node
	var dir: float = signf(node.position.x-ally.position.x)
	Audio.play("hit",-3,0.08)
	game.shake(5.0)
	game.hit_stop(0.05)
	spray(node.position+Vector2(0,-72),dir,26)
	slashes.append({"from":ally.position+Vector2(ally.facing*24.0,-74),"dir":ally.facing,"t":0.14,"heavy":false})
	e.hp = int(e.hp)-1
	if e.hp > 0:
		node.shoved(dir*44.0)
		node.pose_lean(-0.3,0.08)
		e.state = "recover"
		e.t = 1.1
		return
	e.state = "dead"
	stage.add_blood(node.position.x-dir*24.0,1.1)
	node.moving = false
	node.pose_lean(0.0,0.05)
	node.fall(-node.facing,0.35)

func end_wave() -> void:
	in_wave = false
	waves[wave_index]["done"] = true
	wave_index += 1
	player.bound_left = 50.0
	player.bound_right = stage.width-50.0
	ally.follow_target = player
	ally.pose_lean(0.0,0.2)
	game.hud.toast("도익의 창끝에서 피가 떨어졌다. 아무도 말하지 않았다.")
	volley_clock = 1.6

func add_sparks(at: Vector2, color: Color, count: int) -> void:
	for i in range(count):
		sparks.append({"p":at,"v":Vector2(randf_range(-190,190),randf_range(-230,40)),"t":randf_range(0.18,0.42),"c":color})

func tick_sparks(dt: float) -> void:
	for i in range(sparks.size()-1,-1,-1):
		var s: Dictionary = sparks[i]
		s.t -= dt
		s.v.y += 620.0*dt
		s.p += s.v*dt
		if s.t <= 0.0:
			if s.get("blood",false) and s.p.y > FLOOR-90.0 and randf() < 0.34:
				stage.add_blood(s.p.x,0.22)
			sparks.remove_at(i)
	combo_show = maxf(0.0,combo_show-dt)
	for i in range(slashes.size()-1,-1,-1):
		slashes[i].t -= dt
		if slashes[i].t <= 0.0:
			slashes.remove_at(i)

# --- stealth ---------------------------------------------------------------
func setup_stealth() -> void:
	covers = config.get("covers",[])
	for spec: Dictionary in config.get("guards",[]):
		var node: Node2D = spawn("guard",float(spec.a),spec.get("tint","c0c4d0"))
		guards.append({"node":node,"a":float(spec.a),"b":float(spec.b),"dir":1.0,"wait":0.0,"speed":float(spec.get("speed",70)),"seen":0.0})
		node.face(1.0)
		node.moving = true

func reset_stealth() -> void:
	for g: Dictionary in guards:
		g.node.position.x = g.a
		g.dir = 1.0
		g.wait = 0.0

func hidden_now() -> bool:
	if not player.is_crouching():
		return false
	for cover: float in covers:
		if absf(player.position.x-cover) < 38.0:
			return true
	return false

func tick_stealth(dt: float) -> void:
	var seen := false
	var running: bool = Input.is_action_pressed("run") and absf(player.velocity.x) > 200.0
	for g: Dictionary in guards:
		var node: Node2D = g.node
		if g.wait > 0:
			g.wait -= dt
			node.moving = false
			if g.wait <= 0:
				g.dir *= -1.0
				node.face(g.dir)
		else:
			node.moving = true
			node.position.x += g.dir*g.speed*dt
			if (g.dir > 0 and node.position.x >= g.b) or (g.dir < 0 and node.position.x <= g.a):
				g.wait = 1.1
		var offset: float = player.position.x-node.position.x
		if running and absf(offset) < 190.0:
			g.dir = signf(offset)
			node.face(g.dir)
			game.hud.toast("발소리가 너무 크다.")
		if signf(offset) == g.dir and absf(offset) < 270.0 and absf(offset) > 0.0 and not hidden_now():
			seen = true
	if Settings.assist:
		seen = false
	detection = clampf(detection+(dt*1.7 if seen else -dt*1.1),0.0,1.0)
	if detection >= 1.0:
		Audio.play("alert",-3)
		fail("들켰다. 낮게, 천천히.")
	if player.position.x >= goal_x:
		complete()

# --- escort ----------------------------------------------------------------
func setup_escort() -> void:
	ally = stage.actor(config.get("charge","연화"))
	if ally == null:
		ally = spawn("yeonhwa",checkpoint_x-60.0)
	ally.position.x = checkpoint_x-70.0
	ally.visible = true
	ally.follow_target = player
	ally.follow_gap = 72.0
	ally.follow_speed = 165.0
	player.speed_limit = 190.0
	for i in range(2):
		var soldier: Node2D = spawn("guard",checkpoint_x-420.0-i*90.0)
		soldier.face(1.0)
		soldier.moving = true
		pursuers.append({"node":soldier,"gap":420.0+i*90.0,"speed":82.0})

func reset_escort() -> void:
	ally.position.x = checkpoint_x-70.0
	for p: Dictionary in pursuers:
		p.node.position.x = checkpoint_x-p.gap

func tick_escort(dt: float) -> void:
	for p: Dictionary in pursuers:
		p.node.position.x += p.speed*dt
		if p.node.position.x > ally.position.x-28.0:
			fail("군사의 손이 연화에게 닿았다. 다시.")
			return
	if ally.position.x >= goal_x-90.0:
		ally.follow_target = null
		ally.moving = false
		complete()

# --- rope: cut the bonds while Doik holds the swords ----------------------
func setup_rope() -> void:
	player.locked = true
	player.trigger("interact",0.4)
	ally = stage.actor("손도익")
	strike_clock = 2.4
	rope_progress = 0.0

func reset_rope() -> void:
	rope_progress = 0.0
	strike_clock = 2.4
	strike_window = 0.0
	player.locked = true

func tick_rope(dt: float) -> void:
	player.locked = true
	rope_progress = maxf(0.0,rope_progress-dt*0.05)
	if strike_window > 0:
		strike_window -= dt
		if strike_window <= 0:
			hit(0.0,"칼등이 어깨를 스쳤다.")
			strike_clock = randf_range(1.8,2.8)
	else:
		strike_clock -= dt
		if strike_clock <= 0:
			strike_window = 0.85
			Audio.play("alert",-6)
			game.hud.alert_left("칼이 온다 — %s" % Settings.key_label("dodge"))
	if rope_progress >= 1.0:
		Audio.play("rope",-1)
		player.locked = false
		complete()

func _unhandled_input(event: InputEvent) -> void:
	if kind == "battle" and active and not resetting and event.is_action_pressed("interact") and not event.is_echo():
		parry_time = 0.26
		player.trigger("fear",0.2)
		Audio.play("rope",-14,0.2)
		get_viewport().set_input_as_handled()
		return
	if kind != "rope" or not active or resetting or event.is_echo():
		return
	if event.is_action_pressed("interact") or event.is_action_pressed("jump"):
		rope_progress += 0.075
		Audio.play("rope",-9,0.15)
		player.trigger("interact",0.15)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("dodge") and strike_window > 0:
		strike_window = 0.0
		strike_clock = randf_range(1.8,2.8)
		Audio.play("dodge",-4)
		player.trigger("dodge",0.25)
		player.velocity.x = 0.0
		get_viewport().set_input_as_handled()

# --- climb: the persimmon tree up to the study's vent ----------------------
func setup_climb() -> void:
	for spec: Dictionary in config.get("platforms",[]):
		var body := add_box(float(spec.x),float(spec.y)+4.0,float(spec.w),10.0,true)
		platforms.append({"x":float(spec.x),"y":float(spec.y),"w":float(spec.w),"slip":spec.get("slip",false),"body":body,"timer":0.0,"down":0.0,"used":false})

func reset_climb() -> void:
	for p: Dictionary in platforms:
		p.used = false
		p.down = 0.0
		p.body.get_child(0).set_deferred("disabled",false)

func tick_climb(dt: float) -> void:
	for p: Dictionary in platforms:
		if p.down > 0:
			p.down -= dt
			if p.down <= 0:
				p.body.get_child(0).set_deferred("disabled",false)
		if not p.slip or p.used or not player.is_on_floor():
			continue
		if absf(player.position.y-p.y) < 6.0 and absf(player.position.x-p.x) < p.w/2.0+8.0:
			p.timer += dt
			if p.timer > 0.55:
				p.used = true
				p.down = 1.4
				p.body.get_child(0).set_deferred("disabled",true)
				Audio.play("thud",-8)
				game.hud.toast("젖은 가지가 미끄러졌다. 다시.")
	var goal: Dictionary = config.get("vent",{})
	if player.position.distance_to(Vector2(float(goal.x),float(goal.y))) < 70.0:
		player.locked = true
		complete()

# --- drawing ---------------------------------------------------------------
func _draw() -> void:
	for item: Dictionary in obstacles:
		draw_obstacle(item)
	for hazard: Dictionary in low_hazards:
		var x: float = hazard.x
		draw_line(Vector2(x-34,FLOOR-74),Vector2(x+34,FLOOR-66),Color("3a2f22"),8)
		draw_line(Vector2(x-6,FLOOR-70),Vector2(x-22,FLOOR-98),Color("3a2f22"),4)
		draw_line(Vector2(x+14,FLOOR-68),Vector2(x+24,FLOOR-100),Color("3a2f22"),4)
	if config.has("flood"):
		draw_rect(Rect2(flood_x-1600,FLOOR-44,1600,120),Color(0.32,0.28,0.18,0.82))
		for i in range(26):
			var fx: float = flood_x-fposmod(i*53.0,1200.0)
			draw_line(Vector2(fx,FLOOR-44+sin(clock*6.0+i)*4.0),Vector2(fx+30,FLOOR-44+sin(clock*6.0+i+1)*4.0),Color(0.8,0.76,0.62,0.6),2)
		for i in range(10):
			draw_circle(Vector2(flood_x-i*9.0,FLOOR-46+sin(clock*11.0+i)*7.0),5.0-i*0.3,Color(0.85,0.82,0.7,0.7))
	match kind:
		"defend": draw_defend()
		"battle": draw_battle()
		"stealth": draw_stealth()
		"rope": draw_rope()
		"climb": draw_climb()
	var goal_mark: bool = kind in ["chase","defend","stealth","escort","battle"] and not in_wave
	if goal_mark:
		var y: float = FLOOR-120.0+sin(clock*3.0)*4.0
		draw_colored_polygon(PackedVector2Array([Vector2(goal_x,y-12),Vector2(goal_x+9,y),Vector2(goal_x,y+12),Vector2(goal_x-9,y)]),Color("e0bd79"))

func draw_battle() -> void:
	if not in_wave:
		draw_defend()
	# The round shield he picked up; it comes up when he blocks.
	var side: float = player.facing
	var up: bool = parry_time > 0.0
	var at := player.position+Vector2(side*(26.0 if up else 8.0),-72.0 if up else -58.0)
	draw_circle(at,19.0,Color("4a3a28"))
	draw_circle(at,16.0,Color("6e5a3d"))
	draw_circle(at,5.0,Color("a8956c"))
	for e: Dictionary in enemies:
		if e.state == "windup":
			var head: Vector2 = e.node.position+Vector2(0,-160)
			var pulse: float = 0.6+0.4*sin(clock*24.0)
			draw_string(font,head+Vector2(-8,0),"!",HORIZONTAL_ALIGNMENT_LEFT,-1,40,Color(1,0.3,0.15,pulse) if e.heavy else Color(1,0.84,0.4,pulse))
			if e.heavy:
				draw_string(font,head+Vector2(-22,22),"구르기",HORIZONTAL_ALIGNMENT_LEFT,-1,15,Color(1,0.55,0.4))
		elif e.state == "stagger":
			draw_string(font,e.node.position+Vector2(-14,-156),"빈틈",HORIZONTAL_ALIGNMENT_LEFT,-1,16,Color("cfe0c4"))
	for e: Dictionary in enemies:
		if e.state != "windup":
			continue
		# The closing ring says exactly when: block as it meets the inner circle.
		var point: Vector2 = e.node.position+Vector2(e.node.facing*40.0,-76.0)
		var total: float = 0.72 if e.heavy else 0.58
		var k: float = clampf(e.t/total,0.0,1.0)
		var col: Color = Color(1,0.3,0.15) if e.heavy else Color(1,0.86,0.45)
		draw_arc(point,14.0,0,TAU,20,Color(col,0.55),2)
		draw_arc(point,14.0+k*58.0,0,TAU,28,Color(col,0.95-k*0.5),3)
	for sl: Dictionary in slashes:
		var a: float = sl.t/0.14
		var col: Color = Color(1,0.5,0.3,a) if sl.heavy else Color(1,0.96,0.85,a)
		var from: Vector2 = sl.from
		var to: Vector2 = from+Vector2(sl.dir*96.0,8.0)
		draw_line(from,to,col,5.0*a+1.0)
		draw_arc(to-Vector2(sl.dir*40.0,0),46.0,-0.9,0.9,12,Color(col,a*0.5),3) if sl.dir > 0 else draw_arc(to-Vector2(sl.dir*40.0,0),46.0,PI-0.9,PI+0.9,12,Color(col,a*0.5),3)
	for s: Dictionary in sparks:
		var size: float = 4.0 if s.get("blood",false) else 3.0
		draw_rect(Rect2(s.p,Vector2(size,size)),s.c)
	if combo >= 2 and combo_show > 0.0:
		draw_string(font,player.position+Vector2(-36,-146),"막기 ×%d" % combo,HORIZONTAL_ALIGNMENT_LEFT,-1,22,Color(1,0.9,0.6,clampf(combo_show,0,1)))

func draw_obstacle(item: Dictionary) -> void:
	var x: float = item.x
	var h: float = item.h
	if item.type == "log":
		draw_rect(Rect2(x-22,FLOOR-h,44,h),Color("4a3a28"))
		draw_circle(Vector2(x-22,FLOOR-h/2),h/2,Color("6b5539"))
		draw_circle(Vector2(x-22,FLOOR-h/2),h/4,Color("80694a"))
	else:
		draw_rect(Rect2(x-22,FLOOR-h,44,h),Color("5e4a33"))
		draw_rect(Rect2(x-22,FLOOR-h,44,4),Color("8a7350"))
		draw_line(Vector2(x-22,FLOOR-h),Vector2(x+22,FLOOR),Color("3e3122"),2)

func draw_defend() -> void:
	for cover: float in covers:
		draw_rect(Rect2(cover-8,FLOOR-98,16,98),Color("55432d"))
		draw_rect(Rect2(cover-30,FLOOR-104,52,76),Color("6e5a3d"))
		for i in range(5):
			draw_line(Vector2(cover-30+i*13,FLOOR-104),Vector2(cover-30+i*13,FLOOR-28),Color("4a3a28"),2)
	var view: float = player.position.x
	for shot: Dictionary in pending:
		if shot.get("warn",false):
			var y: float = 470.0 if shot.type == "high" else 540.0
			draw_line(Vector2(view-640,y),Vector2(view+640,y),Color(0.9,0.25,0.15,0.16+0.2*sin(clock*30.0)),2)
			draw_colored_polygon(PackedVector2Array([Vector2(view+610,y),Vector2(view+630,y-10),Vector2(view+630,y+10)]),Color("d9503a"))
	for arrow: Dictionary in arrows:
		if arrow.type == "rain":
			var k: float = clampf(1.0-arrow.t,0,1)
			draw_set_transform(Vector2(arrow.x,FLOOR-2),0,Vector2(1,0.16))
			draw_circle(Vector2.ZERO,70,Color(0.85,0.2,0.1,0.14+k*0.3))
			draw_set_transform(Vector2.ZERO)
			for i in range(7):
				var ax: float = arrow.x-60+i*20
				var ay: float = lerpf(-20.0,FLOOR-30,k)-fposmod(i*37.0,70.0)
				draw_line(Vector2(ax,ay),Vector2(ax-3,ay+26),Color("e4d7b6"),2)
		else:
			var y: float = 470.0 if arrow.type == "high" else 540.0
			draw_line(Vector2(arrow.x,y),Vector2(arrow.x+44,y),Color("e4d7b6"),3)
			draw_colored_polygon(PackedVector2Array([Vector2(arrow.x-8,y),Vector2(arrow.x+2,y-5),Vector2(arrow.x+2,y+5)]),Color("cfd6da"))

func draw_stealth() -> void:
	for cover: float in covers:
		draw_rect(Rect2(cover-36,FLOOR-66,72,66),Color("54432e"))
		draw_rect(Rect2(cover-36,FLOOR-66,72,4),Color("7c6545"))
		draw_line(Vector2(cover,FLOOR-66),Vector2(cover,FLOOR),Color("3a2d1e"),2)
	for g: Dictionary in guards:
		var node: Node2D = g.node
		var eye := Vector2(node.position.x,FLOOR-112)
		var far: float = g.dir*270.0
		var tint := Color(1.0,0.8,0.35,0.13).lerp(Color(1.0,0.25,0.15,0.3),detection)
		draw_colored_polygon(PackedVector2Array([eye,eye+Vector2(far,10),eye+Vector2(far,112)]),tint)
	if detection > 0.02:
		var head := Vector2(player.position.x,FLOOR-150)
		draw_string(font,head+Vector2(-6,0),"!" if detection > 0.6 else "?",HORIZONTAL_ALIGNMENT_CENTER,-1,30,Color(1,0.75-detection*0.6,0.3))
	if hidden_now():
		draw_string(font,Vector2(player.position.x-24,FLOOR-112),"숨었다",HORIZONTAL_ALIGNMENT_LEFT,-1,15,Color("cfe0c4"))

func draw_rope() -> void:
	var x: float = player.position.x
	draw_rect(Rect2(x-110,FLOOR-176,220,14),Color(0,0,0,0.65))
	draw_rect(Rect2(x-108,FLOOR-174,216*rope_progress,10),Color("e0bd79"))
	draw_string(font,Vector2(x-110,FLOOR-184),"밧줄을 끊는다 — %s 연타" % Settings.key_label("interact"),HORIZONTAL_ALIGNMENT_LEFT,-1,16,Color("f0e2c6"))
	if strike_window > 0:
		draw_string(font,Vector2(x+24,FLOOR-126),"!",HORIZONTAL_ALIGNMENT_LEFT,-1,44,Color("e65b3e"))

func draw_climb() -> void:
	for p: Dictionary in platforms:
		if p.down > 0:
			continue
		var x: float = p.x
		var w: float = p.w
		draw_line(Vector2(x-w/2,p.y+5),Vector2(x+w/2,p.y+2),Color("4b3a28"),9)
		draw_line(Vector2(x-w/2,p.y+1),Vector2(x+w/2,p.y-2),Color("6d5637"),2)
		if p.slip and not p.used:
			draw_line(Vector2(x-w/4,p.y),Vector2(x+w/4,p.y-1),Color("9fb0b6"),2)
	var goal: Dictionary = config.get("vent",{})
	var y: float = float(goal.y)
	draw_rect(Rect2(float(goal.x)-28,y-50,56,40),Color("20180f"))
	for i in range(1,4):
		draw_line(Vector2(float(goal.x)-28+i*14,y-50),Vector2(float(goal.x)-28+i*14,y-10),Color("6d5637"),2)
	draw_colored_polygon(PackedVector2Array([Vector2(float(goal.x),y-78+sin(clock*3.0)*4),Vector2(float(goal.x)+8,y-68+sin(clock*3.0)*4),Vector2(float(goal.x),y-58+sin(clock*3.0)*4),Vector2(float(goal.x)-8,y-68+sin(clock*3.0)*4)]),Color("e0bd79"))
