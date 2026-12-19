#!/usr/bin/env python3
"""Builds data/campaign.json from the novel in story/source, following each chapter's PLAN.
Gameplay beats, side characters and conditional lines come from build_campaign.py's tables.
Run: python3 tools/build_full_script.py [--check]"""
import copy, json, os, re, sys
HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.join(HERE, "..")
os.chdir(ROOT)
exec(open(os.path.join(HERE, "build_campaign.py"), encoding="utf-8").read().split("def period_of")[0].replace('os.path.dirname(__file__)', repr(HERE)))
exec(open(os.path.join(HERE, "extra_content.py"), encoding="utf-8").read())
for table in (CLUES, DEDUCE, ACTIONS):
    for sid, entry in table.items():
        OLD_EXTRA = table
INFIRMARY = "절 안의 의약소"
PLACES[INFIRMARY] = PLACES.pop("성 밖 암자 · 의약소")
PLACES.update({"남하하는 길": ("river", 1600, 170, "sorrow"), "남하하는 군영": ("camp", 2000, 170, "tension"), "강윤의 군막": ("tent_in", 1280, 170, "ledger"),
               "한언석의 군막": ("tent_in", 1280, 200, "tension"), "도익의 군막": ("tent_in", 1280, 170, "ledger"),
               "조사소 뒷마당": ("detention", 2200, 170, "tension"), "개경 구금소": ("prison", 1280, 640, "tension"), "개경 포로 조사소": ("prison", 1540, 170, "tension"),
               "도통사의 군막 앞": ("camp", 1400, 170, "tension"), "화원 앞": ("capital", 1400, 170, "sorrow")})
for ex in EXTRAS.values():
    for e in ex:
        if e["place"] == "성 밖 암자 · 의약소": e["place"] = INFIRMARY
        if e["place"] == "남쪽 개울가 구금소": e["place"] = "남쪽 개울가 구금소"
ACTORS = {(k[0], INFIRMARY if k[1] == "성 밖 암자 · 의약소" else k[1]): v for k, v in ACTORS.items()}
OLD = {s["id"]: s for c in src["chapters"] for s in c["steps"]}
for table in (OVERRIDE,):
    for sid, patch in table.items():
        if sid in OLD: OLD[sid].update(patch)
for group in INSERT_BEFORE.values():
    for s in group: OLD[s["id"]] = s
for table in (CLUES, DEDUCE, ACTIONS):
    for entry in table.values(): OLD[entry["id"]] = entry
COND = {x["id"]: x for lst in AFTER_IF.values() for x in lst}
COND.update({
 "if_ration": {"who": "서술", "text": "위화도 창고 뒤에서 세어 두었던 열두 자루가 떠올랐다. 그때 함께 적어 둔 ‘틀렸을 수도 있음’을 그는 아직 지우지 않았다.", "flag": "ration_count"},
 "if_letter": {"who": "서술", "text": "박주언의 장 끝에 네 글자가 있었다. 어. 머. 니. 전. 그는 그 뒤를 잇지 못한 채로 두었다.", "flag": "juon_letter"},
 "if_grave": {"who": "서술", "text": "정무생의 이름 옆에는 돌에 그은 금의 모양을 그려 두었다. 찾아올 사람이 있다면 알아볼 것이었다.", "flag": "grave_mark"},
 "if_note": {"who": "서술", "text": "덕암리로 가던 길에 주운 이름 하나도 있었다. 주인도, 사연도 모르는 이름이었다. 그는 모른다고 적었다.", "flag": "lost_note"},
 "if_water": {"who": "서술", "text": "병자 군막에 길어다 준 물 몇 동이는 어느 장부에도 없었다. 김칠복이 그 물을 마셨는지도 알 수 없었다.", "flag": "water"},
 "if_seo": {"who": "유서련", "text": "그날 찬물 길어다 주셨지요. 그래서 말씀드리는 거예요.", "flag": "seo_help"},
})
FRAGMENTS["ch05_015"] = [("정무생은 두 손이 묶인 채 무릎을 꿇고 있었다.", "seen"), ("정무생은 맨발로 숲을 향해 달렸다.", "seen"), ("등에 화살이 박혀 있었다고 도익이 말했다.", "heard"), ("누가 처결을 명령했는지.", "unknown")]

SPEAKERS = [("손도익", "손도익"), ("도익", "손도익"), ("강윤", "강윤"), ("유서련", "유서련"), ("서련", "유서련"), ("한언석", "한언석"), ("별장", "한언석"),
            ("정무생", "정무생"), ("유정현", "유정현"), ("장효립", "장효립"), ("서원길", "서원길"), ("오탁", "오탁"), ("연화", "연화"), ("김칠복", "김칠복"), ("칠복", "김칠복"),
            ("이덕수", "이덕수"), ("목수", "이덕수"), ("며느리", "며느리"), ("노파", "노파"), ("사내", "사내"), ("군사", "군사"), ("여인", "유서련"), ("노인", "노인"), ("아이", "아이")]
SPEECH = re.compile(r"(말했다|물었다|대답했다|답했다|외쳤다|소리쳤다|중얼거렸다|덧붙였다|속삭였다|불렀다|입을 열었다|말을 이었다|되물었다|고함을 질렀다|말을 꺼냈다)")
PURE = re.compile(r"^[가-힣 ]{1,12}(이|가|은|는)( 다시| 낮게| 조용히| 천천히| 낮은 목소리로)? ?(말했다|물었다|대답했다|답했다|외쳤다|소리쳤다|중얼거렸다|되물었다)\.$|^그(가|는)( 다시| 낮은 목소리로)? ?(말했다|물었다|대답했다)\.$|^그녀(가|는)( 다시| 낮은 목소리로)? ?(말했다|물었다|대답했다)\.$")

def load(no):
    return [p.strip() for p in open(f"story/source/chapter_{no:02d}.txt", encoding="utf-8").read().split("\n") if p.strip()]
PARAS = {no: load(no) for no in range(1, 11)}

def subject(p):
    for key, who in SPEAKERS:
        if re.match(rf"^{key}(이|가|은|는|의|도|께서|을|를)?[ ,]", p) and not re.match(rf"^{key}(의|을|를)", p):
            return who
    return None

APPEARS = {"유서련": range(6, 11), "유정현": range(7, 11), "오탁": [3], "연화": [3], "며느리": [3], "노파": [3], "서원길": [4], "장효립": [10], "이덕수": [6, 10], "정무생": range(2, 6), "노인": range(7, 11)}
SPEAKER_FIX = {6: {"피가 멈추지 않습니다": "이덕수"}, 9: {"그 문서에는 날짜를 고친": None},
 3: {"이놈의 짐승이": "군사", "때리지 마십시오": "오탁", "사람을 불러라": "강윤", "정신 차리시오": "강윤", "누…": "오탁", "누렁…": "오탁", "아버님": "며느리", "할아버지": "연화", "일어나": "연화"}}
NOT_SPEAKING = re.compile(r"(바라보|쳐다|대답하지|말도 하지|말을 하지|말하지 못|침묵|기다렸|듣고|들었다|웃었다|돌아보)")

def attribute(no):
    """Speaker per paragraph. Only clear evidence gets a name; a wrong name is worse than none,
    and the novel's narration already says who is talking wherever a quote stays unnamed."""
    paras = PARAS[no]; who = {}
    is_q = lambda k: 0 <= k < len(paras) and paras[k].startswith("“")
    last_subject = None
    for k, p in enumerate(paras):
        if not is_q(k):
            s = subject(p)
            if s: last_subject = s
            elif re.match(r"^그녀(가|는) ", p) and no >= 6: last_subject = "유서련"
            continue
        nxt = paras[k + 1] if k + 1 < len(paras) else ""
        prv = paras[k - 1] if k > 0 else ""
        guess = None
        if not is_q(k + 1) and SPEECH.search(nxt):
            guess = subject(nxt) or (last_subject if re.match(r"^그(녀)?(가|는) ", nxt) else None)
        if guess is None and prv and not is_q(k - 1):
            s = subject(prv)
            if s and SPEECH.search(prv): guess = s
            elif s and len(prv) < 34 and not NOT_SPEAKING.search(prv): guess = s
            elif re.match(r"^(그|그녀)(가|는) ", prv) and SPEECH.search(prv): guess = last_subject
            elif re.match(r"^그리고 ", prv) and SPEECH.search(prv): guess = last_subject
        body = p[1:]
        if guess is None:
            if re.match(r"^(도익아|별장 어른)", body): guess = "강윤"
            if body.startswith("윤아"): guess = "손도익"
            if body.startswith("강 서리님"): guess = "유서련"
        who[k] = guess
    # Back-to-back quotes with nothing between them are one person answering another.
    for _ in range(3):
        for k in sorted(who):
            if who[k] is not None or k - 1 not in who or who[k - 1] is None:
                continue
            other = None
            for j in range(k - 2, max(k - 12, 0), -1):
                w = who.get(j)
                if w and w != who[k - 1]:
                    other = w; break
            if other: who[k] = other
        for k in sorted(who, reverse=True):
            if who[k] is not None or k + 1 not in who or who[k + 1] is None:
                continue
            other = None
            for j in range(k + 2, min(k + 12, len(paras))):
                w = who.get(j)
                if w and w != who[k + 1]:
                    other = w; break
            if other: who[k] = other
    for k, name in SPEAKER_FIX.get(no, {}).items():
        for j in who:
            if paras[j][1:].startswith(k): who[j] = name
    # Sanity: nobody speaks in a chapter they are not in.
    for k in who:
        if who[k] in APPEARS and no not in APPEARS[who[k]]: who[k] = None
    # Sanity: nobody addresses themselves.
    for k in who:
        body = paras[k][1:]
        if who[k] == "강윤" and re.match(r"^(강 서리|서리 나리|윤아|아저씨)", body): who[k] = None
        if who[k] == "손도익" and body.startswith("도익아"): who[k] = None
        if who[k] == "한언석" and body.startswith("별장 어른"): who[k] = None
        if who[k] == "유서련" and body.startswith("서련아"): who[k] = None
    return who

def clean(p):
    p = p.replace("**", "")
    p = re.sub(r"\*([^*]+)\*", r"[color=#e6d09a]\1[/color]", p)
    return p

