extends Node2D
# Builds a scene once per location. Static layers are drawn a single time and only
# scrolled afterwards; rain, fire, markers and hazards update on their own small nodes.
const FLOOR := 560.0
const ActorScript := preload("res://scripts/actor.gd")
const PERIODS := {
	"비 내리는 낮": {"sky":"overcast","sky_tint":"b7c4cb","light":"d5dfe6"},
	"흐린 낮": {"sky":"overcast","sky_tint":"c7d2d6","light":"e4ebee"},
	"낮": {"sky":"overcast","sky_tint":"dde3e2","light":"f5f4ee"},
	"오후": {"sky":"overcast","sky_tint":"e6dcc4","light":"f7efdf"},
	"늦은 오후": {"sky":"distance","sky_tint":"d9c6b4","light":"f2e2cd"},
	"해 질 무렵": {"sky":"distance","sky_tint":"d8ccc8","light":"f4e2d0"},
	"저녁": {"sky":"distance","sky_tint":"a892a4","light":"c5b3c0"},
	"전투의 날": {"sky":"overcast","sky_tint":"c9a988","light":"dcc7ad"},
	"밤": {"sky":"overcast","sky_tint":"7384a4","light":"8d9cc2"},
}
const INTERIOR_LIGHT := {"밤":"968f9c","저녁":"b0a098","오후":"c9b8a2","낮":"d2c4ae","늦은 오후":"bfaa94","해 질 무렵":"b8a090","흐린 낮":"b8b8ae"}
const SURFACES := {"camp":"mud","river":"mud","village":"dirt","detention":"dirt","forest":"mud","fortress":"stone","infirmary":"dirt","capital":"stone","courtyard":"stone","archive":"wood","tent_in":"mat","prison":"stone"}
const AMBIENTS := {"camp":"wind","river":"river","village":"wind","detention":"wind","forest":"night","fortress":"battle","infirmary":"wind","capital":"wind","courtyard":"wind","archive":"room","tent_in":"room","prison":"room"}

var region: String = "camp"
var period: String = "낮"
var width: float = 2000.0
var raining: bool = false
var interior: bool = false
var props: Dictionary = {}
var actors: Dictionary = {}
var parallax: Array = []
var lights: Array[PointLight2D] = []
var light_texture: GradientTexture2D
var ambient_light: CanvasModulate
var content: Node2D
var actor_root: Node2D
var weather: Node2D
var markers: Node2D
var time: float = 0.0
var seed_base: int = 138800
var army: Array = []
var blood: Array = []
var blood_layer: Node2D = null
var rope_from: String = ""
var rope_to: String = ""
var fx: ShaderMaterial = null
var fog_texture: ImageTexture
var hero_light: PointLight2D = null
var splashes: Array = []
# Shadow tint, light tint, saturation, contrast, bloom for each kind of hour.
const GRADES := {
	"비 내리는 낮":[Vector3(0.88,0.96,1.12),Vector3(0.98,1.02,1.06),0.86,1.14,0.35],
	"흐린 낮":[Vector3(0.92,0.97,1.08),Vector3(1.02,1.02,1.0),0.92,1.1,0.35],
	"낮":[Vector3(0.96,0.98,1.04),Vector3(1.05,1.02,0.96),1.02,1.08,0.4],
	"오후":[Vector3(0.96,0.96,1.04),Vector3(1.08,1.02,0.92),1.06,1.08,0.5],
	"늦은 오후":[Vector3(0.92,0.94,1.06),Vector3(1.06,1.02,0.94),1.0,1.06,0.45],
	"해 질 무렵":[Vector3(0.9,0.9,1.08),Vector3(1.06,1.0,0.92),1.0,1.06,0.45],
	"저녁":[Vector3(0.9,0.92,1.1),Vector3(1.06,1.0,0.94),0.96,1.06,0.5],
	"전투의 날":[Vector3(0.92,0.88,0.92),Vector3(1.14,1.0,0.82),0.82,1.2,0.75],
	"밤":[Vector3(0.9,0.94,1.12),Vector3(1.08,1.02,0.94),0.9,1.08,0.6],
}

class Layer extends Node2D:
	var painter: Callable
	func _draw() -> void:
		if painter.is_valid():
			painter.call(self)

class Weather extends Node2D:
	var stage: Node2D
	func _process(_dt: float) -> void:
		queue_redraw()
	func _draw() -> void:
		stage.paint_weather(self)

class Markers extends Node2D:
	var items: Array = []
	var clock: float = 0.0
	func _process(dt: float) -> void:
		clock += dt
		queue_redraw()
	func _draw() -> void:
		for item: Dictionary in items:
			var x: float = item.x
			var y: float = item.y+sin(clock*2.4+x)*3.0
			var size: float = item.size
			var color: Color = item.color
			draw_circle(Vector2(x,y),size*2.2,Color(color,0.12))
			draw_colored_polygon(PackedVector2Array([Vector2(x,y-size),Vector2(x+size*0.75,y),Vector2(x,y+size),Vector2(x-size*0.75,y)]),color)

func _ready() -> void:
	load_props()
	build_fog()
	ambient_light = CanvasModulate.new()
	add_child(ambient_light)
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0,0.35,1.0])
	gradient.colors = PackedColorArray([Color(1,1,1,1),Color(1,1,1,0.42),Color(1,1,1,0)])
	light_texture = GradientTexture2D.new()
	light_texture.gradient = gradient
	light_texture.fill = GradientTexture2D.FILL_RADIAL
	light_texture.fill_from = Vector2(0.5,0.5)
	light_texture.fill_to = Vector2(1.0,0.5)
	light_texture.width = 256
	light_texture.height = 256

func build_fog() -> void:
	# Soft-edged drifting mist: noise fades to nothing at the top and bottom of the strip.
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.007
	noise.fractal_octaves = 4
	var w := 512
	var h := 128
	var src: Image = noise.get_seamless_image(w,h,false,false,0.2)
	var out := Image.create(w,h,false,Image.FORMAT_RGBA8)
	for y in range(h):
		var edge: float = sin(float(y)/float(h-1)*PI)
		edge *= edge
		for x in range(w):
			var n: float = clampf((src.get_pixel(x,y).r-0.35)/0.4,0.0,1.0)
			out.set_pixel(x,y,Color(1,1,1,n*edge))
	fog_texture = ImageTexture.create_from_image(out)

func rim_color() -> Vector3:
	if interior:
		return Vector3(0.34,0.22,0.1)
	return {"밤":Vector3(0.2,0.27,0.44),"저녁":Vector3(0.3,0.22,0.26),"해 질 무렵":Vector3(0.44,0.26,0.12),"늦은 오후":Vector3(0.36,0.25,0.13),"전투의 날":Vector3(0.44,0.22,0.08),"비 내리는 낮":Vector3(0.2,0.26,0.34),"흐린 낮":Vector3(0.2,0.24,0.3)}.get(period,Vector3(0.26,0.24,0.18))

