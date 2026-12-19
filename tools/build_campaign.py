#!/usr/bin/env python3
"""Compiles data/campaign.json from the v0.10 script plus the staging, restored dialogue,
choices-with-consequences and side content below. Run: python3 tools/build_campaign.py"""
import copy, json, os
ROOT = os.path.join(os.path.dirname(__file__), "..")
src = json.load(open(os.path.join(ROOT, "backup_v010/data/campaign.json"), encoding="utf-8"))

KINDS = {"손도익": ("doik", ""), "한언석": ("han", ""), "유서련": ("seo", ""), "유정현": ("yu", ""), "정무생": ("jeong", ""),
         "연화": ("yeonhwa", ""), "오탁": ("otak", ""), "서원길": ("guard", "c8b8a0"), "구금소 보초": ("guard", "b8c0c8"),
         "배급 담당": ("guard", "d8c8a8"), "군량 담당": ("guard", "c0b8a8"), "군사": ("guard", "b0a898"), "군관": ("guard", "e0c8a0"), "이성계": ("han", "ecdcae"), "조민수": ("han", "a8b4c4"), "최영": ("yu", "d8d4c8"), "곽충보": ("guard", "d8c090"),
         "장효립": ("han", "7c7c8c"), "이덕수의 딸": ("yeonhwa", "c8c8e0"), "며느리": ("seo", "b8a890")}

PLACES = {
    "위화도 군영": ("camp", 2200, 180, "sorrow"), "위화도 강변": ("river", 1800, 160, "sorrow"),
    "병자 군막": ("tent_in", 1500, 150, "sorrow"), "한언석의 군막": ("tent_in", 1280, 200, "tension"),
    "행군 중 임시 구금소": ("detention", 1280, 240, "tension"), "덕암리": ("village", 2400, 160, "sorrow"),
    "남쪽 개울가 구금소": ("detention", 2400, 170, "tension"), "구금소 창고 뒤": ("detention", 2400, 170, "tension"),
    "개울 건너 숲": ("forest", 2600, 170, "tension"), "숲의 끝": ("forest", 1280, 640, "sorrow"),
    "군영 바깥": ("camp", 2000, 180, "sorrow"), "개경 성문 밖": ("fortress", 2400, 150, "tension"),
    "성 밖 암자 · 의약소": ("infirmary", 2000, 170, "sorrow"), "개경 민가 골목": ("capital", 1900, 170, "tension"),
    "임시 기록소": ("archive", 1600, 170, "ledger"), "개경 포로 조사소": ("archive", 1280, 170, "tension"),
    "유정현의 집 밖": ("courtyard", 1280, 640, "tension"), "유정현의 집": ("courtyard", 2400, 170, "tension"),
    "도익의 군막": ("tent_in", 1280, 170, "ledger"), "개경 구금소": ("archive", 1280, 640, "tension"),
    "군량 임시 관청": ("archive", 2300, 170, "ledger"), "강윤의 군막": ("tent_in", 1600, 170, "ledger"),
    "개경": ("capital", 1900, 170, "sorrow"), "의약소": ("infirmary", 1500, 400, "sorrow"),
}
OBSERVER = {"개경 구금소", "유정현의 집 밖", "숲의 끝"}

# Steps whose location differs from the v0.10 grouping (kept as natural rooms).
MOVE = {
    **{i: ("병자 군막", "흐린 낮") for i in ["ch02_004", "ch02_005", "ch02_006", "ch02_007", "ch02_008", "ch02_009"]},
    "ch02_010": ("한언석의 군막", "흐린 낮"),
    "ch02_002": ("위화도 강변", "흐린 낮"),
    "ch03_000": ("행군 중 임시 구금소", "낮"),
    "ch05_008": ("숲의 끝", "밤"),
    **{i: ("군영 바깥", "비 내리는 낮") for i in ["ch05_012", "ch05_013", "ch05_014", "ch05_015", "ch05_016", "ch05_017"]},
    **{i: ("강윤의 군막", "밤") for i in ["ch01_x"]},
}

def n(sid, who, text, **kw):
    return {"id": sid, "type": "narrate", "who": who, "text": text, **kw}

