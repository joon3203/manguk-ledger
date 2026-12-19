extends CharacterBody2D
# Foot pivot is the collision capsule's bottom. Frame selection depends on distance,
# rather than elapsed time, keeping gait speed tied to actual world movement.
signal stepped(run: bool)
signal landed
const WALK := 150.0
const RUN := 285.0
const CROUCH := 80.0
const JUMP := 475.0
const GRAVITY := 1150.0
const COYOTE := 0.09
const BUFFER := 0.11
var sprite: AnimatedSprite2D
var clock: float = 0.0
var stride: float = 0.0
var step_mark: float = 0.0
var facing: float = 1.0
var locked: bool = false
var action: String = ""
var action_time: float = 0.0
var state: String = "idle"
var was_grounded: bool = true
var air_time: float = 0.0
var jump_buffer: float = 0.0
var dodge_cooldown: float = 0.0
var invulnerable: float = 0.0
var knockback: float = 0.0
var bound_left: float = 50.0
var bound_right: float = 2350.0
var speed_limit: float = 0.0
var fall_speed: float = 0.0
var script_x: float = -1.0
var dust: Array = []
var ghosts: Array = []
var ghost_clock: float = 0.0
var script_run: bool = false
var nod_time: float = 0.0
var talk_time: float = 0.0

func _ready() -> void:
	floor_snap_length = 8.0
	var shape := CollisionShape2D.new()
	var capsule := CapsuleShape2D.new()
	capsule.radius = 14
	capsule.height = 104
	shape.shape = capsule
	shape.position = Vector2(0,-52)
	add_child(shape)
	sprite = AnimatedSprite2D.new()
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.position = Vector2(0,-64)
	var frames := SpriteFrames.new()
	frames.remove_animation("default")
	for anim: String in ["idle","walk","run","crouch","interact","write","hurt","dodge","jump","land","fear","stop","turn"]:
		frames.add_animation(anim)
		var n: int = 8 if anim in ["idle","walk","run"] else 1
		for i in range(n):
			var path: String = "res://art/hero/%s_%d.png" % [anim,i]
			if ResourceLoader.exists(path): frames.add_frame(anim,load(path))
		frames.set_animation_speed(anim,8)
	sprite.sprite_frames = frames
	var rim_material := ShaderMaterial.new()
	rim_material.shader = load("res://scripts/rim.gdshader")
	sprite.material = rim_material
	add_child(sprite)

func set_rim(color: Vector3) -> void:
	sprite.material.set_shader_parameter("rim",color)

func trigger(a: String, duration: float) -> void:
	action = a
	action_time = duration

func teleport(x: float) -> void:
	position = Vector2(x,560)
	velocity = Vector2.ZERO
	knockback = 0.0
	script_x = -1.0
	action = ""
	action_time = 0.0

func walk_to(x: float, run: bool=false) -> void:
	script_x = clampf(x,bound_left,bound_right)
	script_run = run

func nod() -> void:
	nod_time = 0.5

func is_crouching() -> bool:
	return not locked and Input.is_action_pressed("crouch") and is_on_floor()

func is_dodging() -> bool:
	return action == "dodge"

func hurt(push: float) -> void:
	knockback = push
	invulnerable = 1.1
	trigger("hurt",0.3)