def rename(who, no, k):
    if who == "노인": return "유정현" if no >= 7 else "노인"
    if who == "아이": return "연화" if no == 3 else ("이덕수의 딸" if no in (6, 10) else "아이")
    if who == "유서련" and no == 6 and k < FIRST_NAMED_SEO: return "여인"
    return who
FIRST_NAMED_SEO = next(i for i, p in enumerate(PARAS[6]) if "유서련" in p or "서련" in p)

def pages(no, a, b, who_map):
    """Turns paragraphs a..b into pages: quotes get the speaker's box, narration groups by rhythm."""
    out, buf = [], []
    def flush():
        nonlocal buf
        if buf:
            out.append({"who": "", "text": "\n".join(buf)}); buf = []
    for k in range(a, b + 1):
        p = PARAS[no][k]
        if p == "***" or p.startswith("#") or re.match(r"^\**— 제", p): continue
        if p.startswith("“"):
            flush()
            who = rename(who_map.get(k), no, k)
            text = clean(p)
            if who:
                text = text.strip("“”")
            out.append({"who": who or "", "text": text})
            continue
        if PURE.match(p) and k > 0 and PARAS[no][k - 1].startswith("“"):
            continue
        t = clean(p)
        if len(buf) >= 3 or sum(map(len, buf)) + len(t) > 112:
            flush()
        buf.append(t)
    flush()
    return out

REACTION = re.compile(r"(바라보았다|쳐다보았다|아무 말도 하지 않았다|아무 말도 하지 못했다|대답하지 않았다|대답하지 못했다|잠시 (생각|침묵|망설|말을)|말을 멈췄다|입술을 다물|고개를 끄덕였다|고개를 들었다|고개를 저었다|침묵이 흘렀다|한숨을 쉬었다|숨을 내쉬었다|기다렸다)")

def is_filler(line):
    """A beat of silence that reads well on the page but only costs a button press in play."""
    if line["who"]:
        return False
    parts = line["text"].split("\n")
    return all(REACTION.search(x) and len(x) < 26 for x in parts)

def find(no, text, after=0):
    for k in range(after, len(PARAS[no])):
        if text in PARAS[no][k]: return k
    raise SystemExit(f"anchor not found ch{no}: {text}")

# --- plan vocabulary: T text range, W walk to a person then range, Go walk to a spot, G keep a gameplay beat, IF conditional lines
def T(a, b, place, ops=None): return ("T", a, b, place, ops or [])
def W(who, a, b, place, ops=None): return ("W", who, a, b, place, ops or [])
def Go(title, place, objective=None): return ("Go", title, place, objective)
def G(sid, place): return ("G", sid, place)
def IF(ids, place): return ("IF", ids, place)
def C(place, ops, a=None, b=None, lines=None, end=False): return ("C", place, ops, a, b, lines or [], end)
def Hub(place, sid, exit_title, objective, intro, closing, options, time=2): return ("Hub", place, sid, exit_title, objective, intro, closing, options, time)
def O(title, kind, tint, lines, trait=None, flag=None, pose=None): return {"title": title, "kind": kind, "tint": tint, "lines": [{"who": w, "text": t} for w, t in lines], "trait": trait, "flag": flag, "pose": pose}
def D(sid, place, title, opponent, config): return ("D", sid, place, title, opponent, config)
def L(lines, place, ops=None, gate=None): return ("L", [{"who": w, "text": t} for w, t in lines], place, ops or [], gate)

BAR = ("강윤의 군막", "비 내리는 낮"); CAMP = ("위화도 군영", "비 내리는 낮"); HAN = ("한언석의 군막", "비 내리는 낮")
f = find
R = ("위화도 강변", "흐린 낮"); S = ("병자 군막", "흐린 낮"); S2 = ("병자 군막", "해 질 무렵"); H2 = ("한언석의 군막", "흐린 낮")
D3 = ("행군 중 임시 구금소", "낮"); RD = ("남하하는 길", "낮"); V = ("덕암리", "해 질 무렵"); VN = ("덕암리", "밤"); A3 = ("강윤의 군막", "낮")
K4 = ("남하하는 군영", "낮"); K4B = ("남쪽 개울가 구금소", "늦은 오후"); H4 = ("한언석의 군막", "저녁"); N4 = ("구금소 창고 뒤", "밤"); N4B = ("남쪽 개울가 구금소", "밤")
F = ("개울 건너 숲", "밤"); O5 = ("숲의 끝", "밤"); A5 = ("강윤의 군막", "밤"); H5 = ("한언석의 군막", "낮"); G5 = ("군영 바깥", "비 내리는 낮"); FD = ("개울 건너 숲", "흐린 낮"); H5B = ("한언석의 군막", "저녁"); G5B = ("군영 바깥", "저녁")
GE = ("개경 성문 밖", "해 질 무렵"); GB = ("개경 성문 밖", "전투의 날"); AL = ("개경 민가 골목", "전투의 날"); M6 = (INFIRMARY, "해 질 무렵"); AR = ("임시 기록소", "저녁"); AL2 = ("개경 민가 골목", "밤"); AR2 = ("임시 기록소", "밤")
P7 = ("개경 포로 조사소", "낮"); M7 = (INFIRMARY, "저녁"); O7 = ("유정현의 집 밖", "밤")
Y = ("유정현의 집", "늦은 오후"); AL8 = ("개경 민가 골목", "저녁"); T8 = ("도익의 군막", "밤"); O8 = ("개경 구금소", "밤"); A8 = ("강윤의 군막", "밤")
A9 = ("강윤의 군막", "낮"); Q9 = ("군량 임시 관청", "오후"); H9 = ("한언석의 군막", "밤"); N9 = ("강윤의 군막", "밤")
C10 = ("개경", "해 질 무렵"); M10 = ("의약소", "저녁"); O10 = ("개경 구금소", "밤"); A10 = ("강윤의 군막", "밤")

WALK_EVERY = 26

