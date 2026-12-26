# MiniDungeonMapTranslate (프로젝트 폴더: MiniLeatrixMapsKor-Forever)

WoW Forever(클라이언트 Interface 16001)용 애드온. **던전 지도 애드온이 그리는 지도 위에서 영문 지명만 지우개 패치로 덮고, 게임 언어로 번역한 지명을 FontString으로** 그린다. 지도 애드온의 파일과 지도 그림은 건드리지 않는다.

- 설치 폴더 이름: `MiniDungeonMapTranslate` (이 저장소의 `MiniDungeonMapTranslate/` 폴더를 WoW `_forever_\Interface\AddOns\`에 복사·정션 링크)
- WoW 애드온 경로: `D:\Game\BattleNet\World of Warcraft\_forever_\Interface\AddOns`
- 지원 지도 애드온: Leatrix Maps (기준 버전 **1.60.39**, 2026-12-02 설치 확인; 1.0.0은 1.60.38), Dungeon Quest Atlas (**4.02**, 신규 Forever 던전만), DungeonJournal (Exehn, 폴더 `ForeverDungeonJournal`, **3.0.3**, 애드온 자체 그림을 쓰는 층만), Beester's Dungeon Maps (beest_er, 폴더 `BeestersDungeonMaps`, **1.9.0**, 자체 그림 층만) — **4개 모두 게임에서 확인 완료(2026-11-30, 사용자, 1.0.0)**. 1.1.0(2026-12-02)에 추가, **게임 내 미확인**: Forever Dungeon Routes (Checkov23, **1.6.1**, 클래식 타일 층 + 북쪽 위로 돌린 신규 던전 그림), NeedRoll (CurseForge flowmotion_X, TOC 작성자 mikebvs, **v2.4.0**, 클래식 + 신규 던전 그림). **OpenMap**(CurseForge 1735937, **v0.8.17**, 클래식 + 신규 던전 그림)은 1.2.1(2026-12-07)에 추가, **게임에서 확인 완료(2026-12-07, 사용자)**. **1.2.0(2026-12-03)**: Leatrix Maps·NeedRoll 던전 지도에 내 위치 표시(게임에서 확인 완료, 사용자). **2026-12-11 전체 점검**: Leatrix 1.60.41, DQA 4.05, DJ 3.0.6, BDM 1.10.4(이제 설치됨), FDR 1.7.0, NeedRoll v2.5.2로 업데이트 → 기존 그림 모두 같음(check_pictures), 후킹하는 구조도 모두 그대로(코드 확인). 새 그림은 FDR 공격대 지도 5장뿐(아래 FDR 절). **내 위치 표시: 게임 빌드 71309(2026-12-05)부터 인스턴스 안 `C_Navigation.GetDistance`가 nil → 2026-12-11 화면 방식으로 새로 씀(아래 Position 절, 게임에서 미확인)**. DQA·FDR도 `C_Navigation.GetFrame` 화면 위치 + 카메라 역산으로 바꿈. FDR 1.7.0은 GPL-3.0(1.6.x까지 MIT) → **2026-12-12 사용자 결정으로 이 애드온도 GPL-3.0-or-later로 바꾸고**(LICENSE, MiniDungeonMapTranslate/LICENSE.txt, toc X-License) FDR 1.7.0 Projection.lua의 화면 가장자리 표시 모형을 옮겨 씀(Position.lua `ShowPlace`). DQA(All Rights Reserved) 코드는 여전히 참고 안 함. **1.2.2(2026-12-12) 릴리스**: 화면 방식 위치(Leatrix에서 게임 확인 완료) + 가장자리 표시, GPL-3.0-or-later, FDR 공격대 지도, DQA 4.11. **2026-12-12 전체 점검**: DQA 4.11, DJ 3.0.7, NeedRoll v2.5.4, OpenMap v0.8.18로 업데이트(Leatrix·BDM·FDR은 그대로, 7개 모두 CurseForge/GitHub 최신과 같음, FDJ는 온라인 확인 불가) → **DQA 4.11이 신규 던전 그림 18장을 모두 Leatrix 1.60.41 그림(픽셀까지 같음)으로 바꿈** → `dqa:` 라벨 16개 삭제, `Sources/DungeonQuestAtlas.lua` PICTURES로 Leatrix 라벨 재사용(BLACKMAW1·SHAPERS2도 이제 라벨 있음). 다른 그림·후킹 구조는 그대로. 새 공격대 지도는 없음(NeedRoll: 하이잘·지하굴 지도 아직 없음, DQA 공격대 지도는 오닉시아 게임 지도뿐, DJ·BDM은 지도 없음). **2026-12-13 점검(1.2.3)**: DJ 3.0.8만 바뀜 → 하이잘 정상 공격대 지도 4장(`Media/HyjalSummit*Map.tga`, Santiago Reyes 새 그림, FDR 그림과 다름) → `dj:HyjalSummit*` 라벨 15개. Avuuna's Nest는 번역 자료 없음(영문 유지), Southern Peaks·Verdant Labyrinth는 FDR과 같이 `area`. 지하굴 지도는 DJ에 아직 없음. 다른 6개는 버전·그림 그대로(온라인도 최신). **2026-12-13 두 번째 점검(1.2.4)**: Leatrix 1.60.42(하이잘 정상 `2981`~`2981_4`, Art6 2048x2048; 지하굴 `3052`, Art7 1024x1024, 게임 미니맵으로 만든 **임시 지도**라 제목만 → 그려진 지도로 바뀌면 다시 재기), DQA 4.12(HYJAL~HYJAL4) 추가. **하이잘 4장은 Leatrix·DQA·DJ가 같은 그림** → `dj:HyjalSummit*` 라벨을 Leatrix 키로 바꿈. 후킹 구조는 그대로. 새 공격대는 위치 데이터가 없어 내 위치 표시 안 함. **2026-12-14 점검(1.2.5)**: DQA 4.13, DJ 3.0.9, NeedRoll v2.6.0(그림·구조 그대로)으로 업데이트, 나머지 4개는 최신 그대로. 지하굴 3장은 DQA(`BARROW`~`BARROW3`)와 DJ가 같은 Santiago 그림 → `dj:BarrowDeeps*` 라벨을 DQA도 씀. Leatrix 지하굴(`3052`)은 아직 임시 지도. 감방 이름 4개는 번역 자료 없음(영문 유지), '... Entrance'는 공식 지명 + 입구(임시 번역). **2026-12-15 점검(1.2.6)**: Leatrix 1.60.43, DQA 4.14, DJ 3.0.10, FDR 1.7.1, OpenMap v0.8.19(BDM·NeedRoll 그대로, 7개 모두 CurseForge 최신과 같음). Leatrix 지하굴이 그려진 지도 3장(`3052`~`3052_3`, Art7이 **2048x2048**로 커짐)이 됐고 DJ·DQA 지하굴과 픽셀까지 같음 → `dj:BarrowDeeps*` 라벨을 Leatrix 키로 바꿈. Leatrix 키 계산은 이제 파일 크기를 슬라이스 폭(1024)에서 계산(`Sources/Leatrix.lua` FileSize, 고정 표는 예비). DJ 3.0.10: 검은바위 첨탑 하층 1·2층이 `LowerBlackrockSpireEntrance`(옛 2층 + 표시 하나, `dj:LowerBlackrockSpire2` 라벨 이름을 바꿈)로 합쳐지고 새 층 `LowerBlackrockSpireUrok`(`dj:` 라벨 2개). 후킹 구조는 모두 그대로. **2026-12-17 점검(릴리스 없음)**: DQA 4.16, DJ 3.0.11, FDR 1.7.2, OpenMap v0.8.19.1(Leatrix·BDM·NeedRoll 그대로, 7개 모두 CurseForge 최신). DJ가 자체 그림을 모두 TGA → BLP로 바꾸고 경로에 `.blp`를 붙임 → 우리 소스는 확장자를 떼서 영향 없음(테스트 추가), `check_pictures.py`의 DJ 경로 패턴만 고침. 그림은 압축만 달라짐(옛 판 3장은 BDM·FDR·OpenMap 사본과 차이 0, DJ에만 있는 5장은 라벨 상자 겹쳐 확인) → 다시 빌드하면 패치 색이 최대 10/255 달라질 뿐이라 생성 그림은 1.2.6 그대로 둠(다음 릴리스 빌드 때 바뀜). NeedRoll 달라란(옛 판, 원래 1~4픽셀 어긋남)이 기준 그림 압축 때문에 LABELS로 걸림 → 확인 후 기록. DQA 4.16 위치 계산기는 다른 애드온이 길 안내를 바꾸면 멈춤(`Locator.Rival`), 우리는 DQA가 돌면 양보 → 서로 막히지 않음. DJ 워터마크(`DrawMapWatermark`, 확대 때 흐린 "DJ")·`grafts`는 게임 지도 층(스칼로맨스 등)에만. **2026-12-18 점검(릴리스 없음)**: Leatrix 1.60.44(Gemfall 음소거 버튼만, 던전 지도 코드는 줄 위치만 바뀜: overlay 7277행, SetTexCoord 7970행), DJ 3.0.12, NeedRoll v2.6.1(7개 모두 CurseForge 최신) → 그림 모두 같음, 후킹 구조 그대로(NeedRoll 월드맵 핀 레이어는 .tiles/.pins가 없어 우리 탐색에 안 걸림). **2026-12-19 점검(1.2.7에 들어감)**: NeedRoll v2.6.2가 공격대 지도 7장 추가(`BarrowDeeps*` 3, `HyjalSummit*` 4) = Leatrix 그림과 같음(감방 층의 "ENFEEBLEMENT" 오타 수정과 최정상의 소용돌이 표시 위치만 다름, 패치가 덮는 것 확인) → PICTURES에 Leatrix 키로 연결, 라벨·그림은 그대로. FDR 1.7.3, OpenMap v0.8.19.2, Beester's 새 데이터(버전 표기는 1.10.4 그대로)는 영향 없음. 통합 검사 도구 `tools/check_all.py` 추가. **2026-12-26 점검(1.2.7)**: CurseForge에는 1.2.6까지 올라가 있어서 12-19분과 합쳐 1.2.7 하나로 정리(한때 1.2.8로 커밋 af96ffd).: Leatrix 1.60.47(던전 지도 코드 그대로, check_all의 Leatrix 감시 패턴이 다른 기능의 `local canvas =`까지 잡아서 정확한 줄로 좁힘, `Leatrix_Maps_Masks`는 월드맵 지역 마스크), DQA 4.19, DJ 4.0.2, FDR 1.8.0, NeedRoll v2.6.4, Beester's 새 데이터. **FDR 1.8.0이 공격대 지도를 자체 그림 5장 → Santiago 그림 7장(`maps/raid_*`, Leatrix 그림과 같음, 북쪽 위로 돌려 그림)으로 바꿈** → PICTURES에 Leatrix 키, `fdr:barrowdeeps` 등 라벨 5개 삭제(`raid_hyjalsummit_rootspire` 층 = 에메랄드 전실 그림 `2981_3`). FDR `Locator:Get`은 이제 예측 위치(반환 형태 같음). **DQA 4.17~4.19의 신규 던전·공격대 그림 25장은 256 타일마다 위아래가 뒤집혀 저장됨**(같은 형식의 클래식 사본은 정상, DQA 코드도 뒤집지 않음 → 게임에서도 뒤집혀 보일 가능성, 게임 미확인) → DQA 쪽 문제로 보고 우리 라벨은 그대로, 검사 기록에는 받아들임(DQA가 고치면 다시 걸림). 게임 내 테스트 목록: `Docs/test-checklist.md`
- GitHub: https://github.com/minidice/wow-addon-forever-MiniDungeonMapTranslate (공개 저장소)
- 언어: Babble에 있는 10개(deDE esES esMX frFR itIT koKR ptBR ruRU zhCN zhTW). enUS/enGB는 할 일 없음 — 단 Forever Dungeon Routes가 10° 이상 돌려 그린 그림에서는 영문을 똑바로 다시 씀(1.1.0).
- 이름 변경 이력: 2026-11-30 MiniLeatrixMapsKor → MiniDungeonMapTranslate (배포 전이라 SavedVariables 이전 없음)
- MiniAtlasLootCompact와는 별개 프로젝트

## 절대 지킬 것 (배포 조건)

1. **원본 지도 픽셀을 패치에 넣지 않는다.** 패치는 `tools/build_labels.py`가 새로 생성한다(주변 평균색 샘플링 + 절차적 양피지, 글자 없음). 원본 지도를 잘라 붙이거나 inpaint한 결과를 배포하면 Santiago Reyes(신규 던전 지도)와 Exehn(DungeonJournal 편집본)의 허락이 필요해진다.
2. `reference/`에는 지도 그림이 들어간 미리보기가 있다. **git과 배포 zip에서 제외**한다(.gitignore 처리됨). 스크린샷을 배포 페이지에 쓰는 건 일반적인 수준이면 괜찮다.
3. 지도 애드온 내부 구조가 예상과 다르면 **오류 없이 조용히 비활성**(pcall, 재시도 후 포기). 그쪽으로 버그 제보가 가지 않게 한다.
4. 배포 직후 지원하는 지도 애드온 작성자에게 알리고, 원치 않거나 직접 번역을 지원하면 내린다 → `Docs/release-and-permissions.md`.
5. **다른 사람에게 보내는 메시지 초안·허가 메모는 공개 저장소에 올리지 않는다.** `Docs/release-and-permissions.md`는 로컬 전용(.gitignore). 2026-11-30에 이 파일이 공개 저장소 기록에 있어서 사용자 요청으로 **기록에서 지우고 강제 푸시**함(커밋 번호가 모두 바뀜, 이전 번호 → 새 번호: 1b14711→a699acf, a1c7574→7442cc2, 769c59b→be9921c, 58e9499→bc5d27f, bd9372f→b99cb7d, f28da16→09f8317). 비슷한 문서를 새로 만들 때도 먼저 .gitignore에 넣는다.

## 구조

```
MiniDungeonMapTranslate/      ← 실제 애드온
  MiniDungeonMapTranslate.toc (## OptionalDeps: Leatrix_Maps, DungeonQuestAtlas, ForeverDungeonJournal, BeestersDungeonMaps, ForeverDungeonRoutes, NeedRoll, OpenMap, LibSharedMedia-3.0)
  Data/Labels.lua             생성 파일 (직접 수정 금지): ns.Maps[게임 지도 ID], ns.LeatrixKeys, ns.Glow
  Fonts.lua                   언어별 게임 글꼴 후보 + LibSharedMedia, 로드 가능 여부 검사, 선택 저장
  Core.lua                    범용 렌더러(ShowLabels/LayoutLabels/HideLabels), STYLES, /mdmt 명령
  Position.lua                던전 안 내 위치(비행 조련사 표시의 화면 위치 → 카메라 → 위치, 옛 클라이언트는 거리. 지도 위 표시). Leatrix·NeedRoll만
  Options.lua                 설정 창(게임 설정 > 애드온), /mdmt pos, /mdmt config
  Data/Position.lua           생성 파일(tools/build_position.py): ns.TaxiNodes, ns.PositionMaps[라벨 키]
  Textures/PlayerDot.tga, PlayerArrow.tga  생성 파일(build_position.py): 위치 표시(화살표는 게임 MinimapArrow가 없을 때만)
  Sources/Leatrix.lua         Leatrix canvas 탐지·후킹 → 키 → 지도 ID → 렌더러 호출
  Sources/DungeonQuestAtlas.lua  DQA 지도 뷰(viewport.padMain == "PAD_NEXT_FLOOR") 탐색 → 첫 타일 SetTexture 후킹 → `Art\Maps\<KEY>_1` → PICTURES(4.11부터 Leatrix 그림과 같음 → Leatrix 라벨 키)
  Sources/DungeonJournal.lua  FDJ.RenderCustomDungeonMap 뒤 후킹 → ForeverDungeonJournalFrame.dungeonMapArtTiles[1] 그림 파일 이름
                              → SAME_AS(Leatrix와 같은 그림 → Leatrix 키) 또는 "dj:<파일 이름>"
  Sources/BeestersDungeonMaps.lua  _G.BeestersDungeonMapsView(첫 열기 때 생성 → 월드맵이 열려 있는 동안 0.5초 간격으로 찾음)
                              view.Left 텍스처 이름 <name>a → SAME_AS 또는 "bdm:<name>", 라벨은 view.Art(3:2 전체 그림)에
  Sources/ForeverDungeonRoutes.lua  DR.MapView:UpdateArt 뒤 후킹 → artSource "tiles"(ns.GameMapKey) / "picture"(PICTURES, 회전 place)
  Sources/NeedRoll.lua        구조로 지도 뷰 탐색(.clip/.canvas/.pins/.tiles 12개) → 첫 타일 SetTexture 경로 → CLASSIC/PICTURES
  Sources/OpenMap.lua         _G.OpenMapDungeonView(첫 열기 때 생성) view.floors[view.floor].tiles[1] 경로 → CLASSIC(영문 게임 지도 사본) / PICTURES, 라벨은 view.page에
  Textures/Labels<N>.tga      생성 파일, 32bit RGBA 아틀라스 페이지 (가로 2048, 세로 2의 거듭제곱, 최대 2048): 라벨별 지우개 패치.
                              한 지도의 패치는 한 페이지에만 → 게임은 화면의 지도 페이지만 읽음. Data/Labels.lua 지도 항목의 `page`
  Textures/Glow.tga           생성 파일, 라벨 뒤 glow (64x32)
tools/
  labels.json                 ★ 라벨 원본 데이터 (게임 지도 ID별: 영문 name, 박스, style, lines, 언어별 text 덮어쓰기)
  babble.py                   LibBabble-SubZone(설치된 Atlas 안) 번역 읽기. `python tools/babble.py "King's Square"`
  unofficial_names.json       게임 데이터에 없는 지명의 임시 번역(언어별). 공식 표기가 생기면 삭제
  build_labels.py             패치 생성 + 번역 채우기 + 아틀라스 + Labels.lua + reference 미리보기
  check_all.py                ★ 지도 애드온 업데이트 점검을 한 번에: 버전(CurseForge)·바뀐 파일·그림·우리가 의존하는 코드(WATCH 표) → addons.json
  check_pictures.py           지원 애드온의 그림이 라벨을 잰 그림과 같은지 검사 (애드온 업데이트 때마다) → pictures.json(해시)
  build_position.py           Forever Dungeon Routes 1.6.1(MIT, 1.7.0부터 GPL이라 거부) Data에서 위치 데이터 생성(설치 경로 또는 MDMT_FDR_DIR) + 표시 텍스처
  leatrix_keys.json           Leatrix의 모든 던전 지도 이미지 목록 (87개: 지도 ID, 키, 높이)
  measure.py                  박스 측정 도우미: grid(격자·확대), refine(밝은 글자 박스 힌트), overlay(박스 확인) → reference/measure/
tests/smoke_test.lua          WoW API 목업 검증 (python tests/run_smoke_lupa.py로 실행)
Docs/                         조사 내용, Codex 작업 지시서, 배포/허가 메모
CHANGELOG.md                  버전별 변경 내역(영어 + 한국어) → CurseForge 업로드 때 그 버전 부분을 붙여 넣음
reference/                    (git 제외) 미리보기
```

### 범용 구조
- 라벨 데이터 키는 **그림 단위**: `"226"` = 게임 지도 ID의 Leatrix 그림(1024 x h), `"dj:<파일>"`, `"bdm:<이름>"`, `"fdr:<ID>"`(게임 지도 사본인데 Leatrix 그림과 다른 것), `"nr:<Name>"`. 좌표는 그 그림 대비 비율, `iw`(그림 폭)로 스타일 크기를 맞춘다.
- `ns.ShowLabels(frame, key, place)`: place가 있으면 그림이 돌려져 그려진 것 → `place.ToFrame(u, v)`로 위치 계산, 지우개는 Line으로 회전, 글자는 똑바로. `ns.SetLabelsAlpha(frame, a)`: 지도 그림 투명도 따라가기. `ns.SetLabelsLayer(frame, "BORDER")`: 지도 그림이 BACKGROUND이고 그 애드온의 강조 표시가 BORDER에 있으면 패치를 BORDER −3/−2에(기본 ARTWORK 6/7). 0.5° 미만으로 돈 place는 Line 대신 보통 패치(`place.flat`). place가 있으면 frame 크기는 쓰지 않음.
- Dungeon Quest Atlas: 신규 던전·공격대 그림(`Art/Maps/<KEY>_1..12.tga`)은 4.11부터 Leatrix 그림과 같음 → PICTURES(지하굴은 DJ 그림과 같음 → `dj:` 라벨). **4.13부터 클래식 던전도 모든 클라이언트에서 자체 영문 사본**(`Art/Maps/<지도 ID>_1..12.blp`, 4.12까지는 클라이언트의 언어별 게임 지도, 오닉시아 248만 항상 사본) → `dqa:<지도 ID>` 라벨이 있으면 그것, 없으면 `ns.GameMapKey`. `dqa:` 라벨은 지명 위치가 공용 라벨과 다른 3장: 243·255(Leatrix가 지명을 옮김. 255는 제목이 "BLACKRCKROCK SPIRE"로 깨져 있고 Hall of Binding 글자가 잘려 있음), 279(사본에 방 이름이 있음). 나머지 사본은 FDR 사본과 보스 해골만 다름.
- 소스(Sources/*.lua)는 "이 프레임 = 지도 ID N의 지도 그림 전체"를 알아내서 `ns.ShowLabels(frame, mapID)` / `ns.LayoutLabels(frame)` / `ns.HideLabels(frame)`만 부른다. `ns.RegisterSource{ name, Init, Refresh, Status }`.
- 다른 애드온이 같은 게임 지도를 다른 크기·여백으로 그리면 소스 쪽에서 프레임/좌표 변환이 필요할 수 있다(그때 ShowLabels에 영역 인자 추가 검토).
- 라벨은 지도 프레임의 region이라 핀(자식 프레임)보다 아래에 그려진다. 지우개·glow는 ARTWORK 6/7(지도 텍스처 ARTWORK 0 위), 글자는 OVERLAY.
- 게임에서 확인된 함정(2026-11-30): `SetWordWrap(false)`면 "a\nb"가 "a..."로 잘림 → 쓰지 않는다. 글꼴을 바꾸면 글자색이 초기화되는 것으로 보임 → `SetFont` 뒤에 매번 `SetTextColor`. 화면 상태는 `/mdmt dump`로 확인.
- 확대·축소 후 본문이 외곽선 복사본 밑으로 깔리던 문제(2026-11-30): 같은 레이어의 FontString은 sublevel보다 '마지막으로 바뀐 것'이 위에 그려지는 것으로 보임 → 크기 측정은 숨긴 측정용 FontString으로 하고, 복사본 → 본문 순서로 한 번씩만 적용(`LayoutText` Apply). 테스트가 `touch` 순서로 검사.

## 동작 원리: 던전 안 내 위치 (Position.lua, 2026-12-03 추가, **게임에서 확인 완료(2026-12-03, 사용자)**)

- 사용자 요청: Leatrix Maps·NeedRoll 던전 지도에는 내 위치가 안 나옴(DJ·FDR·DQA는 나옴) → 그 두 애드온 지도로 열렸을 때만 표시, 설정으로 지도 애드온별 끄기, **기본 켜짐**(사용자 결정). 다른 애드온 지도에는 관여 안 함.
- 던전 안에서는 `UnitPosition`이 nil이고 Forever에는 던전 uiMap이 없음 → FDR·DQA와 같은 방식: `C_SuperTrack.SetSuperTrackedMapPin(TaxiNode, id)`로 비행 조련사를 번갈아 추적하고 `C_Navigation.GetDistance()`를 읽어 최소제곱(가우스-뉴턴, 높이 시작값 4개)으로 위치 계산. 코드는 새로 씀(FDR Locator.lua 일부가 OneForAll 코드를 거의 그대로 따르고 그 라이선스가 불분명해서 방식만 참고). **DQA는 All Rights Reserved라 코드 참고 안 함.**
- 데이터는 FDR **1.6.1**(MIT, Checkov23)의 TaxiNodes·Floors(게임 UiMapAssignment 사각형)·Pictures(Santiago 그림의 world→uv 변환)·Dungeons(instanceID) → `Data/Position.lua`(MIT 고지 포함). **FDR 1.7.0부터 GPL-3.0** → `build_position.py`는 MIT가 아닌 FDR이면 멈춤(1.6.1 압축 푼 폴더를 `MDMT_FDR_DIR`로, 또는 지금 파일 유지). 키는 라벨 키와 같음(게임 지도 ID / Leatrix 그림 키). 82장 중 `3001_2`(오색 돌무지 확대 그림)만 데이터 없음. Leatrix 279(통곡의 동굴, 다시 그린 그림)는 위치 표시 안 함. NeedRoll 자체 그림(`nr:`)도 없음.
- 세션: 그 지도가 보이고 설정이 켜져 있고, 지도의 instance = 현재 instance, 전투·죽음 아님일 때만. 시작 때 추적 상태(퀘스트·핀·웨이포인트·콘텐츠·비네트) 기록 → 끝날 때 돌려줌. 세션 중 길 안내 표시(SuperTrackedFrame) 투명. 남이 추적을 바꾸면(SUPER_TRACKING_CHANGED가 우리 비행 조련사가 아님) 세션 종료·5초 쉼, 그 선택 유지.
- **화면 방식(2026-12-11, 게임 빌드 71309부터 인스턴스 안 `GetDistance`가 nil이라 새로 씀, 게임에서 미확인)**: `C_Navigation.GetFrame`이 있으면 이 방식(세션 중 `GetDistance`가 숫자를 4번 주면 그 게임 세션은 거리 방식으로 돌아감). 우리 진영 비행 조련사 전부를 후보로, 하나씩 추적 → 2프레임 뒤 표시(`GetFrame():GetCenter()` × 유효 배율) 읽기, 무효는 버림, 이전 표시와 1픽셀 이하로 같으면 아직 안 바뀐 것으로 보고 기다림(6프레임 **그리고** 0.15초 넘으면 다음, 가장자리 표시는 그때 받음). **가장자리에 붙은 표시도 씀**(2026-12-12): 게임에서 표시 대부분이 화면 아래(카메라 뒤)·옆·위 가장자리에서 8픽셀(768 높이) 안에 붙어 있었고, `WasClampedToScreen`은 화면 안 표시에도 true → 가장자리는 위치로 판단(가장자리에서 max(표시 크기/2, 1.2% 높이)+2 픽셀). 가장자리 표시의 위치는 FDR 1.7.0 모형(`ShowPlace`: 위·아래는 중심으로 향한 선 위, 옆은 돌수록 옆 가장자리를 따라 내려가고 뒤는 아래 가장자리를 따라 중앙으로; 안쪽 거리는 그 바퀴 가장자리 표시의 중앙값)으로 잔차 계산. 서서는 화면 안 12개(또는 후보 전부), 걸을 때 8개 중 화면 안 3개 이상 모이면 핀홀 카메라(위치 3 + 좌우·위아래)를 맞춤: 지난 카메라에서 LM → 안 맞으면 좌우 36 × 위아래 13 격자(카메라 위치는 선형 최소제곱) 상위 3개를 LM, 가장 어긋난 표시를 빼며 다시 맞춤. 한 프레임에 한 단계씩.
  - **초점거리는 맞추지 않고 고정**(리뷰 2026-12-11): 비행 조련사가 수백~수천 야드 밖이라 초점거리와 카메라 거리가 서로를 대신함 → 초점거리를 같이 맞추면 0.3픽셀 잡음에도 평균 5야드·최악 28야드, 걸을 때 초점거리 1% 오차 = 13~44야드 어긋남인데 오차 지표로는 안 걸림. 값은 `cameraFov` 설정에서(세로 반각 = 0.3 × 설정, **게임에서 맞는지 미확인**). 서서 따로 초점거리까지 맞춘 값이 1% 안으로 확실하고 5번이 0.5% 안으로 일치하며 지금 값과 다르면 그 값으로 바꿈(배운 값, `/mdmt pos`에 "focal length N % of the setting's", cameraFov가 바뀌면 버림).
  - 받아들이는 조건: 오차 3픽셀(걸을 때 8, 가장자리 표시가 있으면 6/10, 1080 높이 기준), 격자 탐색은 화면 안 표시 3개 이상(지난 카메라에서는 1개), 초점거리 배우기는 화면 안 표시 8개 이상만으로, 위치 불확실성(JᵀJ 역행렬, 잡음 max(오차, 0.5픽셀)) 5야드(걸을 때 10) 이하("unsure"), 위아래 1.5 rad 이하, 던전 층·그림 범위(`ns.PositionMaps`) ± 150야드 안("outside the dungeon").
  - 한 바퀴의 표시는 4초 지난 것, 멈춘 뒤인데 멈추기 전 것은 버림. 걷기 시작/멈춤 때 진행 중 바퀴 버림. 세션 시작 때 쉬는 시간 초기화.
  - 화면 방식 세션의 "우리 비행 조련사"는 마지막으로 우리가 추적한 하나뿐(진영 전체를 우리 것으로 보면 플레이어가 고른 비행 조련사를 덮어씀).
  - 캐릭터 = 카메라 앞 `GetCameraZoom` 야드(벽에 밀린 카메라는 오차, 알려진 한계). 서서 실패하면 쉬는 시간이 2초씩 늘어남(최대 10초). 카메라가 아래를 많이 보면 비행 조련사(지평선 근처)가 화면 위로 벗어나 위치 없음(알려진 한계). 표시 위치가 정수 픽셀로 반올림되면 정확도가 떨어짐(게임에서 확인 필요).
  - 시뮬레이션 테스트(0.3픽셀 잡음): 서서 약 1초에 0.3야드, 걸을 때 최대 2.1야드, 초점거리 3% 다른 게임에서 배운 뒤 1.4야드, 한 프레임 최대 12ms(lupa). 화면 안 4개 + 나머지 가장자리: 약 2초에 0.2야드, 한 프레임 최대 5ms. DQA 방식(화면 안 표시만, 6 미지수)과 같은 계열이지만 DQA 코드는 참고 안 함.
- 거리 방식(`GetFrame`이 없는 클라이언트, 옛 방식) 측정: 먼저 "호출 안에서" 한 바퀴(전환 직후 거리가 바로 바뀌면) 6개 → 5개 이상·오차 4야드 이하면 위치. 두 번 실패하면 이후 그 게임 세션은 하나씩(전환 후 0.1초 뒤 읽기, 0.7초 응답 없으면 다음). 서서 위치를 찾으면 전환 멈춤(끊김 방지). 36번 연속 무응답이면 정지.
- **FDR과 다른 점**: FDR은 월드맵이 열려 있으면 세션을 안 돌림(추적이 바뀌면 퀘스트 상세가 닫힘, FDR GitHub issue 3). Leatrix 지도는 월드맵 안이라 우리는 **퀘스트 상세(QuestMapFrame.DetailsFrame)가 보일 때만** 전환을 멈추고, 그때 끝나면 상세가 닫힌 뒤 돌려줌. 툴팁이 보이는 동안에도 전환 안 함.
- 다른 애드온 위치 계산기가 돌거나 FDR이 돌리려 하면(`ForeverDungeonRoutes.Locator:Busy()`/`:Wanted()`, `DungeonQuestAtlas.Locator.IsRunning()`) 우리는 멈추고 그쪽 위치(`Get`)를 표시(FDR은 우리를 확인하지 않아서 우리가 양보). 알려진 한계: 월드맵이 열려 있으면 FDR 세션이 멈춰 있어 그 위치가 따라오지 않음.
- 리뷰(2026-12-03) 반영: 돌려줄 추적이 기다리는 중(퀘스트 상세 열림)에 세션이 다시 시작되면 그 기다리던 추적을 이어받음(안 그러면 우리 비행 조련사를 플레이어 것으로 기록해 퀘스트가 사라짐, 테스트 있음). 기다리는 중 추적이 우리 비행 조련사가 아닌 것으로 바뀔 때만 포기. 길 안내 표시는 0이 아닌 값으로만 복원. 길 안내 표시가 숨겨진 채 비행 조련사가 추적 중이면 다른 계산기 것으로 보고 시작 안 함. 거부된 비행 조련사는 인스턴스별. 오류가 나면 그 게임 세션 동안 전부 멈추고 표시 숨김.
- 표시: 지도 프레임의 자식 프레임(레벨 +30), 화면 크기 고정(26), 새 위치로 부드럽게 이동. 방향은 `GetPlayerFacing`(던전 안에서는 없음) → 걸은 방향(5야드 이상). 오래된 위치(전투, 걷는데 3초 이상 새 위치 없음)는 흐리게. `C_Map.GetBestMapForUnit`이 같은 던전의 다른 클래식 층이면 더 흐리게(게임이 맞는 층을 주는지 **미확인**).
- 확인 목록: `Docs/test-checklist.md` 8번.

## 동작 원리: DungeonJournal (3.0.3 기준, Core/Journal.lua)

- 층 데이터(`DUNGEON_MAPS[...].floors`): `tiles = "Interface\\WorldMap\\..."`(클라이언트 언어별 게임 지도 → 이미 번역됨, 해골·배너는 `Media/MapPatches`로 덮음) 또는 `texture = "...\\Media\\<이름>"`(애드온 자체 영문 그림 → 우리가 번역). 게임 타일을 못 읽으면 `Media/Maps/<던전><층>` 영문 사본으로 대체하지만, 이 경우는 지원 안 함(사본은 Leatrix와 달리 지명 위치를 옮기지 않은 원본이라 데이터 없음).
- 3.0.3부터 검은바위 첨탑 하층 6장도 자체 영문 그림(`Media/Maps/LowerBlackrockSpire1..6`, 1002x668; 3.0.10부터 1·2 대신 `Entrance`, 4와 5 사이에 `Urok`): 1은 Leatrix 253과 같음, 2~6은 `dj:LowerBlackrockSpire2..6`.
- 자체 그림 30장 중 22장은 SAME_AS(Leatrix 라벨 또는 `old:` 라벨). 2.1.8 때 24장 중 19장은 **Leatrix 그림과 픽셀 위치까지 같음**(DJ의 Exehn 편집본을 Leatrix가 쓰기 때문) → `Sources/DungeonJournal.lua` SAME_AS로 Leatrix 라벨 재사용. `Media/Maps/*Fresh`는 1002x668(Leatrix 1024x683과 같은 그림의 원래 크기, 비율 좌표라 그대로 맞음).
- 다른 5장 중 3장은 `labels.json`의 `dj:<파일 이름>`: UpperBlackrockSpireMap, ShadowfangKeep313Fresh, SunkenTempleMap(Leatrix 220에서 방 이름을 지운 판 → 제목만). AlcazPrisonMap2·DrownedCityAtalByzalMap은 Leatrix 1.60.39가 같은 그림을 자기 지도로 추가해서 Leatrix 키 `2994_2`·`2970_2`로 이름을 바꿈(2026-12-02, DJ·BDM·FDR이 그 키를 씀).
- 3.0.8: 하이잘 정상 공격대 4개 층(`DUNGEON_MAPS["Hyjal Summit"]`, `Media/HyjalSummit*Map`, 1024x683 of 1024x1024) → Leatrix 1.60.42와 같은 그림, SAME_AS `2981`~`2981_4`(1.2.3에서는 `dj:` 라벨).
- 3.0.9: 지하굴 3개 층(`Media/BarrowDeeps*Map`) → `dj:BarrowDeeps*` 라벨, 오닉시아의 둥지(`OnyxiasLairMap`, 게임 지도와 지명 위치가 같고 색·질감만 다름, 눈으로 확인) → 248. 두 층을 한 화면에 그리는 보기(`composite`, `FDJ.DrawBothLevelsArt`)는 타일 1을 숨기므로 라벨이 나오지 않음(미지원).
- 빌드에 DJ 그림이 필요: 설치 경로 `ForeverDungeonJournal/Media` 또는 환경 변수 `MDMT_DJ_DIR`(압축 푼 폴더). DJ가 업데이트되면 그림 비교(같은 그림인지)부터 다시 한다.

## 동작 원리: Forever Dungeon Routes (1.6.1 기준, MapView.lua)

- 이력: 1.0.0 전에 클래식 층만 구현했다가(bc5d27f) 신규 던전 그림이 기울어져 보여 제외 → **2026-12-02 사용자 요청으로 다시 지원**, 기울어진 그림의 글자를 똑바로 다시 쓰는 방식으로.
- `DR.MapView`(전역 `ForeverDungeonRoutes`) 하나가 창·작은 지도에서 같이 쓰임. `view.canvas` 1002x668, 확대는 SetScale. `UpdateArt` 뒤 `view.artSource`: `tiles`(애드온 폴더의 영문 게임 타일 사본, 모든 클라이언트 영문 → `ns.GameMapKey`: `fdr:<ID>` 또는 Leatrix 라벨), `picture`(Santiago 그림 `maps\<name>`, 17장 모두 이미 잰 그림과 같음 → PICTURES), `gametiles`/`minimap`(할 일 없음, 미니맵이 FDR 기본값).
- 그림 층은 모두 북쪽 위로 돌려 그림(`View:ToCanvas(u, v)`, 0.1~167°). 소스가 `place = { ToFrame = view:ToCanvas }`를 넘기면 Core가 지우개를 **Line 영역**(시작→끝 방향으로 텍스처가 그려짐)으로 돌려 그리고 글자는 똑바로 씀. **10° 이상**(달라란 25°, 아탈바이잘 52°, 뒤안길 −61°, 알카즈 2층 −89°, 블랙모 3~5층 약 −90°, 6층 167°)이면 번역이 없는 지명(영어 클라이언트 포함)도 영문(`src`)을 똑바로 다시 씀(사용자 결정 2026-12-02). `src`는 빌드가 `name` 대문자로 만들고, 그림 문구가 다르면 labels.json `src`로 덮어씀.
- 작은 지도는 지도 그림을 반투명하게 그림(`UpdateMapAlpha`) → `ns.SetLabelsAlpha`로 라벨도 같은 투명도(패치도 같은 투명도라 영문이 약간 비칠 수 있음, 알려진 한계).
- 지도 그림·타일은 canvas의 BACKGROUND, 방 강조는 BORDER Line → `ns.SetLabelsLayer(view.canvas, "BORDER")`로 패치를 그 아래에(리뷰 2026-12-02).
- 1.5.2에서 검은바위 첨탑 상층 1~2층(1002295/6)은 타일이 없어 미니맵만 → fdr: 라벨 삭제.
- **1.8.0(2026-12-26)**: 공격대 지도 7장이 Santiago 그림(`maps/raid_<이름>`, Leatrix 그림과 픽셀까지 같음, `frame`으로 북쪽 위로 돌림)으로 바뀜 → PICTURES에 Leatrix 키(`raid_hyjalsummit_rootspire` = `2981_3`), 아래 1.7.0의 `fdr:<그림 이름>` 라벨은 삭제.
- **1.7.0(2026-12-11 확인)**: 새 공격대 지하굴(The Barrow Deeps, 층 1030521)·하이잘 정상(1029811~4: 정상, 아랫숲, 뿌리의 나선로, 꿈결속 최정상) 지도 5장 추가. FDR이 게임 파일 평면도로 **직접 그린 그림**(GPL, Santiago 그림 아님, `maps/CREDITS.txt`), 북쪽 위(`frame` 없음, 0°) → 라벨 키 `fdr:<그림 이름>`(1024x683), PICTURES에 등록. 지명 22개(제목 5 + 방 17) 중 Southern Peaks·Verdant Labyrinth(하이잘 정상 1층)는 Babble에 번역이 없음 → labels.json `area`(16587, 16590, FDR Rooms에서)로 게임 지명만 씀(클라이언트 언어일 때, **게임에서 이름을 주는지 미확인**), 다른 언어는 영문 유지. 다른 지도 애드온 6개에는 이 공격대 지도가 없음(2026-12-11 기준).
- 빌드에 FDR 파일 필요: 설치 경로 또는 `MDMT_FDR_DIR`.

## 동작 원리: NeedRoll (v2.4.0 기준, UI/Overview.lua, UI/WorldMapOverlay.lua)

- 전역 없음 → `.clip/.canvas/.pins/.tiles(12)` 모양의 프레임을 찾음: 창(`NeedRollFrame`/`NeedRollNativeFrame`/`NeedRollDarkFrame`/`NeedRollElvUIFrame`, 스킨별) 안, 그리고 던전에서 월드맵 위에 까는 레이어(`WorldMapFrame.ScrollContainer` 자식, 처음 보일 때 생성). 0.5초 티커.
- 타일 4x3(256)을 canvas 왼쪽 위부터, 지도는 그중 1002x668. 첫 타일 SetTexture 경로: `Media\Maps\Classic\<던전>\<이름><층>_1`(영문 게임 타일 사본, FDR과 같은 파일 ID → CLASSIC → `ns.GameMapKey`), `Media\Maps\<Name>_1`(Santiago 그림, 대부분 Leatrix와 같음 → PICTURES), 파일 ID(게임 타일, 이미 번역됨 → 없음).
- 다른 그림 3장: 발굴 현장(다른 판) `nr:ExcavationSite`, 검은바위 첨탑 상층 1·2층 `nr:UpperBlackrockSpire1/2`.
- 라벨은 **canvas 자체의 region**으로 그림(자식 프레임이면 NeedRoll의 경로·구역 선(canvas의 OVERLAY Line) 위를 덮음, 리뷰 2026-12-02). 위치는 place(`ToFrame = u*1002*k, v*668*k`, k = 타일 크기/256, 0°라 보통 패치). 패치는 ARTWORK 6(타일 ARTWORK 0 위, 경로 선 아래). 첫 타일 SetSize(월드맵 부드러운 확대 중 매 프레임 `PlaceMapArt`)에서 k가 바뀌면 다시 배치.
- 검은바위 경기장(`blackrockspire7`)은 FDR 1002297과 같은 타일 → `fdr:1002297`.
- 빌드에 NeedRoll 파일 필요: 설치 경로 또는 `MDMT_NR_DIR`.

## 동작 원리: OpenMap (v0.8.17 기준, Map/Dungeons.lua)

- 전역 `OpenMapDungeonView`(던전 지도를 처음 열 때 생성). `view.page`가 그림 1002x668 전체와 정확히 같은 프레임(확대하면 SetSize), 타일 12장은 page의 ARTWORK. 층을 바꾸면 `ShowFloor`가 타일마다 SetTexture → SetShown(빈 종이면 SetShown(false)만). 라벨은 page의 region(보스 핀은 page의 자식, 레벨 +5).
- `view.floors[view.floor].tiles[1]`: **`MapTile\<파일 ID>`** = 클래식 던전 63개 층. OpenMap이 `Data/Forever/Tiles.lua`에서 게임 지도 파일 ID를 **자체 영문 사본으로 바꿈**(일부 언어 클라이언트에서 녹색으로 나오는 문제 때문) → 모든 언어에서 영문. 59개 층은 FDR 사본과 픽셀까지 같음 → CLASSIC → `ns.GameMapKey`, 스칼로맨스 4개 층은 후대(판다리아) 지도라 `om:<파일 ID>` 라벨. (2026-12-07 처음에 "게임 지도라 이미 번역됨"으로 잘못 봤다가 사용자가 게임에서 발견) 파일 ID 그대로면 게임 지도(이미 번역됨, 지금은 없음), `MapDungeonMinimap`(미니맵 그림, 글자 없음), `MapDungeonDrawn\<이름>_1`(Santiago 그림 15장 → PICTURES). 14장은 Leatrix 1.60.39 그림과 같음, `2974`(블랙모 1층)만 옛 판 → `old:2974`.
- 던전 안 플레이어 위치는 OpenMap도 안 보여 줌(우리 위치 표시는 Leatrix·NeedRoll만).
- 빌드에 OpenMap 파일 필요: 설치 경로 또는 `MDMT_OM_DIR`.

## 업데이트 점검 (check_all.py, 2026-12-19)

- **지도 애드온이 업데이트되면 `python tools/check_all.py`만 돌린다.** 바뀐 파일이 없으면 2초, 있으면 1~2분. 걸린 것만 확인하고 `--accept`로 기록(`tools/addons.json`, `tools/pictures.json`은 커밋). 종료 코드 0 = 할 일 없음, 1 = 볼 것 있음, 2 = 검사 실패.
- 변경 여부는 버전 번호가 아니라 파일 크기·시각으로 봄(Beester's는 버전을 안 올리고 새 파일을 올림). CurseForge 새 파일도 올린 시각 > 설치 시각으로 판단(cfwidget.com, 기본 Python User-Agent는 403).
- `CODE`/`LOST` = 우리 소스가 의존하는 함수·줄(`WATCH` 표)이 바뀜/없어짐. 주석·들여쓰기·줄 위치는 무시. **Sources에서 새로 의존하는 것이 생기면 `WATCH`에도 추가.**
- `NEW ART` = 처음 보는 큰 그림이나 12장 타일 묶음(그림 검사가 모르는 폴더에 새 지도가 생긴 경우).
- 바뀐 줄을 보여 주려고 둔 코드 사본은 `reference/watch/`(git 제외, 애드온 작성자 것이라 커밋 금지).

## 옛 판 그림과 그림 검사 (2026-12-07)

- `python tools/check_pictures.py`(check_all.py가 같이 돌림): 지원 애드온 7개가 쓰는 그림 약 390장 전부를 라벨을 잰 그림과 픽셀로 비교해서, 달라진 것(`LABELS` = 라벨 글자 자리가 다름 → 라벨이 틀림, `DIFFERENT` = 다른 곳만 다름), 라벨 없는 새 그림(`NEW`), 없어진 그림(`GONE`), 버전이 바뀐 애드온(→ 후킹하는 코드도 확인)만 알려 준다. 확인이 끝나면 `--accept`로 `tools/pictures.json`(해시만, 그림 없음)에 기록. Beester's는 설치돼 있지 않으면 건너뜀(`MDMT_BDM_DIR`로 압축 푼 폴더 지정).
- 2026-12-07 첫 기록: 남은 `DIFFERENT`는 모두 보스 해골(Leatrix만 지움)과 뒤안길 계단·색이었음(눈으로 확인). NeedRoll의 달라란 두 장은 1~4픽셀 어긋난 렌더링이지만 패치가 글자를 다 덮음.
- **`old:<키>` 라벨** = 다른 애드온이 아직 쓰는, Leatrix 1.60.39보다 옛 판인 Santiago 그림. 1.1.0~1.2.0은 새 판 라벨을 모든 애드온에 써서 지명이 엉뚱한 곳에 나왔음(2026-12-02 "모든 애드온 공통"이라는 확인이 틀렸음).
  - `old:2959` 달라란: DJ·BDM·FDR·NeedRoll / `old:2974` 블랙모 1층: DJ·BDM·FDR·NeedRoll·OpenMap / `old:3001` 구체자의 정원: DJ·BDM·FDR / `old:2970` 가라앉은 도시: BDM·FDR / `old:2999` 로데론(제목 배너 지워진 판): DJ만.
  - 빌드는 `build_labels.py` `OLD` 표의 애드온 그림에서 패치 색을 뜬다. 그 애드온이 새 판으로 바꾸면 검사에 걸린다 → 소스 표의 키에서 `old:`를 떼고, 쓰는 애드온이 없어지면 라벨도 지운다.
  - 내 위치 데이터는 원래 키의 것을 씀(`build_position.py`, NeedRoll.lua).

## 동작 원리: Beester's Dungeon Maps (1.9.0 기준, DungeonMap.lua)

- 클래식 층은 게임 타일을 파일 ID로 그림 → 클라이언트 언어로 이미 번역됨(손대지 않음). 자체 그림 층은 1536x1024 그림을 `Media\Maps\<name>a`(1024 폭) + `<name>b`(512 폭) 두 텍스처로(`view.Left`/`view.Right`).
- 18장 중 17장은 이미 잰 그림과 같음(Santiago Reyes 그림 = Leatrix·DJ와 같은 그림의 고해상도) → SAME_AS. `st2`(가라앉은 사원 하층, 애드온 자체 제작)만 `bdm:st2`("Lower Level"은 임시 번역 koKR "하층").
- 1536 폭 그림은 Labels.lua에 `iw = 1024`로 써서(스타일 크기 기준) 글자 크기가 다른 지도와 같게 함. 좌표 비율은 실제 폭으로 계산.
- 빌드에 BDM 파일 필요: 설치 경로 또는 `MDMT_BDM_DIR`.

## 동작 원리: Leatrix (Leatrix_Maps.lua 1.60.39 기준, 행 번호는 1.60.38)

- 4853행~: `ShowDungeonMaps` 블록. `dungeonArt` 테이블이 인스턴스별 슬라이스 `{map ID, level name, nil, x, y, nil, height, file}`를 정의. file은 `Leatrix_Maps_Dungeon_Art{"",2,…,7}.blp`의 접미사, 각 파일 4096x4096(**Art5~Art7은 2048x2048**(1.60.42까지 Art7은 1024), 1.60.43 `artSizes`, Art5는 위쪽 절반이 지도: 아탈바이잘 `5:0:0`, 오색 돌무지 `5:1024:0`), 슬라이스는 1024 x height(기본 683). Art2~4는 게임 지도에서 보스 해골만 가린 것.
- 5541~5556행: `overlay = CreateFrame("Frame", nil, WorldMapFrame.ScrollContainer)` (+ `overlay.bg`), `canvas = CreateFrame("Frame", nil, overlay)`, `canvas.art = canvas:CreateTexture(nil, "ARTWORK")`. **전역 이름 없음** → `Sources/Leatrix.lua`의 `FindCanvas()`가 구조로 찾는다.
- 6140~6143행: `canvas.art:SetTexture(artPath .. suffix)` 후 `SetTexCoord((x+0.5)/<파일 크기>, ...)`(`Sources/Leatrix.lua` ART_SIZES). → `SetTexture`/`SetTexCoord`를 `hooksecurefunc`로 받아 키 `"<suffix>:<x>:<y>"`를 만들고 `ns.LeatrixKeys`로 지도 ID를 찾는다. 예: 놈리건 톱니바퀴의 전당 `"2:0:0"` = 226, 스트라솔름 십자군 광장 `"3:3072:1368"` = 317.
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
5. `python tests/run_smoke_lupa.py` (시스템 Lua 없음, lupa의 Lua 5.1(게임과 같음)로 실행, 없으면 기본 Lua)

## 남은 일 (우선순위)

1. 게임 내 실제 검증: 후킹, 키 계산, 위치, 줌/드래그, 층 전환, 전투 중 동작, `/reload`, **글꼴 경로(2002B 등) 로드 여부**, 다른 언어(`/mdmt lang`).
2. ~~Dungeon Quest Atlas 게임 내 검증~~ → **게임에서 적용 확인 완료(2026-11-30, 사용자 확인, 커밋 7442cc2 기준)**. 라벨 65개(18장), BLACKMAW1은 지명 없음(4.05까지; 4.11부터 Leatrix 라벨 재사용, **게임 내 미확인**). 이상이 보이면 월드맵 오버레이·메인 창·공격대 패널, 층 전환, 확대/이동 순으로 다시 본다.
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
5. 옵션: 설정 창(2026-12-03 내 위치 체크 2개로 시작, `Options.lua`), 라벨 투명도, 원문 툴팁.
6. 배포: CurseForge 설명(비공식, 지원 애드온 필요, 지도 그림은 원작자 소유), 릴리스 zip에는 `MiniDungeonMapTranslate/`만.

## 규칙

- UI 문구·주석은 한국어 OK, 코드 식별자는 영어. 사용자 메시지는 한국어 + 영어 병기(다국어 사용자).
- `Data/Labels.lua`, `Textures/Labels<N>.tga`, `Textures/Glow.tga`는 생성물 — 직접 수정하지 말고 `labels.json`/생성기를 고친다.
- Leatrix가 업데이트되면 `Docs/leatrix-internals.md`의 확인 목록부터 다시 본다.
