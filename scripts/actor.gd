extends Node2D
# A person or animal standing in a scene. All art is bottom-centre anchored on the floor line.
# guard.png and the cow are painted facing left; everything else faces right.
const ART_FACES_LEFT := ["guard","cow"]
const GAIT := {
	"guard":{"top":0.78,"centre":0.56,"amount":0.1,"cycle":84.0},"doik":{"top":0.78,"centre":0.42,"amount":0.1,"cycle":84.0},
	"jeong":{"top":0.74,"centre":0.5,"amount":0.13,"cycle":80.0},"otak":{"top":0.76,"centre":0.45,"amount":0.1,"cycle":66.0},
	"han":{"top":0.84,"centre":0.5,"amount":0.07,"cycle":84.0},"seo":{"top":0.86,"centre":0.5,"amount":0.06,"cycle":74.0},
	"yu":{"top":0.86,"centre":0.5,"amount":0.06,"cycle":76.0},"yeonhwa":{"top":0.8,"centre":0.5,"amount":0.08,"cycle":54.0},
	"cow":{"top":0.62,"centre":0.52,"amount":0.05,"cycle":120.0},
}
const HEIGHTS := {"doik":139.0,"han":132.0,"seo":121.0,"yu":126.0,"jeong":117.0,"yeonhwa":85.0,"guard":138.0,"otak":115.0,"cow":99.0}
var sprite: Sprite2D
var kind: String = ""
var phase: float = 0.0
var clock: float = 0.0
var base_scale: float = 1.0
var moving: bool = false
var lying: bool = false
var gait_target: float = 0.0
var follow_target: Node2D = null
var follow_gap: float = 90.0
var follow_speed: float = 200.0
var rider: Sprite2D = null
var lean: float = 0.0
var facing: float = -1.0
var material_gait: ShaderMaterial = null
var gait_phase: float = 0.0
var gait_amount: float = 0.0
var last_x: float = 0.0
var talk_time: float = 0.0
var nod_time: float = 0.0
var shake_time: float = 0.0
var kneel: float = 0.0
var kneel_target: float = 0.0
var cycle: float = 90.0
var sliding: bool = false
var glance_clock: float = 3.0
var glance_time: float = 0.0
var wander_home: float = -1.0
var wander_clock: float = 0.0
var hero_ref: Node2D = null
var bedded: bool = false
var blanket_side: float = 1.0

func setup(actor_kind: String, tint: Color=Color.WHITE, scale_factor: float=1.0, art: String="") -> void:
	kind = actor_kind
	phase = randf()*TAU
	sprite = Sprite2D.new()
	sprite.centered = false
	# Every character is baked at the hero's pixel size by tools/gen_cast_pixels.gd.
	var texture: Texture2D = load("res://art/cast_px/%s.png" % (art if art != "" else kind))
	sprite.texture = texture
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	base_scale = scale_factor
	sprite.offset = Vector2(-texture.get_width()/2.0,-texture.get_height()+2.0)
	sprite.scale = Vector2(base_scale,base_scale)
	# The baked art is already toned; tints only tell people apart, they mustn't black them out.
	sprite.modulate = tint.lerp(Color.WHITE,0.45)
	add_child(sprite)
	if GAIT.has(kind):
		var g: Dictionary = GAIT[kind]
		cycle = g.cycle
		material_gait = ShaderMaterial.new()
		material_gait.shader = load("res://scripts/gait.gdshader")
		material_gait.set_shader_parameter("leg_top",g.top)
		material_gait.set_shader_parameter("front",-1.0 if art_key_faces_left(art,kind) else 1.0)
		sprite.material = material_gait
		gait_target = g.amount
	queue_redraw()

func art_key_faces_left(_art: String, actor_kind: String) -> bool:
	return actor_kind in ART_FACES_LEFT

func set_rim(color: Vector3) -> void:
	if material_gait != null:
		material_gait.set_shader_parameter("rim",color)