DEBATE4 = D("ch04_d", K4B, "대질 — 명부의 이름 하나", "서원길", {
 "stake":"처결 명부의 군사 배춘의 목숨", "credit":4, "flag_win":"db_ch04_win", "flag_lose":"db_ch04_lose", "scorn":"그 종이가 내 말과 무슨 상관입니까, 서리 나리?",
 "intro":[["","정무생의 이름에는 붉은 점이 찍혀 있었다. 그것은 위에서 내려온 것이었다."],["","그러나 명부에는 점이 없는 이름도 있었다. 배춘. 스물둘. 고발한 사람은 서원길이었다."],["강윤","한 번만 더 묻겠네. 배춘이 무엇을 했나?"]],
 "stages":[
  {"hint":"군사들을 모아 놓고 비난했다면, 본 사람이 있어야 한다.","statements":[
    {"t":"배춘은 회군 명령이 내린 날 군사들을 모아 놓고 회군을 비난했습니다.","press":[["강윤","모아 놓았다니, 몇 명이나?"],["서원길","여럿입니다. 다들 보았을 겁니다."]],"answer":["동료 군사의 반증"],"hit":[["강윤","군사들에게 물었네. 선동이나 무기를 든 모습을 본 사람은 하나도 없었어."],["서원길","…그, 제가 본 건 그 자리뿐이니까요."]]},
    {"t":"그 말을 제 귀로 똑똑히 들었습니다.","press":[["강윤","어디서?"],["서원길","병자 군막 근처입니다."]]},
    {"t":"저는 거짓말을 하지 않습니다. 그저 들은 대로 보고했을 뿐입니다.","press":[["강윤","누구에게 보고했나?"],["서원길","상관에게요. 그 이름까지 말씀드려야 합니까?"]]},
  ]},
  {"hint":"명부에 정말 ‘불복’이라 적혀 있었나? 글자를 그대로 떠올려 보자.","statements":[
    {"t":"제 말을 못 믿으시겠다면 명부를 보십시오. 위에서 배춘을 불복자로 확정했습니다.","press":[["강윤","확정이라고?"],["서원길","명부에 올랐으니 그런 것 아닙니까."]],"answer":["처결 명부"],"hit":[["강윤","명부의 글자를 읽어 보게. ‘회군 불복 의심’. 의심이라 적혀 있네. 붉은 점도 없고."],["서원길","…"]]},
    {"t":"명부에 오른 사람을 서리 나리가 어찌 빼겠습니까?","press":[["강윤","빼겠다는 말은 아직 하지 않았네."],["서원길","얼굴에 쓰여 있습니다."]]},
  ]},
  {"hint":"그날 그가 어디 있었는지 적힌 기록이 있었던가. 없다면 그의 진술 자체를 보자.","statements":[
    {"t":"어쨌든 저는 그날 병자 군막 근처를 지키고 있었으니 들었을 수밖에요.","press":[["강윤","정말 근무였나?"],["서원길","그렇습니다."]],"answer":["서원길의 진술","그날의 근무표"],"hit":[["강윤","자네 처음 진술을 보게. 누구 앞에서 무엇을 했느냐고 묻자 답하지 못했네. 들은 말뿐이고, 그날의 근무표에도 자네 이름은 없어."],["서원길","서리 나리, 저는… 시키는 대로 적어 올렸을 뿐입니다."]]},
    {"t":"다른 군사들도 같은 말을 할 겁니다.","press":[["강윤","이름을 대 보게."],["서원길","…지금은 기억나지 않습니다."]]},
  ]},
 ],
 "items":[{"title":"그날의 근무표","text":"병자 군막 근처 근무표에 서원길의 이름이 없었다. 자유 시간에 직접 찾아낸 기록.","flag":"duty_roster"}],
 "win":[["한언석","둘 다 그만. …서원길의 보고만으로 배춘을 처결할 수는 없겠군. 명부에서 뺀다."],["강윤","정무생은요?"],["한언석","붉은 점은 내 손으로 지울 수 없네. 하나 살린 것으로 만족하게."],["","한 사람의 이름에서 ‘의심’이 지워졌다. 다른 한 사람의 이름 옆 붉은 점은 그대로였다."]],
 "lose":[["한언석","그만하게, 강 서리. 자네 말은 앞뒤가 맞지 않네."],["서원길","저는 거짓말을 하지 않았습니다."],["","그날 밤, 명부의 이름 하나에 붉은 점이 더 찍혔다. 배춘이었다."]],
})
DEBATE6 = D("ch06_d", AL, "대질 — 목수를 끌어낸 군사", "군사", {
 "stake":"목수 이덕수의 다리", "credit":3, "flag_win":"db_ch06_win", "flag_lose":"db_ch06_lose", "scorn":"서리 나리, 지금 전쟁 중이오. 종이 쪼가리 치우시오!",
 "intro":[["강윤","잠깐만 기다려주십시오. 이 사람은 무기를 들지 않았습니다."],["군사","패잔병을 숨겼지 않느냐! 본보기로 다스려야 한다."]],
 "items":[{"title":"도성 진입 전 군령","text":"민가의 약탈과 무단 살상을 금지한다. 도성에 들어오기 전 전달받은 문서."},{"title":"곱단의 증언","text":"이웃 곱단: 이덕수는 칼을 든 적이 없다. 문을 열어 준 것뿐이다.","met":"곱단"}],
 "stages":[
  {"hint":"이덕수가 직접 뭐라고 했더라. 피아를 모르고 사람을 들였다고 했다.","statements":[
    {"t":"저자는 칼을 들고 우리에게 맞섰다! 그러니 적이다.","press":[["강윤","칼은 어디 있습니까?"],["군사","…방 안에 있겠지!"]],"answer":["목수 이덕수의 증언","곱단의 증언"],"hit":[["강윤","칼을 든 것을 본 사람은 없습니다. 그는 피아를 모르고 다친 사람을 들였을 뿐이라 했고, 손에는 대팻밥뿐입니다."],["군사","그, 그래도 숨겼다는 건 사실이오!"]]},
    {"t":"제 입으로 자백하지 않았느냐.","press":[["강윤","무엇을 자백했습니까?"],["군사","다친 놈을 숨겼다고!"]]},
  ]},
  {"hint":"민가와 관련해 내려온 명령이 있었다. 품속 문서를 떠올리자.","statements":[
    {"t":"역적을 돕는 자는 그 자리에서 다스려도 된다는 게 군법이오.","press":[["강윤","어느 군법입니까?"],["군사","…다들 그렇게 한다!"]],"answer":["도성 진입 전 군령"],"hit":[["강윤","여기 군령이 있습니다. 민가의 약탈과 무단 살상을 금한다. 조사 없이 다스릴 수 없습니다."],["군사","…"]]},
    {"t":"서리 나리는 전쟁이 장부 정리하는 일인 줄 아시오?","press":[["강윤","장부도 전쟁에 포함됩니다."],["군사","입만 살았구먼."]]},
  ]},
 ],
 "win":[["","군사의 창대가 내려갔다. 더는 사내의 다리를 치지 못했다."],["군사","그렇다면 자네가 책임질 텐가?"]],
 "lose":[["군사","말이 많소, 서리 나리."],["","창대가 사내의 무릎을 다시 내리쳤다. 뼈 부러지는 소리가 골목에 울렸다. 문틈의 아이가 그것을 보고 있었다."],["군사","자, 이래도 할 말이 있으면. 자네가 책임질 텐가?"]],
})
DEBATE9 = D("ch09_d", H9, "대질 — 네 이름이 적힌 문서", "한언석", {
 "stake":"강윤 자신의 혐의", "credit":3, "flag_win":"db_ch09_win", "flag_lose":"db_ch09_lose", "scorn":"그것으로 무엇을 증명하겠다는 건가? 다시 생각하게.",
 "intro":[["한언석","내가 감찰이라 치고 묻겠네. 나를 설득하지 못하면 그쪽도 설득하지 못해."]],
 "items":[{"title":"병자 군막의 증인 현만","text":"그날 서리 나리가 병자 군막에 떡을 들고 오는 걸 보았다는 군사.","met":"현만"},{"title":"나란히 놓은 필적","text":"서명 몇 개에 같은 사람이 쓴 듯한 획이 셋. 다만 그럴 듯해 보인다는 것뿐.","flag":"handwriting"}],
 "stages":[
  {"hint":"그날 내가 어디 있었는지 적힌 기록이 있다.","statements":[
    {"t":"그날 자네는 개경 창고에서 곡식을 인수했다. 문서에 그렇게 적혀 있네.","press":[["강윤","적혀 있을 뿐입니다."],["한언석","세상 일이 다 그렇게 적혀 있는 대로 흘러가지."]],"answer":["위화도 근무 일지","병자 군막의 증인 현만"],"hit":[["강윤","그날 저는 위화도에 있었습니다. 근무 일지가 있고, 증언할 사람도 있습니다."],["한언석","좋아. 하지만 일지도 고칠 수 있는 종이지."]]},
    {"t":"자네는 출정 전에 군량 명부를 베껴 쓴 적이 있지.","press":[["강윤","그렇습니다."],["한언석","순순히 인정하는군. 그러면 자네 글씨가 군량 문서에 있는 것이 이상한 일은 아니야."]]},
  ]},
  {"hint":"서명을 그렇게 오래 들여다봤다. 획이 달랐다.","statements":[
    {"t":"그래도 서명은 자네 것이지 않나. 자기 이름을 남이 쓰겠나?","press":[["강윤","어떤 획을 보셨습니까?"],["한언석","나는 글씨 감정인이 아니네."]],"answer":["강윤 명의의 위조 서명","나란히 놓은 필적"],"hit":[["강윤","제 필체가 아닙니다. 획의 순서가 다릅니다. 같은 사람이 쓴 듯한 다른 이름도 있습니다."],["한언석","그것은 그럴 듯해 보인다는 말이지. …그러나 그럴 듯한 것이 없는 것보다 낫네."]]},
    {"t":"이름을 빌려 준 것일 수도 있지. 서리들끼리 흔한 일 아닌가?","press":[["강윤","흔합니까?"],["한언석","자네보다 내가 군영에 오래 있었네."]]},
  ]},
 ],
 "win":[["한언석","됐네. 내가 감찰이었다면 오늘은 자네를 돌려보냈을 걸세. 내일은 모르고."],["","한언석은 문서를 접었다. 그의 눈에 처음으로 무언가 스쳤다. 강윤은 그것이 안도인지 계산인지 알 수 없었다."]],
 "lose":[["한언석","자네 말대로라면 자네는 벌써 곤장을 맞고 있을 걸세. 준비하게. 그 사람들은 나처럼 묻지 않네."],["","강윤은 문서를 다시 받아 들었다. 손이 떨렸다."]],
})
DEBATE10 = D("ch10_d", C10, "대질 — 감찰 앞에서", "장효립", {
 "stake":"개인 장부, 그 안의 모든 이름", "audit":True, "portrait":"한언석", "portrait_tint":"7c7c8c", "flag_win":"db_ch10_win", "flag_lose":"db_ch10_lose", "scorn":"장난하시오? 지금 내 앞에서 그걸 내미는 거요?",
 "intro":[["","제출을 끝내고 돌아서는데 낯선 관복이 길을 막았다. 감찰 장효립이었다."],["장효립","업무로 작성한 초본은 전부 냈다 했소? 업무가 아닌 것도 있는 모양이군."]],
 "items":[{"title":"병자 군막의 증인 현만","text":"그날 서리 나리가 병자 군막에 떡을 들고 오는 걸 보았다는 군사.","met":"현만"},{"title":"사흘 치 군량 보고","text":"위화도 창고 뒤에서 직접 세어 둔 열두 자루의 차이. 틀렸을 수도 있음이라고 함께 적음.","flag":"ration_count"}],
 "stages":[
  {"hint":"명령서의 글자를 그대로 떠올리자. 무엇을 중지하라고 했나.","statements":[
    {"t":"기록을 중지하라 명했는데 아직도 적고 있으니 명령 위반이오.","press":[["강윤","무엇을 중지하라 하셨습니까?"],["장효립","읽을 줄 안다면서 그걸 묻소?"]],"answer":["장효립의 기록 중지 명령"],"hit":[["강윤","군량 관련 문서의 대조와 전사를 중지하라 하셨습니다. 이 책에는 군량 문서가 아니라 사람의 이름이 적혀 있습니다."],["장효립","말장난이 능하시군."]]},
    {"t":"초본을 다 냈다는 말은 거짓이었소.","press":[["강윤","업무로 쓴 것은 다 냈습니다."],["장효립","거짓말은 아니라 이거요? 어디서 많이 듣던 말이군."]]},
  ]},
  {"hint":"첫 장의 그 아이. 군적패가 내 손에 있었다.","statements":[
    {"t":"이 첫 장의 박주언은 공식 기록상 탈영병이오. 탈영병을 기리는 책이라니, 역심 아니오?","press":[["강윤","탈영을 보신 분이 있습니까?"],["장효립","기록이 그렇게 말하오."]],"answer":["박주언의 군적패","첫 장부의 세 이름"],"hit":[["강윤","공식 기록을 쓴 사람이 저입니다. 사인 미상이라 적었다가, 명령으로 고쳤습니다. 군적패가 있습니다. 평산 출신, 열아홉."],["장효립","…스스로 거짓을 썼다고 말하는 것이오?"],["강윤","그래서 이 책이 있습니다."]]},
    {"t":"죽은 자들 이름을 적어 무엇 하겠다는 거요?","press":[["강윤","아무것도 못 합니다."],["장효립","그걸 아는군."]]},
  ]},
  {"hint":"군량 문서의 내 이름. 그날 어디 있었는지 말할 수 있다.","statements":[
    {"t":"게다가 군량 인수 명단에 당신 이름이 있소. 곡식을 빼돌린 자가 자기 죄를 덮으려는 것 아니오?","press":[["강윤","인수증을 보셨습니까?"],["장효립","보았으니 묻는 거요."]],"answer":["위화도 근무 일지","병자 군막의 증인 현만"],"hit":[["강윤","그날 저는 위화도에 있었습니다. 일지가 있고, 함께 있던 군사가 있습니다."],["장효립","일지 말이오……"]]},
    {"t":"군량 차이 같은 건 처음부터 없었소. 셈이 틀렸겠지.","press":[["강윤","여러 창고에서 같은 숫자가 나왔습니다."],["장효립","그것도 당신 셈이오."]],"answer":["사흘 치 군량 보고","반복된 곡식 수량 차이"],"hit":[["강윤","출고와 인수가 여러 창고에서 같은 모양으로 어긋납니다. 틀렸을 수도 있다는 표시까지 함께 적었습니다."],["장효립","…표시까지 했단 말이오?"]]},
  ]},
 ],
 "win":[["장효립","오늘은 그 책을 도로 넣으시오."],["장효립","다만 기억해 두시오. 당신이 적은 만큼 나도 적고 있소."],["","장효립은 돌아섰다. 강윤은 책을 품에 넣었다. 손끝에 이름들의 무게가 느껴졌다."]],
 "lose":[["장효립","말이 많소. 이건 내가 보관하겠소."],["","장효립은 작은 책을 펼쳐 앞쪽 장들을 천천히 찢어 냈다. 박주언이 있는 첫 장은 남기고, 그 뒤의 이름들 일부가 그의 소매로 사라졌다."],["장효립","나머지는 돌려드리지. 다시 적어 보시오. 기억이 얼마나 믿을 만한지."],["","강윤은 남은 책을 받아 들었다. 찢긴 자국을 손가락으로 더듬었다. 그날 밤부터 그는 기억나는 이름을 다시 적기 시작했다."]],
})
AFTER_DEBATE = {
 "if_baechun_dead": {"who":"서술","text":"무덤 가운데 새로 판 자리가 하나 더 있었다. 강윤은 배춘의 군적패 번호만 겨우 알아냈다.","flag":"db_ch04_lose"},
 "if_baechun_alive": {"who":"서술","text":"행렬 뒤쪽에서 누군가 고개를 숙였다. 배춘이었다. 그는 말을 걸지 않았다. 그 편이 나았다.","flag":"db_ch04_win"},
 "if_yi_saved": {"who":"이덕수의 딸","text":"아버지 이제 대패도 잡아요. 다리는 아직 절지만요.","flag":"db_ch06_win"},
 "if_yi_broken": {"who":"이덕수의 딸","text":"아버지는 이제 못 걸어요. 의원이 평생 그럴 거래요. 그래도 이름은 달아야 한대요.","flag":"db_ch06_lose"},
 "if_han_trust": {"who":"서술","text":"장효립을 만나기 전날 한언석이 사람을 보내 왔다. 전갈은 한 줄이었다. ‘어제처럼 답하게.’","flag":"db_ch09_win"},
}
COND.update(AFTER_DEBATE)
COND.update(COND_EXTRA)
def DX(no, place):
    sid, title, opponent, conf = DEBATES_EXTRA[no]
    return D(sid, place, title, opponent, conf)