func apply_grade() -> void:
	if fx == null:
		return
	var g: Array = GRADES.get(period,GRADES["낮"])
	fx.set_shader_parameter("shadow_tint",g[0])
	fx.set_shader_parameter("light_tint",g[1] if not interior else Vector3(1.12,1.0,0.86))
	fx.set_shader_parameter("saturation",g[2])
	fx.set_shader_parameter("contrast",g[3])
	fx.set_shader_parameter("bloom",g[4] if not interior else 0.3)
	fx.set_shader_parameter("vignette",0.5 if interior else 0.4)

func load_props() -> void:
	for key: String in ["distance","overcast","house","stable","cart","tree"]:
		var path: String = "res://art/overcast_v10.png" if key == "overcast" else "res://art/%s.png" % key
		props[key] = load(path)
	var atlas: Texture2D = load("res://art/campaign_modules.png")
	var regions := {
		"pavilion":Rect2(0,0,772,500),"gate":Rect2(776,0,760,490),"shelves":Rect2(0,595,750,380),"temple":Rect2(750,510,786,465),
		"wall_tile":Rect2(1250,270,270,205),"wall_tower":Rect2(786,225,122,250),
		"lantern":Rect2(162,262,36,84),"tent_inside":Rect2(292,250,250,216),"rug":Rect2(290,455,240,24),
	}
	for key: String in regions:
		var texture := AtlasTexture.new()
		texture.atlas = atlas
		texture.region = regions[key]
		props[key] = texture

func build(config: Dictionary, chapter_no: int) -> void:
	for child in get_children():
		if child != ambient_light:
			child.queue_free()
	parallax.clear()
	lights.clear()
	army.clear()
	blood.clear()
	rope_from = ""
	rope_to = ""
	actors.clear()
	region = config.get("region","camp")
	period = config.get("period","낮")
	width = float(config.get("width",2000))
	interior = region in ["archive","tent_in","prison"]
	raining = bool(config.get("raining",period == "비 내리는 낮")) and not interior
	seed_base = 138800+chapter_no*17+region.hash()%97
	apply_grade()
	content = Node2D.new()
	add_child(content)
	if interior:
		ambient_light.color = Color(INTERIOR_LIGHT.get(period,"b9a892"))
		add_layer(paint_interior,1.0)
	else:
		var info: Dictionary = PERIODS.get(period,PERIODS["낮"])
		ambient_light.color = Color(info.light)
		add_layer(paint_sky,0.13,info)
		add_layer(paint_far,0.5)
	add_layer(paint_region,1.0)
	add_layer(paint_ground,1.0)
	if config.get("army",false):
		add_army()
	var decals := Layer.new()
	decals.painter = paint_blood
	content.add_child(decals)
	blood_layer = decals
	actor_root = Node2D.new()
	content.add_child(actor_root)
	for spec: Dictionary in config.get("actors",[]):
		add_actor(spec)
	add_lights()
	if not interior:
		add_layer(paint_foreground,1.08,{},true)
	weather = Weather.new()
	weather.stage = self
	weather.z_index = 20
	add_child(weather)
	markers = Markers.new()
	markers.z_index = 21
	add_child(markers)

func add_layer(painter: Callable, factor: float, info: Dictionary={}, front: bool=false) -> void:
	var layer := Layer.new()
	layer.painter = painter.bind(info) if not info.is_empty() else painter
	if front:
		layer.z_index = 10
	content.add_child(layer)
	if factor != 1.0:
		parallax.append([layer,factor])

func scroll(camera_x: float) -> void:
	for item: Array in parallax:
		item[0].position.x = camera_x*(1.0-item[1])

func _process(dt: float) -> void:
	time += dt
	if hero_light != null and is_instance_valid(hero_light):
		var player: Node2D = get_parent().player
		hero_light.position = player.position+Vector2(0,-70)
	for fighter: Dictionary in army:
		var node: Sprite2D = fighter.node
		var t: float = time*fighter.speed+fighter.phase
		node.position.x = fighter.x+sin(t*0.5)*fighter.range
		node.position.y = fighter.y-absf(sin(t*3.0))*2.5
		node.skew = sin(t*2.0)*0.14*fighter.dir
	for i in range(lights.size()):
		lights[i].energy = lights[i].get_meta("energy")*(1.0+sin(time*7.3+i*1.7)*0.05+sin(time*13.1+i)*0.03)

func paint_dust_veil(c: CanvasItem) -> void:
	for i in range(8):
		c.draw_rect(Rect2(-100,478+i*9,width+200,9),Color(0.72,0.6,0.46,0.035*(i+1)))

# Two lines of men clashing behind the walking plane, far rows smaller and darker.
func add_army() -> void:
	var root := Node2D.new()
	content.add_child(root)
	add_layer(paint_dust_veil,1.0)
	var cast: Texture2D = load("res://art/cast_px/doik.png")
	var guard: Texture2D = load("res://art/cast_px/guard.png")
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_base
	for row in range(3):
		var y: float = 524.0+row*9.0
		var size: float = 62.0+row*12.0
		var dark: float = 0.17+row*0.06
		var x: float = -60.0+row*37.0
		var side: float = 1.0
		while x < width+60.0:
			var sprite := Sprite2D.new()
			var pick: Texture2D = cast if rng.randf() < 0.45 else guard
			sprite.texture = pick
			sprite.centered = false
			sprite.offset = Vector2(-pick.get_width()/2.0,-pick.get_height())
			var k: float = size/pick.get_height()
			sprite.scale = Vector2(k,k)
			sprite.flip_h = side < 0
			sprite.modulate = Color(dark*1.1,dark,dark*0.95)
			sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
			root.add_child(sprite)
			army.append({"node":sprite,"x":x,"y":y,"phase":rng.randf()*TAU,"speed":rng.randf_range(0.8,1.5),"range":rng.randf_range(4,14),"dir":side})
			x += rng.randf_range(46,96)
			side = -side