# Dialogue restored from story/source; each entry plays straight after the given step.
AFTER = {
 "ch02_003": [n("ch02_003a","강윤","어제는 삼백스물셋이었는데. 셋이 어디로 갔나?"),
   n("ch02_003b","배급 담당","하나는 죽었고, 둘은 병들었습니다. 뒤쪽 군막에 있습니다."),
   n("ch02_003c","강윤","그럼 아직 살아 있는 것 아닌가. 살아 있는 사람을 배급 인원에서 빼는가?"),
   n("ch02_003d","서술","강윤은 배급 인원 옆에 작은 글씨를 적었다. 병자 이 명, 배급에서 제외. 그는 잠시 망설이다가 덧붙였다. 생존.")],
 "ch02_005": [n("ch02_005a","강윤","잘 만들었군."), n("ch02_005b","정무생","거짓말이 심하십니다."),
   n("ch02_005c","강윤","웃는 얼굴 아닌가?"), n("ch02_005d","정무생","그건 맞습니다. …보십시오. 정말 웃으시지 않습니까.")],
 "ch02_009": [n("ch02_009a","강윤","그것은 장수들이 판단할 일이네."),
   n("ch02_009b","정무생","그렇겠지요. 그래도 장수들도 배가 고프면 밥을 먹어야 하지 않겠습니까.")],
 "ch03_000": [n("ch03_000a","한언석","네가 군사들 앞에서 회군을 반대했다는 말이 있다. 왕명을 거스르는 것이 두렵다고 했다지?"),
   n("ch03_000b","정무생","그런 말은 했습니다. 하지만 그게 아닙니다. 저는 누구의 명령을 따라야 죄를 짓지 않는 것인지 알고 싶었습니다.",
     variants=[{"d":"ch02_014","i":0,"text":"그런 말은 했습니다. 하지만 그게 아닙니다. 서리 나리께서도 모른다고 하셨습니다. 저도 모르겠어서 물었을 뿐입니다."},
               {"d":"ch02_014","i":1,"text":"그런 말은 했습니다. 하지만 그게 아닙니다. 서리 나리께서 장수의 명령을 따르라 하셔서, 저는 그대로 따르고 있었습니다."},
               {"d":"ch02_014","i":2,"text":"그런 말은 했습니다. 하지만 그게 아닙니다. 어떤 명령도 사람 목숨보다 앞서지 않는다고 서리 나리께서 그러셨는데, 그 말이 무서워 다시 물었을 뿐입니다."}]),
   n("ch03_000c","강윤","제가 그 말을 직접 들었습니다. 그 자리에서 회군을 반대하는 말은 없었습니다."),
   n("ch03_000d","한언석","강 서리. 자네는 기록을 맡은 사람이지, 죄인을 심문하는 사람이 아닐세. 그 차이를 잊지 말게. …데려가라."),
   n("ch03_000e","정무생","서리 나리!",ops=[["move","정무생",1500,2.2],["move","군사",1560,2.2]])],
 "ch03_009": [n("ch03_009a","오탁","누…… 누렁……"), n("ch03_009b","며느리","아버님! 아버님!")],
 "ch03_007": [n("ch03_007a","강윤","이름이 무엇이냐?"), n("ch03_007b","연화","연화요. 여덟 살이요.")],
 "ch03_012": [n("ch03_012a","한언석","강 서리. 우리 군대에는 굶주린 사람이 수천 명일세. 그 소 한 마리가 수레를 끌면 더 많은 군량을 옮길 수 있겠지."),
   n("ch03_012b","강윤","군대가 수천 명을 생각한다면, 그 수천 명을 위해 희생되는 집안은 누가 생각합니까?"),
   n("ch03_012c","한언석","자네는 내가 그 대답을 알고 있다고 생각하나? 나도 모르네. 다만 오늘 수레가 움직이지 못하면 내일 굶어 죽는 군사들이 생길 걸세. …그 소를 징발하게.")],
 "ch03_018": [n("ch03_018a","강윤","그래. 우리가 죽였다."),],
 "ch04_002": [n("ch04_002a","강윤","정무생이 군사들을 선동했나? 무기를 들었나? 명령을 거부했나?"),
   n("ch04_002b","서원길","그런 것은…… 보지 못했습니다."),
   n("ch04_002c","강윤","그 말이 사실이라고 해서 자네의 고발이 사실이 되는 것은 아니네. 정무생이 두려워했다는 사실과 회군을 거부했다는 주장은 다른 일일세.")],
 "ch04_005": [n("ch04_005a","강윤","언제부터 그렇게 말을 잘했느냐?"), n("ch04_005b","손도익","네가 책을 읽는 동안 나는 사람을 봤으니까.")],
 "ch04_010": [n("ch04_010a","강윤","그 두려움 때문에 사람을 죽여도 된다는 말씀입니까? 이 사람들은 아직 재판도 받지 않았습니다."),
   n("ch04_010b","한언석","자네 말은 옳네. 그러나 옳은 말이라고 해서 언제나 쓸모 있는 것은 아니지.")],
 "ch05_001": [n("ch05_001a","강윤","군령이라면 발령한 자와 집행하는 자가 있어야 할 것이오. 나는 군적을 맡은 서리요. 이 사람의 사망을 기록하려면 알아야 하오."),
   n("ch05_001b","군사","그렇다면 적어라. 군령을 거부하다 처형되었다고."),
   n("ch05_001c","강윤","그는 군령을 거부한 적이 없소."), n("ch05_001d","군사","그걸 네놈이 어떻게 아느냐?"),
   n("ch05_001e","강윤","내가 들었으니까."), n("ch05_001f","군사","그럼 네놈도 같은 죄를 지었겠군."),
   n("ch05_001g","손도익","칼을 내려."), n("ch05_001h","군사","네놈도 죽고 싶으냐?"),
   n("ch05_001i","손도익","아니. 그래서 내리라는 거다. …윤아! 밧줄을 풀어!",ops=[["shake",6],["sfx","hit",-3],["move","군사",1010,0.25]])],
 "ch05_003": [n("ch05_003a","강윤","은혜 같은 것은 생각하지 말게. 집에 돌아가게. 분이에게 돌아가게."), n("ch05_003b","정무생","예. 예, 서리 나리.")],
 "ch05_008": [n("ch05_008a","정무생","분아…… 아버지가…… 조금…… 늦겠다……",ops=[["wait",0.6]])],
 "ch05_011": [n("ch05_011a","강윤","우리가 가만히 있었다면……"), n("ch05_011b","손도익","그랬어도 죽었겠지. 명령이 내려왔으니까. …모르겠다. 정말 모르겠어.")],
 "ch05_012": [n("ch05_012a","강윤","별장 어른! 그 일은 제가 시작했습니다. 저도 같은 벌을……"),
   n("ch05_012b","한언석","자네는 군적을 맡은 서리일세. 지금 자네가 하는 일을 대신할 사람이 얼마나 있다고 생각하나."),
   n("ch05_012c","손도익","그만해. 도익이 말했다. 이번에는 네가 살아 있어라.",text2=True)],
 "ch10_001": [n("ch10_001a","이덕수의 딸","아저씨, 글씨 쓸 줄 알아요? 아버지가 자기 이름을 문 앞에 달아달래요. 우리 집이라고 알려주려고요."),
   n("ch10_001b","강윤","그래. 사람들이 알게 될 거다.")],
 "ch10_004": [n("ch10_004a","강윤","그렇다면 협박일 수도 있습니다."), n("ch10_004b","유서련","알고 있습니다. 하지만 아버지가 직접 쓰신 글씨인 것도 사실이에요.")],
 "ch10_011": [n("ch10_011a","강윤","다시 만날 수 있겠지?"), n("ch10_011b","손도익","살아 있으면."), n("ch10_011c","강윤","그럼 보겠지.")],
}

# Lines that change with what the player chose earlier.
AFTER_IF = {
 "ch03_018": [n("ch03_018b","손도익","네가 유예를 요구했다는 말이 돌더라. 별장 귀에도 들어갔을 거다.",d="ch03_008",i=0),
              n("ch03_018c","손도익","빈 수레를 찾던 군사가 그러더라. 수레는 있었다고. 다만 아무도 그걸 끌 소를 내놓지 않았다고.",d="ch03_008",i=1)],
 "ch05_011": [n("ch05_011c","손도익","네가 함께 나가자 했을 때, 나는 고맙다고 생각했다. 지금도 그렇다. 그래서 더 모르겠다.",d="ch04_015",i=0),
              n("ch05_011d","손도익","명령서를 요구한 건 옳았어. 옳아서 뭐가 달라졌는지는 모르겠지만.",d="ch04_015",i=1),
              n("ch05_011e","손도익","계획부터 세우자 한 건 나였지. 화살 한 발은 계획에 없었다.",d="ch04_015",i=2)],
 "ch05_012": [n("ch05_012d","서술","곤장을 맞은 어깨로 도익은 추격자의 시선을 돌리던 밤의 이야기를 하지 않았다.",d="ch05_004",i=2)],
 "ch06_014": [n("ch06_014a","손도익","이웃들이 나서 줄 줄은 몰랐다. 네 장부보다 사람들 입이 더 빠르더라.",d="ch06_013",i=1)],
 "ch07_008": [],
 "ch08_008": [n("ch08_008a","서술","서련은 군사들 앞으로 한 걸음 나서서 집주인의 딸로서 입회를 요구했다. 잠깐의 시간이 그렇게 벌렸다.",d="ch08_007",i=0),
              n("ch08_008b","서술","강윤은 이미 우물 뒤의 담장 높이를 눈으로 재 두었다. 어디로 달릴지는 알고 있었다.",d="ch08_007",i=2)],
 "ch09_006": [n("ch09_006a","서술","강윤이 기억으로 복원한 숫자 하나가 문서와 달랐다. 그는 맨 위에 적어 둔 문장을 다시 읽었다. 기억에 의한 복원, 원문 대조 필요.",memory=False),
              n("ch09_006b","서술","기억으로 복원한 숫자는 문서와 정확히 맞았다. 그래도 강윤은 맨 위의 문장을 지우지 않았다.",memory=True)],
 "ch10_002": [n("ch10_002a","장효립","담당 관리를 찾아가 따졌다는 서리가 자네로군. 말은 이미 위까지 올라왔소.",d="ch09_007",i=1)],
 "ch10_001b": [n("ch10_001c","서술","그날 증언해 주었던 이웃 하나가 말없이 못을 건네주었다.",d="ch06_013",i=1)],
 "ch10_010": [n("ch10_010a","서술","품속의 군적패는 아직 젖은 나무 냄새를 풍겼다. 평산까지 가져갈 수 있을지는 알 수 없었다.",d="ch01_006",i=2),
              n("ch10_010b","서술","박주언의 장 맨 아래에는 ‘평산에 어머니가 있다’는 말이 여백 그대로 남아 있었다.",d="ch01_006",i=1),
              n("ch10_010c","서술","박주언의 장에는 ‘손도익에게 들음’이라는 표시가 그대로 남아 있었다. 그 네 글자가 장부를 버티게 했다.",d="ch01_006",i=0),
              n("ch10_010d","서술","그 뒤로도 장은 이어졌다. 군적에 없는 이름이 열다섯을 넘어가고 있었다. 누렁이를 먹이던 아이부터 칼을 닦던 노병까지.",names_min=15)],
 "ch09_014": [],
}

