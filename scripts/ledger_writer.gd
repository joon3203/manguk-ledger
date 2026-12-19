extends Control
# The heart of the game: copy the order, then write down the person.
# Each line is sorted by how you know it. Nothing stops you from writing it wrong.
const Book := preload("res://scripts/book.gd")
var game: Node
var event: Dictionary = {}
var done_callback: Callable
var fragments: Array = []
var tags: Array = []
var rows: Array = []
var confirm: Button
var finished: bool = false

func open(owner_game: Node, ev: Dictionary, callback: Callable) -> void:
	game = owner_game
	event = ev
	done_callback = callback
	fragments = ev.get("fragments",[])
	tags.resize(fragments.size())
	tags.fill("")
	size = Vector2(1280,720)
	UIKit.dim(self,0.55)
	Audio.play_music("ledger",1.2)
	Audio.play("page",-4)
	var paper := UIKit.panel(self,Vector2(70,44),Vector2(1140,632),true)
	var binding := Book.Paper.new()
	binding.page_size = Vector2(1140,632)
	paper.add_child(binding)
	UIKit.label(paper,"공식 장부",Vector2(36,26),17,UIKit.INK_SOFT)
	UIKit.label(paper,str(ev.title),Vector2(36,52),26,UIKit.INK)
	UIKit.label(paper,"위에서 내려온 대로 적는다.",Vector2(36,98),16,UIKit.INK_SOFT)
	UIKit.rich(paper,Vector2(36,136),Vector2(480,150),23,UIKit.INK)
	paper.get_child(-1).text = str(ev.official)
	var seal := ColorRect.new()
	seal.color = UIKit.RED
	seal.position = Vector2(440,250)
	seal.size = Vector2(66,66)
	seal.rotation = -0.08
	paper.add_child(seal)
	UIKit.label(seal,"確認",Vector2(9,18),22,Color("f3e0cc"))
	var guide := UIKit.rich(paper,Vector2(36,340),Vector2(480,270),17,UIKit.INK_SOFT)
	guide.text = "[color=#8a4a2c]본 것[/color] — 내 눈으로 보았거나 직접 읽은 것\n[color=#8a4a2c]들은 것[/color] — 다른 사람의 말로 전해 들은 것\n[color=#8a4a2c]모르는 것[/color] — 아직 아무도 확인하지 못한 것\n\n틀리게 적어도 아무도 고쳐 주지 않는다. 다만 장부는 그렇게 남는다."
	UIKit.label(paper,"개인 장부",Vector2(610,26),17,UIKit.INK_SOFT)
	UIKit.label(paper,"무엇을 어떻게 알게 되었는가",Vector2(610,52),22,UIKit.INK)
	var y := 96.0
	var row_height: float = minf(92.0,440.0/maxf(fragments.size(),1.0))
	var first: Button = null
	for i in range(fragments.size()):
		UIKit.label(paper,str(fragments[i].t),Vector2(610,y),17,UIKit.INK,500)
		var row: Array = []
		var x := 610.0
		for tag: String in ["seen","heard","unknown"]:
			var b := UIKit.button(paper,Book.tag_name(tag),Vector2(x,y+row_height-42),Vector2(112,34),set_tag.bind(i,tag),15)
			row.append(b)
			x += 120.0
			if first == null:
				first = b
		rows.append(row)
		y += row_height
	confirm = UIKit.button(paper,"개인 장부에 적는다",Vector2(790,574),Vector2(320,44),write_down,18)
	confirm.disabled = true
	if first != null:
		first.grab_focus()

func set_tag(index: int, tag: String) -> void:
	tags[index] = tag
	Audio.play("write",-10,0.1)
	var options := ["seen","heard","unknown"]
	for k in range(3):
		rows[index][k].modulate = Color(1.0,0.82,0.55) if options[k] == tag else Color(1,1,1,0.72)
	confirm.disabled = tags.has("")
	if not confirm.disabled:
		confirm.grab_focus()

func write_down() -> void:
	if finished:
		return
	finished = true
	var lines: Array = []
	var right := 0
	for i in range(fragments.size()):
		lines.append({"t":fragments[i].t,"tag":tags[i],"true":fragments[i].s})
		if tags[i] == fragments[i].s:
			right += 1
	Audio.play("stamp",-4)
	var record := {"id":event.id,"chapter":game.chapter,"title":event.title,"official":event.official,"lines":lines,"right":right,"total":fragments.size()}
	var tween := create_tween()
	tween.tween_interval(0.35)
	tween.tween_property(self,"modulate:a",0.0,0.45)
	tween.tween_callback(func() -> void:
		Audio.play_music(str(game.scene_cfg.get("music","sorrow")),1.2)
		done_callback.call(record)
		queue_free())