HUBS = {
 1: Hub(CAMP, "ch01_h", "내 군막으로 돌아간다", "해가 지기 전, 어디에 들를까", "한언석의 군막을 나오니 해가 지기까지 조금 시간이 있었다. 군막으로 곧장 돌아갈 수도, 어딘가 들를 수도 있었다.", "젖은 하늘이 어두워지고 있었다. 강윤은 군막으로 돌아갔다.", [
   O("박주언이 발견된 강변", None, "", [("", "박주언이 발견됐다는 자리에는 이미 불어난 물이 차 있었다. 남은 것은 없었다."), ("", "아무것도 찾지 못했다는 사실도 강윤은 작게 적어 두었다.")], "evidence", "river_checked"),
   O("도익과 말린 고기를 나눈다", "doik", "ffffff", [("손도익", "밥은 먹었냐? 장부가 밥 먹여 주는 거 아니다."), ("강윤", "그럼 네가 먹여 줄 테냐."), ("손도익", "오늘은 그래 주마. 내일은 모르고.")], "doik_trust", "doik_meal"),
   O("박주언과 한 막사를 쓰던 군사", "guard", "b8b0a0", [("군사", "그 애요? 글을 배우고 싶어 했습니다. 어머니께 편지를 쓴다고요. 글자를 넷까지 배웠지요."), ("강윤", "무슨 글자였나?"), ("군사", "어. 머. 니. 전."), ("", "강윤은 그 네 글자를 여백에 옮겨 적었다.")], "memory", "juon_letter"),
 ]),
 2: Hub(R, "ch02_h", "병자 군막으로 간다", "해 지기 전, 무엇을 할까", "도통사의 군막을 나왔을 때 강윤의 손은 아직 떨리고 있었다. 저녁 배급까지는 시간이 있었다.", "해가 기울기 시작했다. 강윤은 남겨 둔 떡을 품에 넣었다.", [
   O("군량 자루를 직접 세어 본다", None, "", [("", "강윤은 창고 뒤로 돌아가 자루를 하나씩 세었다. 장부보다 열두 자루 적었다."), ("", "셈이 틀렸을 수도 있었다. 그는 틀렸을 수도 있다고 함께 적었다.")], "evidence", "ration_count"),
   O("병자 군막에 물을 길어다 준다", None, "", [("", "강물을 길어다 끓였다. 군사 하나가 왜 서리가 이런 일을 하느냐고 물었다."), ("강윤", "물도 군량일세. 적어 두지.")], "compassion", "water"),
   O("모닥불가의 소문을 듣는다", "guard", "c0b098", [("군사", "돌아간다더라. 별장 밑에 있는 놈이 그랬다."), ("군사", "돌아가면 역적이고, 건너가면 물귀신이지. 서리 나리, 나리는 어느 쪽에 적으실 겁니까?")], "authority", "rumor"),
 ]),
 3: Hub(RD, "ch03_h", "덕암리 쪽으로 걷는다", "행렬이 쉬는 동안", "행렬이 언덕 아래에서 잠시 멈췄다. 곧 다시 움직일 것이었다.", "앞쪽에서 북이 울렸다. 행렬이 다시 움직였다.", [
   O("진창에 빠진 수레를 함께 민다", None, "", [("", "강윤은 장부를 품에 넣고 수레를 밀었다. 흙탕물이 얼굴까지 튀었다. 군사들이 처음으로 그를 보고 웃었다.")], "care", "cart_push"),
   O("길가에 버려진 군장을 살핀다", None, "", [("", "버려진 군장 속에 접힌 종이가 있었다. 삐뚤빼뚤한 글씨로 누군가의 이름 하나만 적혀 있었다."), ("", "주인을 찾을 길은 없었다. 강윤은 그 이름을 베껴 두었다.")], "memory", "lost_note"),
   O("도익과 정무생 이야기를 한다", "doik", "ffffff", [("손도익", "면회라도 가 볼까 했더니 안 된다더라."), ("강윤", "내가 알아보마."), ("손도익", "너는 붓만 들어. 알아보는 건 내가 한다.")], "doik_trust", "talk_jeong"),
 ]),
 4: Hub(K4, "ch04_h", "군영 뒤편으로 간다", "서원길을 만난 뒤", "서원길은 더 말하지 않을 터였다. 그러나 군영에는 다른 입도 있었다.", "해가 더 기울기 전에 움직여야 했다.", [
   O("서원길이 말한 날의 근무표를 찾는다", None, "", [("", "그날 병자 군막 근처 근무표에는 서원길의 이름이 없었다."), ("", "없다는 것이 거짓말의 증거는 아니었다. 강윤은 그렇게 적었다.")], "evidence", "duty_roster"),
   O("구금된 군사들의 끼니를 묻는다", "guard", "b8c0c8", [("군사", "구금된 놈들 밥은 장부에 없습니다. 있는 놈이 없는 놈 먹이는 거지요."), ("강윤", "그럼 내 몫에서 한 줌 넣게."), ("군사", "…적지는 않겠습니다.")], "care", "feed_prisoners"),
   O("한언석의 막사 앞을 지나간다", None, "", [("", "막사 안에서 낮은 목소리가 들렸다. 개경에 들어가기 전에 끝내야 한다는 말, 명부라는 말."), ("", "들은 말이었다. 누가 했는지는 보지 못했다.")], "strategy", "overheard"),
 ]),
 5: Hub(G5, "ch05_h", "언덕을 내려간다", "정무생의 무덤 앞에서", "언덕 위에는 다른 사람이 없었다. 강윤은 바로 내려가지 못했다.", "비가 다시 굵어졌다.", [
   O("납작한 돌에 표시를 남긴다", None, "", [("", "강윤은 먹 깎는 칼로 돌에 작은 금을 그었다. 이름을 새길 수는 없었다. 찾아올 사람만 알아볼 표시였다.")], "memory", "grave_mark"),
   O("도익의 등에 약을 바른다", "doik", "d8c8b8", [("손도익", "살살 해라. 붓 쥐던 손이 왜 이리 맵냐."), ("강윤", "미안하다."), ("손도익", "그 말은 다시 하지 마라.")], "doik_trust", "doik_back"),
   O("다른 무덤들의 수를 센다", None, "", [("", "표시 없는 무덤까지 세어 보니 장부의 사망자보다 일곱이 많았다."), ("", "강윤은 숫자 옆에 물음표를 그렸다.")], "evidence", "graves_count"),
 ]),
 6: Hub(M6, "ch06_h", "의약소를 나선다", "저녁이 오기 전, 의약소에서", "싸움 소리가 조금씩 멀어졌다. 강윤은 아직 군영으로 돌아가라는 명을 받지 않았다.", "저녁이 다가왔다. 군적을 정리하라는 전갈이 왔다.", [
   O("붕대 빠는 일을 돕는다", None, "", [("유서련", "서리님이 하실 일이 아닙니다."), ("강윤", "이것도 적을 일이 있으면 적겠습니다."), ("유서련", "그럼 찬물부터 길어 오세요.")], "compassion", "seo_help"),
   O("김칠복 곁에 앉는다", None, "", [("", "칠복은 없는 왼팔이 가렵다고 했다. 강윤은 어디가 가렵냐고 물었고, 칠복은 처음으로 웃었다.")], "memory", "chilbok_sit"),
   O("약재 장부를 들여다본다", None, "", [("", "들어온 약재와 쓴 약재가 정확히 맞았다. 누군가 매일 밤 맞춰 온 글씨였다."), ("유서련", "장부를 볼 줄 아시면 틀린 데나 찾아 주세요."), ("강윤", "틀린 데가 없습니다."), ("유서련", "아버지께 배웠어요.")], "evidence", "med_ledger"),
 ]),
 7: Hub(M7, "ch07_h", "자리에서 일어난다", "서련의 이야기를 들은 뒤", "서련은 다시 일을 시작했다. 강윤은 곧바로 떠나지 못했다.", "약 달이는 냄새 사이로 밤이 내려왔다.", [
   O("구금된 유정현의 안부를 알아봐 준다", None, "", [("", "강윤은 조사소 서리에게 사람을 보냈다. 살아 있다, 밥은 먹는다는 두 줄이 돌아왔다."), ("유서련", "…두 줄이면 충분합니다.")], "care", "seo_news"),
   O("약탕 불을 대신 지킨다", None, "", [("", "서련이 쓰러지듯 잠깐 앉았다. 강윤은 아무 말 없이 불만 보았다."), ("", "약이 넘치기 직전에 그녀가 일어났다. 고맙다는 말은 하지 않았다. 강윤도 바라지 않았다.")], "respect", "seo_rest"),
   O("문밖의 검은 옷 사내를 살핀다", None, "", [("", "골목 끝에 검은 옷이 서 있었다. 강윤이 보자 천천히 돌아섰다."), ("", "얼굴은 보지 못했다. 강윤은 옷과 시각만 적었다.")], "caution", "black_seen"),
 ]),
 8: Hub(AL8, "ch08_h", "도익을 따라간다", "숨을 돌리는 동안", "골목 안쪽은 조용했다. 도익은 앞쪽을 살피러 갔다. 잠시 숨을 고를 수 있었다.", "도익이 손짓했다. 지금이었다.", [
   O("서련의 까진 손을 싸매 준다", None, "", [("유서련", "강 서리님 손이 더 심한데요."), ("강윤", "제 손은 글씨만 쓰면 됩니다."), ("유서련", "그 글씨 때문에 도망치는 중이에요.")], "care", "seo_hand"),
   O("본 숫자를 흙바닥에 써 본다", None, "", [("", "강윤은 나뭇가지로 숫자를 써 보고 곧 발로 지웠다. 흙은 장부보다 안전했다.")], "evidence", "dirt_numbers"),
   O("지나온 길을 돌아본다", None, "", [("", "담장 너머로 횃불이 흔들렸다. 검은 옷 사내는 뛰지 않았다. 뛰지 않아도 된다는 듯이.")], "caution", "no_hurry"),
 ]),
 9: Hub(Q9, "ch09_h", "서명 명단 쪽으로 간다", "관청이 닫히기 전에", "해가 기울고 있었다. 서고를 닫기까지 조금 남았다.", "서리 하나가 곧 닫는다고 외쳤다.", [
   O("어깨로 무게를 기억하는 짐꾼을 찾는다", "otak", "b8b0a0", [("짐꾼", "그날 수레가 가벼웠소. 글은 모르오. 어깨가 아오."), ("강윤", "증언해 주시겠습니까?"), ("짐꾼", "어깨가 증언을 어떻게 하오.")], "witness", "porter"),
   O("다른 서리의 필적을 슬쩍 비교한다", None, "", [("", "서명 몇 개를 나란히 놓았다. 같은 사람이 쓴 듯한 획이 셋 있었다. 다만 그럴 듯해 보인다는 것뿐이었다.")], "evidence", "handwriting"),
   O("위화도 일지를 맡은 서리에게 부탁한다", "jeong", "c8c0b0", [("서리", "일지요? 남겨는 두겠습니다. 근데 나리, 그걸 왜 지금 찾으십니까?"), ("강윤", "아직 모르네."), ("서리", "모르는 일에 그런 표정을 하시는군요.")], "solidarity", "log_kept"),
 ]),
}
TONGSA = ("도통사의 군막 앞", "흐린 낮"); GARDEN = ("화원 앞", "낮")
HISTORY_CH2 = [
 L([("", "한언석은 군량 장부를 든 강윤을 데리고 도통사의 군막으로 향했다. 강윤이 장수들을 이토록 가까이 보는 것은 처음이었다."),
    ("", "우군도통사 이성계. 좌군도통사 조민수.\n장부에서 이름으로만 적던 사람들이었다.")], TONGSA),
 L([("조민수", "물은 불고 군량은 바닥났소. 회군을 청하는 글을 올렸는데 답은 아직 없소?"),
    ("이성계", "답은 왔소. 빨리 진군하라는 독촉이오."),
    ("", "이성계의 시선이 군막 입구의 강윤에게 닿았다."),
    ("이성계", "군량 장부를 맡은 서리인가. 온전히 배급하면 며칠 남았나?"),
    ("강윤", "사흘에서 나흘입니다. 다른 부대의 재고와 추가 보급은 확인되지 않았습니다."),
    ("이성계", "확인되지 않은 것은 확인되지 않았다고 말하는군."),
    ("", "그는 지도 위의 강줄기를 손끝으로 눌렀다."),
    ("이성계", "작은 나라가 큰 나라를 거스르는 일. 여름에 군사를 일으키는 일. 온 나라가 원정에 나선 틈에 왜구가 드는 일. 장마에 활의 아교가 풀리고 군사가 병드는 일."),
    ("이성계", "떠나기 전에 왕께 그 넷을 아뢰었소. 그 넷이 모두 이 강가에 와 있소."),
    ("조민수", "돌아가면 우리는 역적이 되오."),
    ("이성계", "건너가면 저 군사들이 죽소."),
    ("", "두 장수는 더 말하지 않았다. 한언석이 강윤의 소매를 끌었다.\n강윤은 들은 말을 어느 장부에도 적지 않았다. 아직은.")], TONGSA, gate="이성계"),
]
HISTORY_CH6 = [L([("", "남산 쪽에서 누런 용을 그린 큰 깃발이 올라갔다.\n이성계의 깃발이라고 누군가 외쳤다."),
    ("", "깃발이 오르자 성 안의 군사들이 흩어지기 시작했다. 사람들은 훗날 그 순간을 승리라고 적을 것이었다.\n강윤의 발밑에는 방금까지 그에게 창을 겨누던 사내가 누워 있었다.")], ("개경 성문 밖", "전투의 날"))]
