# CurseForge page text (MiniDungeonMapTranslate 1.2.4)

Paste the part between the lines into the CurseForge description (Markdown).
Summary field (short description): Translates the English place names on WoW: Forever dungeon maps from Leatrix Maps, Dungeon Quest Atlas, DungeonJournal, Beester's Dungeon Maps, Forever Dungeon Routes, NeedRoll and OpenMap into your game language.

---

> **Not needed on English clients** (with one exception, see Forever Dungeon Routes below). This addon replaces the *English* place names painted into dungeon map pictures with your game language. On an English client (enUS / enGB) there is nothing to translate, so it does nothing.

> **Does nothing on its own.** It is an unofficial companion addon: install it together with one of the supported map addons below. It is not made by or affiliated with their authors. Please report problems here, not to them.

## What it does

Several map addons for **WoW: Forever** show dungeon maps as pictures with the place names written in English. MiniDungeonMapTranslate covers those English names with a small parchment patch and writes the name in your game language on top, in the game's own fonts:

- Title banners and area names, e.g. *THE HALL OF GEARS* → *톱니바퀴의 전당* (Korean), *DIE HALLE DER ZAHNRÄDER* (German), ...
- Follows the map when you zoom, drag and change floors.
- Floors that a map addon already draws from the game's own (translated) map art are left alone.

## Supported map addons

