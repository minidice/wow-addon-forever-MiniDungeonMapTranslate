# MiniDungeonMapTranslate (WoW Forever)

**비공식** 던전 지도 번역 애드온. 던전 지도 애드온이 그리는 지도의 영문 지명을 지우고, 게임 언어(한국어·독일어·프랑스어·스페인어·이탈리아어·포르투갈어·러시아어·중국어 간체/번체)로 바꿔 보여줍니다.

- 지원:
  - [Leatrix Maps](https://www.curseforge.com/wow/addons/leatrix-maps) (던전 지도 옵션 켜짐)
  - [Dungeon Quest Atlas](https://www.curseforge.com/wow/addons/dungeon-quest-atlas) — 모든 지도(클래식 던전, 신규 Forever 던전, 공격대). 4.13부터 클래식 던전도 자체 영문 그림을 씀
  - [DungeonJournal](https://www.curseforge.com/wow/addons/dungeonjournal) — 애드온 자체 그림을 쓰는 층(신규 Forever 던전, 공격대(하이잘 정상, 지하굴, 오닉시아의 둥지), 줄파락, 통곡의 동굴, 검은바위 첨탑 등). 게임 지도를 쓰는 층은 이미 번역됨
  - [Beester's Dungeon Maps](https://www.curseforge.com/wow/addons/beesters-dungeon-maps) — 자체 그림 층(신규 Forever 던전, 가라앉은 사원 하층). 클래식 층은 게임 지도라 이미 번역됨
  - Forever Dungeon Routes — 클래식 던전(영문 지도 사본)과 신규 던전 그림. 신규 던전 그림은 북쪽이 위로 오게 돌려 그려지므로, 지우개는 같이 돌리고 지명은 똑바로 씀. 10° 이상 돌아간 그림은 영어 클라이언트에서도 영문 지명을 똑바로 다시 씀
  - NeedRoll — 클래식 던전·공격대(영문 지도 사본)와 신규 던전 그림, 창과 월드맵 위 레이어 모두
  - [OpenMap](https://www.curseforge.com/projects/1735937) — 클래식 던전·공격대(영문 지도 사본)와 신규 Forever 던전 그림
- 지도 애드온의 파일과 지도 그림은 수정하거나 재배포하지 않습니다. 영문을 덮는 패치는 직접 생성한 것이고, 번역 글자는 게임 안에서 글꼴로 그립니다.
- 지명은 공식 클라이언트 표기(LibBabble-SubZone)를 따릅니다. 영어와 같은 이름(예: 독일어 Stratholme)은 원본 그대로 둡니다.
- 게임 클라이언트에 지역 이름이 있으면(던전 이름, Forever 신규 지역 등) 게임이 주는 이름을 먼저 씁니다.
- 게임 데이터에 없는 지명(지도 제작자가 붙인 이름, 일부 층 이름)은 공식 번역이 없어 `tools/unofficial_names.json`의 **임시 번역**을 씁니다. 게임에서 `/mdmt dump`로 확인할 수 있습니다.
- **던전 안 내 위치**(1.2.0): Leatrix Maps·NeedRoll은 던전 지도에 플레이어 위치를 보여 주지 않아, 그 지도가 열려 있을 때 내 위치(화살표)를 그립니다. 던전 안에서는 게임이 위치를 알려 주지 않으므로 비행 조련사 길 안내 표시가 화면에 나오는 위치로 계산합니다(1.2.2, 그전에는 거리)(Forever Dungeon Routes·Dungeon Quest Atlas와 같은 방식, 지도가 열려 있고 전투 중이 아닐 때만, 추적하던 퀘스트는 지도를 닫으면 돌아옴). 설정 창(게임 메뉴 > 설정 > 애드온) 또는 `/mdmt pos leatrix`, `/mdmt pos needroll`로 지도 애드온별로 끌 수 있습니다(기본 켜짐). 다른 애드온의 지도에는 관여하지 않습니다. 위치 데이터(비행 조련사, 층 좌표)는 Forever Dungeon Routes(Checkov23, MIT)에서, 화면 가장자리에 붙은 길 안내 표시의 모형은 Forever Dungeon Routes 1.7.0(GNU GPL v3)에서 가져옴.
- 라이선스: GNU GPL v3 이상(`LICENSE`). 지도 그림은 이 애드온에 들어 있지 않고 원래 조건을 따릅니다.
- 명령어 `/mdmt`: 켜기/끄기 · `font` 글꼴 목록·변경 · `lang deDE|auto` 표시 언어 · `mode` 지우개만 보기 · `pos [leatrix|needroll]` 내 위치 · `config` 설정 창 · `status` · `debug`

## 개발
```
python -m pip install pillow numpy lupa
python tools/build_labels.py --preview koKR,deDE   # 지우개 패치·아틀라스·Data/Labels.lua 생성 + reference/ 미리보기
python tools/build_position.py                     # 내 위치 데이터(Data/Position.lua)·표시 텍스처 생성 (Forever Dungeon Routes 필요)
python tests/run_smoke_lupa.py                     # 목업 테스트
python tools/check_all.py                          # 지도 애드온 업데이트 후: 버전·그림·후킹하는 코드 중 바뀐 것만 알려 줌 (--accept로 기록)
python tools/check_pictures.py                     # (그림 검사만)
```
자세한 구조와 작업 방법은 `CLAUDE.md` 참고.

## 현재 지원
- Leatrix Maps: 던전·공격대 지도 89장 전체 (클래식 + Forever 신규 던전·공격대, 1.60.43)
- Dungeon Quest Atlas: 신규 Forever 던전 18장, 하이잘 정상 4장, 지하굴 3장, 클래식 게임 지도 사본 전체(3장은 별도 `dqa:` 라벨)
- DungeonJournal: 자체 그림 38장 (9장은 별도 `dj:` 라벨)
- Beester's Dungeon Maps: 자체 그림 18장 (17장은 데이터 공유, 1장 별도)
- Forever Dungeon Routes: 클래식 타일 층 69개(10개는 별도 `fdr:` 라벨) + 신규 던전 그림 17장 + 공격대 그림 7장(1.8.0부터, Leatrix 라벨)
- NeedRoll: 클래식 71개 층(FDR과 같은 게임 지도) + 신규 던전 그림 13장(3장 별도 `nr:` 라벨) + 공격대 그림 7장(지하굴, 하이잘 정상)
- 지도 애드온마다 같은 던전 그림의 판이 다를 수 있어, Leatrix Maps보다 옛 판인 그림 5장은 별도 `old:` 라벨을 씁니다
- OpenMap: 클래식 63개 층(59개는 게임 지도 라벨 공유, 스칼로맨스 4개 층은 별도 `om:` 라벨) + 신규 던전 그림 15장
