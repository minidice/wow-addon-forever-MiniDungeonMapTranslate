# Leatrix Maps 내부 조사 (2026-11-29, 1.60.38)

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
1. `canvas.art`가 여전히 존재하고 `SetTexture(artPath .. suffix)` + `SetTexCoord((x + 0.5) / 4096, ...)` 패턴인지.
2. `dungeonArt` 테이블의 슬라이스 좌표가 바뀌었는지 → `tools/leatrix_keys.json` 재생성 (파싱 스크립트는 아래).
3. 지도 그림 자체가 바뀌었는지 (같은 키라도 라벨 위치가 달라질 수 있음) → `reference/preview_*.png`로 비교.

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
