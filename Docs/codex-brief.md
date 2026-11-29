# Codex task: parchment label plates for the eraser patches

> **Status 2026-11-30: done by Codex, then rejected by the user.** The project went back to the eraser
> style (blend into the map, soft glow behind the text). This brief is kept for history only; do not redo it.

(Written 2026-11-30. The project's own notes are in `CLAUDE.md`; read it first.)

## Context
MiniDungeonMapTranslate is a WoW addon. It hides the English place names printed in dungeon map pictures
(drawn by another addon, Leatrix Maps) with a generated "eraser" patch, and draws the translated name on top
in game with fonts. `tools/build_labels.py` generates the patches (`make_eraser`) and packs them into
`MiniDungeonMapTranslate/Textures/Labels.tga`.

The text now looks fine in game. The patch behind it does not: it reads as a smudge or a flat pill. The
current procedural parchment (`side_colors`, `noise`, `parchment`, `eraser_alpha`) tries to blend into the
map and cannot, especially over rooftops, because we may not copy any map pixels.

## Goal
Change the patch from "invisible eraser" to an **intentional parchment label plate**, as if a small slip of
parchment had been pasted onto the map with the name written on it. It must look hand-made and match the
aged-parchment look of the maps, at 1x and at 4x zoom.

### `label` style (small place names, about 70-140 x 20-36 map px)
- A parchment slip slightly lighter and warmer than the surrounding map color, with:
  - deckled or torn, irregular edges, not a rounded rectangle;
  - a thin darker aged rim, slightly burnt or browned at the edge;
  - paper grain, faint fibres, a few specks and soft mottling;
  - a very soft, low-opacity drop shadow outside the edge, so it sits on the map.
- Tint it toward the averages from `side_colors()`. It must stay readable under dark brown text.
- It must fully cover `text_box` (fully opaque there). It may use the whole `cover_box`.
- Vary the shape per label (seeded) so they do not all look identical.

### `title` style (banner, about 230 x 30 map px)
- This sits inside the scroll banner at the top of each map. Make it a smooth banner-plate fill:
  - lighter in the middle, darker top and bottom;
  - fine grain;
  - edges that fade into the banner frame;
  - no torn edges.
- It must fully cover `text_box`.

## Hard rules
1. **Never put map pixels in the output.** You may read only the averages already computed by
   `sample_color()` / `side_colors()`. No crops, inpainting, or copying of the map image. This is a
   licensing condition.
2. Generate everything with numpy/Pillow code in `tools/build_labels.py`:
   - no external image files;
   - no downloaded assets;
   - deterministic for a given seed.
3. Keep `make_eraser(img, lab, seed) -> RGBA Image` (size = cover_box x `SCALE`) and the rest of the
   pipeline (atlas packing, `Data/Labels.lua` format, `labels.json` format) unchanged.
4. Do not edit `MiniDungeonMapTranslate/*.lua`, with one exception. If the new plates make the yellow
   glow behind label text unnecessary, you may change only the `glow` entry of `STYLES.label` in
   `MiniDungeonMapTranslate/Core.lua` (lower its alpha, or remove the `glow =` line). If you do, make
   the same change in `PREVIEW_STYLES` in `tools/build_labels.py`.
5. Do not touch `reference/` except to write new preview and comparison images. Do not create git commits.

## How to check
- Run `python tools/build_labels.py --preview koKR,deDE`.
  - Use `python`, not `py`: Pillow is only installed for `python`.
  - It reads the installed Leatrix map pictures and writes `reference/preview_<map>_<locale>.png`.
- Run `python tests/run_smoke_lupa.py`. It must print `smoke test ok`.
- Write `reference/style_compare.png`, a before/after sheet:
  - Before: `reference/preview_317_koKR.png` and `preview_226_koKR.png` as they are when you start (copy
    them first).
  - After: the same two files once you are done.
  - Show both at 1x, and a 3x crop around a few labels.
- Look at the result yourself and iterate until the plates look intentional and good, not like smudges.

## Report back
- What you changed (functions, parameters).
- Any `STYLES` glow change.
- Your own honest assessment of the remaining weak spots.