func face(dir: float) -> void:
	facing = 1.0 if dir >= 0 else -1.0
	sprite.flip_h = (facing < 0) != (kind in ART_FACES_LEFT)

# Cast art faces right by default.
func face_towards(x: float) -> void:
	face(1.0 if x > position.x else -1.0)

# The sick lie under a blanket with only the head showing, not a statue tipped over.
func set_lying(side: float=1.0) -> void:
	lying = true
	bedded = true
	blanket_side = side
	var texture: Texture2D = sprite.texture
	var head_rows: float = texture.get_height()*0.24
	sprite.material = null
	sprite.region_enabled = true
	sprite.region_rect = Rect2(0,0,texture.get_width(),head_rows)
	sprite.offset = Vector2(-texture.get_width()/2.0,-head_rows)
	sprite.rotation = -PI/2*side
	sprite.position = Vector2(-54.0*side,-16.0)
	sprite.skew = 0.0
	queue_redraw()

# A body on the ground: flattened to lying depth, slumped, darkened.
func set_dead(side: float=1.0) -> void:
	lying = true
	sprite.rotation = PI/2*side
	sprite.scale = Vector2(base_scale*0.56,base_scale)
	sprite.skew = 0.22*side
	sprite.position = Vector2(-side*40,-5)
	sprite.modulate = sprite.modulate*Color(0.74,0.72,0.72)
	queue_redraw()