func _physics_process(dt: float) -> void:
	clock += dt
	queue_redraw()
	action_time = maxf(0,action_time-dt)
	dodge_cooldown = maxf(0,dodge_cooldown-dt)
	invulnerable = maxf(0,invulnerable-dt)
	jump_buffer = maxf(0,jump_buffer-dt)
	if action_time == 0: action = ""
	var direction: float = 0.0
	if not locked:
		direction = Input.get_axis("move_left","move_right")
		direction = signf(direction) if absf(direction) > 0.2 else 0.0
	if script_x >= 0.0:
		var gap: float = script_x-position.x
		if absf(gap) < 6.0:
			script_x = -1.0
		else:
			direction = signf(gap)
	var crouching: bool = is_crouching()
	var running: bool = (not locked and Input.is_action_pressed("run")) or (script_x >= 0.0 and script_run)
	var speed: float = RUN if running else WALK
	if crouching: speed = CROUCH
	if speed_limit > 0: speed = minf(speed,speed_limit)
	if direction and direction != facing:
		facing = direction
	var accel: float = 1250.0 if direction != 0.0 else 1500.0
	velocity.x = move_toward(velocity.x,direction*speed,dt*accel)
	if action == "dodge": velocity.x = facing*390
	if knockback != 0.0:
		velocity.x = knockback
		knockback = move_toward(knockback,0.0,dt*900)
	if locked and knockback == 0.0 and script_x < 0.0: velocity.x = 0
	if is_on_floor():
		air_time = 0.0
	else:
		air_time += dt
		var rising_cut: bool = velocity.y < -120 and not Input.is_action_pressed("jump")
		velocity.y += GRAVITY*dt*(1.9 if rising_cut else 1.0)
	if not locked and jump_buffer > 0 and air_time < COYOTE and action != "dodge":
		velocity.y = -JUMP
		jump_buffer = 0
		air_time = COYOTE
		Audio.play("jump",-6,0.08)
	var before: Vector2 = position
	if velocity.y > 0.0:
		fall_speed = velocity.y
	move_and_slide()
	position.x = clampf(position.x,bound_left,bound_right)
	if position.y > 700: teleport(position.x)
	stride += absf(position.x-before.x)
	if is_on_floor() and stride-step_mark > (88.0 if running else 40.0):
		step_mark = stride
		stepped.emit(running)
		if running:
			puff(3,26.0)
	if is_on_floor() and not was_grounded:
		# Only a real drop bends the knees; stepping off a low branch shouldn't look like a collapse.
		if fall_speed > 430.0:
			trigger("land",0.1)
		if fall_speed > 200.0:
			puff(8,70.0)
		fall_speed = 0.0
		landed.emit()
	was_grounded = is_on_floor()
	state = "idle"
	if absf(velocity.x)>8: state = "run" if absf(velocity.x)>190.0 else "walk"
	if crouching: state = "crouch"
	if not is_on_floor(): state = "jump"
	if action != "": state = action
	sprite.flip_h = facing<0
	nod_time = maxf(0.0,nod_time-dt)
	talk_time = maxf(0.0,talk_time-dt)
	var gesture: float = 0.0
	if nod_time > 0.0:
		gesture += sin(nod_time/0.5*PI)*0.12*facing
	if talk_time > 0.0:
		gesture += sin(clock*5.0)*0.02*facing
	sprite.skew = gesture
	sprite.animation = state
	if state in ["walk","run"]:
		sprite.frame = int(stride/(22.0 if state=="run" else 10.0))%8
	elif state == "idle": sprite.frame = int(clock*5)%8
	else: sprite.frame = 0
	update_effects(dt)
	sprite.modulate.a = 0.45 if invulnerable > 0 and int(clock*16)%2 == 0 else 1.0

func _unhandled_input(event: InputEvent) -> void:
	if locked or event.is_echo(): return
	if event.is_action_pressed("jump"): jump_buffer = BUFFER
	if event.is_action_pressed("dodge") and is_on_floor() and dodge_cooldown == 0 and action != "hurt":
		trigger("dodge",0.34)
		puff(6,60.0)
		dodge_cooldown = 0.7
		invulnerable = maxf(invulnerable,0.34)
		Audio.play("dodge",-5,0.06)

func puff(count: int, spread: float) -> void:
	for i in range(count):
		dust.append({"p":position+Vector2(randf_range(-10,10),-3),"v":Vector2(randf_range(-spread,spread)-velocity.x*0.08,randf_range(-34,-8)),"t":randf_range(0.28,0.55),"s":randf_range(2,5)})

func update_effects(dt: float) -> void:
	for i in range(dust.size()-1,-1,-1):
		dust[i].t -= dt
		dust[i].p += dust[i].v*dt
		dust[i].v *= 0.94
		if dust[i].t <= 0.0:
			dust.remove_at(i)
	for i in range(ghosts.size()-1,-1,-1):
		ghosts[i].t -= dt
		if ghosts[i].t <= 0.0:
			ghosts.remove_at(i)
	if action == "dodge" or (state == "run" and absf(velocity.x) > 250.0):
		ghost_clock -= dt
		if ghost_clock <= 0.0:
			ghost_clock = 0.05 if action == "dodge" else 0.11
			ghosts.append({"p":position,"tex":sprite.sprite_frames.get_frame_texture(state,sprite.frame),"t":0.3 if action == "dodge" else 0.16,"flip":sprite.flip_h,"max":0.3 if action == "dodge" else 0.16})

func _draw() -> void:
	for g: Dictionary in ghosts:
		var at: Vector2 = g.p-position+Vector2(-64,-128)
		var size := Vector2(128,128)
		var rect := Rect2(at,size)
		if g.flip:
			draw_set_transform(Vector2(g.p.x-position.x,0),0,Vector2(-1,1))
			rect = Rect2(Vector2(-64,g.p.y-position.y-128),size)
		draw_texture_rect(g.tex,rect,false,Color(0.65,0.75,0.95,0.32*g.t/g.max))
		draw_set_transform(Vector2.ZERO)
	for d: Dictionary in dust:
		draw_circle(d.p-position,d.s,Color(0.72,0.66,0.56,0.3*clampf(d.t/0.3,0.0,1.0)))
	if is_on_floor():
		draw_set_transform(Vector2(0,-2),0,Vector2(1,0.22))
		draw_circle(Vector2.ZERO,23,Color(0.02,0.03,0.04,0.28))
		draw_set_transform(Vector2.ZERO)