HISTORY_CH7 = [
 L([("", "문서를 전하러 나온 강윤은 화원 앞 길에서 걸음을 멈췄다.\n군사들 사이로 백발의 노장이 끌려 나오고 있었다."),
    ("", "최영. 왜구를 물리치며 평생을 싸운 장수.\n장부에는 이제 패장으로 적힐 사람이었다.")], GARDEN),
 Go("끌려 나오는 사람들", GARDEN, "길가의 사람들 틈으로 다가간다"),
 C(GARDEN, [["bars", True], ["cam", 830], ["zoom", 1.35, 470], ["wait", 0.5]], lines=[("이성계", "이런 사변은 내 본심이 아니오. 요동을 치는 일은 대의를 거슬렀고, 나라는 위태로우며 백성의 원망이 하늘에 닿았소. 어쩔 수 없었소. 부디 잘 가시오."), ("", "최영은 대답하지 않았다."), ("", "끌려가던 그의 눈이 강윤의 품에 안긴 장부에 닿았다."), ("최영", "적는 자냐."), ("강윤", "예."), ("최영", "황금 보기를 돌같이 하라고 아비에게 배웠다. 그러나 그것도 네 눈으로 본 일은 아니니, 함부로 적지 마라.")]),
 C(GARDEN, [["walk_off", "최영", 1380, 70.0], ["walk_off", "호위1", 1380, 70.0], ["walk_off", "호위2", 1380, 70.0], ["pan", 1050, 6.0], ["wait", 2.5]], lines=[("", "군사들이 그를 밀었다."), ("", "훗날 두 장수가 마주 보고 울었다는 말이 돌았다. 강윤이 선 자리에서는 얼굴이 보이지 않았다."), ("", "그는 본 것만 적었다.")], end=True),
]