# --- actors ----------------------------------------------------------------
func add_actor(spec: Dictionary) -> Node2D:
	var actor: Node2D = ActorScript.new()
	actor_root.add_child(actor)
	actor.setup(spec.kind,Color(spec.get("tint","ffffff")),float(spec.get("scale",1.0)),variant_for(spec))
	actor.position = Vector2(float(spec.x),FLOOR)
	actor.face(float(spec.get("face",-1)))
	actor.set_rim(rim_color())
	if spec.get("pose","") == "lying":
		actor.set_lying(float(spec.get("side",1)))
	elif spec.get("pose","") == "dead":
		actor.set_dead(float(spec.get("side",1)))
		add_blood(float(spec.x)-20.0,1.0)
	if spec.get("hidden",false):
		actor.visible = false
	if spec.has("wander") or str(spec.get("id","")).begins_with("ch"):
		if spec.get("pose","") == "" and get_parent() != null and spec.kind != "cow":
			actor.start_wander(get_parent().player)
	var actor_id: String = spec.get("id",str(spec.kind)+str(spec.x))
	actor.set_meta("id",actor_id)
	actors[actor_id] = actor
	return actor

# Named leads keep their own art; everyone else draws a face from the crowd.
func variant_for(spec: Dictionary) -> String:
	var id: String = str(spec.get("id",""))
	if id in ["손도익","한언석","유서련","유정현","정무생","연화","오탁","이성계","조민수","최영","장효립"] or spec.has("art"):
		return str(spec.get("art",""))
	var pools := {"guard":["guard","guard_1","guard_2","guard_3","guard_4","guard_5","guard_6","guard_7","guard_8"],"jeong":["jeong_1","jeong_2","jeong"],"otak":["otak_1","jeong_2","otak"],"seo":["seo_1","seo_2"],"yu":["yu_1","yu"],"han":["han_1","han"],"doik":["guard_4","guard_5"]}
	var pool: Array = pools.get(spec.kind,[])
	return "" if pool.is_empty() else str(pool[absi(id.hash())%pool.size()])

# A pool that slowly spreads, for when the camera stays on it.
func bleed(x: float, radius: float, seconds: float) -> void:
	if not Settings.gore or blood_layer == null:
		return
	var pool := {"x":x,"r":4.0,"y":2.0,"seed":randi()}
	blood.append(pool)
	var tween := create_tween()
	tween.tween_method(func(v: float) -> void:
		pool.r = v
		blood_layer.queue_redraw(),4.0,radius,seconds)

func add_blood(x: float, amount: float) -> void:
	if not Settings.gore or blood_layer == null:
		return
	blood.append({"x":x,"r":randf_range(18.0,34.0)*amount,"y":randf_range(-2.0,10.0),"seed":randi()})
	blood_layer.queue_redraw()

func paint_blood(c: CanvasItem) -> void:
	for pool: Dictionary in blood:
		var rng := RandomNumberGenerator.new()
		rng.seed = pool.seed
		c.draw_set_transform(Vector2(pool.x,FLOOR+pool.y),0,Vector2(1,0.2))
		c.draw_circle(Vector2.ZERO,pool.r,Color(0.2,0.015,0.015,0.9))
		for i in range(7):
			c.draw_circle(Vector2(rng.randf_range(-pool.r,pool.r)*1.3,rng.randf_range(-pool.r,pool.r)*0.9),rng.randf_range(2,pool.r*0.45),Color(0.26,0.02,0.02,0.85))
		c.draw_set_transform(Vector2.ZERO)

func actor(id: String) -> Node2D:
	var found: Variant = actors.get(id)
	return found if is_instance_valid(found) else null

# --- lights ----------------------------------------------------------------
func add_light(x: float, y: float, radius: float, color: String, energy: float) -> void:
	var light := PointLight2D.new()
	light.texture = light_texture
	light.position = Vector2(x,y)
	light.texture_scale = radius/128.0
	light.color = Color(color)
	light.energy = energy
	light.set_meta("energy",energy)
	content.add_child(light)
	lights.append(light)

func night_factor() -> float:
	if interior:
		return 1.0
	return {"밤":1.0,"저녁":0.7,"해 질 무렵":0.45,"늦은 오후":0.2,"전투의 날":0.3,"비 내리는 낮":0.3}.get(period,0.0)

func add_lights() -> void:
	var k := night_factor()
	# Enough moon or lamp spill that the people in a dark scene stay readable.
	hero_light = null
	if period == "밤" and not interior:
		hero_light = PointLight2D.new()
		hero_light.texture = light_texture
		hero_light.texture_scale = 3.0
		hero_light.color = Color("c6d2f0")
		hero_light.energy = 0.55
		content.add_child(hero_light)
	if k <= 0.0:
		return
	var warm := "ffb066"
	match region:
		"camp","detention":
			for x in lantern_spots():
				add_light(x,450,260,warm,0.9*k)
		"village":
			for x: float in [344.0,913.0,1590.0]:
				add_light(x,440,240,warm,0.8*k)
		"infirmary","courtyard","capital":
			for x in lantern_spots():
				add_light(x,440,280,warm,0.9*k)
		"fortress":
			for x: float in [420.0,1560.0,1960.0]:
				add_light(x,500,300,"ff8a4a",1.0)
		"forest":
			add_light(width*0.5,430,900,"a8bce8",0.7)
		"archive":
			for x: float in [240.0,640.0,1040.0,1440.0]:
				if x < width:
					add_light(x,395,360,"ffc27a",1.1)
		"tent_in":
			add_light(width*0.5,405,540,"ffb56b",1.25)
		"prison":
			for x: float in [260.0,width-300.0]:
				add_light(x,330,430,"ff9c55",1.25)

func lantern_spots() -> Array:
	var spots: Array = []
	var x := 300.0
	while x < width:
		spots.append(x)
		x += 620.0
	return spots

# --- painters --------------------------------------------------------------
func tex(c: CanvasItem, key: String, x: float, y: float, w: float, h: float, tint: Color=Color.WHITE) -> void:
	c.draw_texture_rect(props[key],Rect2(x,y,w,h),false,tint)

func paint_sky(c: CanvasItem, info: Dictionary) -> void:
	tex(c,info.sky,0,-140,1536,660,Color(info.sky_tint))
	# A long sky must cover far scenes as well.
	if width > 2200:
		tex(c,info.sky,1536,-140,1536,660,Color(info.sky_tint))

func paint_far(c: CanvasItem) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_base
	var dim := Color("7f9296") if night_factor() < 0.7 else Color("56677f")
	if region in ["camp","detention","river"]:
		var x := -60.0
		while x < width*0.9:
			var s := rng.randf_range(0.55,0.85)
			tex(c,"tree",x,548-290*s,225*s,288*s,dim)
			x += rng.randf_range(260,520)
	elif region == "village":
		for x: float in [120.0,760.0,1320.0,1900.0]:
			tex(c,"tree",x,290,200,258,dim)
	elif region == "forest":
		var x := -80.0
		while x < width:
			var s := rng.randf_range(0.8,1.15)
			tex(c,"tree",x,548-400*s,310*s,396*s,Color("3c4a58"))
			x += rng.randf_range(120,240)
	elif region in ["capital","courtyard"]:
		var x := -40.0
		while x < width*0.8:
			var s := rng.randf_range(0.34,0.46)
			tex(c,"temple",x,548-465*s-40,786*s,465*s,Color("8892a0"))
			x += rng.randf_range(330,470)

