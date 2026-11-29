# MiniDungeonMapTranslate (프로젝트 폴더: MiniLeatrixMapsKor-Forever)

WoW Forever(클라이언트 Interface 16001)용 애드온. **던전 지도 애드온이 그리는 지도 위에서 영문 지명만 지우개 패치로 덮고, 게임 언어로 번역한 지명을 FontString으로** 그린다. 지도 애드온의 파일과 지도 그림은 건드리지 않는다.

- 설치 폴더 이름: `MiniDungeonMapTranslate` (이 저장소의 `MiniDungeonMapTranslate/` 폴더를 WoW `_forever_\Interface\AddOns\`에 복사·정션 링크)
- WoW 애드온 경로: `D:\Game\BattleNet\World of Warcraft\_forever_\Interface\AddOns`
- 지원 지도 애드온: Leatrix Maps (기준 버전 **1.60.38**, 2026-11-22), Dungeon Quest Atlas (**3.18**, 신규 Forever 던전만)
- GitHub: https://github.com/minidice/wow-addon-forever-MiniDungeonMapTranslate (공개 저장소)
- 언어: Babble에 있는 10개(deDE esES esMX frFR itIT koKR ptBR ruRU zhCN zhTW). enUS/enGB는 할 일 없음.
- 이름 변경 이력: 2026-11-30 MiniLeatrixMapsKor → MiniDungeonMapTranslate (배포 전이라 SavedVariables 이전 없음)
- MiniAtlasLootCompact와는 별개 프로젝트

## 절대 지킬 것 (배포 조건)

1. **원본 지도 픽셀을 패치에 넣지 않는다.** 패치는 `tools/build_labels.py`가 새로 생성한다(주변 평균색 샘플링 + 절차적 양피지, 글자 없음). 원본 지도를 잘라 붙이거나 inpaint한 결과를 배포하면 Santiago Reyes(신규 던전 지도)와 Exehn(DungeonJournal 편집본)의 허락이 필요해진다.
2. `reference/`에는 지도 그림이 들어간 미리보기가 있다. **git과 배포 zip에서 제외**한다(.gitignore 처리됨). 스크린샷을 배포 페이지에 쓰는 건 일반적인 수준이면 괜찮다.
3. 지도 애드온 내부 구조가 예상과 다르면 **오류 없이 조용히 비활성**(pcall, 재시도 후 포기). 그쪽으로 버그 제보가 가지 않게 한다.
4. 배포 직후 지원하는 지도 애드온 작성자에게 알리고, 원치 않거나 직접 번역을 지원하면 내린다 → `Docs/release-and-permissions.md`.

## 구조

```
MiniDungeonMapTranslate/      ← 실제 애드온
  MiniDungeonMapTranslate.toc (## OptionalDeps: Leatrix_Maps, LibSharedMedia-3.0)
  Data/Labels.lua             생성 파일 (직접 수정 금지): ns.Maps[게임 지도 ID], ns.LeatrixKeys, ns.Glow
  Fonts.lua                   언어별 게임 글꼴 후보 + LibSharedMedia, 로드 가능 여부 검사, 선택 저장
  Core.lua                    범용 렌더러(ShowLabels/LayoutLabels/HideLabels), STYLES, /mdmt 명령
  Sources/Leatrix.lua         Leatrix canvas 탐지·후킹 → 키 → 지도 ID → 렌더러 호출
  Sources/DungeonQuestAtlas.lua  DQA 지도 뷰(viewport.padMain == "PAD_NEXT_FLOOR") 탐색 → 첫 타일 SetTexture 후킹 → "dqa:<KEY>"
  Textures/Labels.tga         생성 파일, 32bit RGBA 아틀라스 (가로 2048, 세로 2의 거듭제곱): 라벨별 지우개 패치 + glow 1개
tools/
  labels.json                 ★ 라벨 원본 데이터 (게임 지도 ID별: 영문 name, 박스, style, lines, 언어별 text 덮어쓰기)
  babble.py                   LibBabble-SubZone(설치된 Atlas 안) 번역 읽기. `python tools/babble.py "King's Square"`
  unofficial_names.json       게임 데이터에 없는 지명의 임시 번역(언어별). 공식 표기가 생기면 삭제
  build_labels.py             패치 생성 + 번역 채우기 + 아틀라스 + Labels.lua + reference 미리보기
  leatrix_keys.json           Leatrix의 모든 던전 지도 이미지 목록 (79개: 지도 ID, 키, 높이)
  measure.py                  박스 측정 도우미: grid(격자·확대), refine(밝은 글자 박스 힌트), overlay(박스 확인) → reference/measure/
tests/smoke_test.lua          WoW API 목업 검증 (python tests/run_smoke_lupa.py로 실행)
Docs/                         조사 내용, Codex 작업 지시서, 배포/허가 메모
reference/                    (git 제외) 미리보기
```

### 범용 구조
- 라벨 데이터 키는 **그림 단위**: `"226"` = 게임 지도 ID의 Leatrix 그림(1024 x h), `"dqa:ALCAZ"` = Dungeon Quest Atlas 그림(1002 x 668). 좌표는 그 그림 대비 비율, `iw`(그림 폭)로 스타일 크기를 맞춘다.
- Dungeon Quest Atlas: 클래식 던전은 클라이언트의 언어별 블리자드 지도(`interface\worldmap\...`)를 써서 이미 번역돼 있음 → 신규 던전 그림(`Art/Maps/<KEY>_1..12.tga`)만 라벨. 그림은 DQA 저작(All Rights Reserved), BLACKMAW는 Santiago Reyes 그림 → 평균색만 사용 원칙 동일.
- 소스(Sources/*.lua)는 "이 프레임 = 지도 ID N의 지도 그림 전체"를 알아내서 `ns.ShowLabels(frame, mapID)` / `ns.LayoutLabels(frame)` / `ns.HideLabels(frame)`만 부른다. `ns.RegisterSource{ name, Init, Refresh, Status }`.
- 다른 애드온이 같은 게임 지도를 다른 크기·여백으로 그리면 소스 쪽에서 프레임/좌표 변환이 필요할 수 있다(그때 ShowLabels에 영역 인자 추가 검토).
- 라벨은 지도 프레임의 region이라 핀(자식 프레임)보다 아래에 그려진다. 지우개·glow는 ARTWORK 6/7(지도 텍스처 ARTWORK 0 위), 글자는 OVERLAY.
- 게임에서 확인된 함정(2026-11-30): `SetWordWrap(false)`면 "a\nb"가 "a..."로 잘림 → 쓰지 않는다. 글꼴을 바꾸면 글자색이 초기화되는 것으로 보임 → `SetFont` 뒤에 매번 `SetTextColor`. 화면 상태는 `/mdmt dump`로 확인.
- 확대·축소 후 본문이 외곽선 복사본 밑으로 깔리던 문제(2026-11-30): 같은 레이어의 FontString은 sublevel보다 '마지막으로 바뀐 것'이 위에 그려지는 것으로 보임 → 크기 측정은 숨긴 측정용 FontString으로 하고, 복사본 → 본문 순서로 한 번씩만 적용(`LayoutText` Apply). 테스트가 `touch` 순서로 검사.

## 동작 원리: Leatrix (Leatrix_Maps.lua 1.60.38 기준)

- 4853행~: `ShowDungeonMaps` 블록. `dungeonArt` 테이블이 인스턴스별 슬라이스 `{map ID, level name, nil, x, y, nil, height, file}`를 정의. file은 `Leatrix_Maps_Dungeon_Art{"",2,3,4}.blp`의 접미사, 각 파일 4096x4096, 슬라이스는 1024 x height(기본 683). Art2~4는 게임 지도에서 보스 해골만 가린 것.
- 5541~5556행: `overlay = CreateFrame("Frame", nil, WorldMapFrame.ScrollContainer)` (+ `overlay.bg`), `canvas = CreateFrame("Frame", nil, overlay)`, `canvas.art = canvas:CreateTexture(nil, "ARTWORK")`. **전역 이름 없음** → `Sources/Leatrix.lua`의 `FindCanvas()`가 구조로 찾는다.
- 6140~6143행: `canvas.art:SetTexture(artPath .. suffix)` 후 `SetTexCoord((x+0.5)/4096, ...)`. → `SetTexture`/`SetTexCoord`를 `hooksecurefunc`로 받아 키 `"<suffix>:<x>:<y>"`를 만들고 `ns.LeatrixKeys`로 지도 ID를 찾는다. 예: 놈리건 톱니바퀴의 전당 `"2:0:0"` = 226, 스트라솔름 십자군 광장 `"3:3072:1368"` = 317.
- 현재 버전은 게임 내장 타일(`Interface\WorldMap\...`) 경로를 쓰지 않는다(`bundledArt` 비어 있음). 타일 경로가 다시 쓰이면 `canvas.art`가 숨겨지므로 라벨도 숨겨진다 — 그 경우 지원 추가 필요.
- 전투 중 크기 값이 secret일 수 있어 `issecretvalue` 검사 (Leatrix의 `IsSecret`과 동일한 이유).

## 번역·글꼴

- 번역 우선순위: `labels.json`의 `text` 덮어쓰기 > Babble 공식 표기 > `tools/unofficial_names.json`(게임 데이터에 없는 이름의 임시 번역, 별도 파일로 분리).
- 번역: `labels.json`의 `name`(영문)으로 Babble에서 언어별 공식 표기를 가져온다. 영어와 같은 이름(대소문자 무시)이면 그 언어는 패치 없이 원본 유지. 언어별로 고치고 싶으면 `"text": {"koKR": ["줄1", "줄2"]}`.
- `uppercase_locales`(라틴·키릴)는 원본 지도처럼 대문자로.
- 줄 나누기: 영문이 2줄(`lines: 2`)이면 긴 번역을 가운데 공백에서 나눈다(빌드 시). 게임에서는 한 줄이 75% 미만으로 줄어들 상황이면 두 줄로 바꿔 본다(`Core.lua` Fit/SplitTwo). 그래도 넓으면 패치 폭(`mw`)에 맞게 축소.
- 글꼴: 기본은 그 언어의 게임 글꼴(koKR `Fonts\2002B.TTF`, 라틴 `FRIZQT__`, ruRU `FRIZQT___CYR`, zhCN `ARHei`, zhTW `bHEI00M`). `/mdmt font`로 제목/라벨 따로 바꿈(게임 글꼴 + LibSharedMedia). 로드 안 되는 파일은 목록에서 빠짐. **게임에서 실제 경로가 되는지 미확인**(Forever Fonts 폴더는 `.slug` 형식).
- 모양(크기·색·외곽선·그림자·glow)은 `Core.lua` `STYLES` → `/reload`. `build_labels.py`의 `PREVIEW_STYLES`/`PREVIEW_FONTS`는 미리보기 근사치라 같이 맞춘다.

## 작업 흐름

1. 게임에서 `/mdmt debug` 켜고 던전 지도를 열면 Leatrix 키와 지도 ID가 출력된다(`/mdmt status`로도 확인). `tools/leatrix_keys.json`에도 전체 목록이 있다.
2. `tools/labels.json`에 지도 ID와 라벨(`name`, `text_box`, `cover_box`, `style`, 필요하면 `lines`)을 추가. 좌표는 그 지도 그림(1024 x h) 기준 픽셀. 영문 이름이 Babble 키와 다를 수 있음(예: 지도 "Crusader's Square" → Babble "Crusaders' Square") → `python tools/babble.py`로 확인.
3. `python tools/build_labels.py --preview koKR,deDE` (Pillow, numpy 필요 — `py` 런처의 3.14엔 Pillow가 없고 `python`(D:\Util\Python314)에 있음. 지도 BLP와 Babble을 설치 경로에서 읽음). 번역이 없으면 `! <locale>: no translation` 경고.
4. `reference/preview_<지도ID>_<locale>.png`로 확인 → 게임에서 `/reload`, `/mdmt lang deDE`로 다른 언어도 확인.
5. `python tests/run_smoke_lupa.py` (시스템 Lua 없음, lupa로 실행)

## 남은 일 (우선순위)

1. 게임 내 실제 검증: 후킹, 키 계산, 위치, 줌/드래그, 층 전환, 전투 중 동작, `/reload`, **글꼴 경로(2002B 등) 로드 여부**, 다른 언어(`/mdmt lang`).
2. Dungeon Quest Atlas 게임 내 검증(월드맵 오버레이·메인 창·공격대 패널, 층 전환, 확대/이동). 라벨 65개(18장) 입력 완료(2026-11-30, BLACKMAW1은 지명 없음).
   - 게임 데이터에 없는(지도 제작자·커뮤니티가 붙인) 이름 9개: Main Unit, Matarius Cell, Depths of the Fallen Grove / the Elders / the Burrow / Forbidden Magic, The Path of the Shaper, Loris' Tar Pits, Isiz's Pillar. 확인 범위: Babble(게임 CSV 기반), Leatrix_Maps_Locale.lua, 설치된 애드온 전체, Wowhead·공략 사이트 검색. Forever엔 던전 지도가 없어 게임에서 노출되지 않음.
     → koKR은 **임시 번역**으로 표시(사용자 승인 2026-11-30): `tools/unofficial_names.json`에만 둔다. 생성된 Labels.lua에 `-- UNOFFICIAL` 주석과 `unofficial = { koKR = true }`, 빌드 출력에 목록, 게임에서 `/mdmt dump`에 "임시 번역" 표시. 공식 표기가 생기면 그 파일에서 지운다(공식 Babble이 항상 우선).
   - "MAXIMUM SECURITY UNIT"은 공식 지역명 "Maximum Security"(최고 보안 시설)로 연결.
3. Leatrix 클래식 지도: 79장 박스 측정 대신, 클라이언트의 언어별 블리자드 지도 타일을 Leatrix canvas 위에 겹치는 방안 검토(Leatrix 그림 1024x683 = 블리자드 1002x668의 1.022배로 보임; 보스 해골·제목 배너 처리 필요).
4. 패치 품질: 제목 배너가 평평한 판처럼 보임, 지붕 위 패치 경계. 현재는 지우개(주변 평균색 그라디언트 + 절차적 결·점·얼룩, 불규칙 가장자리) + 은은한 glow.
   - 2026-11-30 결정: Codex가 만든 '붙인 양피지 쪽지'(찢어진 가장자리·테두리·그림자, glow 없음, `Docs/codex-brief.md`) 스타일은 **사용자가 거절** → 지우개 방식 유지. 같은 방향을 다시 제안하지 말 것.
5. 옵션: 설정 창(지금은 `/mdmt`만), 라벨 투명도, 원문 툴팁.
6. 배포: CurseForge 설명(비공식, 지원 애드온 필요, 지도 그림은 원작자 소유), 릴리스 zip에는 `MiniDungeonMapTranslate/`만.

## 규칙

- UI 문구·주석은 한국어 OK, 코드 식별자는 영어. 사용자 메시지는 한국어 + 영어 병기(다국어 사용자).
- `Data/Labels.lua`, `Textures/Labels.tga`는 생성물 — 직접 수정하지 말고 `labels.json`/생성기를 고친다.
- Leatrix가 업데이트되면 `Docs/leatrix-internals.md`의 확인 목록부터 다시 본다.