PLANS = {
 1: [C(CAMP, [["hero_hide"], ["bars", True], ["cam", 300], ["pan", 1800, 16.0], ["march", 5, 40, 1500, 22.0, "guard", "9c9c94"]], 0, 7, end=True), T(8, 14, BAR), W("손도익", 15, 65, BAR), G("ch01_003", BAR), G("c01b", BAR), D(TUTORIAL[0], BAR, TUTORIAL[1], TUTORIAL[2], TUTORIAL[3]), T(66, 181, BAR), G("ch01_006", BAR), T(182, 198, BAR), T(199, 212, CAMP), Go("한언석의 군막", CAMP, "한언석의 군막으로 간다"),
     T(213, 300, HAN), DX(1, HAN), T(301, 323, HAN), T(324, 331, CAMP), G("c01a", CAMP), HUBS[1], G("a01", ("위화도 강변", "밤")), G("d01", ("위화도 강변", "밤")), T(332, 351, BAR), IF(["if_margin"], BAR), G("ch01_010", BAR), T(352, 383, BAR)],
 2: [T(3, f(2, "강윤은 군량을 기록하는") - 1, R), W("배급 담당", f(2, "강윤은 군량을 기록하는"), 49, R), G("ch02_001", R), G("c02a", R), Go("병자 군막", R, "병자 군막으로 간다"), G("ch02_004", S), W("정무생", 51, 158, S), G("ch02_006", S), G("c02b", S), DX(2, S), IF(["if_munbo_up"], S), G("d02", S),
     T(160, f(2, "군량 장부를 품에 안고"), R), W("한언석", f(2, "군량 장부를 품에 안고") + 1, 245, H2), *HISTORY_CH2, HUBS[2], G("a02", ("위화도 강변", "저녁")), G("ch02_008", S2), T(247, 347, S2), T(349, 428, ("위화도 강변", "밤")), C(R, [["hero_hide"], ["bars", True], ["cam", 600], ["pan", 1300, 13.0], ["march", 12, -80, 1900, 15.0, "guard", "b8b0a0"], ["sfx", "gong", -14]], 430, f(2, "강윤", 436), end=True), T(f(2, "강윤", 436) + 1, 458, R), G("ch02_014", R), T(476, 493, R), G("ch02_015", R), T(494, 566, R)],
 3: [T(3, 30, D3), T(32, 115, D3), T(117, 150, RD), HUBS[3], T(151, 167, RD), T(169, 175, V), G("ch03_002", V), T(176, 202, V), G("ch03_004", V), DX(3, V), G("c03b", V), W("오탁", 204, f(3, "그런데 저희 집도 위태롭습니다"), V), G("ch03_006", V), G("ch03_008", V),
     C(V, [["bars", True], ["hero_x", 610], ["hero_face", 1], ["hide", "연화"], ["cam", 930], ["zoom", 1.5, 462], ["move", "오탁", 880, 0.9], ["move", "군사", 952, 1.0, True], ["face", "군사", 1], ["rope", "군사", "누렁이"], ["kneel", "오탁", 0.0], ["lean", "군사", -0.28, 0.3], ["wait", 0.5], ["sfx", "rope", -6], ["lean", "군사", 0.05, 0.2], ["wait", 0.4], ["lean", "군사", -0.3, 0.25]], 233, 235),
     C(V, [["lean", "군사", 0.3, 0.1], ["sfx", "hit", -8], ["tremble", "누렁이"], ["shoved", "누렁이", 22], ["wait", 0.2], ["sfx", "moo", -3], ["shake", 3]], 236, 238),
     C(V, [["move", "오탁", 928, 0.28, True], ["face", "오탁", 1], ["lean", "오탁", 0.22, 0.1], ["sfx", "rope", -4], ["tremble", "오탁"], ["tremble", "군사"], ["face", "군사", -1], ["lean", "군사", -0.12, 0.1], ["wait", 0.5]], 239, 241),
     C(V, [["rope_off"], ["slowmo", 0.3], ["lean", "군사", 0.36, 0.07], ["lunge", "군사", 26, 0.09], ["sfx", "dodge", -2], ["wait", 0.08], ["shoved", "오탁", -92], ["fall", "오탁", -1], ["wait", 0.34], ["slowmo_off"], ["ambience_only"], ["flash", "ffffffcc"], ["sfx", "thud", 3], ["shake", 16], ["blood", 846, 0.5], ["wait", 1.4]], 242, 245),
     C(V, [["zoom", 1.95, 498], ["cam", 850], ["lean", "군사", 0.0, 0.6], ["bleed", 838, 38, 7.0], ["wait", 2.4]], 246, 248),
     C(V, [["hero_run", 770], ["zoom", 1.55, 470], ["wait", 1.1], ["hero", "crouch", 40.0], ["show", "연화", 1150]], 249, 253),
     C(V, [["closeup", "오탁"], ["zoom", 1.7, 490], ["wait", 0.8]], 254, 264),
     C(V, [["closeup_off"], ["wait", 1.5], ["zoom", 1.25, 440], ["cam", 850], ["sfx", "alert", -12], ["show", "며느리", 560], ["face", "며느리", 1], ["move", "며느리", 700, 0.75, True], ["kneel", "며느리", 1.0], ["move", "연화", 960, 3.0]], 265, 276),
     C(V, [["closeup", "연화"], ["wait", 0.5]], 277, 283),
     C(V, [["closeup_off"], ["move", "연화", 872, 1.4, True], ["face", "연화", -1], ["kneel", "연화", 1.0]], 284, 287),
     C(V, [["cam", 1000], ["zoom", 1.45, 455], ["wait", 0.6], ["sfx", "moo", -2], ["tremble", "누렁이"], ["wait", 2.2], ["music", "sorrow"]], 288, 289, end=True),
     G("ch03_010", V), T(291, 346, V), G("c03a", V), G("d03", V), W("한언석", 348, 403, V), C(V, [["bars", True], ["cam", 1200], ["zoom", 1.25, 430], ["move", "누렁이", 2300, 11.0], ["move", "연화", 1500, 4.0], ["pan", 1700, 9.0]], 405, 437, end=True), IF(["ch03_018b", "ch03_018c", "if_seed_saved"], V),
     T(439, f(3, "*오탁.*", 439) - 1, VN), G("ch03_017", VN), T(f(3, "*오탁.*", 439), 482, VN), T(484, 570, A3)],
 4: [T(3, f(4, "서원길이라는 자는") - 1, K4), W("서원길", f(4, "서원길이라는 자는"), 109, K4), G("ch04_001", K4), HUBS[4], T(111, 176, K4), G("ch04_003", K4), G("ch04_006", K4), W("구금소 보초", 178, 218, K4B), G("c04a", K4B), G("c04b", K4B), W("한언석", 220, f(4, "왕명 고수를 주장") - 4, H4), G("ch04_008", H4), G("d04", H4), T(f(4, "왕명 고수를 주장") - 3, 375, H4), G("ch04_009", H4), T(377, 403, K4B), DEBATE4, T(405, 465, K4B), G("ch04_012", K4B),
     G("ch04_012s", N4), T(467, 478, N4B), G("ch04_015", N4B), T(479, 608, N4B)],
 5: [T(0, 51, F), T(52, 73, F, [["shake", 6], ["sfx", "hit", -3]]), G("ch05_002", F), T(88, 95, F), G("ch05_004", F), T(99, 123, F), T(124, 158, F, [["hide", "정무생"], ["hide", "손도익"], ["hide", "군사"], ["hide", "군사2"]]), G("ch05_006", F), T(176, 209, F, [["sfx", "arrow", -2], ["wait", 0.5], ["sfx", "arrow_hit", -2]]),
     C(O5, [["music", "sorrow"], ["bars", True], ["zoom", 1.6, 500], ["sfx", "arrow", -4]], 210, f(5, "나무", 215) - 1), C(O5, [["prop", "wood_face"]], f(5, "나무", 215), f(5, "나무", 215) + 6), C(O5, [["prop_off"], ["closeup", "정무생"], ["wait", 0.5]], f(5, "나무", 215) + 7, f(5, "늦겠다", 215)), C(O5, [["closeup_off"], ["zoom", 1.1, 400], ["wait", 1.2]], f(5, "늦겠다", 215) + 1, 293, end=True), T(294, 371, A5), IF(["ch05_011c", "ch05_011d", "ch05_011e"], A5), T(372, 413, H5), G("c05b", H5), DX(5, H5), T(414, 485, H5), IF(["ch05_012d"], H5), T(486, 537, A5), IF(["if_doik_beaten", "if_doik_ok"], A5), G("ch05_009", FD), G("c05a", FD), G("d05", FD), G("ch05_013", G5), IF(["if_baechun_dead", "if_baechun_alive"], G5), T(538, 577, G5), HUBS[5], T(578, 592, G5), G("ch05_015", G5), T(593, 666, H5B), T(667, 742, A5), T(743, 767, G5B)],
 6: [T(0, 33, GE), G("ch06_002", GE), T(34, 135, GE), C(GB, [["hero_hide"], ["bars", True], ["sfx", "gong", -6], ["cam", 300], ["pan", 1400, 11.0], ["march", 10, -100, 1500, 12.0, "guard", "b8b0a0"], ["wait", 0.5]], 136, 157, end=True), T(158, 210, GB), G("ch06_003", GB), T(211, 222, GB), *HISTORY_CH6, T(223, 273, GB), G("c06a", GB), T(274, 349, AL), G("ch06_012", AL), DEBATE6, G("ch06_013", AL), T(381, 465, AL), IF(["ch06_014a"], AL), T(466, 471, M6), W("유서련", 472, 597, M6), G("ch06_005", M6), G("ch06_008", M6), G("c06b", M6), HUBS[6], T(598, 604, M6),
     T(605, 657, AR), G("ch06_017", AR), G("ch06_017p", AR), G("d06", AR), T(658, 679, AR), T(680, 753, AL2), T(754, 780, AR2), G("ch06_016", AR2), T(781, 825, AR2)],
 7: [T(0, 31, P7), *HISTORY_CH7, T(32, 59, P7), G("ch07_002", P7), G("ch07_004", P7), G("c07a", P7), DX(7, P7), T(60, 108, P7), W("유서련", 109, 192, M7), IF(["if_seo"], M7), G("ch07_007", M7), G("c07b", M7), G("d07", M7), T(193, 232, M7), G("ch07_009", M7), G("ch07_010", M7), HUBS[7], T(233, 252, M7), G("ch07_012", M7), G("a07", ("조사소 뒷마당", "밤")), T(253, 278, O7, [["bars", True], ["zoom", 1.3, 430]])],
 8: [T(0, 2, Y), G("ch08_001", Y), T(3, 87, Y), G("c08b", Y), G("ch08_003", Y), T(108, 139, Y), G("ch08_004", Y), G("c08a", Y), G("ch08_005", Y), G("d08", Y), T(140, 186, Y), G("ch08_007", Y), G("ch08_007p", Y), T(187, 203, Y), DX(8, Y), T(204, 248, Y), IF(["ch08_008a", "ch08_008b"], Y), G("ch08_010", Y), T(263, 300, AL8), IF(["if_torn_scrap"], AL8), HUBS[8], T(301, 332, AL8), T(333, f(8, "노인", 345) - 8, T8), G("ch08_012", T8), G("ch08_012p", T8), G("ch08_015", T8), T(f(8, "노인", 345) - 7, 412, O8, [["bars", True], ["zoom", 1.3, 430]]), T(413, 433, A8, [["bars", False]])],
 9: [T(0, 33, A9), G("ch09_001", A9), T(34, 75, A9), T(76, 129, Q9), G("ch09_003", Q9), G("ch09_004", Q9), G("ch09_006", Q9), G("ch09_006p", Q9), IF(["ch09_006a", "ch09_006b", "if_ration"], Q9), T(134, 144, Q9), G("ch09_007", Q9), HUBS[9], G("ch09_008", Q9), G("c09a", Q9), G("c09b", Q9), G("d09", Q9), T(145, 216, Q9), G("a09", ("군량 임시 관청", "밤")), G("ch09_012", N9), G("ch09_013", N9), G("ch09_016", N9), T(217, 253, H9), DEBATE9, T(254, 288, H9)],
 10: [T(3, 11, C10), G("ch10_001", C10), T(13, 55, C10), IF(["ch10_001c", "if_yi_saved", "if_yi_broken"], C10), G("c10b", C10), T(57, 91, C10), G("ch10_003", C10), G("c10a", C10), G("d10", C10), IF(["ch10_002a", "if_han_trust"], C10), DEBATE10, G("a10", ("개경", "밤")), W("유서련", 93, 133, M10), IF(["if_yu_hand", "if_seo_arm"], M10), T(134, 142, M10), G("ch10_005", M10), T(f(10, "그래도 한 가지"), 166, M10), T(168, 237, O10, [["bars", True], ["zoom", 1.25, 430]]), W("손도익", 239, 293, A10, [["bars", False]]), G("ch10_010", A10), IF(["ch10_010a", "ch10_010b", "ch10_010c", "ch10_010d", "if_letter", "if_grave", "if_note", "if_water"], A10),
      T(295, f(10, "아직 이름이 없던") - 1, A10), G("ch10_012", A10), T(f(10, "아직 이름이 없던"), 334, A10), T(336, 357, A10), W("한언석", 359, 470, A10), T(472, 518, A10), G("ch10_014", A10), T(519, 536, A10), G("ch10_016", A10), C(A10, [["music", "ending"], ["bars", True], ["zoom", 1.55, 470], ["hero", "write", 30.0]], 537, 558), C(A10, [["wait", 0.6], ["title", "망국의 장부", "亡國의 帳簿"], ["sfx", "gong", -8], ["wait", 4.5], ["title_off"]], 560, 561, end=True)],
}

