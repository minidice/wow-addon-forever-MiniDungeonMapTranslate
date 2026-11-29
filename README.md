# MiniDungeonMapTranslate (WoW Forever)

**비공식** 던전 지도 번역 애드온. 던전 지도 애드온이 그리는 지도의 영문 지명을 지우고, 게임 언어(한국어·독일어·프랑스어·스페인어·이탈리아어·포르투갈어·러시아어·중국어 간체/번체)로 바꿔 보여줍니다.

- 지원: [Leatrix Maps](https://www.curseforge.com/wow/addons/leatrix-maps) (던전 지도 옵션 켜짐). 다른 지도 애드온은 추가 예정.
- 지도 애드온의 파일과 지도 그림은 수정하거나 재배포하지 않습니다. 영문을 덮는 패치는 직접 생성한 것이고, 번역 글자는 게임 안에서 글꼴로 그립니다.
- 지명은 공식 클라이언트 표기(LibBabble-SubZone)를 따릅니다. 영어와 같은 이름(예: 독일어 Stratholme)은 원본 그대로 둡니다.
- 명령어 `/mdmt`: 켜기/끄기 · `font` 글꼴 목록·변경 · `lang deDE|auto` 표시 언어 · `mode` 지우개만 보기 · `status` · `debug`

## 개발
```
python -m pip install pillow numpy lupa
python tools/build_labels.py --preview koKR,deDE   # 지우개 패치·아틀라스·Data/Labels.lua 생성 + reference/ 미리보기
python tests/run_smoke_lupa.py                     # 목업 테스트
```
자세한 구조와 작업 방법은 `CLAUDE.md` 참고.

## 현재 지원
- 놈리건 · 톱니바퀴의 전당 (시범)
- 스트라솔름 · 십자군 광장 (시범)