VARIANTS = {
 "ch09_014": [{"d":"ch09_013","i":0,"text":"보고도 없이 필적부터 모은다지. 내 귀에는 다 들어오네. 자네가 조사하는 대상이 이제 자네 자신이 되었어. 오늘부터 이 일을 혼자 조사하지 말게."},
              {"d":"ch09_013","i":2,"text":"다른 서리들 이름까지 들추고 다닌다지. 자네가 조사하는 대상이 이제 자네 자신이 되었네. 오늘부터 이 일을 혼자 조사하지 말게."}],
 "ch10_004": [{"d":"ch07_009","i":1,"text":"아버지가 편지를 보내셨어요. 더 찾지 말라고. 강 서리님은 아버지의 무죄를 전제하지 않겠다고 하셨지요. 그 말이 이제야 무섭습니다. 진실 때문에 아버지가 죽는다면 어떤 선택을 해야 할까요?"}],
 "ch03_004": [],
}

TEXT = {  # Wording fixes where the old adaptation spoke in stage directions or doubled up.
 "ch05_008": "정무생은 쓰러진 자리에서 딸이 만든 작은 나무 얼굴을 꺼냈다. 집의 감나무, 아내 복녀의 목소리, 뛰어다니는 분이를 떠올렸다.",
 "ch05_011": "다시는 그러지 말자. 사람을 구한다는 생각으로 사람을 죽이는 짓. 밧줄을 풀었을 때는 정말 살 줄 알았다. 그런데 화살 한 발이면 끝이더라.",
 "ch03_012": "별장 어른, 소를 징발하지 않게 해주십시오. 주인이 죽었습니다. 남은 가족은 소가 없으면 농사를 지을 수 없습니다.",
 "ch03_018": "무슨 일이 있었느냐? …죽은 사람이 있느냐? 소의 주인이라고? 우리가 죽였느냐?",
 "ch10_001": "목수 이덕수의 딸이 집 앞에 서 있었다. 강윤은 나무판에 이덕수라는 세 글자를 새겨주었다. 아이는 이름을 손가락으로 더듬었다.",
 "ch10_004": "아버지가 편지를 보내셨어요. 더 찾지 말라고. 아버지를 살리고 싶어요. 그분이 잘못했다면 그 잘못까지 알고 싶지만, 진실 때문에 아버지가 죽는다면 어떤 선택을 해야 할까요?",
}
DROP = {"ch03_013", "ch03_014", "ch03_005x"}
OVERRIDE = {
 "ch03_012": {"approach":"한언석","who":"강윤"},
 "ch08_003": {"type":"encounter","title":"감나무를 타고 환기구로","text":"서련은 웃음을 참고 손을 내밀었다. 그들은 칼 대신 오래된 기억을 이용해 서재로 들어갔다.",
   "config":{"kind":"climb","start":700,"music":"tension","hint":"Space 뛰어오르기  ·  가지를 밟고 지붕까지","platforms":[{"x":930,"y":478,"w":130},{"x":1060,"y":400,"w":120,"slip":True},{"x":950,"y":322,"w":130},{"x":1120,"y":300,"w":240}],"vent":{"x":1200,"y":300},"goal":1200}},
 "ch03_010": {"config":{"kind":"escort","start":560,"goal":1090,"charge":"연화","music":"tension","hint":"연화는 달릴 수 없다  ·  걸어서 외양간 안쪽까지"}},
 "ch05_002": {"title":"도익이 막는 사이, 밧줄을 끊어라","config":{"kind":"rope","start":940,"goal":940,"music":"action","hint":"칼이 오면 구르기로 피한다"},
   "text":"밧줄이 끊어졌다. 도익이 창대로 칼을 막아내는 동안, 군영 쪽에서는 말발굽 소리가 가까워졌다."},
 "ch05_006": {"title":"개울을 따라 달려라","config":{"kind":"chase","start":200,"goal":2460,"music":"action","checkpoints":[860,1650],
   "hint":"Shift 달리기  ·  S 낮추기  ·  Q 구르기: 막아선 군사와 말발굽",
   "obstacles":[{"x":560,"type":"low"},{"x":800,"type":"guard","tint":"8a8f9c"},{"x":1040,"type":"low"},{"x":1420,"type":"low"},{"x":1640,"type":"guard","tint":"7c8290"},{"x":1980,"type":"low"},{"x":2240,"type":"guard","tint":"8a8f9c"}],
   "pursuers":[{"gap":440,"speed":232,"tint":"8a8f9c"},{"gap":560,"speed":226,"tint":"7c8290"}],"horses":[1180,2080]}},
 "ch06_003": {"title":"성문 앞의 싸움","config":{"kind":"battle","start":150,"goal":2200,"music":"action","checkpoints":[720,1240,1760],"covers":[520,1100,1640,2040],
   "waves":[{"x":760,"count":2,"say":"창이 온다! 방패를 들어라!"},{"x":1280,"count":3,"heavy":1,"flank":True,"say":"둘러싸인다! 도익에게서 떨어지지 마라!"},{"x":1800,"count":3,"boss":True,"say":"적장이다! 붉은 찌르기를 조심해라!"}],
   "hint":"E 막기: 찌르기 직전에  ·  Q 구르기: 붉은 찌르기  ·  S 낮추기: 화살  ·  Shift 달리기"}},
 "ch08_010": {"title":"담장을 넘어 달아나라","config":{"kind":"chase","start":300,"goal":2240,"music":"action","checkpoints":[1200],
   "hint":"Shift 달리기  ·  S 낮추기: 빨랫줄  ·  Q 구르기: 막아선 군사",
   "obstacles":[{"x":640,"type":"low"},{"x":900,"type":"guard","tint":"59595f"},{"x":1180,"type":"low"},{"x":1500,"type":"guard","tint":"59595f"},{"x":1720,"type":"low"},{"x":1980,"type":"guard","tint":"59595f"}],
   "pursuers":[{"gap":420,"speed":222,"tint":"59595f"},{"gap":540,"speed":216,"tint":"59595f"}]}},
 "ch04_015": {},
}
INSERT_BEFORE = {
 "ch04_013": [{"id":"ch04_012s","type":"encounter","title":"보초의 눈을 피해 창고 뒤로","text":"강윤은 창고 뒤 그늘에 몸을 붙였다. 먼저 와 있던 도익이 말없이 턱짓을 했다. 안에서 사람의 기척이 났다.",
   "scene_place":"구금소 창고 뒤","scene_period":"밤",
   "config":{"kind":"stealth","start":170,"goal":2240,"music":"tension","checkpoints":[1160],"hint":"S 낮추기: 상자 뒤에 숨는다  ·  Shift로 달리면 들린다",
     "covers":[470,820,1160,1500,1880],"guards":[{"a":560,"b":760,"speed":70},{"a":1240,"b":1460,"speed":64},{"a":1600,"b":1820,"speed":82}]}}],
 "ch06_018": [{"id":"ch06_017p","type":"puzzle","title":"지급 장부와 부대의 보고를 나란히",
   "text":"장부에만 있는 곡식이 있었다. 그러나 이 차이만으로 누가 무엇을 했는지는 말할 수 없었다. 강윤은 날짜와 부대를 함께 옮겨 적었다.",
   "config":{"kind":"crosscheck","intro":"같은 날, 같은 부대를 말하는 문서끼리 맞춰 본다.","left_title":"지급 장부","right_title":"부대의 보고",
     "left":[{"key":"a","text":"초닷새 · 좌군 · 백 석 지급","found":"백 석을 지급했다는데 받은 것은 마흔 석이다."},{"key":"b","text":"초여드레 · 우군 · 칠십 석 지급","found":"칠십 석을 지급했다는데 받았다는 기록이 없다."}],
     "right":[{"key":"b","text":"초여드레 · 우군 · 수령 없음"},{"key":"x","text":"초엿새 · 좌군 · 쉰 석 수령"},{"key":"a","text":"초닷새 · 좌군 · 마흔 석 수령"}]}}],
 "ch08_007": [],
 "ch08_008": [{"id":"ch08_007p","type":"puzzle","title":"밀랍에 싸인 장부","text":"",
   "config":{"kind":"memory_see","intro":"곧 빼앗길지도 모른다. 숫자를 눈에 담아 둔다.","seconds":6,"bonus":{"d":"ch08_007","i":1,"seconds":12},"rows":[["팔백","삼백이십"],["천이백","오백"],["육백","무"]]}}],
 "ch08_013": [{"id":"ch08_012p","type":"puzzle","title":"기억으로 복원한다","text":"",
   "config":{"kind":"memory_recall","intro":"장부는 빼앗겼다. 본 대로 적는다. 틀린 기억도 틀린 채로 장부에 남는다.",
     "rows":[["팔백","삼백이십",["이백칠십","삼백이십","오백"]],["천이백","오백",["오백","육백","사백"]],["육백","무",["이백","삼백","무"]]]}}],
 "ch09_007": [{"id":"ch09_006p","type":"puzzle","title":"출고와 인수를 대조한다",
   "text":"반복되는 차이였다. 다만 이 문서들은 누가 그랬는지 말해 주지 않는다. 강윤은 확인된 차이와 추정을 따로 적었다.",
   "config":{"kind":"crosscheck","intro":"창고의 출고 기록과 인수 기록을 날짜별로 맞춘다. 사이를 설명하는 이송 서류가 있는지도 본다.","left_title":"창고 출고 기록","right_title":"운송 · 인수 기록",
     "left":[{"key":"a","text":"그믐 · 서창 · 팔백 석 출고","found":"팔백 석이 나갔는데 삼백이십 석이 도착했다. 손실을 설명하는 서류는 없다."},{"key":"b","text":"초사흘 · 동창 · 천이백 석 출고","found":"천이백 석이 나갔는데 오백 석이 도착했다. 우물의 장부와 같은 숫자다."},{"key":"c","text":"초아흐레 · 남창 · 육백 석 출고","found":"육백 석 곁에 인수 기록이 없다. ‘무’라고 적혀 있던 줄이다."}],
     "right":[{"key":"c","text":"초아흐레 · 남창 · 인수 기록 없음"},{"key":"x","text":"그믐 · 북창 · 사백 석 인수"},{"key":"a","text":"그믐 · 서창 · 삼백이십 석 인수"},{"key":"b","text":"초사흘 · 동창 · 오백 석 인수"}]}}],
}
FRAGMENTS = {
 "ch01_010":[("박주언. 열아홉. 평산 출신.","seen"),("목에 줄 자국이 있었다.","heard"),("죽기 전날, 적군에게도 어머니가 있는지 물었다.","heard"),("탈영 여부와 사망 경위.","unknown")],
 "ch02_015":[("병자 둘이 살아 있는데도 배급 인원에서 빠졌다.","seen"),("정무생은 자기 물과 떡을 칠복에게 나누어 주었다.","seen"),("고향 상주에 아내 복녀와 딸 분이가 기다린다.","heard"),("회군이 충성인지 반역인지.","unknown")],
 "ch03_017":[("군사가 오탁을 밀쳤고, 머리가 외양간 옆 돌에 부딪혔다.","seen"),("오탁은 마지막으로 누렁이의 이름을 부르려 했다.","seen"),("아들이 죽고 며느리와 손녀 연화만 남았다.","heard"),("군사가 죽일 뜻으로 밀었는지.","unknown")],
 "ch04_012":[("명부에 열두 이름. 정무생의 이름 옆에 붉은 점.","seen"),("서원길은 정무생이 왕명 거역을 역적의 길이라 했다고 진술했다.","heard"),("정무생이 선동하거나 무기를 든 것을 본 사람은 없다고 동료들이 말했다.","heard"),("명부를 누가 만들었는지.","unknown")],
 "ch05_015":[("정무생은 두 손이 묶인 채 무릎을 꿇고 있었다.","seen"),("숲의 진흙에 짚신 한 짝과 나무 조각이 남아 있었다.","seen"),("등에 화살이 박혀 있었다고 도익이 말했다.","heard"),("누가 처결을 명령했는지.","unknown")],
 "ch06_016":[("김칠복은 살았으나 왼팔을 잃었다.","seen"),("이름 모를 군사는 마지막으로 어머니를 불렀다고 한다.","heard"),("목수 이덕수는 풀려났다.","seen"),("지급했다는 곡식이 어디로 갔는지.","unknown")],
 "ch07_012":[("유가에 봉인이 붙었다는 보고가 있다.","seen"),("유정현은 군량과 병장기를 맡았다고 진술했다.","heard"),("유정현은 수량의 불일치를 이야기한 적이 있다고 딸이 말했다.","heard"),("그 자신에게 어느 만큼 책임이 있는지.","unknown")],
 "ch08_015":[("우물 두레박 아래 밀랍에 싼 장부가 있었다.","seen"),("숫자 곁에 붉은 숫자가 병기되어 있었다.","seen"),("유정현은 《삼국사기》를 자주 읽었다고 서련이 말했다.","heard"),("붉은 숫자의 뜻.","unknown")],
 "ch09_016":[("인수 명단 맨 아래에 내 이름이 있고, 내 필체가 아니다.","seen"),("근무 일지상 그날 나는 위화도에 있었다.","seen"),("위화도에서도 배급을 못 받은 군사가 있었다고 담당자가 말했다.","heard"),("누가 내 이름을 썼는지.","unknown")],
 "ch10_016":[("나는 그날 개경 창고에 가지 않았다.","seen"),("《삼국사기》 곁에 붉은 주석이 있었다.","seen"),("유정현이 더 찾지 말라는 편지를 보냈다고 서련이 말했다.","heard"),("이름과 곡식을 함께 적은 자가 누구인지.","unknown")],
}
# Extra stage: who stands where. Unlisted speakers are placed automatically.
ACTORS = {
 (2,"덕암리"):[{"id":"오탁","kind":"otak","x":755,"face":1},{"id":"누렁이","kind":"cow","x":985,"face":-1},{"id":"연화","kind":"yeonhwa","x":1150,"face":-1},
   {"id":"군사","kind":"guard","x":1360,"tint":"b0a898"},{"id":"며느리","kind":"seo","x":1240,"tint":"b8a890","hidden":True},{"id":"한언석","kind":"han","x":2150}],
 (2,"행군 중 임시 구금소"):[{"id":"한언석","kind":"han","x":760,"face":-1},{"id":"정무생","kind":"jeong","x":520,"face":1},{"id":"군사","kind":"guard","x":420,"face":1,"tint":"b0a898"}],
 (1,"병자 군막"):[{"id":"칠복","kind":"jeong","x":760,"pose":"lying","tint":"bcae9c"},{"id":"병자1","kind":"otak","x":1040,"pose":"lying","tint":"a89c8c"},{"id":"병자2","kind":"guard","x":1240,"pose":"lying","tint":"988c80"},{"id":"정무생","kind":"jeong","x":640,"face":-1}],
 (1,"한언석의 군막"):[{"id":"한언석","kind":"han","x":760,"face":-1}],
 (4,"개울 건너 숲"):[{"id":"정무생","kind":"jeong","x":990,"face":-1},{"id":"손도익","kind":"doik","x":880,"face":1},{"id":"군사","kind":"guard","x":1100,"tint":"8a8f9c"},{"id":"군사2","kind":"guard","x":1170,"tint":"7c8290"}],
 (4,"숲의 끝"):[{"id":"정무생","kind":"jeong","x":640,"pose":"dead"}],
 (5,"개경 성문 밖"):[{"id":"손도익","kind":"doik","x":560,"face":-1},{"id":"쓰러진1","kind":"guard","x":1040,"pose":"dead","tint":"8a8078"},{"id":"쓰러진2","kind":"guard","x":1420,"pose":"dead","side":-1,"tint":"7c746c"},{"id":"쓰러진3","kind":"guard","x":1880,"pose":"dead","tint":"8a8078"}],
 (5,"성 밖 암자 · 의약소"):[{"id":"유서련","kind":"seo","x":1010,"face":-1},{"id":"김칠복","kind":"jeong","x":400,"pose":"lying","tint":"c4bca8"},{"id":"부상병","kind":"guard","x":1500,"pose":"lying","tint":"a09888"},{"id":"손도익","kind":"doik","x":1320,"face":-1}],
 (5,"개경 민가 골목"):[{"id":"군관","kind":"guard","x":980,"tint":"e0c8a0","face":-1},{"id":"이덕수","kind":"otak","x":1100,"tint":"c8c0b0","face":-1},{"id":"손도익","kind":"doik","x":1320,"face":-1}],
 (6,"개경 구금소"):[],
 (6,"유정현의 집 밖"):[{"id":"검은 옷","kind":"yu","x":560,"tint":"3c3c44","face":1},{"id":"군사","kind":"guard","x":760,"tint":"59595f","face":-1}],
 (7,"개경 구금소"):[{"id":"유정현","kind":"yu","x":720,"face":-1,"tint":"bbb3a4"},{"id":"군사","kind":"guard","x":520,"tint":"8c8c8c","face":1}],
 (7,"유정현의 집"):[{"id":"유서련","kind":"seo","x":560,"face":1}],
 (8,"강윤의 군막"):[{"id":"한언석","kind":"han","x":640,"face":1},{"id":"유서련","kind":"seo","x":1040,"face":-1}],
 (9,"개경 구금소"):[{"id":"장효립","kind":"han","x":520,"tint":"7c7c8c","face":1},{"id":"유정현","kind":"yu","x":760,"tint":"bbb3a4","face":-1}],
}
OPS = {
 "ch06_003":[["hide","손도익"]],
 "ch06_004":[["show","손도익",2100],["hero_x",2020],["sfx","arrow",-4],["wait",0.3],["sfx","arrow_hit",-4]],
 "ch03_010":[["hide","군사"]],
 "ch03_011":[["show","연화",1090]],
 "ch08_003":[["hide","유서련"]],
 "ch08_004":[["show","유서련",1000]],
 "ch08_010":[["hide","유서련"]],
 "ch01_002":[["hero","interact",0.4]],
 "ch03_009":[["show","며느리"],["move","군사",830,1.6,True],["sfx","hit",-4],["shake",7],["fall","오탁",1],["wait",0.4]],
 "ch03_015":[["move","누렁이",2300,6.0],["wait",0.5]],
  "ch04_013":[["sfx","thud",-6]],
 "ch04_016":[["hero","fear",1.2]],
 "ch05_005":[["hide","정무생"],["hide","손도익"],["hide","군사"],["hide","군사2"]],
 "ch05_007":[["sfx","arrow",-2],["wait",0.5],["sfx","arrow_hit",-2],["shake",3]],
 
 "ch07_013":[["sfx","thud",-8]],
 "ch08_008":[["sfx","alert",-8]],
 "ch10_018":[["music","ending"],["hero","write",6.0]],
 "ch10_017":[["hero","write",4.0]],
}
MUSIC_CHANGE = {"ch05_007":"sorrow","ch03_009":"tension","ch06_005":"sorrow"}