KEEP_OVERRIDE = {
 "ch04_012s": {"bypass": {"met": "노을손", "prompt": "보초 교대 시각이다. 낮에 이름을 적어 준 노을손이 횃불 곁에 있다.", "yes": "노을손에게 눈감아 달라고 부탁한다.", "no": "혼자 어둠을 따라 간다.", "lines": "노을손은 강윤을 보더니 횃불을 반대쪽으로 옮겨 들었다. 아무 말도 하지 않았다. 창고 뒤까지 그늘이 이어졌다."}},
 "ch03_010": {"bypass": {"met": "권삼", "prompt": "군사들이 연화 쪽으로 돌아선다. 수레를 고치던 권삼이 강윤과 눈이 마주쳤다.", "yes": "권삼에게 군사들을 붙잡아 달라고 눈짓한다.", "no": "직접 연화를 데려간다.", "lines": "권삼이 수레 축이 부러졌다고 소리쳤다. 군사들이 그쪽으로 몰렸다. 강윤은 연화의 손을 잡고 외양간 안쪽으로 걸었다. 아이의 손은 차가웠다."}},
 "ch08_010": {"bypass": {"met": "봉선", "prompt": "우물 뒤편, 담장 아래로 찬모 봉선이 다니던 쪽문이 보인다.", "yes": "봉선이 말한 쪽문으로 빠져나간다.", "no": "담장을 넘어 큰길로 달린다.", "lines": "쪽문은 안에서 빗장만 걸려 있었다. 감나무에 물을 주러 다니던 길이었다. 두 사람이 골목으로 나왔을 때 등 뒤에서 군사들의 고함이 멀어졌다."}},
 "ch06_013": {"text": "그렇다면 자네가 책임질 텐가? 군사가 한 걸음 다가왔다. 이덕수를 살리기 위해 무엇을 내세울까?",
   "options": ["제 이름을 적으라고 말한다.", "문 안에 숨은 이웃들도 증인으로 세운다.", "군기가 무너지면 회군의 명분이 사라진다고 지적한다."],
   "reactions": ["“제 이름을 적으십시오.” 강윤이 말했다.", "강윤이 골목을 돌아보자 닫힌 문 몇 개가 조금 열렸다. “제 이름도 함께 적으십시오.” 강윤이 말했다.", "“군대가 백성을 지킨다는 명분이 여기서 무너집니다. 제 이름을 적으십시오.” 강윤이 말했다."]},
 "ch02_014": {"text": "저는 누구의 말을 따라야 하는 겁니까? 정무생이 묻는다."},
 "ch08_003": {"text": ""},
 "ch05_002": {"text": ""},
 "ch05_006": {"text": ""},
 "ch06_003": {"text": ""},
 "ch03_010": {"text": ""},
 "ch08_010": {"text": ""},
}
CHOICE_AFTER = {"ch10_005": "서련의 대답을 강윤은 오래 듣고 있었다."}