func paint_region(c: CanvasItem) -> void:
	c.draw_rect(Rect2(-100,516,width+200,44),band_color())
	call("region_"+region,c)

func band_color() -> Color:
	return {"river":Color("3a4a4c"),"forest":Color("1d2a2a"),"village":Color("47463a"),"fortress":Color("3f3d38")}.get(region,Color("2b3a3c"))

func tent(c: CanvasItem, x: float, barred: bool=false, tint: Color=Color.WHITE, flip: bool=false) -> void:
	if flip:
		c.draw_set_transform(Vector2(x+530,0),0,Vector2(-1,1))
		tex(c,"pavilion",0,205,530,343,tint)
		c.draw_set_transform(Vector2.ZERO)
	else:
		tex(c,"pavilion",x,205,530,343,tint)
	if barred:
		for i in range(7):
			c.draw_rect(Rect2(x+172+i*22,425,5,122),Color("3a3429"))
		c.draw_rect(Rect2(x+168,425,142,6),Color("3a3429"))

func crate(c: CanvasItem, x: float, s: float=1.0) -> void:
	var w := 44.0*s
	var h := 34.0*s
	c.draw_rect(Rect2(x,548-h,w,h),Color("5e4a33"))
	c.draw_rect(Rect2(x,548-h,w,3),Color("80694a"))
	c.draw_line(Vector2(x,548-h),Vector2(x+w,548),Color("3e3122"),2)
	c.draw_rect(Rect2(x,548-h,w,h),Color("3e3122"),false,1)

func palisade(c: CanvasItem, x0: float, x1: float, y: float=410.0, color: Color=Color("3f3527")) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_base+int(x0)
	var x := x0
	while x < x1:
		var top := y+rng.randf_range(-10,10)
		c.draw_rect(Rect2(x,top,17,548-top),color.lightened(rng.randf_range(-0.08,0.08)))
		c.draw_colored_polygon(PackedVector2Array([Vector2(x,top),Vector2(x+8.5,top-13),Vector2(x+17,top)]),color.lightened(0.05))
		x += 19.0
	c.draw_rect(Rect2(x0,y+40,x1-x0,6),Color("2a2319"))
	c.draw_rect(Rect2(x0,y+96,x1-x0,6),Color("2a2319"))

func fence(c: CanvasItem, base: float, count: int=6) -> void:
	for i in range(count):
		var x := base+i*35.0
		c.draw_rect(Rect2(x,508,5,42),Color("2b2a26"))
		if i < count-1:
			c.draw_line(Vector2(x,517),Vector2(x+35,514),Color("54493a"),5)

func wounded_cots(c: CanvasItem, x0: float, count: int) -> void:
	for i in range(count):
		var x := x0+i*128.0
		c.draw_rect(Rect2(x,534,104,10),Color("6a5a42"))
		c.draw_rect(Rect2(x+5,544,6,6),Color("3b3226"))
		c.draw_rect(Rect2(x+93,544,6,6),Color("3b3226"))
		c.draw_rect(Rect2(x+6,526,92,10),Color("cfc6ac"))
		c.draw_rect(Rect2(x+6,520,20,9),Color("e0d9c4"))

func well(c: CanvasItem, x: float) -> void:
	c.draw_rect(Rect2(x,500,90,48),Color("5a5f5b"))
	for i in range(4):
		c.draw_rect(Rect2(x+i*23+1,500,21,48),Color("5a5f5b").lightened(0.04*(i%2)),false,1)
	c.draw_rect(Rect2(x-7,493,104,10),Color("818378"))
	c.draw_rect(Rect2(x+5,430,6,64),Color("4d3d2b"))
	c.draw_rect(Rect2(x+79,430,6,64),Color("4d3d2b"))
	c.draw_rect(Rect2(x-4,425,98,8),Color("4d3d2b"))
	c.draw_line(Vector2(x+45,433),Vector2(x+45,482),Color("a89570"),2)
	c.draw_rect(Rect2(x+36,482,18,14),Color("6d5637"))

func stone_wall_run(c: CanvasItem, x0: float, x1: float, s: float=1.0) -> void:
	var x := x0
	var w := 270.0*s
	while x < x1:
		tex(c,"wall_tile",x,548-205*s,w,205*s)
		x += w-3.0

func region_camp(c: CanvasItem) -> void:
	var x := 90.0
	var i := 0
	while x < width-300:
		var worn: Color = [Color.WHITE,Color("d9d6c6"),Color("e8e2d0")][i%3]
		tent(c,x,false,worn,i%2 == 1)
		if i%2 == 0:
			crate(c,x+535)
			crate(c,x+565,0.7)
		else:
			fence(c,x+540,4)
		x += 680.0+float(i%3)*70.0
		i += 1

func region_river(c: CanvasItem) -> void:
	# A low bank with the swollen river behind it, in place of a paved road.
	for i in range(14):
		var y := 470.0+i*5.0
		c.draw_rect(Rect2(-100,y,width+200,5),Color("5b5a44").lerp(Color("3d4a44"),i/14.0))
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_base
	for i in range(int(width/16.0)):
		var x := i*16.0+rng.randf_range(-5,5)
		var h := rng.randf_range(18,44)
		c.draw_line(Vector2(x,546),Vector2(x+rng.randf_range(-4,6),546-h),Color("56603f"),2)
	tent(c,520,false,Color("c9c9b6"))
	tent(c,width-620,false,Color("c9c9b6"))
	crate(c,1180)
	crate(c,1215,0.8)
	fence(c,240,5)

func region_detention(c: CanvasItem) -> void:
	palisade(c,-20,width+20,404)
	if width > 1400:
		tex(c,"house",width*0.44,270,480,278,Color("99948a"))
		tent(c,110,true)
		tent(c,width-620,true)
	else:
		tent(c,width*0.5-265,true)
	for x: float in [320.0,width-320.0]:
		c.draw_rect(Rect2(x-3,430,6,118),Color("3c3020"))
		c.draw_circle(Vector2(x,424),8,Color("f0a64d"))
	crate(c,width*0.3)
	crate(c,width*0.3+36,0.8)

