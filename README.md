# 망국의 장부 · 제1부 회군 — 1.0 출시 후보

Godot 4.5.1 프로젝트입니다. `project.godot`을 열고 F5로 실행합니다. 메인 씬은 `scenes/campaign.tscn`입니다.

## 조작
A D 이동 / Shift 달리기 / Space 뛰어오르기(길게 누르면 더 높이, 8화 나무 오르기) / S 낮추기 / Q 구르기 / E 조사·대화·전투 중 막기 / J 장부 / L 지난 대화 / Esc 메뉴 / F5 빠른 저장 / F9 빠른 불러오기. 게임패드 지원. 키는 설정에서 바꿀 수 있습니다.

## 구조
- `scripts/game.gd` 진행 · 저장 / `stage.gd` 지역별 무대 / `encounter.gd` 액션 / `ledger_writer.gd` 장부 작성 / `puzzle.gd` 대조·기억 / `hud.gd` `menus.gd` `book.gd` `ending.gd` 화면
- `data/campaign.json`은 생성물입니다. 소설 원문 `story/source`와 `tools/build_full_script.py`의 화별 진행표로 만듭니다. 조사·선택·액션·조연 표는 `tools/build_campaign.py`, 추가 단서·추리·대질·액션은 `tools/extra_content.py`에 있습니다. 고친 뒤 `python3 tools/build_full_script.py`를 실행합니다.
- 오디오는 `tools/gen_audio.py`, 주인공 걷기 프레임은 `tools/gen_hero_frames.gd`, 픽셀 인물 그림(`art/cast_px`)은 `tools/gen_cast_pixels.gd`로 생성합니다.
- 설정의 "간추린 이야기"(기본 켬)는 침묵 묘사 약 330쪽을 건너뜁니다. E를 길게 누르면 글을 빠르게 넘깁니다.
- 자동 플레이 검사: `godot --path . -- --qa --qa-out=<폴더> --qa-speed=5`. 봇 저장은 `qa_` 접두어로 분리됩니다.
- `backup_v010/`은 0.10 원본 코드·데이터입니다. 대본 원본이므로 빌드 스크립트가 읽습니다. 지우지 마십시오.

## 출시 전 남은 일
`RELEASE_CHECKLIST_KR.md`를 보십시오.