func fall(side: float=1.0, duration: float=0.5) -> void:
	lying = true
	var tween := create_tween().set_parallel(true)
	tween.tween_property(sprite,"rotation",PI/2*side,duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_property(sprite,"position",Vector2(-side*40,-5),duration)
	tween.tween_property(sprite,"scale",Vector2(base_scale*0.56,base_scale),duration)
	tween.tween_property(sprite,"skew",0.22*side,duration)
	tween.tween_property(sprite,"modulate",sprite.modulate*Color(0.74,0.72,0.72),duration)
	queue_redraw()

# Body language for fights: pull back, then drive forward along the facing direction.
func pose_lean(amount: float, duration: float) -> void:
	var dir: float = facing
	create_tween().tween_property(self,"lean",amount*dir,duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

func lunge(distance: float, duration: float) -> void:
	create_tween().tween_property(self,"position:x",position.x+facing*distance,duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

# Being shoved is the one time feet go backwards.
func shoved(distance: float) -> void:
	sliding = true
	var tween := create_tween()
	tween.tween_property(self,"position:x",position.x+distance,0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_callback(func() -> void: sliding = false)

func walk_to(x: float, duration: float) -> void:
	face_towards(x)
	moving = true
	var tween := create_tween()
	tween.tween_property(self,"position:x",x,duration)
	tween.tween_callback(func() -> void: moving = false)

func nod() -> void:
	nod_time = 0.5

# Bystanders pace a little while nobody needs them, and stop when the hero comes near.
func start_wander(hero: Node2D) -> void:
	wander_home = position.x
	hero_ref = hero
	wander_clock = randf_range(1.0,6.0)

func tick_wander(dt: float) -> void:
	if wander_home < 0.0 or lying or moving or follow_target != null:
		return
	if hero_ref != null and absf(hero_ref.position.x-position.x) < 190.0:
		return
	wander_clock -= dt
	if wander_clock <= 0.0:
		wander_clock = randf_range(4.0,10.0)
		var to: float = wander_home+randf_range(-46.0,46.0)
		walk_to(to,absf(to-position.x)/46.0+0.2)

func shake_body() -> void:
	shake_time = 0.8

func talk(seconds: float) -> void:
	talk_time = seconds

func walk_off(x: float, speed: float=120.0) -> void:
	walk_to(x,absf(x-position.x)/speed)
	get_tree().create_timer(absf(x-position.x)/speed).timeout.connect(func() -> void:
		if is_instance_valid(self): visible = false)

func _process(dt: float) -> void:
	clock += dt
	if follow_target != null:
		var gap: float = follow_target.position.x-position.x
		moving = absf(gap) > follow_gap
		if moving:
			position.x += signf(gap)*follow_speed*dt
			face(signf(gap))
		elif absf(gap) > 8:
			face(signf(gap))
	# Legs follow distance actually covered, so feet don't skate.
	var moved: float = position.x-last_x
	last_x = position.x
	# Nobody walks backwards: whoever is moving turns to face where they are going.
	if absf(moved) > 0.5 and not lying and not sliding and signf(moved) != facing:
		face(signf(moved))
	gait_phase += absf(moved)*TAU/cycle
	gait_amount = move_toward(gait_amount,gait_target if absf(moved) > 0.05 else 0.0,dt*1.2)
	if material_gait != null:
		material_gait.set_shader_parameter("phase",gait_phase)
		material_gait.set_shader_parameter("amount",gait_amount)
	if lying:
		return
	talk_time = maxf(0.0,talk_time-dt)
	nod_time = maxf(0.0,nod_time-dt)
	shake_time = maxf(0.0,shake_time-dt)
	kneel = move_toward(kneel,kneel_target,dt*2.0)
	var body_bend: float = lean*facing
	var head_nod: float = 0.0
	var extra_y: float = 0.0
	if gait_amount > 0.01:
		extra_y = -absf(sin(gait_phase))*2.2
		body_bend += 0.05+sin(gait_phase)*0.02
		head_nod += sin(gait_phase*2.0)*0.012
	else:
		# Weight shifts and breath: nobody stands like a post.
		body_bend += sin(clock*0.7+phase)*0.012
		head_nod += sin(clock*1.3+phase*2.0)*0.008
		glance_clock -= dt
		if glance_clock < 0.0:
			glance_clock = randf_range(4.0,11.0)
			glance_time = randf_range(0.6,1.4)
		if glance_time > 0.0:
			glance_time -= dt
			head_nod -= 0.03
	if talk_time > 0.0:
		head_nod += sin(clock*7.0+phase)*0.035
		body_bend += sin(clock*2.6+phase)*0.035
		extra_y += -absf(sin(clock*7.0))*0.6
	if nod_time > 0.0:
		var nod_k: float = sin(nod_time/0.5*PI)
		head_nod += nod_k*0.09
		body_bend += nod_k*0.1
	if shake_time > 0.0:
		body_bend += sin(clock*24.0)*0.03
	if kind == "cow":
		# Grazing: the head dips and lifts on its own time.
		head_nod = maxf(0.0,sin(clock*0.5+phase))*0.05
	sprite.position.y = extra_y
	sprite.rotation = 0.0
	if material_gait != null:
		material_gait.set_shader_parameter("bend",body_bend)
		material_gait.set_shader_parameter("head",head_nod)
	tick_wander(dt)
	sprite.scale = Vector2(base_scale,base_scale*(1.0-kneel*0.32)*(1.0+sin(clock*1.6+phase)*0.006))

func _draw() -> void:
	if bedded:
		var d: float = blanket_side
		draw_rect(Rect2(-74,-7,148,7),Color("4e3f2b"))
		draw_rect(Rect2(-72,-9,144,3),Color("7a6848"))
		var col: Color = sprite.modulate*Color("a0946f")
		var pts := PackedVector2Array()
		for i in range(11):
			var t: float = i/10.0
			pts.append(Vector2(lerpf(-44.0,68.0,t)*d,-8.0-sin(t*PI)*20.0-sin(t*PI*3.0)*3.0))
		pts.append(Vector2(68.0*d,-6.0))
		pts.append(Vector2(-44.0*d,-6.0))
		draw_colored_polygon(pts,col)
		draw_polyline(pts.slice(0,11),col.lightened(0.18),1)
		return
	draw_set_transform(Vector2(-30 if lying else 0,-2),0,Vector2(2.2 if lying else 1.0,0.2))
	draw_circle(Vector2.ZERO,22,Color(0,0,0,0.3))
	draw_set_transform(Vector2.ZERO)