func region_village(c: CanvasItem) -> void:
	tex(c,"tree",50,164,310,396)
	tex(c,"house",210,242,530,305)
	tex(c,"stable",850,282,385,265)
	# The stone by the stable.
	c.draw_colored_polygon(PackedVector2Array([Vector2(806,558),Vector2(812,536),Vector2(830,526),Vector2(852,532),Vector2(862,558)]),Color("5e5d55"))
	c.draw_polyline(PackedVector2Array([Vector2(812,536),Vector2(830,526),Vector2(852,532)]),Color("8a897d"),2)
	tex(c,"house",1500,260,490,282)
	tex(c,"tree",2010,175,290,370)
	tex(c,"cart",1880,442,190,107)
	for base: float in [20.0,1300.0,2110.0]:
		fence(c,base,5)

func region_forest(c: CanvasItem) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_base+5
	var x := -40.0
	while x < width:
		var s := rng.randf_range(0.85,1.25)
		tex(c,"tree",x,552-396*s,310*s,396*s,Color("56626b"))
		x += rng.randf_range(300,620)
	for i in range(5):
		c.draw_rect(Rect2(-100,430+i*22,width+200,22),Color(0.55,0.65,0.75,0.022*(i+1)))
	# A stream cuts across the middle of the wood.
	c.draw_rect(Rect2(-100,530,width+200,18),Color("29363d"))

func region_fortress(c: CanvasItem) -> void:
	stone_wall_run(c,-40,width*0.5-300,1.25)
	tex(c,"gate",width*0.5-340,116,700,432)
	stone_wall_run(c,width*0.5+340,width+40,1.25)
	for x: float in [300.0,1330.0,1820.0]:
		tex(c,"cart",x,472,150,80,Color("8b8075"))
	for x: float in [640.0,1560.0]:
		c.draw_line(Vector2(x,548),Vector2(x+14,500),Color("54483a"),3)
		c.draw_line(Vector2(x+30,548),Vector2(x+20,508),Color("54483a"),3)

func region_infirmary(c: CanvasItem) -> void:
	tex(c,"temple",width*0.5-380,245,760,303)
	fence(c,120,5)
	wounded_cots(c,290,2)
	wounded_cots(c,width*0.5+420,2)
	fence(c,width-260,5)
	for x: float in [width*0.5-470.0]:
		c.draw_rect(Rect2(x,448,4,100),Color("4b3d2c"))
		c.draw_rect(Rect2(x+80,448,4,100),Color("4b3d2c"))
		c.draw_line(Vector2(x,452),Vector2(x+84,452),Color("8c7d60"),2)
		c.draw_rect(Rect2(x+14,453,24,40),Color("d8d0bb"))
		c.draw_rect(Rect2(x+44,453,24,34),Color("c9c0a8"))

func region_capital(c: CanvasItem) -> void:
	var x := 40.0
	var i := 0
	while x < width-300:
		if i%2 == 0:
			tex(c,"temple",x,300,420,248,Color("b6b0a4"))
			x += 420.0
		else:
			tex(c,"house",x,290,440,258,Color("cfc7b5"))
			x += 440.0
		fence(c,x+4,2)
		x += 86.0
		i += 1

func region_courtyard(c: CanvasItem) -> void:
	stone_wall_run(c,-20,width+20,0.82)
	tex(c,"temple",width*0.5-110,232,620,316)
	tex(c,"tree",width*0.5-430,160,310,396)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in range(26):
		c.draw_circle(Vector2(width*0.5-430+rng.randf_range(50,270),rng.randf_range(195,340)),4,Color("d9792e"))
	well(c,width*0.5-600)
	# The seal across the gate, in red.
	var gx := 220.0
	c.draw_rect(Rect2(gx-52,420,104,128),Color("3e2e20"))
	c.draw_line(Vector2(gx,420),Vector2(gx,548),Color("20170f"),3)
	c.draw_line(Vector2(gx-52,470),Vector2(gx+52,478),Color("e6dcc2"),8)
	c.draw_rect(Rect2(gx-10,462,20,22),Color("a9352a"))

func region_archive(c: CanvasItem) -> void:
	var x := 40.0
	var i := 0
	while x < width-300:
		if i%2 == 0:
			tex(c,"shelves",x,300,500,250)
		else:
			# Between the shelves: a clerk's low table, stacked receipts and a lamp.
			c.draw_rect(Rect2(x+120,500,260,10),Color("5c4630"))
			c.draw_rect(Rect2(x+136,510,10,40),Color("3e2f20"))
			c.draw_rect(Rect2(x+354,510,10,40),Color("3e2f20"))
			for k in range(6):
				c.draw_rect(Rect2(x+150+k*30,492-(k%3)*5,26,8+(k%3)*5),Color("c9b98f").darkened(0.05*(k%2)))
			c.draw_rect(Rect2(x+350,478,8,22),Color("6b533a"))
			c.draw_circle(Vector2(x+354,474),5,Color("ffcc7a"))
		x += 560.0
		i += 1

func spear_rack(c: CanvasItem, x: float) -> void:
	c.draw_rect(Rect2(x,420,74,6),Color("4a3a26"))
	c.draw_rect(Rect2(x,498,74,6),Color("4a3a26"))
	c.draw_rect(Rect2(x+4,412,6,138),Color("3a2c1c"))
	c.draw_rect(Rect2(x+64,412,6,138),Color("3a2c1c"))
	for i in range(4):
		var sx := x+16.0+i*14.0
		c.draw_line(Vector2(sx,548),Vector2(sx,352),Color("5a452c"),3)
		c.draw_colored_polygon(PackedVector2Array([Vector2(sx,330),Vector2(sx+4,352),Vector2(sx-4,352)]),Color("8e969a"))

