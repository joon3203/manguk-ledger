class_name StageDirection
extends RefCounted
# Reads the narration as stage directions, so people on screen do what the sentence just said.
const NAMES := {"강윤":"강윤","손도익":"손도익","도익":"손도익","유서련":"유서련","서련":"유서련","한언석":"한언석","별장":"한언석","정무생":"정무생","유정현":"유정현","노인":"유정현","장효립":"장효립","서원길":"서원길","오탁":"오탁","연화":"연화","이덕수":"이덕수","군사":"군사","이성계":"이성계","최영":"최영","조민수":"조민수"}
static var pronoun_owner: String = ""
static var walked_on: String = ""

static func subject_of(sentence: String) -> String:
	var clean: String = sentence.strip_edges()
	for key: String in NAMES:
		if clean.begins_with(key):
			var next: String = clean.substr(key.length(),1)
			if next in ["은","는","이","가","도"," ",","]:
				pronoun_owner = NAMES[key]
				return NAMES[key]
	if clean.begins_with("그는 ") or clean.begins_with("그가 ") or clean.begins_with("그리고 ") or clean.begins_with("그녀는 ") or clean.begins_with("그녀가 "):
		return pronoun_owner
	return ""

static func perform(game: Node, text: String) -> void:
	var plain: String = RegEx.create_from_string("\\[[^\\]]*\\]").sub(text,"",true)
	for sentence: String in plain.split("\n"):
		var who: String = subject_of(sentence)
		if who == "강윤":
			hero(game,sentence)
		elif who != "":
			other(game,who,sentence)

static func has_any(sentence: String, words: Array) -> bool:
	for word: String in words:
		if sentence.contains(word):
			return true
	return false

static func nearest_person(game: Node) -> Node2D:
	var best: Node2D = null
	var best_gap: float = 99999.0
	for id: String in game.stage.actors:
		if not is_instance_valid(game.stage.actors[id]) or id.begins_with("ch") or id.begins_with("enc") or id.begins_with("march"):
			continue
		var actor: Node2D = game.stage.actors[id]
		if not actor.visible or actor.lying:
			continue
		var gap: float = absf(actor.position.x-game.player.position.x)
		if gap < best_gap:
			best_gap = gap
			best = actor
	return best

static func hero(game: Node, s: String) -> void:
	var player: CharacterBody2D = game.player
	var may_walk: bool = walked_on != str(game.event.get("id",""))
	if has_any(s,["붓을 들","붓을 가져","적었다","적기 시작","먹을 갈","덧붙였"]):
		player.trigger("write",2.4)
	elif has_any(s,["장부를 펼","책을 꺼냈","책을 펼","문서를 펼","문서를 꺼냈"]):
		player.trigger("interact",1.2)
	elif has_any(s,["무릎을","주저앉","쓰러졌"]):
		player.trigger("crouch",1.8)
	elif has_any(s,["고개를 숙","고개를 끄덕","고개를 저"]):
		player.nod()
	elif has_any(s,["멈칫","얼굴이 굳","표정이 굳","손이 떨","놀라","숨이 막","얼어붙"]):
		player.trigger("fear",1.3)
	elif has_any(s,["돌아보","돌아섰","몸을 돌렸"]):
		player.facing = -player.facing
	if not may_walk:
		return
	# At most one such walk per beat, so narration can't send him back and forth.
	if has_any(s,["달려갔","달려들","뛰어갔"]):
		walked_on = str(game.event.get("id",""))
		var person: Node2D = nearest_person(game)
		if person != null and absf(person.position.x-player.position.x) > 95.0:
			player.walk_to(person.position.x-signf(person.position.x-player.position.x)*80.0,true)
	elif has_any(s,["다가갔","걸어갔","앞으로 나섰","한 걸음","앞으로 걸어"]):
		walked_on = str(game.event.get("id",""))
		var person: Node2D = nearest_person(game)
		if person != null and absf(person.position.x-player.position.x) > 95.0:
			player.walk_to(person.position.x-signf(person.position.x-player.position.x)*80.0)

static func other(game: Node, who: String, s: String) -> void:
	var actor: Node2D = game.stage.actor(who)
	if actor == null or not actor.visible or actor.lying:
		return
	var player: CharacterBody2D = game.player
	if has_any(s,["고개를 숙","고개를 끄덕","고개를 저","허리를 숙"]):
		actor.nod()
	elif has_any(s,["무릎을 꿇","주저앉"]):
		actor.kneel_target = 1.0
	elif has_any(s,["일어났","일어섰","몸을 일으"]):
		actor.kneel_target = 0.0
	elif has_any(s,["울었","흐느","어깨가 떨","손이 떨","떨리고"]):
		actor.shake_body()
	elif has_any(s,["쓰러졌","넘어졌"]) and actor.kind != "cow":
		actor.fall(-actor.facing)
	elif has_any(s,["창을 겨누","창을 들","칼을 들","창을 고쳐"]):
		actor.pose_lean(0.14,0.25)
	elif has_any(s,["창을 내려","칼을 내려","칼을 거두"]):
		actor.pose_lean(0.0,0.3)
	if has_any(s,["군막을 나갔","떠났다","돌아갔다","걸어 나갔","자리를 떴","밖으로 나갔"]):
		var away: float = 60.0 if actor.position.x < player.position.x else game.stage.width-60.0
		actor.walk_off(away)
	elif has_any(s,["다가왔","앞으로 나섰","한 걸음","앞으로 걸어","다가섰"]):
		var gap: float = player.position.x-actor.position.x
		if absf(gap) > 95.0:
			var to: float = player.position.x-signf(gap)*85.0
			actor.walk_to(to,absf(to-actor.position.x)/130.0)
