extends SceneTree
# Rebuilds the hero's walk cycle with legs that really alternate, and cleans stray pixels from
# the run frames. Reads originals from backup_v010/art_hero. Run:
#   godot --headless --path . -s tools/gen_hero_frames.gd
const SRC := "res://backup_v010/art_hero/"
const OUT := "res://art/hero/"

func _init() -> void:
	var root: String = ProjectSettings.globalize_path("res://")
	var idle := Image.load_from_file(root+"backup_v010/art_hero/idle_0.png")
	idle.convert(Image.FORMAT_RGBA8)
	var donor := Image.load_from_file(root+"backup_v010/art_hero/walk_3.png")
	donor.convert(Image.FORMAT_RGBA8)
	var boot := front_boot(donor)
	print("boot size ",boot.get_size())
	for i in range(8):
		var frame := walk_frame(idle,boot,TAU*i/8.0)
		frame.save_png(root+"art/hero/walk_%d.png" % i)
	for i in range(8):
		var run := Image.load_from_file(root+"backup_v010/art_hero/run_%d.png" % i)
		run.convert(Image.FORMAT_RGBA8)
		keep_largest(run)
		run.save_png(root+"art/hero/run_%d.png" % i)
	for name: String in ["hurt_0","dodge_0"]:
		var im := Image.load_from_file(root+"backup_v010/art_hero/%s.png" % name)
		im.convert(Image.FORMAT_RGBA8)
		keep_largest(im)
		im.save_png(root+"art/hero/%s.png" % name)
	quit()

# The right-hand connected shape below the hem in a split-stride frame is a clean flat boot.
func front_boot(src: Image) -> Image:
	var top := 112
	var best := Rect2i()
	var seen := {}
	for y in range(top,128):
		for x in range(128):
			if src.get_pixel(x,y).a < 0.5 or seen.has(Vector2i(x,y)):
				continue
			var stack: Array[Vector2i] = [Vector2i(x,y)]
			var box := Rect2i(x,y,1,1)
			while not stack.is_empty():
				var p: Vector2i = stack.pop_back()
				if p.x < 0 or p.x >= 128 or p.y < top or p.y >= 128 or seen.has(p) or src.get_pixelv(p).a < 0.5:
					continue
				seen[p] = true
				box = box.expand(p).expand(p+Vector2i.ONE)
				for d: Vector2i in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
					stack.append(p+d)
			if box.position.x > best.position.x:
				best = box
	return src.get_region(best)

func walk_frame(idle: Image, boot: Image, t: float) -> Image:
	var out := Image.create(128,128,false,Image.FORMAT_RGBA8)
	var spread: float = absf(sin(t))
	var bob: int = 0 if spread > 0.7 else -1
	var hem := 110
	var waist := 72
	var cx := 64.0
	# legs first, far one darker, so the hem falls over them
	var a := 20.0
	var near := Vector2(cx+a*sin(t),maxf(0.0,cos(t))*5.0)
	var far := Vector2(cx-a*sin(t),maxf(0.0,-cos(t))*5.0)
	draw_leg(out,boot,far,Color(0.62,0.62,0.68),hem+bob)
	draw_leg(out,boot,near,Color.WHITE,hem+bob)
	# upper body: leans slightly into the walk, robe flares with the stride
	for y in range(0,hem):
		var below: float = clampf(float(y-waist)/float(hem-waist),0.0,1.0)
		var flare: float = 1.0+0.42*spread*below*below
		var lean: float = (72.0-y)*0.045
		var trail: float = -3.0*spread*below
		for x in range(128):
			var sx: float = cx+(x-cx-lean-trail)/flare
			var ix := int(round(sx))
			if ix < 0 or ix >= 128:
				continue
			var c: Color = idle.get_pixel(ix,y)
			if c.a > 0.5:
				var ny: int = y+bob
				if ny >= 0:
					out.set_pixel(x,ny,c)
	return out

func draw_leg(out: Image, boot: Image, foot: Vector2, tint: Color, hem: int) -> void:
	var w := boot.get_width()
	var h := boot.get_height()
	var left := int(foot.x-w/2.0)
	var top := 128-h-int(foot.y)
	# trouser from under the robe down to the boot
	var knee := Vector2(64.0+(foot.x-64.0)*0.35,hem-14.0)
	var shin := Vector2(foot.x-2.0,top+2.0)
	var steps := 24
	for s in range(steps+1):
		var p: Vector2 = knee.lerp(shin,float(s)/steps)
		for dx in range(-3,4):
			var px := int(p.x)+dx
			var py := int(p.y)
			if px >= 0 and px < 128 and py >= 0 and py < 128:
				out.set_pixel(px,py,Color(0.13,0.13,0.17)*tint)
	for y in range(h):
		for x in range(w):
			var c: Color = boot.get_pixel(x,y)
			if c.a > 0.5 and left+x >= 0 and left+x < 128 and top+y < 128:
				out.set_pixel(left+x,top+y,Color(c.r*tint.r,c.g*tint.g,c.b*tint.b,1.0))

# Sheet slicing left fragments of neighbouring cells at the edges.
func keep_largest(im: Image) -> void:
	var seen := {}
	var parts: Array = []
	for y in range(128):
		for x in range(128):
			if im.get_pixel(x,y).a < 0.1 or seen.has(Vector2i(x,y)):
				continue
			var part: Array[Vector2i] = []
			var stack: Array[Vector2i] = [Vector2i(x,y)]
			while not stack.is_empty():
				var p: Vector2i = stack.pop_back()
				if p.x < 0 or p.x >= 128 or p.y < 0 or p.y >= 128 or seen.has(p) or im.get_pixelv(p).a < 0.1:
					continue
				seen[p] = true
				part.append(p)
				for d: Vector2i in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
					stack.append(p+d)
			parts.append(part)
	var biggest: int = 0
	for part: Array[Vector2i] in parts:
		biggest = maxi(biggest,part.size())
	for part: Array[Vector2i] in parts:
		if part.size() < biggest:
			for p: Vector2i in part:
				im.set_pixelv(p,Color(0,0,0,0))