func region_tent_in(c: CanvasItem) -> void:
	var cx := width*0.5
	# Hanging map, racks and chests come from the same painted set as the outside of the tent.
	# The alcove painted inside the tent art becomes the back of the room, with drapes either side.
	tex(c,"tent_inside",cx-270,168,540,380)
	for side: float in [-1.0,1.0]:
		var edge: float = cx+side*270.0
		c.draw_colored_polygon(PackedVector2Array([Vector2(edge,110),Vector2(edge-side*96,110),Vector2(edge-side*6,420),Vector2(edge+side*18,548),Vector2(edge+side*64,548),Vector2(edge+side*34,300)]),Color("8e8468"))
		c.draw_line(Vector2(edge-side*96,110),Vector2(edge-side*6,420),Color("5f5844"),2)
		c.draw_line(Vector2(edge-side*40,110),Vector2(edge+side*10,430),Color("6f6650"),2)
		c.draw_rect(Rect2(edge-8,412,18,12),Color("6b533a"))
	c.draw_rect(Rect2(cx-290,102,580,12),Color("4a3a26"))
	# A campaign map on hide: river, hills and a few troop stones, not a graph.
	var mx := cx-600.0
	c.draw_rect(Rect2(mx,150,190,150),Color("2e2214"))
	c.draw_colored_polygon(PackedVector2Array([Vector2(mx+6,156),Vector2(mx+184,153),Vector2(mx+187,294),Vector2(mx+90,298),Vector2(mx+7,293)]),Color("a8946b"))
	c.draw_polyline(PackedVector2Array([Vector2(mx+10,196),Vector2(mx+60,204),Vector2(mx+90,184),Vector2(mx+130,200),Vector2(mx+180,226)]),Color("4e6a72"),4)
	for h: Vector2 in [Vector2(34,262),Vector2(68,250),Vector2(100,268),Vector2(150,262),Vector2(46,170),Vector2(150,172)]:
		c.draw_colored_polygon(PackedVector2Array([Vector2(mx+h.x-10,h.y+8),Vector2(mx+h.x,h.y-8),Vector2(mx+h.x+10,h.y+8)]),Color("75623f"))
	for t: Vector2 in [Vector2(88,216),Vector2(104,222),Vector2(120,212)]:
		c.draw_circle(Vector2(mx+t.x,t.y),3.5,Color("7a2a20"))
	spear_rack(c,cx-500)
	spear_rack(c,cx+430)
	# round shield leaning against the wall
	c.draw_circle(Vector2(cx+338,500),42,Color("3e2f1e"))
	c.draw_circle(Vector2(cx+338,500),36,Color("6b5436"))
	c.draw_arc(Vector2(cx+338,500),24,0,TAU,24,Color("4a3a26"),3)
	c.draw_circle(Vector2(cx+338,500),8,Color("a08b60"))
	crate(c,cx-400,1.5)
	crate(c,cx-352,1.1)
	crate(c,cx+170,1.2)
	# Lamp hung from the ridge on a cord.
	c.draw_line(Vector2(cx+190,0),Vector2(cx+190,262),Color("2a2118"),2)
	tex(c,"lantern",cx+170,256,40,92)

func region_prison(c: CanvasItem) -> void:
	# A cell on the right behind iron bars, the questioner's table on the left.
	var cell := width-470.0
	c.draw_rect(Rect2(cell,190,420,360),Color("15171a"))
	for i in range(15):
		c.draw_rect(Rect2(cell+i*30,186,8,364),Color("3c3f42"))
		c.draw_rect(Rect2(cell+i*30,186,2,364),Color("62666a"))
	for y: float in [186.0,360.0,540.0]:
		c.draw_rect(Rect2(cell-4,y,430,10),Color("3c3f42"))
	c.draw_rect(Rect2(200,488,300,12),Color("4d3a27"))
	c.draw_rect(Rect2(214,500,10,50),Color("33261a"))
	c.draw_rect(Rect2(476,500,10,50),Color("33261a"))
	for k in range(4):
		c.draw_rect(Rect2(232+k*44,478-(k%2)*4,38,10+(k%2)*4),Color("bfae86"))
	for x: float in [260.0,width-300.0]:
		c.draw_rect(Rect2(x-3,300,6,40),Color("2a2118"))
		c.draw_circle(Vector2(x,292),9,Color("ffb35c"))

func paint_interior(c: CanvasItem) -> void:
	var w := width+40
	if region == "prison":
		c.draw_rect(Rect2(-20,0,w,560),Color("2e3134"))
		var rng := RandomNumberGenerator.new()
		rng.seed = 1388
		for row in range(14):
			var x := -40.0 if row%2 else -10.0
			while x < w:
				var bw := rng.randf_range(70,120)
				c.draw_rect(Rect2(x,row*40.0,bw-3,37),Color("3c4043").lightened(rng.randf_range(-0.08,0.05)))
				x += bw
		c.draw_rect(Rect2(-20,0,w,30),Color("15171a"))
	elif region == "tent_in":
		c.draw_rect(Rect2(-20,0,w,560),Color("3f4034"))
		var folds := int(w/90.0)
		for i in range(folds):
			var x := i*90.0
			c.draw_colored_polygon(PackedVector2Array([Vector2(x,0),Vector2(x+70,0),Vector2(x+58,560),Vector2(x+12,560)]),Color("4c4d3e"))
			c.draw_line(Vector2(x+6,0),Vector2(x+14,560),Color("2e2f26"),2)
		# Canvas sags in swags between the ridge ropes.
		c.draw_rect(Rect2(-20,0,w,46),Color("26271f"))
		var sx := -40.0
		while sx < w:
			var pts := PackedVector2Array()
			for k in range(13):
				var t: float = k/12.0
				pts.append(Vector2(sx+t*220.0,46.0+sin(t*PI)*38.0))
			pts.append(Vector2(sx+220,0))
			pts.append(Vector2(sx,0))
			c.draw_colored_polygon(pts,Color("2f3027"))
			c.draw_polyline(pts.slice(0,13),Color("5f5844"),3)
			sx += 220.0
		for x: float in [120.0,width-130.0]:
			c.draw_rect(Rect2(x,0,14,560),Color("3b2d1e"))
	else:
		c.draw_rect(Rect2(-20,0,w,560),Color("4d3e2c"))
		var i := 0.0
		while i < w:
			c.draw_rect(Rect2(i,0,88,560),Color("574632") if int(i/90.0)%2 == 0 else Color("513f2d"))
			i += 90.0
		c.draw_rect(Rect2(-20,0,w,44),Color("2d2217"))
		c.draw_rect(Rect2(-20,44,w,10),Color("6b5438"))
		for x in range(int(w/560.0)+2):
			c.draw_rect(Rect2(x*560.0+6,44,24,516),Color("35281b"))
		# Paper-latticed windows carry the time of day in from outside.
		var sky: Color = Color("8fa0b8") if period in ["밤"] else Color("e2cda2")
		for x in range(int(w/560.0)+1):
			var wx := x*560.0+160
			c.draw_rect(Rect2(wx,84,220,150),Color("2d2217"))
			c.draw_rect(Rect2(wx+6,90,208,138),sky)
			for k in range(1,5):
				c.draw_line(Vector2(wx+6+k*42,90),Vector2(wx+6+k*42,228),Color("3b2d1e"),3)
			for k in range(1,3):
				c.draw_line(Vector2(wx+6,90+k*46),Vector2(wx+214,90+k*46),Color("3b2d1e"),3)

