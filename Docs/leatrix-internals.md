# Leatrix Maps 내부 조사 (2026-11-29, 1.60.38; 2026-12-02 1.60.39 확인)

## 설치된 애드온 중 던전 지도 관련
| 애드온 | 던전 내부 지도 | 비고 |
|---|---|---|
| Leatrix_Maps | **있음** (Show dungeon maps, 1.60.27부터 기본 켜짐) | `Leatrix_Maps_Dungeon_Art~Art4.blp` 4장, 각 4096x4096 ≈ 11MB |
| Atlas | 없음 | 지도 모듈(Atlas_ClassicWoW 등) 미설치 |
| Atlas_DungeonLocs | 대륙별 던전 위치 지도만 | `DLEast_Forever`, `DLWest_Forever` |
| ForeverDungeonLoot | 없음 | `Textures/Dungeons/*.tga`는 던전 대표 장면 이미지 |

## 지도 그림 출처 (Leatrix_Maps.lua 4856~4862행 주석)
- 클래식 던전: 게임 지도 원본에서 보스 해골·일부 제목 배너를 가린 **DungeonJournal(Exehn) 판본**, 허락받아 사용.
- Forever 통곡의 동굴(전체 구조), 신규 Forever 던전 9곳(+블랙모 요새 6층): **Santiago Reyes, "Atlas de Azeroth: Forever"**.
- 클래식 구조 스칼로맨스: 게임에 없어서 애드온 파일에 포함.
- 핀: 처음엔 MapUtils(D4KiR, 허락), 지금은 DungeonJournal 데이터로 갱신.
- 지명·제목 텍스트는 **그림에 박혀 있음** → 문자열 번역 불가, 덮어쓰기 방식 필요.

## 프레임 구조
```
WorldMapFrame.ScrollContainer
 └ overlay  (Frame, SetAllPoints, .bg = 검은 배경 텍스처, 마우스/휠 처리, SetClipsChildren)
    └ canvas (Frame, 지도 크기, 줌/이동 시 크기·위치 변경)
       ├ canvas.art  (Texture, ARTWORK) ← 애드온 폴더 지도
       ├ tiles[1..12] (Texture, ARTWORK) ← 게임 내장 지도 타일 (현재 미사용)
       └ pin 프레임들 (보스, 입구, 층 이동)
```
- 층 메뉴: `levelMenu`, 레벨 이름은 `L["..."]` (Leatrix 자체 로캘, 한글 번역 일부 있음).
- `/ltm dun` 으로 미리보기 가능 (previewID).

## 업데이트 시 확인 목록
1. `canvas.art`가 여전히 존재하고 `SetTexture(artPath .. suffix)` + `SetTexCoord((x + 0.5) / 크기, ...)` 패턴인지. 4096이 아닌 파일(`artSizes`, 1.60.39에서 Art5 = 2048)은 `Sources/Leatrix.lua`의 `ART_SIZES`에 넣는다.
2. `dungeonArt` 테이블의 슬라이스 좌표가 바뀌었는지 → `tools/leatrix_keys.json` 재생성 (파싱 스크립트는 아래).
3. 지도 그림 자체가 바뀌었는지 (같은 키라도 라벨 위치가 달라질 수 있음). 옛 그림은 남아 있지 않으므로: 커밋된 `Textures/Labels*.tga`와 새로 빌드한 패치의 라벨별 평균색을 비교하면(패치는 주변 색으로 만들어짐) 바뀐 그림이 드러난다. 의심되는 지도는 `python tools/measure.py overlay <키>`로 박스를 겹쳐 본다. → 2026-12-07부터는 `python tools/check_pictures.py`가 모든 애드온의 그림을 한 번에 비교한다.
4. 새 지도가 생기면 같은 그림이 이미 다른 키(`dj:` 등)로 재어져 있는지 먼저 비교한다.

### 1.60.39 확인 결과 (2026-12-02)
- 프레임 구조·후킹 지점 그대로. Art5(2048x2048) 추가 → 키 계산에 파일 크기 반영.
- 지도 3장 추가: `2970_2` 아탈바이잘(Art5 0,0), `2994_2` 최고 보안 시설(Art4 3072,2736), `3001_2` 오색 돌무지(Art5 1024,0). 앞 2장은 DJ 그림과 같아서 그 라벨을 옮김.
- 기존 슬라이스 위치는 그대로. 클래식 그림은 변화 없음(패치 색 비교).
- 2959 달라란, 3001 구체자의 정원, 2974 검은아귀 숲, 2999 로데론의 폐허(제목)는 라벨이 현재 그림과 맞지 않아 다시 잼. (정정 2026-12-07: 새 판은 Leatrix·OpenMap뿐, 다른 애드온은 옛 판 → `old:` 라벨)

```python
# leatrix_keys.json 재생성: Leatrix_Maps.lua의 dungeonArt 블록 파싱
import re, json
src = open("Leatrix_Maps.lua", encoding="utf-8").read().splitlines()
start = next(i for i, l in enumerate(src) if "local dungeonArt = {" in l)
out = []
for ln in src[start:start + 60]:
    m = re.match(r'\s*\[(\d+)\] = \{(.*)\}, -- (.+)$', ln)
    if not m: continue
    inst, body, name = m.groups()
    for e in re.finditer(r'\{([^{}]*)\}', body):
        p = [s.strip() for s in e.group(1).split(',')]
        x, y = int(p[3]), int(p[4]); h = int(p[6]) if len(p) > 6 and p[6] != 'nil' else 683
        f = p[7].strip('"') if len(p) > 7 else ''
        lvl = None if p[1] == 'nil' else re.sub(r'L\["(.*)"\].*', r'\1', p[1])
        out.append(dict(instance=int(inst), dungeon=name.strip(), map=p[0].strip('"'), level=lvl, art=f, x=x, y=y, h=h, key=f"{f}:{x}:{y}"))
json.dump(out, open("leatrix_keys.json", "w"), ensure_ascii=False, indent=1)
```