def E(place, title, kind, tint, name, note, lines, pose=None):
    return {"place":place,"title":title,"kind":kind,"tint":tint,"name":name,"note":note,"lines":[{"who":w,"text":t} for w,t in lines],"pose":pose}
EXTRAS = {
 0:[E("위화도 군영","말을 돌보는 소년","yeonhwa","c8d0c0","석개","열셋. 말먹이를 나르는 아이. 말이 죽으면 자기도 쓸모없어진다고 했다.",[("소년","석개라고 합니다. 군적에는 없어요. 말먹이 나르는 아이는 군사가 아니라던데요."),("강윤","그럼 말이 먹는 양만 장부에 오르겠구나."),("소년","네. 말은 적히는데 저는 안 적혀요. 이상하죠?")]),
    E("위화도 군영","칼을 닦는 노병","guard","a8a8a0","마천길","쉰둘. 세 번째 원정. 이번엔 돌아갈 집이 있는지부터 궁금하다고 했다.",[("노병","마천길이오. 원정이 벌써 세 번째라. 집 떠날 때 아이가 걸음마를 했는데, 이제는 그놈 아이가 걸음마를 할 거요."),("노병","서리 양반, 내 이름 옆엔 뭐라고 적혀 있소? 아직 산 사람이라고 돼 있소?")]),
    E("위화도 군영","젖은 곡식을 말리는 취사병","guard","d0c0a0","곽돌","취사병. 곰팡이 핀 쌀을 골라내며, 먹는 사람에겐 말하지 말라고 했다.",[("취사병","곽돌입니다. 곰팡이 핀 쌀은 골라내는데, 골라낸 걸 버리지는 못합니다. 내일 또 섞여 들어가겠지요."),("취사병","장부엔 그냥 쌀이라고 적으십시오. 곰팡이는 숫자가 안 되니까.")])],
 1:[E("위화도 강변","강을 내려다보는 군사","guard","b8b8a8","우덕","강원 사람. 헤엄을 못 친다. 오늘이 진군이 아니기를 빌고 있었다.",[("군사","우덕이라 합니다. 저는 헤엄을 못 칩니다. 산골이라. 이 얘길 누구한테 해야 합니까, 나리?"),("강윤","내게 하게. 적어는 두겠네."),("군사","적어 두면 물이 얕아집니까?")]),
    E("병자 군막","기침하는 사내","otak","a8a090","문보","병자 군막의 맨 끝자리. 강윤에게 이름을 대고서야 자기 나이를 기억해 냈다.",[("병자","문보…… 문보올시다. 나이는…… 이런, 나이가 몇이더라."),("강윤","천천히 말하게."),("병자","마흔…… 넷. 그래, 마흔넷이오. 이름을 물어 주는 사람이 오래 없어서.")]),
    E("위화도 강변","빈 자루를 접는 군사","guard","c0b098","한막동","군량 수레꾼. 자루를 접어 두면 다음에 찰 것 같아서 그런다고 했다.",[("군사","한막동이오. 빈 자루는 접어 둡니다. 다음엔 찰 것 같잖소."),("군사","이게 군량 장부에 뭐라고 적히는지 압니까? 빈 자루 몇 개라고 적히지. 그럼 내가 접은 건 뭐요?")])],
 2:[E("덕암리","곡식 자루가 사라진 마루의 아이","yeonhwa","d8c8b8","순덕","아홉 살. 첫 집의 아이. 자루가 놓였던 자리를 손바닥으로 쓸고 있었다.",[("아이","순덕이에요. 여기 자루가 있었어요. 여기 이만큼."),("강윤","…그래. 적어 두마."),("아이","적으면 돌아와요?")]),
    E("덕암리","절을 멈추지 않는 노파","otak","d0c4b8","개똥어멈","덕암리 노파. 진짜 이름은 자기도 오래 안 불려 봐서 잊었다고 했다.",[("노파","이름 말이오? 개똥이 어멈이라 하오. 개똥이는 죽었는데 나는 아직 개똥이 어멈이오."),("강윤","본래 이름은 무엇입니까?"),("노파","그런 걸 묻는 사람은 처음이오. …잊어버렸소.")]),
    E("덕암리","수레를 고치는 군사","guard","b0a898","권삼","징발을 맡은 군사 중 하나. 자기 고향에도 소가 있다고 했다.",[("군사","권삼이오. 내 고향에도 소가 있소. 지금쯤 누가 끌고 갔겠지."),("군사","내가 나쁜 놈이라 생각하시오? 그럼 적으시오. 다만 내일 수레 안 움직이면 그것도 적으시오.")])],
 3:[E("남쪽 개울가 구금소","명부에 오른 젊은 군사","jeong","c0b8a8","배춘","명부의 열두 이름 가운데 하나. 왜 올랐는지 모른다고 했다.",[("군사","배춘입니다. 제 이름이 명부에 있다는 게 정말입니까? 저는 아무 말도 안 했습니다."),("강윤","아무 말도 하지 않았다는 것까지 적겠네."),("군사","그게 오히려 죄가 되면요?")],"lying"),
    E("남쪽 개울가 구금소","횃불을 지키는 보초","guard","b8c0c8","노을손","보초. 이름이 곱다는 말을 듣기 싫어했다. 정무생에게 몰래 물을 주었다.",[("보초","노을손이오. 웃지 마시오. 어머니가 저녁에 낳았다고."),("보초","…안에 있는 사람들, 물은 주고 있소. 이건 적지 마시오. 아니, 적으시오. 어찌 되든.")]),
    E("남쪽 개울가 구금소","개울에서 빨래하는 군사","guard","a8a898","장수복","처결 명부를 나른 전령의 동료. 전령이 그날 밥을 못 먹었다고 전했다.",[("군사","장수복입니다. 명부 가져온 놈이 제 동무요. 그날 밥을 못 먹더군요."),("군사","그놈 이름은 묻지 마십시오. 대신 제 이름을 적으시오. 그놈이 밥을 못 먹었다는 것도.")])],
 4:[E("개울 건너 숲","개울가의 탈영병","jeong","a0a098","남쪽을 물은 사내","개울가의 사내. 이름은 끝내 대지 않고 남쪽이 어느 쪽이냐고만 물었다.",[("사내","서리요? 그럼 나를 못 본 겁니다."),("강윤","이름만 말하게. 적지는 않겠네."),("사내","그건 또 무슨 소용이오. …남쪽이 어느 쪽이오?")]),
    E("군영 바깥","무덤가의 군사","guard","a8a8a0","엄길보","무덤을 파는 일을 맡았다. 판 자리를 세어 둔다. 숫자가 장부와 다르다고 했다.",[("군사","엄길보요. 내가 판 자리가 장부보다 일곱 많소."),("강윤","일곱은 어디 있습니까?"),("군사","여기 있지. 장부에만 없소.")]),
    E("군영 바깥","곤장 맞은 자리를 씻기는 군사","guard","c0b8a0","정돌이","도익의 등을 씻겨 주던 군사. 도익이 신음 한 번 내지 않았다고 전했다.",[("군사","정돌이요. 도익 형님 등은 내가 씻겼소. 한 번도 소리를 안 냅디다."),("군사","그런데 밤에 자면서 누구 이름을 부르더군. 분이라고.")])],
 5:[E("성 밖 암자 · 의약소","팔을 싸매는 늙은 승려","yu","a8987c","혜월","암자의 승려. 다친 사람에게 어느 편인지 묻지 않는다고 했다.",[("승려","혜월이라 하오. 어느 편이냐고요? 피가 다 같은 색이라 구별을 못 하겠소."),("승려","장부에 적으신다면 약이 모자란다고도 적어 주시오. 거기엔 왜 숫자가 없소?")]),
    E("개경 성문 밖","시신을 뒤집는 소년","yeonhwa","a8a8a0","돌이","성문 밖의 소년. 신발을 벗겨 판다. 아버지를 찾는 중이기도 했다.",[("소년","돌이요. 신발을 벗겨요. 팔려고요. …아버지도 찾고요."),("강윤","아버지 이름이 무엇이냐?"),("소년","그건 왜요? 아버지도 신발이 있어요.")]),
    E("개경 민가 골목","대문을 지키는 아낙","seo","c0a890","곱단","목수 이덕수의 이웃. 그날 나서서 말해 준 사람이 자기라고 했다.",[("아낙","곱단이오. 나는 무서워서 문을 잠갔소. 그런데 저 집 아이 우는 소리는 문을 넘어오더군."),("아낙","내 이름을 적겠다고? 그럼 ‘문을 열었음’이라고 적어 주시오. 잠근 건 빼고.")])],
 6:[E("성 밖 암자 · 의약소","약탕기를 지키는 처녀","seo","b8c8b0","복순","의약소에서 일한다. 서련이 무엇을 숨기고 웃는지 안다고 했다.",[("처녀","복순이에요. 서련 아씨는 웃을 때 왼손을 감춰요. 손이 떨려서요."),("처녀","이건 아씨한테 말하지 마세요. 장부에는…… 적으셔도 돼요.")]),
    E("개경 포로 조사소","문서를 나르는 늙은 서리","yu","a8a8a0","황서방","옛 조정의 서리. 이긴 쪽의 양식에 맞춰 같은 글을 다시 적고 있었다.",[("서리","황서방이라 하게. 어제 쓴 글을 오늘 또 쓰네. ‘역적’ 자리에 ‘충신’을 넣고 ‘충신’ 자리에 ‘역적’을 넣지."),("서리","젊은이, 글씨는 얌전히 쓰게. 다음 사람이 고치기 쉽게.")]),
    E("성 밖 암자 · 의약소","문밖을 살피는 아이","yeonhwa","c8b8c8","막내","유씨 집안 찬모의 아이. 검은 옷의 사내를 보았다고 했다.",[("아이","막내예요. 검은 옷 입은 아저씨가 또 왔어요. 아씨 어디 가는지 물어봤어요."),("강윤","뭐라고 대답했느냐?"),("아이","몰라요 했어요. 진짜 몰라서요.")])],
 7:[E("유정현의 집","담 너머에서 지켜보는 찬모","seo","b0a090","봉선","유씨 집안의 찬모. 봉인이 붙은 뒤에도 감나무에 물을 주러 온다.",[("찬모","봉선이라 하오. 대감 어른이 죄인이든 뭐든, 감나무가 무슨 죄요."),("찬모","그 집 책들, 태운 게 아니라 실어 갔소. 내가 봤소. 아니, 그렇게 본 것 같소.")]),
    E("도익의 군막","군막 밖의 파수","guard","a8b0b8","강쇠","도익이 믿는 파수. 오늘 밤 아무도 못 봤다고 미리 말해 두었다.",[("파수","강쇠요. 오늘 밤 아무도 못 봤소. 지금 말해 두는 거요."),("강윤","그것도 적을까?"),("파수","강쇠가 못 봤다고 적으시오. 그건 사실이 될 테니.")]),
    E("유정현의 집","봉인을 지키는 졸린 군사","guard","b0a898","팔룡","봉인을 지키는 군사. 왜 지키는지는 듣지 못했다.",[("군사","팔룡이오. 뭘 지키는지 모르겠소. 저 종이요? 저 문이요?"),("군사","들어가시려거든 제가 졸 때 가시오. 저는 자주 졸거든.")])],
 8:[E("군량 임시 관청","서명을 베끼다 들킨 젊은 서리","jeong","c8c0b0","권필","젊은 서리. 상관의 서명을 대신 쓰는 일이 일상이라고 털어놓았다.",[("서리","권필입니다. 어른들 서명은 대개 제가 합니다. 다들 바쁘시니까요."),("강윤","내 이름도 써 보았나?"),("서리","……써 본 적은 없습니다. 그런데 써 달라면 쓸 수 있습니다. 그게 무섭지요.")]),
    E("군량 임시 관청","곡식 자루를 세는 짐꾼","otak","c0b8a8","오복","창고 짐꾼. 자루를 세는 법은 모르지만 무게는 어깨가 기억한다고 했다.",[("짐꾼","오복이오. 글은 모르오. 근데 그날 어깨가 가벼웠던 건 아오."),("짐꾼","팔백 석을 졌다고? 내 어깨는 그 절반도 안 졌다 그러는데.")]),
    E("강윤의 군막","위화도에서 온 군사","guard","b8b8a8","현만","위화도에서 함께 있었던 군사. 그날 강윤을 봤다고 증언해 주겠다 했다.",[("군사","현만이오. 그날 서리 나리가 병자 군막에 떡 들고 오는 걸 봤소."),("군사","나는 글을 모르니 나리가 대신 적으시오. 내가 본 대로.")])],
 9:[{"place":"개경","title":"길을 지나는 문신","kind":"yu","tint":"c8c8d8","name":None,"note":"","lines":[{"who":"서술","text":"낡은 관복의 문신이 걸음을 멈추고 강윤의 장부를 내려다보았다. 지나가던 서리들이 고개를 숙이며 포은 대감이라 불렀다."},{"who":"정몽주","text":"서리인가. 어제 쓴 글을 오늘 고치는 세상일세. 그래도 쓰게. 고친 자국까지 함께 남도록."},{"who":"서술","text":"정몽주. 강윤은 그 이름을 공식 장부 어디에도 옮기지 않았다. 다만 들은 말이라고 작게 적었다."}],"pose":None},
    {"place":"개경","title":"문서를 든 사대부","kind":"han","tint":"b8c0b0","name":None,"note":"","lines":[{"who":"서술","text":"이성계의 막료로 드나든다는 사대부가 군량 문서 한 묶음을 옆구리에 끼고 있었다."},{"who":"정도전","text":"군적을 맡았다지. 글은 칼보다 오래 가네. 다만 이긴 쪽의 글이 조금 더 오래 가지. 자네는 어느 쪽 글을 쓰나?"},{"who":"강윤","text":"본 대로 쓰려 합니다."},{"who":"정도전","text":"그것이 제일 위험한 쪽일세."}],"pose":None},
    E("개경","폐허에서 못을 줍는 노인","otak","b8b0a0","갑수","불탄 집터에서 못을 줍는다. 이 못으로 다시 지을 집의 수를 세고 있다.",[("노인","갑수요. 못이 멀쩡하면 집이 또 서는 거요. 왕이 바뀌어도 못은 못이오."),("노인","장부 하시오? 못 몇 개도 적으시오. 그게 나라 아니오?")]),
    E("의약소","한 팔로 약초를 찧는 군사","jeong","c8c0b0","김칠복","스물하나. 왼팔을 잃은 뒤에도 살아 있다. 나무 얼굴 이야기를 해 달라고 했다.",[("칠복","정무생 형님이 제 입에 떡을 넣어 줬다지요. 저는 기억이 안 납니다."),("강윤","물에 적셔서 조금씩 넣어 주었네."),("칠복","…그거 적어 주십시오. 김칠복이 그 떡을 먹고 살았다고.")]),
    E("개경","길을 묻는 아낙","seo","a89888","복녀","상주에서 왔다는 아낙. 군영에서 소식이 끊긴 남편을 찾아 개경까지 왔다.",[("아낙","상주에서 왔습니다. 정무생이라고, 혹시 군적에서 보셨습니까? 제 남편인데요."),("서술","강윤은 한동안 말을 하지 못했다. 공식 장부의 문장이 먼저 떠올랐다. 군령을 위반하여 도주하던 중 사망."),("강윤","…앉으십시오. 제가 아는 것을 말씀드리겠습니다. 본 것과 들은 것을 나누어서요.")])],
}