func paint_ground(c: CanvasItem) -> void:
	var surface: String = SURFACES.get(region,"dirt")
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_base+3
	match surface:
		"stone": ground_stone(c,rng)
		"wood": ground_wood(c,rng)
		"mat": ground_mat(c,rng)
		"mud": ground_earth(c,rng,Color("3d3a30"),Color("2b2a24"),true)
		_: ground_earth(c,rng,Color("5a5140"),Color("3c362a"),false)
	# Everything below the walking plane falls off into shadow.
	for band in range(16):
		c.draw_rect(Rect2(-100,562+band*10,width+200,10),Color(0.02,0.03,0.04,float(band)/32.0))

func ground_earth(c: CanvasItem, rng: RandomNumberGenerator, top: Color, low: Color, puddles: bool) -> void:
	c.draw_rect(Rect2(-100,546,width+200,174),low)
	c.draw_rect(Rect2(-100,546,width+200,26),top)
	for i in range(int(width/9.0)):
		var x := rng.randf_range(-20,width)
		var y := rng.randf_range(547,640)
		var col := top.lerp(low,rng.randf()).lightened(rng.randf_range(-0.08,0.1))
		c.draw_rect(Rect2(x,y,rng.randf_range(4,26),rng.randf_range(1,4)),col)
	for i in range(int(width/70.0)):
		var x := rng.randf_range(0,width)
		c.draw_line(Vector2(x,548),Vector2(x+rng.randf_range(-7,9),rng.randf_range(532,542)),Color("3d4a33"),2)
	if puddles:
		for i in range(int(width/190.0)):
			var x := rng.randf_range(0,width)
			var y := rng.randf_range(570,640)
			var w := rng.randf_range(50,150)
			c.draw_set_transform(Vector2(x,y),0,Vector2(1,0.16))
			c.draw_circle(Vector2.ZERO,w*0.5,Color(0.55,0.65,0.75,0.13))
			c.draw_set_transform(Vector2.ZERO)

func ground_stone(c: CanvasItem, rng: RandomNumberGenerator) -> void:
	c.draw_rect(Rect2(-100,546,width+200,174),Color("2c2f2e"))
	var palette := [Color("565a55"),Color("4a4f4e"),Color("60605a"),Color("4e5552")]
	for row in range(6):
		var wx: float = -60.0 if row%2 else -10.0
		while wx < width+60:
			var w := rng.randf_range(38,82)
			var y := 549.0+row*25.0+rng.randi_range(-2,2)
			var col: Color = palette[rng.randi_range(0,3)]
			c.draw_colored_polygon(PackedVector2Array([Vector2(wx+4,y),Vector2(wx+w-4,y-1),Vector2(wx+w,y+8),Vector2(wx+w-3,y+22),Vector2(wx+2,y+23),Vector2(wx,y+9)]),col)
			c.draw_line(Vector2(wx+4,y+1),Vector2(wx+w-4,y),col.lightened(0.12),1)
			wx += w+2.0

func ground_wood(c: CanvasItem, rng: RandomNumberGenerator) -> void:
	c.draw_rect(Rect2(-100,546,width+200,174),Color("4a3724"))
	for row in range(8):
		var y := 548.0+row*22.0
		c.draw_rect(Rect2(-100,y,width+200,20),Color("5e4630").lightened(rng.randf_range(-0.07,0.05)))
		var x := rng.randf_range(-100,0)
		while x < width:
			c.draw_line(Vector2(x,y),Vector2(x,y+20),Color("2f2216"),2)
			x += rng.randf_range(180,340)

func ground_mat(c: CanvasItem, rng: RandomNumberGenerator) -> void:
	# Trodden earth with straw mats laid unevenly over it.
	c.draw_rect(Rect2(-100,546,width+200,174),Color("332b20"))
	for i in range(int(width/8.0)):
		c.draw_rect(Rect2(rng.randf_range(-20,width),rng.randf_range(547,700),rng.randf_range(6,30),rng.randf_range(1,3)),Color("3f3627").lightened(rng.randf_range(-0.06,0.08)))
	var x := 40.0
	while x < width-60:
		var w := rng.randf_range(260,420)
		var y := rng.randf_range(549,556)
		var d := rng.randf_range(74,104)
		c.draw_colored_polygon(PackedVector2Array([Vector2(x+14,y),Vector2(x+w,y+rng.randf_range(-2,2)),Vector2(x+w-16,y+d),Vector2(x-6,y+d)]),Color("6d5d3f"))
		for j in range(int(w/5.0)):
			var lx := x+j*5.0
			c.draw_line(Vector2(lx+8,y+1),Vector2(lx-3,y+d-1),Color("5b4e34").lightened(rng.randf_range(-0.06,0.06)),1)
		x += w+rng.randf_range(10,40)

func paint_foreground(c: CanvasItem) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_base+9
	if region in ["fortress","capital","courtyard"]:
		return
	var dark := Color(0.035,0.055,0.06)
	for i in range(int(width/15.0)):
		var x := i*15.0+rng.randf_range(-7,7)
		var top := rng.randf_range(650,700)
		var bend := rng.randf_range(-16,16)
		c.draw_polyline(PackedVector2Array([Vector2(x,745),Vector2(x+bend*0.4,(745+top)/2),Vector2(x+bend,top)]),dark,rng.randf_range(2,5))

func paint_weather(c: CanvasItem) -> void:
	var cam: Camera2D = get_viewport().get_camera_2d()
	var left: float = (cam.get_screen_center_position().x-640.0) if cam != null else 0.0
	paint_fog(c,left)
	if rope_from != "" and actor(rope_from) != null and actor(rope_to) != null:
		var a: Node2D = actor(rope_from)
		var b: Node2D = actor(rope_to)
		var pa: Vector2 = a.position+Vector2(a.facing*14.0,-78)
		var pb: Vector2 = b.position+Vector2(b.facing*58.0,-66)
		var mid: Vector2 = (pa+pb)/2.0+Vector2(0,10.0+sin(time*9.0)*2.0)
		c.draw_polyline(PackedVector2Array([pa,mid,pb]),Color("8a6d40"),2)
	paint_campfires(c)
	if raining:
		paint_rain(c,left)
	elif region == "fortress":
		paint_battle_air(c,left)
	elif not interior:
		paint_motes(c,left)
	elif region == "archive":
		for i in range(14):
			var x := left+fposmod(i*131.0+time*4.0,1300.0)
			c.draw_rect(Rect2(x,230+sin(time*0.4+i)*90+i*12,2,2),Color(1,0.9,0.7,0.22))
		paint_window_shafts(c,left)
	elif region == "tent_in":
		for i in range(9):
			var x := width*0.5-220+fposmod(i*59.0+time*5.0,440.0)
			c.draw_rect(Rect2(x,470-fposmod(time*9.0+i*43.0,230.0),2,2),Color(1,0.78,0.45,0.3))

