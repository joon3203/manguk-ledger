extends SceneTree
# Re-bakes every character at the hero's pixel scale and palette, so they read as one cast.
#   godot --headless --path . -s tools/gen_cast_pixels.gd
const CAST := {"doik":[Rect2i(211,7,242,511),126],"han":[Rect2i(671,16,211,505),124],"seo":[Rect2i(1145,71,178,451),112],"yu":[Rect2i(223,524,204,486),118],"jeong":[Rect2i(686,525,187,485),112],"yeonhwa":[Rect2i(1140,652,165,357),80]}
const LOOSE := {"guard":["art/guard.png",124],"otak":["art/otak.png",106],"cow":["art/cow_fixed.png",92]}

func _init() -> void:
	var root: String = ProjectSettings.globalize_path("res://")
	var hero := Image.load_from_file(root+"art/hero/idle_0.png")
	hero.convert(Image.FORMAT_RGBA8)
	var target: Array = stats(hero)
	print("hero sat %.3f lum %.3f" % target)
	var atlas := Image.load_from_file(root+"art/cast_v10.png")
	atlas.convert(Image.FORMAT_RGBA8)
	for key: String in CAST:
		bake(atlas.get_region(CAST[key][0]),int(CAST[key][1]),target,root+"art/cast_px/%s.png" % key,key)
	for key: String in LOOSE:
		var im := Image.load_from_file(root+str(LOOSE[key][0]))
		im.convert(Image.FORMAT_RGBA8)
		bake(im,int(LOOSE[key][1]),target,root+"art/cast_px/%s.png" % key,key)
	variants(root)
	quit()

# Soldiers and villagers: swap heads between bodies and shift cloth colours, so a crowd isn't clones.
func variants(root: String) -> void:
	var out: String = root+"art/cast_px/"
	var recipes: Array = [
		["guard_1","guard","doik",0.0,1.0],["guard_2","guard","jeong",0.04,0.96],["guard_3","guard","guard",-0.05,1.06],
		["guard_4","doik","guard",0.0,0.94],["guard_5","doik","jeong",0.07,1.04],["guard_6","jeong","guard",-0.03,1.0],
		["guard_7","doik","otak",-0.06,0.96],["guard_8","jeong","doik",0.05,1.02],
		["jeong_1","jeong","otak",0.05,1.0],["jeong_2","otak","jeong",-0.04,1.0],["otak_1","otak","otak",0.09,1.05],
		["seo_1","seo","seo",0.3,0.95],["seo_2","seo","seo",-0.2,1.05],["yu_1","yu","han",0.12,0.95],["han_1","han","yu",-0.08,1.0],
	]
	for r: Array in recipes:
		var body := Image.load_from_file(out+str(r[1])+".png")
		var head := Image.load_from_file(out+str(r[2])+".png")
		body.convert(Image.FORMAT_RGBA8)
		head.convert(Image.FORMAT_RGBA8)
		# guard_* must face left like the guard art; everything else faces right.
		var wants_left: bool = str(r[0]).begins_with("guard")
		if (str(r[1]) == "guard") != wants_left:
			body.flip_x()
		if (str(r[2]) == "guard") != wants_left:
			head.flip_x()
		if r[1] != r[2]:
			swap_head(body,head)
		shift_cloth(body,float(r[3]),float(r[4]))
		body.save_png(out+str(r[0])+".png")

func head_box(im: Image) -> Rect2i:
	# The head is the narrow mass at the top: find the first run of rows that widens into shoulders.
	var w := im.get_width()
	var top := 0
	var column_sum := 0.0
	var count := 0
	var used := im.get_used_rect()
	top = used.position.y
	var rows := int(used.size.y*0.2)
	for y in range(top,top+rows):
		for x in range(w):
			if im.get_pixel(x,y).a > 0.5 and absf(x-w/2.0) < w*0.34:
				column_sum += x
				count += 1
	var cx := int(column_sum/maxf(count,1))
	return Rect2i(cx-15,top,30,rows)

func swap_head(body: Image, head: Image) -> void:
	var from := head_box(head)
	var to := head_box(body)
	from.position.x = clampi(from.position.x,0,head.get_width()-from.size.x)
	for y in range(to.position.y,to.end.y):
		for x in range(maxi(to.position.x,0),mini(to.end.x,body.get_width())):
			body.set_pixel(x,y,Color(0,0,0,0))
	for y in range(from.size.y):
		for x in range(from.size.x):
			var c: Color = head.get_pixel(from.position.x+x,from.position.y+y)
			var nx: int = to.position.x+x
			var ny: int = to.end.y-from.size.y+y
			if c.a > 0.5 and nx >= 0 and nx < body.get_width() and ny >= 0:
				body.set_pixel(nx,ny,c)