AMBIENT = [
 {"who":"손도익","from":1,"to":5,"lines":["비가 그치면 뭐 할 거냐고? 그때 생각해 보자.","장부만 보지 말고 앞도 봐라. 그러다 말에 밟힌다.","네 글씨는 곱던데 내 이름은 왜 이리 못생겼냐.","배고프면 말해라. 줄 건 없지만 같이 배고파 줄 수는 있다."]},
 {"who":"손도익","from":6,"to":10,"lines":["…오늘은 창 얘기는 하지 말자.","잠은 잤냐. 너 얼굴이 네 장부 색이다.","살아 있으면 된 거다. 일단은.","그 여의원한테 어깨 보였다. 괜찮다는 말 다시 하면 때린다더라."]},
 {"who":"한언석","from":1,"to":10,"lines":["할 말이 있으면 문서로 올리게.","자네는 묻는 버릇부터 고치게. 그것 때문에 살아 있기도 하지만.","지금은 바쁘네. 지금이 아닌 때는 없겠지만."]},
 {"who":"정무생","from":2,"to":5,"lines":["분이 짚신은 왼쪽이 조금 더 큽니다. 일부러요. 왼발을 많이 쓰거든요.","서리 나리는 고향이 어디십니까? …아, 군적에 있겠군요. 제 건 보셨겠고요.","배가 좀 낫습니다. 나리께서 웃으시니까요."]},
 {"who":"유서련","from":6,"to":10,"lines":["지금은 손이 비지 않아요. 말은 들을 수 있습니다.","물 좀 떠다 주시면 그동안 말씀드릴게요.","강 서리님, 어제 언제 주무셨어요? 얼굴을 보면 압니다.","숫자 이야기라면 나중에요. 환자 앞에서는 안 합니다."]},
 {"who":"연화","from":3,"to":3,"lines":["아저씨 글씨 쓸 줄 알아요? 누렁이도 써 주세요.","누렁이는 풀을 왼쪽부터 먹어요.","할아버지가 그랬는데요, 소는 사람 말 다 알아듣는대요."]},
 {"who":"오탁","from":3,"to":3,"lines":["나리, 저 소는 군량이 아니라 내년입니다.","젊은이는 서리요? 글자로 소를 끌 수 있으면 좋겠소."]},
 {"who":"군사","from":1,"to":10,"lines":["서리 나리, 저는 뭐라고 적혀 있습니까? 아니, 듣지 않는 게 낫겠습니다.","비키십시오. 명령입니다. 제 명령은 아닙니다만.","집에 갈 수 있겠습니까? …모르시겠지요."]},
 {"who":"서원길","from":4,"to":4,"lines":["저는 들은 대로 말했을 뿐입니다.","더 하실 말씀 없으면 가 보겠습니다."]},
 {"who":"이성계","from":2,"to":2,"lines":["군량 말고 또 적을 것이 있나?"]},
 {"who":"조민수","from":2,"to":2,"lines":["서리는 나가 있거라."]},
]
out = {"title": src["title"], "revision": "1.0.0", "ambient": AMBIENT, "adaptation": "제1부 소설 원문 전체를 바탕으로 한 게임판", "chapters": []}
src["chapters"][6].setdefault("archive", []).append("최영은 회군 후 유배되었다가 그해 12월 처형되었다. 평생 탐욕이 있었다면 내 무덤에 풀이 날 것이요 그렇지 않다면 풀이 나지 않을 것이라 했다고 전하며, 그의 무덤은 붉은 무덤이라 불렸다는 이야기가 남아 있다.")
stats = {"named": 0, "unnamed": 0, "pages": 0, "chars": 0}
for ci, chap in enumerate(src["chapters"]):
    no = ci + 1
    who_map = attribute(no)
    steps, scenes, cursors = [], {}, {}
    hub_options = []
    def scene_of(place):
        key = f"{place[0]}|{place[1]}"
        if key not in scenes:
            region, width, start, music = PLACES[place[0]]
            actors = ACTORS.get((ci, place[0]), [])
            if place == VN: actors = [{"id": "연화", "kind": "yeonhwa", "x": 1150, "face": -1}]
            # Stage lists describe one moment; the same place at another time starts empty.
            if place in (FD, A9, N9): actors = []
            if place == AL2: actors = [a for a in actors if a["id"] == "손도익"]
            scenes[key] = {"place": place[0], "period": place[1], "region": region, "width": width, "start": start, "music": music, "actors": copy.deepcopy(actors), "extras": []}
            if place[0] in OBSERVER:
                scenes[key]["observer"] = True; scenes[key]["focus"] = 640
            cursors[key] = start + 300
            if place == GB: scenes[key]["army"] = True
            if place == TONGSA: scenes[key]["actors"] = [{"id":"조민수","kind":"han","x":680,"tint":"a8b4c4","face":1},{"id":"이성계","kind":"han","x":860,"tint":"ecdcae","face":-1},{"id":"호위1","kind":"guard","x":1040,"tint":"b8b0a0"},{"id":"한언석","kind":"han","x":300,"face":1}]
            if place == GARDEN: scenes[key]["actors"] = [{"id":"이성계","kind":"han","x":760,"tint":"ecdcae","face":1},{"id":"최영","kind":"yu","x":900,"tint":"d8d4c8","face":-1},{"id":"호위1","kind":"guard","x":990,"tint":"b8b0a0"},{"id":"호위2","kind":"guard","x":1060,"tint":"a8a090"}]
        return key, scenes[key]
    def place_actor(cfg, key, who):
        have = {a.get("id") for a in cfg["actors"]}
        if who in have or who not in KINDS: return
        k, tint = KINDS[who]
        x = min(cursors[key], cfg["width"] - 120)
        actor = {"id": who, "kind": k, "x": x, "face": -1}
        if tint: actor["tint"] = tint
        cfg["actors"].append(actor)
        cursors[key] += 230
    n = 0
    def new_id():
        global n
        n += 1
        return f"ch{no:02d}_b{n:03d}"
    def emit_text(lines, place, ops, gate=None):
        key, cfg = scene_of(place)
        for line in lines:
            stats["pages"] += 1; stats["chars"] += len(line["text"])
            if line["who"]: stats["named"] += 1
            elif line["text"].startswith("“"): stats["unnamed"] += 1
            if is_filler(line):
                line["minor"] = True; stats["filler"] = stats.get("filler", 0) + 1
        # Only someone with a real exchange here takes the stage; a stray line doesn't summon them.
        counts = {}
        for line in lines:
            if line["who"]: counts[line["who"]] = counts.get(line["who"], 0) + 1
        for who, count in counts.items():
            if count < 2 or cfg.get("observer"): continue
            if who == "한언석" and "한언석" not in place[0]: continue
            if who == "유정현" and place != P7: continue
            place_actor(cfg, key, who)
        # Long stretches get broken up: the person talking walks on, and you catch up to them.
        pieces, cut, since = [], 0, 0
        for j, line in enumerate(lines):
            since += 0 if line.get("minor") else 1
            onstage = line["who"] and line["who"] != "강윤" and line["who"] in counts and counts[line["who"]] >= 2 and not cfg.get("observer") and line["who"] in {a.get("id") for a in cfg["actors"]}
            if since >= WALK_EVERY and onstage and j > cut:
                pieces.append((lines[cut:j], None)); cut = j; since = 0
                pieces.append((None, line["who"]))
        pieces.append((lines[cut:], None))
        first = True
        pending_walk = None
        for chunk_lines, walker in pieces:
            if walker:
                pending_walk = walker
                continue
            i = 0
            while i < len(chunk_lines) or (first and gate):
                chunk = chunk_lines[i:i + 22]; i += 22
                step = {"id": new_id(), "type": "narrate", "who": "서술", "scene": key, "lines": chunk}
                if first and ops: step["ops"] = ops
                if first and gate:
                    step["type"] = "talk"; step["walk"] = True; step["who"] = gate; step["approach"] = gate; step["x"] = 0
                if pending_walk:
                    step["type"] = "talk"; step["walk"] = True; step["who"] = pending_walk; step["approach"] = pending_walk; step["x"] = 0
                    step["objective"] = f"{pending_walk}{'을' if (ord(pending_walk[-1]) - 0xAC00) % 28 else '를'} 따라간다"
                    step["ops"] = step.get("ops", []) + [["walk_ahead", pending_walk]]
                    pending_walk = None
                steps.append(step); first = False
    for item in PLANS[no]:
        kind = item[0]
        if kind == "T":
            emit_text(pages(no, item[1], item[2], who_map), item[3], item[4])
        elif kind == "W":
            key, cfg = scene_of(item[4])
            place_actor(cfg, key, item[1])
            emit_text(pages(no, item[2], item[3], who_map), item[4], item[5], gate=item[1])
        elif kind == "Go":
            key, cfg = scene_of(item[2])
            steps.append({"id": new_id(), "type": "investigate", "title": item[1], "noevidence": True, "objective": item[3] or item[1], "lines": [], "x": min(cursors[key], cfg["width"] - 120), "scene": key})
            cursors[key] += 280
        elif kind == "C":
            _, place, ops, a, b, custom, end = item
            key, cfg = scene_of(place)
            lines = pages(no, a, b, who_map) if a is not None else [{"who": w, "text": t} for w, t in custom]
            for line in lines:
                line["cine"] = line["who"] == ""
                place_actor(cfg, key, line["who"]) if False else None
                stats["pages"] += 1; stats["chars"] += len(line["text"])
            first = True; i = 0
            while first or i < len(lines):
                step = {"id": new_id(), "type": "narrate", "who": "서술", "scene": key, "lines": lines[i:i + 22]}
                if first: step["ops"] = ops
                steps.append(step); first = False; i += 22
            if end:
                steps.append({"id": new_id(), "type": "narrate", "who": "서술", "scene": key, "lines": [], "ops": [["bars", False], ["hero_show"]]})
        elif kind == "Hub":
            _, place, sid, exit_title, objective, intro, closing, options, time = item
            key, cfg = scene_of(place)
            steps.append({"id": sid, "type": "hub", "title": exit_title, "objective": objective, "intro": intro, "closing": closing, "time": time, "x": cfg["width"] - 110, "scene": key})
            hub_options.append((key, sid, options))
        elif kind == "D":
            _, sid, place, title, opponent, conf = item
            key, cfg = scene_of(place)
            place_actor(cfg, key, opponent)
            conf = dict(conf); conf["opponent"] = opponent
            steps.append({"id": sid, "type": "debate", "title": title, "scene": key, "config": conf})
        elif kind == "L":
            key, cfg = scene_of(item[2])
            if item[4]:
                place_actor(cfg, key, item[4])
            emit_text(item[1], item[2], item[3], gate=item[4])
        elif kind == "IF":
            key, _ = scene_of(item[2])
            lines = []
            for sid in item[1]:
                c = COND[sid]
                line = {"who": "" if c["who"] == "서술" else c["who"], "text": c["text"]}
                for cond in ("d", "i", "memory", "names_min", "flag", "met"):
                    if cond in c: line[cond] = c[cond]
                lines.append(line)
            steps.append({"id": new_id(), "type": "narrate", "who": "서술", "scene": key, "lines": lines})
        elif kind == "G":
            sid = item[1]
            s = copy.deepcopy(OLD[sid])
            s.update(KEEP_OVERRIDE.get(sid, {}))
            for drop in ("region", "place", "period", "observer", "continuous", "mood", "portrait", "scene_place", "scene_period"):
                s.pop(drop, None)
            key, cfg = scene_of(item[2])
            s["scene"] = key
            if s["type"] == "investigate":
                s["x"] = min(cursors[key], cfg["width"] - 120); cursors[key] += 280
            if sid in OPS:
                s["ops"] = OPS[sid]
            if sid in FRAGMENTS:
                s["fragments"] = [{"t": t, "s": k} for t, k in FRAGMENTS[sid]]
            steps.append(s)
    # free-order runs of investigation
    gid = 0
    for i in range(len(steps) - 1):
        a, b = steps[i], steps[i + 1]
        if a["type"] == "investigate" and b["type"] == "investigate" and a["scene"] == b["scene"] and not a.get("noevidence") and not b.get("noevidence"):
            if "group" not in a:
                gid += 1; a["group"] = gid
            b["group"] = a["group"]
    # free-time activities, placed where the required stops leave room
    for key, sid, options in hub_options:
        cfg = scenes[key]
        for idx, opt in enumerate(options):
            taken = [float(a["x"]) for a in cfg["actors"]] + [float(st["x"]) for st in steps if st["scene"] == key and st["type"] == "investigate"] + [float(x["x"]) for x in cfg["extras"]] + [cfg["width"] - 110.0]
            x, probe = None, cfg["start"] + 170.0
            while probe < cfg["width"] - 100:
                if all(abs(probe - t) >= 130 for t in taken):
                    x = probe; break
                probe += 40.0
            if x is None:
                x = float(cfg["width"]) + 30.0; cfg["width"] += 240
                for st in steps:
                    if st["id"] == sid: st["x"] = cfg["width"] - 110
            oid = f"{sid}{idx}"
            if opt["kind"]:
                actor = {"id": oid, "kind": opt["kind"], "x": x, "face": -1, "tint": opt["tint"]}
                cfg["actors"].append(actor)
            extra = {"id": oid, "id_actor": oid, "x": x, "title": opt["title"], "lines": opt["lines"], "hub_step": sid}
            if opt["trait"]: extra["trait"] = opt["trait"]
            if opt["flag"]: extra["flag"] = opt["flag"]
            cfg["extras"].append(extra)
    # side characters
    for e in EXTRAS.get(ci, []):
        candidates = [k for k in scenes if scenes[k]["place"] == e["place"]]
        if not candidates:
            raise SystemExit(f"no scene {e['place']} in chapter {no}")
        # Prefer a scene the player actually walks in.
        walkable = [k for k in candidates if any(s["scene"] == k and (s["type"] in ("investigate", "hub") or s.get("walk")) for s in steps)]
        if not walkable:
            raise SystemExit(f"nowhere to walk for extra {e['name']} in {e['place']} ch{no}")
        cfg = scenes[walkable[0]]
        taken = [float(a["x"]) for a in cfg["actors"]] + [float(s["x"]) for s in steps if s["scene"] == walkable[0] and s["type"] == "investigate"]
        x, probe = None, cfg["start"] + 170.0
        while probe < cfg["width"] - 100:
            if all(abs(probe - t) >= 130 for t in taken):
                x = probe; break
            probe += 40.0
        if x is None:
            cfg["width"] += 260; x = cfg["width"] - 200.0
        sid = f"ch{no:02d}_x{len(cfg['extras'])}_{(e['name'] or e['lines'][1]['who'])[:2]}"
        actor = {"id": sid, "kind": e["kind"], "x": x, "face": -1, "tint": e["tint"]}
        if e.get("pose"): actor["pose"] = e["pose"]
        cfg["actors"].append(actor)
        extra = {"id": sid, "id_actor": sid, "x": x, "title": e["title"], "lines": e["lines"]}
        if e["name"]:
            extra["name"] = e["name"]; extra["note"] = e["note"]
        cfg["extras"].append(extra)
    for key, cfg in scenes.items():
        needed = max([cursors.get(key, 0)] + [float(a["x"]) + 120 for a in cfg["actors"]])
        if needed > cfg["width"]:
            cfg["width"] = int(needed + 120)
    c = {k: chap[k] for k in ("title", "subtitle", "foot", "archive", "historical_note") if k in chap}
    c["scenes"] = scenes; c["steps"] = steps
    out["chapters"].append(c)
    used = sum(len(p) for p in PARAS[no]); got = sum(len(l["text"]) for s in steps for l in s.get("lines", []))
    print(no, c["title"], "steps", len(steps), "scenes", len(scenes), f"원문 {used} → 수록 {got}")
json.dump(out, open("data/campaign.json", "w", encoding="utf-8"), ensure_ascii=False)
print(stats, "extras", sum(len(s["extras"]) for c in out["chapters"] for s in c["scenes"].values()), os.path.getsize("data/campaign.json"))
if "--check" in sys.argv:
    import random
    random.seed(4)
    for c in out["chapters"]:
        beats = [s for s in c["steps"] if s.get("lines") and len(s["lines"]) > 15]
        for s in random.sample(beats, min(2, len(beats))):
            print("\n==", s["id"], s["scene"])
            for l in s["lines"][:14]:
                print(f'  [{l["who"] or "-"}] {l["text"][:46]}'.replace("\n", " / "))
