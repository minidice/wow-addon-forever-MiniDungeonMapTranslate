# MiniDungeonMapTranslate (프로젝트 폴더: MiniLeatrixMapsKor-Forever)

WoW Forever(클라이언트 Interface 16001)용 애드온. **던전 지도 애드온이 그리는 지도 위에서 영문 지명만 지우개 패치로 덮고, 게임 언어로 번역한 지명을 FontString으로** 그린다. 지도 애드온의 파일과 지도 그림은 건드리지 않는다.

- 설치 폴더 이름: `MiniDungeonMapTranslate` (이 저장소의 `MiniDungeonMapTranslate/` 폴더를 WoW `_forever_\Interface\AddOns\`에 복사·정션 링크)
- WoW 애드온 경로: `D:\Game\BattleNet\World of Warcraft\_forever_\Interface\AddOns`
- 지원 지도 애드온: Leatrix Maps (기준 버전 **1.60.38**, 2026-11-22), Dungeon Quest Atlas (**3.18**, 신규 Forever 던전만), DungeonJournal (Exehn, 폴더 `ForeverDungeonJournal`, **2.1.8**, 애드온 자체 그림을 쓰는 층만, 2026-11-30 추가 · 게임 내 미검증), Forever Dungeon Routes (Checkov23, 폴더 `ForeverDungeonRoutes`, **1.4.0**, 클래식 던전·공격대 타일 층, 2026-11-30 추가 · 게임 내 미검증), Beester's Dungeon Maps (beest_er, 폴더 `BeestersDungeonMaps`, **1.9.0**, 자체 그림 층만, 2026-11-30 추가 · 게임 내 미검증). 게임 내 테스트 목록: `Docs/test-checklist.md`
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
  MiniDungeonMapTranslate.toc (## OptionalDeps: Leatrix_Maps, DungeonQuestAtlas, ForeverDungeonJournal, LibSharedMedia-3.0)
  Data/Labels.lua             생성 파일 (직접 수정 금지): ns.Maps[게임 지도 ID], ns.LeatrixKeys, ns.Glow
  Fonts.lua                   언어별 게임 글꼴 후보 + LibSharedMedia, 로드 가능 여부 검사, 선택 저장
  Core.lua                    범용 렌더러(ShowLabels/LayoutLabels/HideLabels), STYLES, /mdmt 명령
  Sources/Leatrix.lua         Leatrix canvas 탐지·후킹 → 키 → 지도 ID → 렌더러 호출
  Sources/DungeonQuestAtlas.lua  DQA 지도 뷰(viewport.padMain == "PAD_NEXT_FLOOR") 탐색 → 첫 타일 SetTexture 후킹 → "dqa:<KEY>"
  Sources/DungeonJournal.lua  FDJ.RenderCustomDungeonMap 뒤 후킹 → ForeverDungeonJournalFrame.dungeonMapArtTiles[1] 그림 파일 이름
                              → SAME_AS(Leatrix와 같은 그림 → Leatrix 키) 또는 "dj:<파일 이름>"
  Sources/ForeverDungeonRoutes.lua  DR.MapView:UpdateArt 뒤 후킹 → 타일 층이면 view.canvas(1002x668, SetScale 줌)에
                              "fdr:<ID>" 또는 같은 ID의 Leatrix 라벨(279 제외)
  Sources/BeestersDungeonMaps.lua  _G.BeestersDungeonMapsView(첫 열기 때 생성 → 월드맵이 열려 있는 동안 0.5초 간격으로 찾음)
                              view.Left 텍스처 이름 <name>a → SAME_AS 또는 "bdm:<name>", 라벨은 view.Art(3:2 전체 그림)에
  Textures/Labels<N>.tga      생성 파일, 32bit RGBA 아틀라스 페이지 (가로 2048, 세로 2의 거듭제곱, 최대 2048): 라벨별 지우개 패치.
                              한 지도의 패치는 한 페이지에만 → 게임은 화면의 지도 페이지만 읽음. Data/Labels.lua 지도 항목의 `page`
  Textures/Glow.tga           생성 파일, 라벨 뒤 glow (64x32)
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

## 동작 원리: DungeonJournal (2.1.8 기준, Core/Journal.lua)

- 층 데이터(`DUNGEON_MAPS[...].floors`): `tiles = "Interface\\WorldMap\\..."`(클라이언트 언어별 게임 지도 → 이미 번역됨, 해골·배너는 `Media/MapPatches`로 덮음) 또는 `texture = "...\\Media\\<이름>"`(애드온 자체 영문 그림 → 우리가 번역). 게임 타일을 못 읽으면 `Media/Maps/<던전><층>` 영문 사본으로 대체하지만, 이 경우는 지원 안 함(사본은 Leatrix와 달리 지명 위치를 옮기지 않은 원본이라 데이터 없음).
- 자체 그림 24장 중 19장은 **Leatrix 그림과 픽셀 위치까지 같음**(DJ의 Exehn 편집본을 Leatrix가 쓰기 때문) → `Sources/DungeonJournal.lua` SAME_AS로 Leatrix 라벨 재사용. `Media/Maps/*Fresh`는 1002x668(Leatrix 1024x683과 같은 그림의 원래 크기, 비율 좌표라 그대로 맞음).
- 다른 5장은 `labels.json`의 `dj:<파일 이름>`: UpperBlackrockSpireMap, ShadowfangKeep313Fresh, AlcazPrisonMap2, DrownedCityAtalByzalMap, SunkenTempleMap(Leatrix 220에서 방 이름을 지운 판 → 제목만).
- 빌드에 DJ 그림이 필요: 설치 경로 `ForeverDungeonJournal/Media` 또는 환경 변수 `MDMT_DJ_DIR`(압축 푼 폴더). DJ가 업데이트되면 그림 비교(같은 그림인지)부터 다시 한다.

## 동작 원리: Forever Dungeon Routes (1.4.0 기준, MapView.lua)

- `DR = _G.ForeverDungeonRoutes`, `DR.MapView`는 창과 작은 지도가 같이 쓰는 지도 뷰 하나. `View:UpdateArt()`가 층 그림을 고른다: 클래식 층은 `DR.Floors[ID].tiles`(파일 ID 12개)를 **애드온 폴더의 타일 사본**(`tiles/<파일 ID>.blp`, Forever 1.60.1 게임 파일 그대로, 영문)으로 **모든 클라이언트에서** 그림 → 한국어 클라이언트에서도 영문. 신규 던전은 Santiago Reyes 그림(`maps/*.blp`)을 북쪽 위로 **회전**해 그리거나, 1.3.7부터 기본값인 게임 미니맵 그림(글자 없음)을 씀 → 둘 다 지원 안 함.
- 타일 층 69개 중 대부분은 Leatrix 그림과 같은 게임 지도(Forever 빌드 지도 = Leatrix가 쓴 것, 차이는 보스 해골뿐. 243 지명 이동·255 배너도 같음) → 같은 ID의 Leatrix 라벨을 그대로 씀(비율 좌표).
- 다른 12개는 `labels.json`의 `fdr:<ID>`: 213·221·291(Leatrix가 지운 제목 배너가 있음), 292, 279(옛 구조 통곡의 동굴), 311~314(그림자송곳니 다른 층), 1002295~1002297(검은바위 첨탑 층).
- 빌드에 FDR 파일 필요: 설치 경로 또는 환경 변수 `MDMT_FDR_DIR`(압축 푼 폴더, `Data/Floors.lua`와 `tiles/`).

## 동작 원리: Beester's Dungeon Maps (1.9.0 기준, DungeonMap.lua)

- 클래식 층은 게임 타일을 파일 ID로 그림 → 클라이언트 언어로 이미 번역됨(손대지 않음). 자체 그림 층은 1536x1024 그림을 `Media\Maps\<name>a`(1024 폭) + `<name>b`(512 폭) 두 텍스처로(`view.Left`/`view.Right`).
- 18장 중 17장은 이미 잰 그림과 같음(Santiago Reyes 그림 = Leatrix·DJ와 같은 그림의 고해상도) → SAME_AS. `st2`(가라앉은 사원 하층, 애드온 자체 제작)만 `bdm:st2`("Lower Level"은 임시 번역 koKR "하층").
- 1536 폭 그림은 Labels.lua에 `iw = 1024`로 써서(스타일 크기 기준) 글자 크기가 다른 지도와 같게 함. 좌표 비율은 실제 폭으로 계산.
- 빌드에 BDM 파일 필요: 설치 경로 또는 `MDMT_BDM_DIR`.

## 동작 원리: Leatrix (Leatrix_Maps.lua 1.60.38 기준)

- 4853행~: `ShowDungeonMaps` 블록. `dungeonArt` 테이블이 인스턴스별 슬라이스 `{map ID, level name, nil, x, y, nil, height, file}`를 정의. file은 `Leatrix_Maps_Dungeon_Art{"",2,3,4}.blp`의 접미사, 각 파일 4096x4096, 슬라이스는 1024 x height(기본 683). Art2~4는 게임 지도에서 보스 해골만 가린 것.
- 5541~5556행: `overlay = CreateFrame("Frame", nil, WorldMapFrame.ScrollContainer)` (+ `overlay.bg`), `canvas = CreateFrame("Frame", nil, overlay)`, `canvas.art = canvas:CreateTexture(nil, "ARTWORK")`. **전역 이름 없음** → `Sources/Leatrix.lua`의 `FindCanvas()`가 구조로 찾는다.
- 6140~6143행: `canvas.art:SetTexture(artPath .. suffix)` 후 `SetTexCoord((x+0.5)/4096, ...)`. → `SetTexture`/`SetTexCoord`를 `hooksecurefunc`로 받아 키 `"<suffix>:<x>:<y>"`를 만들고 `ns.LeatrixKeys`로 지도 ID를 찾는다. 예: 놈리건 톱니바퀴의 전당 `"2:0:0"` = 226, 스트라솔름 십자군 광장 `"3:3072:1368"` = 317.
- 현재 버전은 게임 내장 타일(`Interface\WorldMap\...`) 경로를 쓰지 않는다(`bundledArt` 비어 있음). 타일 경로가 다시 쓰이면 `canvas.art`가 숨겨지므로 라벨도 숨겨진다 — 그 경우 지원 추가 필요.
- 전투 중 크기 값이 secret일 수 있어 `issecretvalue` 검사 (Leatrix의 `IsSecret`과 동일한 이유).

## 번역·글꼴

- 번역 우선순위: `labels.json`의 `text` 덮어쓰기 > Babble 공식 표기 > `tools/unofficial_names.json`(게임 데이터에 없는 이름의 임시 번역, 별도 파일로 분리).
- **게임 지명 우선(2026-11-30)**: 빌드 시 Babble의 `Data/LocalizedNameIndexes_ClassicForever.lua`(Forever 클라이언트 AreaTable, 영문 이름 → ID 목록)에서 ID를 찾아 라벨에 `en`, `area = {ID...}`를 넣는다(`text` 덮어쓰기가 있으면 안 넣음). 게임에서는 표시 언어 = 클라이언트 언어일 때 `C_Map.GetAreaInfo(id)` 이름을 먼저 쓴다(`Core.lua` LabelText: ID들이 같은 이름을 줄 때만, 영어와 같으면 원본 유지, 대문자 언어는 UTF-8 대문자, 저장된 이름과 같으면 빌드 때 줄바꿈 유지). 없으면 저장된 문자열. `/mdmt dump`에 "게임 지명" 줄.
  - 범위: 던전 이름(제목)과 Forever 신규 지역 대부분은 AreaTable에 있음(340개 중 119개). **클래식 던전 안의 방 이름(The Hall of Gears 등)은 Forever AreaTable에 없음** → Babble 문자열 그대로.
  - **게임에서 GetAreaInfo가 이 ID들에 이름을 주는지 미확인**.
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
2. ~~Dungeon Quest Atlas 게임 내 검증~~ → **게임에서 적용 확인 완료(2026-11-30, 사용자 확인, 커밋 a1c7574 기준)**. 라벨 65개(18장), BLACKMAW1은 지명 없음. 이상이 보이면 월드맵 오버레이·메인 창·공격대 패널, 층 전환, 확대/이동 순으로 다시 본다.
   - 게임 데이터에 없는(지도 제작자·커뮤니티가 붙인) 이름 9개: Main Unit, Matarius Cell, Depths of the Fallen Grove / the Elders / the Burrow / Forbidden Magic, The Path of the Shaper, Loris' Tar Pits, Isiz's Pillar. 확인 범위: Babble(게임 CSV 기반), Leatrix_Maps_Locale.lua, 설치된 애드온 전체, Wowhead·공략 사이트 검색. Forever엔 던전 지도가 없어 게임에서 노출되지 않음.
     → koKR은 **임시 번역**으로 표시(사용자 승인 2026-11-30): `tools/unofficial_names.json`에만 둔다. 생성된 Labels.lua에 `-- UNOFFICIAL` 주석과 `unofficial = { koKR = true }`, 빌드 출력에 목록, 게임에서 `/mdmt dump`에 "임시 번역" 표시. 공식 표기가 생기면 그 파일에서 지운다(공식 Babble이 항상 우선).
   - "MAXIMUM SECURITY UNIT"은 공식 지역명 "Maximum Security"(최고 보안 시설)로 연결.
3. Leatrix 전체 지도 측정 완료(2026-11-30, 게임 내 미검증): Leatrix 그림 79장 모두 라벨 입력(Leatrix 275개 + 기존 → 전체 340개, 95장). 213 불의 심장부는 그림에 글자가 없음.
   - 서브에이전트 8개가 `tools/measure.py`로 측정 → `reference/measure/frag_L1..8.json` → labels.json에 합침. 영문 3줄 라벨은 `lines: 2`로.
   - 그림 가장자리의 작은 제작자 표기("... - WORLD OF WARCRAFT FOREVER", 신규 던전 그림)는 지명이 아니라서 지우지 않음.
   - 게임 데이터에 없는 층 이름(Gordok Commons, Graveyard, Armory, Cathedral)은 Leatrix_Maps_Locale.lua의 10개 언어 번역을, Naxxramas "Center"는 koKR "중앙"을 **임시 번역**으로 `unofficial_names.json`에 추가.
   - 2026-11-30 결정: 클라이언트의 언어별 게임 지도 타일을 Leatrix canvas에 겹치는 방식은 구현까지 해 봤으나 **사용자가 거절** → 되돌림(커밋 안 함). 같은 방향을 다시 제안하지 말 것.
     - 이유: Leatrix가 지명 위치를 옮기거나 배너를 고친 지도가 있어 겹치면 어긋남, 46장을 일일이 확인하기 어려움.
     - 조사 결과(박스 측정에 참고): Leatrix 클래식 그림 = 게임 지도 1002x668을 1024x683으로 늘린 것 + 보스 해골 지움. 일부 지도는 제목 배너 삭제(213·221·291 등), 255는 상층 구역 삭제·배너를 LOWER BLACKROCK SPIRE로 변경, 243은 THE GRIM GUZZLER·THE DOMICILE 위치 이동. DQA `Art/Maps/<ID>_1..12.blp`에 영문 게임 지도 사본이 있어 비교에 쓸 수 있다.
4. 패치 품질: 제목 배너가 평평한 판처럼 보임, 지붕 위 패치 경계. 현재는 지우개(주변 평균색 그라디언트 + 절차적 결·점·얼룩, 불규칙 가장자리) + 은은한 glow.
   - 2026-11-30 결정: Codex가 만든 '붙인 양피지 쪽지'(찢어진 가장자리·테두리·그림자, glow 없음, `Docs/codex-brief.md`) 스타일은 **사용자가 거절** → 지우개 방식 유지. 같은 방향을 다시 제안하지 말 것.
5. 옵션: 설정 창(지금은 `/mdmt`만), 라벨 투명도, 원문 툴팁.
6. 배포: CurseForge 설명(비공식, 지원 애드온 필요, 지도 그림은 원작자 소유), 릴리스 zip에는 `MiniDungeonMapTranslate/`만.

## 규칙

- UI 문구·주석은 한국어 OK, 코드 식별자는 영어. 사용자 메시지는 한국어 + 영어 병기(다국어 사용자).
- `Data/Labels.lua`, `Textures/Labels<N>.tga`, `Textures/Glow.tga`는 생성물 — 직접 수정하지 말고 `labels.json`/생성기를 고친다.
- Leatrix가 업데이트되면 `Docs/leatrix-internals.md`의 확인 목록부터 다시 본다.