func shift_cloth(im: Image, hue: float, value: float) -> void:
	for y in range(im.get_height()):
		for x in range(im.get_width()):
			var c: Color = im.get_pixel(x,y)
			if c.a < 0.5:
				continue
			var skin: bool = c.h > 0.02 and c.h < 0.12 and c.s > 0.18 and c.v > 0.42
			if not skin:
				im.set_pixel(x,y,Color.from_hsv(fposmod(c.h+hue,1.0),c.s,clampf(c.v*value,0.0,1.0)))

func stats(im: Image) -> Array:
	var sat := 0.0
	var lum := 0.0
	var n := 0
	for y in range(im.get_height()):
		for x in range(im.get_width()):
			var c: Color = im.get_pixel(x,y)
			if c.a > 0.5:
				sat += c.s
				lum += c.get_luminance()
				n += 1
	return [sat/n,lum/n]

func bake(src: Image, height: int, target: Array, path: String, key: String) -> void:
	var k: float = float(height)/src.get_height()
	var im: Image = src.duplicate()
	im.resize(maxi(int(src.get_width()*k),1),height,Image.INTERPOLATE_LANCZOS)
	var w := im.get_width()
	var h := im.get_height()
	for y in range(h):
		for x in range(w):
			var c: Color = im.get_pixel(x,y)
			im.set_pixel(x,y,Color(c.r,c.g,c.b,1.0 if c.a > 0.55 else 0.0))
	keep_largest(im)
	var own: Array = stats(im)
	var sat_gain: float = clampf(float(target[0])/maxf(own[0],0.01),0.45,1.0)
	# Nureongi is named for her yellow coat; keep it.
	if key == "cow":
		sat_gain = 0.82
	var lum_gamma: float = clampf(log(float(target[1])*1.1)/log(maxf(own[1],0.02)),0.55,1.25)
	# The soldier's armour is painted near-black; open it up so plates and faces read.
	if key == "guard":
		lum_gamma *= 0.74
	var out := Image.create(w+4,h+2,false,Image.FORMAT_RGBA8)
	for y in range(h):
		for x in range(w):
			var c: Color = im.get_pixel(x,y)
			if c.a < 0.5:
				continue
			var hue: float = c.h
			var s: float = c.s*sat_gain
			var v: float = pow(c.v,lum_gamma)
			# Fewer value steps give the same chunky shading as the hero.
			v = round(v*22.0)/22.0
			s = round(s*14.0)/14.0
			out.set_pixel(x+2,y+2,Color.from_hsv(hue,s,v))
	# The hero has a dark contour; give everyone the same line.
	var lined: Image = out.duplicate()
	var ink := Color("15141c")
	for y in range(h+2):
		for x in range(w+4):
			if out.get_pixel(x,y).a > 0.5:
				continue
			for d: Vector2i in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
				var p := Vector2i(x,y)+d
				if p.x >= 0 and p.x < w+4 and p.y >= 0 and p.y < h+2 and out.get_pixelv(p).a > 0.5:
					lined.set_pixel(x,y,ink)
					break
	lined.save_png(path)
	print("%s %dx%d sat %.2f→x%.2f gamma %.2f" % [key,w,h,own[0],sat_gain,lum_gamma])

func keep_largest(im: Image) -> void:
	var seen := {}
	var parts: Array = []
	var w := im.get_width()
	var h := im.get_height()
	for y in range(h):
		for x in range(w):
			if im.get_pixel(x,y).a < 0.5 or seen.has(Vector2i(x,y)):
				continue
			var part: Array[Vector2i] = []
			var stack: Array[Vector2i] = [Vector2i(x,y)]
			while not stack.is_empty():
				var p: Vector2i = stack.pop_back()
				if p.x < 0 or p.x >= w or p.y < 0 or p.y >= h or seen.has(p) or im.get_pixelv(p).a < 0.5:
					continue
				seen[p] = true
				part.append(p)
				for d: Vector2i in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
					stack.append(p+d)
			parts.append(part)
	var biggest := 0
	for part: Array[Vector2i] in parts:
		biggest = maxi(biggest,part.size())
	for part: Array[Vector2i] in parts:
		if part.size() < biggest/8:
			for p: Vector2i in part:
				im.set_pixelv(p,Color(0,0,0,0))