# Cooking fires give the camps something alive to look at.
func paint_campfires(c: CanvasItem) -> void:
	if not region in ["camp","river","detention"] or raining:
		return
	var x := 760.0
	while x < width:
		c.draw_rect(Rect2(x-16,552,32,5),Color("3a2b1c"))
		for j in range(20):
			var life := fposmod(time*1.6+j*0.19,1.0)
			var size: float = lerpf(5.0,1.0,life)
			c.draw_rect(Rect2(x+sin(j*2.4)*lerpf(14.0,3.0,life)+sin(time*9.0+j)*2.0,550.0-life*40.0,size,size*1.5),Color(1.0,lerpf(0.8,0.3,life),lerpf(0.3,0.05,life),1.0-life*0.7))
		x += 1300.0

func paint_fog(c: CanvasItem, left: float) -> void:
	var settings: Array = {"camp":[0.2,410.0],"river":[0.32,390.0],"forest":[0.3,380.0],"detention":[0.14,420.0],"village":[0.14,420.0],"fortress":[0.3,330.0],"courtyard":[0.1,420.0],"infirmary":[0.13,420.0],"capital":[0.1,420.0]}.get(region,[0.0,0.0])
	if settings[0] <= 0.0:
		return
	var tint := Color(0.78,0.84,0.9,settings[0])
	if period in ["해 질 무렵","늦은 오후"]:
		tint = Color(1.0,0.74,0.52,settings[0]*0.8)
	elif period == "밤":
		tint = Color(0.55,0.65,0.85,settings[0])
	elif region == "fortress":
		tint = Color(0.42,0.36,0.3,settings[0]*1.5)
	for layer in range(2):
		var speed: float = 14.0+layer*12.0
		var x: float = left-fposmod(time*speed+layer*400.0,1024.0)
		var y: float = float(settings[1])+layer*38.0
		for i in range(3):
			c.draw_texture_rect(fog_texture,Rect2(x+i*1024.0,y,1024,260),false,tint)

func paint_rain(c: CanvasItem, left: float) -> void:
	for i in range(70):
		var x := left+fposmod(i*97.3-time*60.0,1340.0)-30.0
		var y := fposmod(i*53.7+time*330.0,640.0)
		c.draw_line(Vector2(x,y),Vector2(x-2,y+9),Color(0.72,0.82,0.92,0.14),1)
	for i in range(80):
		var x := left+fposmod(i*71.3-time*110.0,1340.0)-30.0
		var y := fposmod(i*43.7+time*560.0,720.0)
		c.draw_line(Vector2(x,y),Vector2(x-6,y+18),Color(0.8,0.88,0.96,0.3),1)
	for i in range(22):
		var x := left+fposmod(i*151.7-time*90.0,1320.0)
		var y := fposmod(i*91.3+time*980.0,760.0)
		c.draw_line(Vector2(x,y),Vector2(x-11,y+34),Color(0.86,0.92,1.0,0.22),2)
	# Drops landing on the ground and in puddles.
	for i in range(44):
		var k: float = fposmod(time*2.3+i*0.377,1.0)
		var x := left+fposmod(i*211.3+floor(time*2.3+i*0.377)*97.0,1300.0)
		var y := 553.0+fposmod(i*31.7,92.0)
		c.draw_arc(Vector2(x,y),2.0+k*9.0,PI,TAU,8,Color(0.82,0.9,0.98,0.5*(1.0-k)),1)

func paint_motes(c: CanvasItem, left: float) -> void:
	var warm: bool = period in ["해 질 무렵","늦은 오후","저녁"]
	if warm:
		for i in range(6):
			var x := left+1180.0-i*210.0+sin(time*0.2+i)*14.0
			c.draw_colored_polygon(PackedVector2Array([Vector2(x,-10),Vector2(x+70,-10),Vector2(x-210,560),Vector2(x-340,560)]),Color(1.0,0.72,0.42,0.028+0.012*sin(time*0.5+i)))
	for i in range(30):
		var x := left+fposmod(i*173.0+time*(6.0+i%4),1300.0)
		var y := 300.0+sin(time*0.5+i)*70.0+i*8.0
		var glow: float = 0.22+0.2*sin(time*1.5+i*1.3)
		if period == "밤" and i%3 == 0:
			c.draw_circle(Vector2(x,y),3.0,Color(0.75,0.95,0.55,glow*0.5))
			c.draw_rect(Rect2(x,y,2,2),Color(0.85,1.0,0.6,glow+0.35))
		else:
			c.draw_rect(Rect2(x,y,2,1),Color(0.95,0.82,0.6,glow))

func paint_battle_air(c: CanvasItem, left: float) -> void:
	if not army.is_empty():
		for i in range(18):
			var k := fposmod(time*0.55+i*0.137,1.0)
			var start := left+fposmod(i*233.0,1500.0)-100.0
			var ax := start+k*640.0
			var ay := 150.0-sin(k*PI)*120.0+i*9.0
			c.draw_line(Vector2(ax,ay),Vector2(ax-14,ay-3+k*9.0),Color(0.1,0.09,0.08,0.75),2)
		for fx_x: float in [300.0,1330.0,1820.0]:
			# Pixel flames licking up from the broken cart: tongues narrow and redden as they rise.
			for j in range(34):
				var life := fposmod(time*1.7+j*0.173,1.0)
				var size: float = lerpf(5.0,1.0,life)
				var spread: float = lerpf(34.0,8.0,life)
				var fx_px := fx_x+75.0+sin(j*2.4)*spread+sin(time*9.0+j)*3.0
				c.draw_rect(Rect2(fx_px,510.0-life*72.0,size,size*1.6),Color(1.0,lerpf(0.82,0.28,life),lerpf(0.3,0.05,life),1.0-life*0.7))
	for i in range(40):
		var x := left+fposmod(i*97.0+time*30.0,1320.0)
		var y := fposmod(640.0-i*29.0-time*46.0,640.0)
		var size: float = 2.0 if i%4 else 3.0
		c.draw_rect(Rect2(x+sin(time*2.0+i)*6.0,y,size,size),Color(1,0.62,0.26,0.75))
	for i in range(6):
		var x := left+fposmod(i*311.0-time*11.0,1500.0)-120.0
		c.draw_circle(Vector2(x,160+i*18),130.0+i*22,Color(0.1,0.09,0.08,0.075))

func paint_window_shafts(c: CanvasItem, left: float) -> void:
	var x := 160.0
	while x < width:
		if x+240.0 > left and x-400.0 < left+1280.0:
			c.draw_colored_polygon(PackedVector2Array([Vector2(x+10,92),Vector2(x+212,92),Vector2(x+60,560),Vector2(x-250,560)]),Color(1.0,0.86,0.6,0.05))
		x += 560.0