def period_of(s, place):
    return MOVE.get(s["id"], (None, s.get("period")))[1]

out = {"title": src["title"], "revision": "1.0.0", "adaptation": src.get("adaptation"), "chapters": []}
for ci, chap in enumerate(src["chapters"]):
    steps = []
    for s in chap["steps"]:
        if s["id"] in DROP:
            continue
        for extra in INSERT_BEFORE.get(s["id"], []):
            steps.append(copy.deepcopy(extra))
        s = copy.deepcopy(s)
        s.update(OVERRIDE.get(s["id"], {}))
        if s["id"] in TEXT:
            s["text"] = TEXT[s["id"]]
        if s["id"] in VARIANTS and VARIANTS[s["id"]]:
            s["variants"] = VARIANTS[s["id"]]
        steps.append(s)
        for extra in AFTER.get(s["id"], []):
            steps.append(copy.deepcopy(extra))
            # a follow-up line may itself be followed by conditional ones
            for cond in AFTER_IF.get(extra["id"], []):
                steps.append(copy.deepcopy(cond))
        for extra in AFTER_IF.get(s["id"], []):
            steps.append(copy.deepcopy(extra))
    # locations
    last_place, last_period = None, None
    for s in steps:
        if s["id"] in MOVE:
            s["place"], s["period"] = MOVE[s["id"]]
        elif "scene_place" in s:
            s["place"], s["period"] = s.pop("scene_place"), s.pop("scene_period")
        elif "place" not in s or s["id"][5:7] not in ("",) and s["type"] == "narrate" and "region" not in s:
            s["place"], s["period"] = last_place, last_period
        last_place, last_period = s["place"], s["period"]
        # Dialogue "continuous" lines follow whoever is on stage.
    # normalise speech
    for s in steps:
        s.pop("continuous", None); s.pop("portrait", None); s.pop("mood", None); s.pop("observer", None); s.pop("region", None); s.pop("text2", None)
        if s.get("voice") == "thought" and "강윤" in s.get("text", ""):
            s["who"] = "서술"; s.pop("voice"); s["type"] = "narrate"
        if s["type"] == "talk" and s.get("who") in ("강윤", "서술") and not s.get("approach"):
            s["type"] = "narrate"
        if s["id"] in ("ch02_013", "ch03_003", "ch06_006", "ch08_014", "ch03_016"):
            s["who"] = "서술"
    for s in steps:
        if s["id"] == "ch05_012c":
            s["text"] = "그만해. …이번에는 네가 살아 있어라."
        for k in ("d","i","memory","names_min"):
            if k in s:
                s.setdefault("cond", {})[k] = s.pop(k)
    # scenes
    scenes = {}
    grouped = []
    i = 0
    while i < len(steps):
        s = steps[i]
        key = f"{s['place']}|{s['period']}"
        s["scene"] = key
        if key not in scenes:
            region, width, start, music = PLACES[s["place"]]
            scenes[key] = {"place": s["place"], "period": s["period"], "region": region, "width": width, "start": start, "music": music,
                           "actors": copy.deepcopy(ACTORS.get((ci, s["place"]), [])), "extras": []}
            if s["place"] in OBSERVER:
                scenes[key]["observer"] = True; scenes[key]["focus"] = 640
            if s["place"] == "개경 구금소":
                pass
        i += 1
    # free-order investigation groups
    gid = 0
    for i in range(len(steps) - 1):
        a, b = steps[i], steps[i + 1]
        if a["type"] == "investigate" and b["type"] == "investigate" and a["scene"] == b["scene"]:
            if "group" not in a:
                gid += 1; a["group"] = gid
            b["group"] = a["group"]
    # layout
    cursors = {}
    partner = {}
    for s in steps:
        cfg = scenes[s["scene"]]
        key = s["scene"]
        gap = 300 if cfg["width"] > 1700 else 210
        cursor = cursors.get(key, cfg["start"] + 260)
        have = {a.get("id"): a for a in cfg["actors"]}
        who = s.get("approach", s.get("who"))
        if s["type"] == "investigate":
            s["x"] = min(cursor, cfg["width"] - 120); cursor += gap; partner[key] = None
        elif s["type"] == "talk":
            if who not in have and who in KINDS:
                k, tint = KINDS[who]
                actor = {"id": who, "kind": k, "x": min(cursor, cfg["width"] - 120), "face": -1}
                if tint: actor["tint"] = tint
                cfg["actors"].append(actor); have[who] = actor
                cursor += gap
            s["walk"] = partner.get(key) != who
            partner[key] = who
            s["x"] = have[who]["x"] if who in have else min(cursor, cfg["width"] - 120)
        elif s["type"] == "narrate" and s.get("who") in KINDS and s["who"] not in have and s["who"] not in ("강윤",):
            k, tint = KINDS[s["who"]]
            actor = {"id": s["who"], "kind": k, "x": min(max(cursor - 80, 320), cfg["width"] - 120), "face": -1}
            if tint: actor["tint"] = tint
            cfg["actors"].append(actor)
        elif s["type"] in ("encounter", "choice", "record", "puzzle", "cutscene"):
            partner[key] = None
        if s["type"] != "talk":
            s.pop("walk", None)
        if s["id"] in OPS:
            s["ops"] = OPS[s["id"]] + s.get("ops", [])
        if s["id"] in MUSIC_CHANGE:
            s.setdefault("ops", []).insert(0, ["music", MUSIC_CHANGE[s["id"]]])
        if s["id"] in FRAGMENTS:
            s["fragments"] = [{"t": t, "s": k} for t, k in FRAGMENTS[s["id"]]]
        cursors[key] = cursor
        if s.get("cond"):
            s.update(s.pop("cond"))
    # side content sits between the required stops
    for e in EXTRAS.get(ci, []):
        candidates = [k for k in scenes if scenes[k]["place"] == e["place"]]
        if not candidates:
            raise SystemExit(f"no scene {e['place']} in chapter {ci+1}")
        cfg = scenes[candidates[-1] if False else candidates[0]]
        taken = [float(a["x"]) for a in cfg["actors"]] + [float(s["x"]) for s in steps if s["scene"] in candidates and s["type"] == "investigate"] + [float(x["x"]) for x in cfg["extras"]]
        x = None
        probe = cfg["start"] + 170.0
        while probe < cfg["width"] - 100:
            if all(abs(probe - t) >= 150 for t in taken):
                x = probe; break
            probe += 40.0
        if x is None:
            cfg["width"] += 260; x = cfg["width"] - 200.0
        sid = f"ch{ci+1:02d}_x{len(cfg['extras'])}_{abs(hash(e['title'])) % 1 if False else e['name'][:2]}"
        actor = {"id": sid, "kind": e["kind"], "x": x, "face": -1, "tint": e["tint"]}
        if e.get("pose"): actor["pose"] = e["pose"]
        cfg["actors"].append(actor)
        cfg["extras"].append({"id": sid, "id_actor": sid, "x": x, "title": e["title"], "name": e["name"], "note": e["note"], "lines": e["lines"]})
    # expand interiors that overflow
    for key, cfg in scenes.items():
        needed = max(cursors.get(key, 0), max([float(a["x"]) for a in cfg["actors"]] or [0]) + 120)
        if cfg["region"] in ("archive", "tent_in", "detention", "capital", "infirmary") and needed > cfg["width"]:
            cfg["width"] = int(needed + 120)
    c = {k: chap[k] for k in ("title", "subtitle", "foot", "archive", "historical_note") if k in chap}
    c["scenes"] = scenes
    c["steps"] = steps
    out["chapters"].append(c)

with open(os.path.join(ROOT, "data/campaign.json"), "w", encoding="utf-8") as f:
    json.dump(out, f, ensure_ascii=False, indent=0)
total = sum(len(c["steps"]) for c in out["chapters"])
print("steps", total, "names", sum(len(s["extras"]) for c in out["chapters"] for s in c["scenes"].values()))
for ci, c in enumerate(out["chapters"]):
    print(ci + 1, c["title"], len(c["steps"]), {k.split("|")[0]: v["width"] for k, v in c["scenes"].items()})