| Map addon | What gets translated |
|---|---|
| [Leatrix Maps](https://www.curseforge.com/wow/addons/leatrix-maps) (dungeon maps option on) | All dungeon and raid maps: classic dungeons and raids, and the new Forever dungeons and raids |
| [Dungeon Quest Atlas](https://www.curseforge.com/wow/addons/dungeon-quest-atlas) | The new Forever dungeon maps, the Hyjal Summit raid and Onyxia's Lair (its other classic maps already come from the game in your language) |
| [DungeonJournal](https://www.curseforge.com/wow/addons/dungeonjournal) | Floors drawn from its own pictures: the new Forever dungeons, the Hyjal Summit raid, Zul'Farrak, Wailing Caverns, Shadowfang Keep, Blackrock Spire, Sunken Temple |
| [Beester's Dungeon Maps](https://www.curseforge.com/wow/addons/beesters-dungeon-maps) | Floors drawn from its own pictures: the new Forever dungeons and the Sunken Temple lower level |
| [Forever Dungeon Routes](https://www.curseforge.com/wow/addons/forever-dungeon-routes) | Classic dungeons and raids (its English copies of the game maps) and the new Forever dungeon maps (the drawn map, not the minimap pictures) |
| [NeedRoll](https://www.curseforge.com/wow/addons/needroll) | Classic dungeons and raids (its English copies of the game maps) and the new Forever dungeon maps, in its window and on the world map |
| [OpenMap](https://www.curseforge.com/projects/1735937) | Classic dungeons and raids (its English copies of the game maps) and the new Forever dungeon maps |

You only need the map addon(s) you already use.

## Your position in dungeons (Leatrix Maps, NeedRoll)

Leatrix Maps and NeedRoll show no player position on their dungeon maps. While one of their dungeon maps of the dungeon you are in is open, MiniDungeonMapTranslate draws your position on it (an arrow while you walk).

- Inside dungeons the game gives addons no position, so it is worked out from where the game shows the flight masters' navigation marker on the screen, the same way Forever Dungeon Routes and Dungeon Quest Atlas do it. It runs only while the map is open and you are out of combat.
- Meanwhile the game's navigation marker is hidden and your tracked quest is set aside; it comes back when you close the map.
- On by default. Turn it off per map addon: game menu > Options > AddOns > MiniDungeonMapTranslate, or `/mdmt pos leatrix`, `/mdmt pos needroll`.
- Maps of other addons are left alone. If Forever Dungeon Routes' or Dungeon Quest Atlas' own locator is running, it is used instead.

**Forever Dungeon Routes turns the new dungeon maps north up**, so the names painted on them are tilted. The parchment patches turn with the map and the names are written upright, easy to read. On maps turned 10 degrees or more (Dalaran, Ataal'Byzal, the Underbelly, Alcaz Prison, the lower levels of Blackmaw Hold) this also happens on **English clients**: the English names are rewritten upright.

## Languages

German, Spanish (EU and Latin America), French, Italian, Brazilian Portuguese, Russian, Korean, Simplified and Traditional Chinese (and English for the turned Forever Dungeon Routes maps).

- Names come from the game itself: the client's own area names where the game has them, and otherwise the official names of each game client (from LibBabble-SubZone).
- Where a name is the same as in English (e.g. German *Stratholme*), the original art is kept.
- A few names on the new Forever maps were invented by the map artists and do not exist in the game data. They have a **temporary translation** (Korean, plus some floor names in all languages); `/mdmt dump` shows which ones.

## Commands

- `/mdmt` – on / off
- `/mdmt font` – list fonts and pick one for titles and for labels (game fonts and LibSharedMedia fonts)
- `/mdmt lang deDE` – show another language (`/mdmt lang auto` = your game language)
- `/mdmt pos` – your position on Leatrix Maps / NeedRoll maps (`/mdmt pos leatrix`, `/mdmt pos needroll` = on / off)
- `/mdmt config` – settings
- `/mdmt status` – which map addons were found
- `/mdmt dump` – what is on screen (for bug reports)

## Notes

- The map pictures belong to the map addons and their artists (Blizzard Entertainment; Santiago Reyes, *Atlas de Azeroth: Forever*; Exehn's DungeonJournal edits). This addon does not include or change any of their files or pictures: the patches are generated from scratch (plain parchment, no pixels of the maps) and the names are drawn in game.
- The flight master and dungeon floor coordinates for the position come from [Forever Dungeon Routes](https://www.curseforge.com/wow/addons/forever-dungeon-routes) by Checkov23 (MIT license), and so does the model of how the game holds navigation markers at the screen's edge (GNU GPL v3).
- License: GNU GPL v3 or later.
- If a map addon changes the way it draws its maps, this addon switches itself off for that map addon instead of throwing errors, until it is updated.
- Bug reports: please include a screenshot and the output of `/mdmt status` and `/mdmt dump`.

## 한국어

> **영어 클라이언트에서는 필요 없습니다** (Forever Dungeon Routes의 돌려 그린 지도만 예외). 던전 지도 그림에 적힌 **영문 지명**을 게임 언어로 바꿔 주는 애드온이라, 영어 클라이언트(enUS/enGB)에서는 대부분 아무것도 하지 않습니다.

> **단독으로는 동작하지 않습니다.** 비공식 보조 애드온이라 아래 지도 애드온 중 하나와 함께 설치해야 합니다. 그 애드온 작성자들과는 무관하니, 문제는 이 페이지로 알려 주세요.

### 지원하는 지도 애드온

| 지도 애드온 | 번역되는 지도 |
|---|---|
| [Leatrix Maps](https://www.curseforge.com/wow/addons/leatrix-maps) (던전 지도 옵션 켜짐) | 모든 던전·공격대 지도: 클래식 던전과 공격대, 신규 Forever 던전과 공격대 |
| [Dungeon Quest Atlas](https://www.curseforge.com/wow/addons/dungeon-quest-atlas) | 신규 Forever 던전 지도, 하이잘 정상 공격대, 오닉시아 둥지 (다른 클래식 지도는 게임 지도를 써서 이미 게임 언어로 나옴) |
| [DungeonJournal](https://www.curseforge.com/wow/addons/dungeonjournal) | 애드온 자체 그림을 쓰는 층: 신규 Forever 던전, 하이잘 정상 공격대, 줄파락, 통곡의 동굴, 그림자송곳니 성채, 검은바위 첨탑, 가라앉은 사원 |
| [Beester's Dungeon Maps](https://www.curseforge.com/wow/addons/beesters-dungeon-maps) | 애드온 자체 그림을 쓰는 층: 신규 Forever 던전, 가라앉은 사원 하층 |
| [Forever Dungeon Routes](https://www.curseforge.com/wow/addons/forever-dungeon-routes) | 클래식 던전·공격대(게임 지도의 영문 사본)와 신규 Forever 던전 지도 (미니맵 그림이 아닌 그려진 지도) |
| [NeedRoll](https://www.curseforge.com/wow/addons/needroll) | 클래식 던전·공격대(게임 지도의 영문 사본)와 신규 Forever 던전 지도, 창과 월드맵 모두 |
| [OpenMap](https://www.curseforge.com/projects/1735937) | 클래식 던전·공격대(게임 지도의 영문 사본)와 신규 Forever 던전 지도 |

이미 쓰고 있는 지도 애드온만 있으면 됩니다.

### 기능과 사용법

- 영문 지명을 양피지 패치로 덮고 게임 글꼴로 한국어 지명을 씁니다. 확대·이동·층 전환을 따라갑니다.
- Forever Dungeon Routes는 신규 던전 지도를 북쪽이 위로 오게 돌려서 그립니다. 패치는 지도와 같이 돌리고 지명은 똑바로 씁니다. 10° 이상 돌아간 지도에서는 영어 클라이언트에서도 영문 지명을 똑바로 다시 씁니다.
- 지명은 게임 클라이언트의 지역 이름과 공식 클라이언트 표기를 따릅니다. 게임에 없는 이름(지도 제작자가 붙인 이름)은 **임시 번역**이며 `/mdmt dump`로 확인할 수 있습니다.
- **던전 안 내 위치(Leatrix Maps, NeedRoll):** 두 애드온의 던전 지도에는 내 위치가 나오지 않아, 지금 있는 던전의 지도가 열려 있으면 내 위치(걸을 때는 화살표)를 그립니다. 던전 안에서는 게임이 위치를 알려 주지 않아 비행 조련사 길 안내 표시가 화면에 나오는 위치로 계산합니다(Forever Dungeon Routes·Dungeon Quest Atlas와 같은 방식, 지도가 열려 있고 전투 중이 아닐 때만). 그동안 길 안내 표시는 숨겨지고, 추적하던 퀘스트는 지도를 닫으면 돌아옵니다. 기본 켜짐, 게임 메뉴 > 설정 > 애드온 > MiniDungeonMapTranslate 또는 `/mdmt pos leatrix`, `/mdmt pos needroll`로 끌 수 있습니다. 위치 좌표 데이터는 Forever Dungeon Routes(Checkov23, MIT), 화면 가장자리 표시 모형은 Forever Dungeon Routes 1.7.0(GNU GPL v3). 라이선스: GNU GPL v3 이상.
- 명령어: `/mdmt`(켜기/끄기), `/mdmt font`(글꼴), `/mdmt lang`(표시 언어), `/mdmt pos`(내 위치), `/mdmt config`(설정), `/mdmt status`, `/mdmt dump`
- 지도 그림은 각 지도 애드온과 원작자의 것이며, 이 애드온은 그 파일을 포함하거나 수정하지 않습니다.

---
