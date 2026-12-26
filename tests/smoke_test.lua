-- Smoke test with a minimal WoW API mock. Run from the project root:
--   python tests/run_smoke_lupa.py      (no system Lua needed)
--   lua tests/smoke_test.lua            (Lua 5.1+)
-- Simulates Leatrix Maps' overlay/canvas/art and checks labels, languages, zoom, fonts and commands.

unpack = unpack or table.unpack
function hooksecurefunc(obj, name, fn)
	local orig = obj[name]
	obj[name] = function(...) local r = { orig(...) }; fn(...); return unpack(r) end
end
SlashCmdList = {}
local TICKERS = {}
C_Timer = {
	After = function(_, fn) fn() end,
	NewTicker = function(_, fn) local t = { fn = fn, Cancel = function(self) self.cancelled = true end }; table.insert(TICKERS, t); return t end,
}
STANDARD_TEXT_FONT = "Fonts\\FRIZQT__.TTF"
local LOCALE = "koKR"
function GetLocale() return LOCALE end
-- pretend these files are not on the client (no Chinese fonts at all)
local MISSING_FONTS = {
	["Fonts\\K_Damage.TTF"] = true,
	["Fonts\\ARHei.ttf"] = true, ["Fonts\\ARKai_T.ttf"] = true, ["Fonts\\ARKai_C.ttf"] = true,
}
local printed = {}
print = function(...) local t = {} for i = 1, select("#", ...) do t[#t + 1] = tostring((select(i, ...))) end printed[#printed + 1] = table.concat(t, " ") end
local realPrint = _G.io and function(s) io.write(s, "\n") end or function() end

local function Region(kind)
	local r = { kind = kind, shown = true, points = {}, w = 0, h = 0, scripts = {} }
	function r:GetObjectType() return self.kind end
	function r:Show() self.shown = true end
	function r:Hide() self.shown = false end
	function r:SetShown(v) self.shown = v and true or false end
	function r:IsShown() return self.shown end
	function r:SetTexture(t) self.tex = t end
	function r:GetTexture() return self.tex end
	function r:SetTexCoord(l, rr, t, b) self.tc = { l, t, l, b, rr, t, rr, b } end
	function r:GetTexCoord() return unpack(self.tc or { 0, 0, 0, 1, 1, 0, 1, 1 }) end
	function r:ClearAllPoints() self.points = {} end
	function r:SetPoint(...) self.points[#self.points + 1] = { ... } end
	function r:SetSize(w, h) self.w, self.h = w, h end
	function r:GetSize() return self.w, self.h end
	function r:SetVertexColor(...) self.vc = { ... } end
	function r:CreateTexture(_, layer, _, sub)
		local t = Region("Texture"); t.sub = sub; t.layer = layer
		self.regions = self.regions or {}; table.insert(self.regions, t); return t
	end
	function r:GetDrawLayer() return self.layer end
	function r:GetRegions() return unpack(self.regions or {}) end
	function r:CreateFontString()
		local t = Region("FontString")
		self.fonts = self.fonts or {}; table.insert(self.fonts, t); return t
	end
	-- FontString bits: width ~ 0.9 * size per character (UTF-8 aware), height = size per line
	function r:SetFont(path, size)
		if MISSING_FONTS[path] then return false end
		self.font, self.size = path, size
		self.color = { 1, 1, 1, 1 } -- like some clients: a font change resets the text color to white
		return true
	end
	function r:GetFont() return self.font, self.size end
	function r:SetText(t)
		if t == "BOOM" then error("Font not set") end -- simulated client error
		self.text = t
		TOUCH = (TOUCH or 0) + 1; self.touch = TOUCH -- in game, the FontString changed last is drawn on top
	end
	function r:SetAlpha(a) self.alpha = a end
	function r:SetTextColor(...) self.color = { ... } end
	function r:SetDrawLayer(layer, sub) self.layer, self.sub = layer, sub end
	function r:SetJustifyH() end
	function r:SetWordWrap(v) self.wrap = v end
	function r:SetSpacing() end
	function r:GetStringWidth()
		local best = 0
		for line in (self.text .. "\n"):gmatch("(.-)\n") do
			local _, n = line:gsub("[^\128-\191]", "")
			best = math.max(best, n * self.size * 0.9)
		end
		return best
	end
	function r:GetStringHeight() local _, n = self.text:gsub("\n", ""); return (n + 1) * self.size end
	function r:GetChildren() return unpack(self.children or {}) end
	function r:HookScript(ev, fn) self.scripts[ev] = fn end
	function r:SetScript(ev, fn) self.scripts[ev] = fn end
	function r:RegisterEvent() end
	function r:SetClipsChildren(v) self.clips = v end
	function r:SetFrameLevel(l) self.level = l end
	function r:GetFrameLevel() return self.level or 1 end
	function r:GetAlpha() return self.alpha or 1 end
	function r:GetEffectiveAlpha() return self.alpha or 1 end
	function r:GetTextColor() return unpack(self.color or { 1, 1, 1, 1 }) end
	function r:GetText() return self.text end
	function r:SetScale(s) self.scale = s end
	function r:GetWidth() return self.w end
	function r:IsVisible() return self.shown and (not self.parent or self.parent:IsVisible()) end
	function r:GetEffectiveScale() return self.effScale or 1 end
	function r:EnableMouse() end
	function r:SetRotation(a) self.rotation = a end
	-- Line regions (turned patches): a texture drawn from the start to the end point, thickness wide
	function r:CreateLine(_, layer, _, sub)
		local t = Region("Line"); t.sub = sub; t.layer = layer
		function t:SetStartPoint(_, rel, x, y) self.start = { x, y, rel } end
		function t:SetEndPoint(_, rel, x, y) self.stop = { x, y, rel } end
		function t:SetThickness(v) self.thickness = v end
		self.lines = self.lines or {}; table.insert(self.lines, t); return t
	end
	return r
end
local frames = {}
function CreateFrame(_, _, parent) local f = Region("Frame"); f.parent = parent; table.insert(frames, f); return f end
GameFontNormal = Region("FontString"); GameFontNormal.font = STANDARD_TEXT_FONT

-- Leatrix-like structure
local container, overlay, canvas = Region("Frame"), Region("Frame"), Region("Frame")
overlay.bg = Region("Texture")
canvas.art = Region("Texture")
overlay.children = { canvas }
container.children = { overlay }
WorldMapFrame = Region("Frame"); WorldMapFrame.ScrollContainer = container

-- DungeonJournal-like: its namespace exists at login, the journal frame only once it is first opened
local djFrame = Region("Frame")
djFrame.dungeonMapArtHolder = Region("Frame")
djFrame.dungeonMapArtTiles = {}
ForeverDungeonJournal_NS = {
	RenderCustomDungeonMap = function(texture, w, h) -- simplified: draw one floor picture (or a client tile id)
		local holder = djFrame.dungeonMapArtHolder
		local t = djFrame.dungeonMapArtTiles[1]
		if not t then t = holder:CreateTexture(nil, "ARTWORK"); djFrame.dungeonMapArtTiles[1] = t end
		t:Hide()
		holder:SetSize(w or 900, h or 600)
		t:SetTexture(texture)
		t:Show()
	end,
}

-- Forever Dungeon Routes-like: one view object with a fixed 1002 x 668 canvas, 12 tiles and a picture texture.
-- UpdateArt draws a floor and sets artSource; picture floors are turned (here by fdrView.angle, clockwise on screen,
-- about the canvas center) and ToCanvas gives the canvas position of a picture point.
local fdrCanvas = Region("Frame")
fdrCanvas:SetSize(1002, 668)
local fdrTiles = {}
for i = 1, 12 do fdrTiles[i] = fdrCanvas:CreateTexture(nil, "BACKGROUND") end
local fdrView = { canvas = fdrCanvas, tiles = fdrTiles, picture = fdrCanvas:CreateTexture(nil, "BACKGROUND"), angle = 0 }
ForeverDungeonRoutes = {
	Floors = { [226] = { tiles = { 1 } }, [279] = { tiles = { 1 } },
		[1029591] = { image = { file = "maps\\dalaran" } }, [1030651] = { image = { file = "maps\\hallofthanes" } } },
	MapView = fdrView,
}
function fdrView:UpdateArt()
	local info = ForeverDungeonRoutes.Floors[self.floor]
	self.artSource = self.minimap and "minimap" or (info.tiles and "tiles") or "picture"
end
function fdrView:ToCanvas(u, v)
	if self.artSource ~= "picture" then return u * 1002, v * 668 end
	local a = math.rad(self.angle)
	local x, y = u * 1002 - 501, v * 668 - 334
	return 501 + math.cos(a) * x - math.sin(a) * y, 334 + math.sin(a) * x + math.cos(a) * y
end
function fdrView:UpdateMapAlpha()
	for _, t in ipairs(self.tiles) do t:SetAlpha(self.mapAlpha or 1) end
	self.picture:SetAlpha(self.mapAlpha or 1)
end

-- NeedRoll-like: its window (global name) holds a map view (clip > canvas with 12 tiles); another view is laid on
-- the game's world map the first time it shows
local function NeedRollView()
	local v = Region("Frame")
	v.clip, v.canvas, v.pins = Region("Frame"), Region("Frame"), {}
	v.tiles = {}
	for i = 1, 12 do v.tiles[i] = v.canvas:CreateTexture(nil, "ARTWORK") end
	return v
end
local nrWindow, nrPane, nrView = Region("Frame"), Region("Frame"), NeedRollView()
nrWindow.children = { nrPane }; nrPane.children = { nrView }

-- Load addon files in .toc order
local ns = {}
for _, path in ipairs({ "Data/Labels.lua", "Data/Position.lua", "Fonts.lua", "Core.lua", "Position.lua", "Options.lua", "Sources/Leatrix.lua", "Sources/DungeonQuestAtlas.lua", "Sources/DungeonJournal.lua", "Sources/BeestersDungeonMaps.lua", "Sources/ForeverDungeonRoutes.lua", "Sources/NeedRoll.lua", "Sources/OpenMap.lua" }) do
	local chunk = assert(loadfile("MiniDungeonMapTranslate/" .. path))
	chunk("MiniDungeonMapTranslate", ns)
end
local ev = frames[1].scripts.OnEvent
ev(frames[1], "ADDON_LOADED", "MiniDungeonMapTranslate")
ev(frames[1], "PLAYER_LOGIN")
local slash = SlashCmdList.MINIDUNGEONMAPTRANSLATE

local function patches()
	local out = {}
	for _, t in ipairs(canvas.regions or {}) do if t.sub == 6 then out[#out + 1] = t end end
	return out
end
local function shownCount(list)
	local n = 0
	for _, t in ipairs(list or {}) do if t.shown then n = n + 1 end end
	return n
end
local function shownFont(text)
	for _, f in ipairs(canvas.fonts or {}) do
		if f.shown and f.text == text then return f end
	end
end
local function mainFont(text) -- the last FontString with this text is the main one (drawn on top)
	local found
	for _, f in ipairs(canvas.fonts or {}) do
		if f.shown and f.text == text then found = f end
	end
	return found
end
local function showGnomeregan()
	canvas.art:SetTexture("Interface\\AddOns\\Leatrix_Maps\\Leatrix_Maps_Dungeon_Art2")
	canvas.art:SetTexCoord(0.5 / 4096, (1024 - 0.5) / 4096, 0.5 / 4096, (683 - 0.5) / 4096)
end
local function showStratholme()
	canvas.art:SetTexture("Interface\\AddOns\\Leatrix_Maps\\Leatrix_Maps_Dungeon_Art3")
	canvas.art:SetTexCoord((3072 + 0.5) / 4096, (4096 - 0.5) / 4096, (1368 + 0.5) / 4096, (2051 - 0.5) / 4096)
end

-- Leatrix shows Gnomeregan / The Hall of Gears (Art2 0,0 -> map 226) on a 1024 x 683 canvas
canvas:SetSize(1024, 683)
showGnomeregan()
assert(shownCount(patches()) == 4, "koKR: expected 4 patches, got " .. shownCount(patches()))
local title = patches()[1]
assert(math.abs(title.points[1][4] - 404) < 0.5, "title x")
assert(math.abs(title.w - 224) < 0.5, "title width")
assert(title.tc[1] == ns.Maps[226][1].e[1], "eraser texcoords")
assert(title.tex == ns.AtlasPages[ns.Maps[226].page], "eraser uses the map's atlas page")
do
	local glows = 0
	for _, t in ipairs(canvas.regions) do
		if t.shown and t.tex == ns.GlowPath then glows = glows + 1 end
	end
	assert(glows > 0, "glow uses its own texture")
end
local tf = assert(mainFont("놈리건"), "title FontString shown")
assert(tf.font == "Fonts\\2002B.TTF", "koKR default font is 2002B, got " .. tostring(tf.font))
assert(math.abs(tf.size - 19) < 0.01, "title font size at 1x")
assert(shownCount(canvas.fonts) > 4, "outline copies shown")
assert(math.abs(mainFont("톱니바퀴의\n전당").size - 12) < 0.01, "label size")
-- colors survive SetFont (mock resets them to white like the real client seemed to)
for _, f in ipairs(canvas.fonts) do
	if f.shown and f.text == "톱니바퀴의\n전당" then
		local c = f.color
		assert(not (c[1] == 1 and c[2] == 1 and c[3] == 1 and c[4] == 1), "text color applied after SetFont")
	end
	assert(f.wrap ~= false, "word wrap must stay on (off truncates \"a\\nb\" to \"a...\")")
end
assert(math.abs(mainFont("톱니바퀴의\n전당").color[1] - 0.22) < 0.01, "main label text is dark brown")
-- title gradient: 4 clipping band frames on the canvas, each showing the title text in its color, stacked
local function titleBands()
	local out = {}
	for _, f in ipairs(frames) do
		if f.parent == canvas and f.clips and f.shown then out[#out + 1] = f end
	end
	return out
end
do
	local bands = titleBands()
	assert(#bands == 4, "4 gradient bands shown, got " .. #bands)
	local prevTop, prevG
	for _, b in ipairs(bands) do
		local fs = b.fonts[1]
		assert(fs.shown and fs.text == "놈리건", "band shows the title text")
		assert(fs.points[1][2] == canvas, "band text anchored to the canvas like the main text")
		local top = b.points[1][5]
		if prevTop then assert(top < prevTop, "bands go downward") end
		if prevG then assert(fs.color[2] < prevG, "colors get darker toward the bottom") end
		prevTop, prevG = top, fs.color[2]
	end
end
-- textures below text: patch/glow are ARTWORK, text OVERLAY
assert(patches()[1].sub == 6, "patch in ARTWORK 6")

-- Another Leatrix map without labels hides everything (Ragefire Chasm: Art 2048,0 = 213, no lettering)
canvas.art:SetTexture("Interface\\AddOns\\Leatrix_Maps\\Leatrix_Maps_Dungeon_Art")
canvas.art:SetTexCoord((2048 + 0.5) / 4096, (3072 - 0.5) / 4096, 0.5 / 4096, (683 - 0.5) / 4096)
assert(#ns.Maps[213] == 0, "213 has no labels")
for _, t in ipairs(canvas.regions) do assert(not t.shown, "textures should hide on a map without labels") end
assert(shownCount(canvas.fonts) == 0, "fonts should hide on a map without labels")

-- Stratholme Crusaders' Square (Art3 3072,1368 -> map 317): 7 labels
showStratholme()
assert(shownCount(patches()) == 7, "expected 7 Stratholme patches")
assert(mainFont("십자군 광장"), "crusaders square")

-- Leatrix 1.60.39: Art5 is 2048 x 2048, so its texture coordinates are fractions of 2048
-- (Shaper's Terrace / Prismatic Talus: Art5 1024,0 -> "3001_2"; Atal'Byzal: Art5 0,0 -> "2970_2")
canvas.art:SetTexture("Interface\\AddOns\\Leatrix_Maps\\Leatrix_Maps_Dungeon_Art5")
canvas.art:SetTexCoord((1024 + 0.5) / 2048, (2048 - 0.5) / 2048, 0.5 / 2048, (683 - 0.5) / 2048)
assert(mainFont(ns.Maps["3001_2"][2].text.koKR), "Leatrix Art5 key (2048 wide): Prismatic Talus")
canvas.art:SetTexCoord(0.5 / 2048, (1024 - 0.5) / 2048, 0.5 / 2048, (683 - 0.5) / 2048)
assert(mainFont(ns.Maps["2970_2"][2].text.koKR), "Leatrix Art5 0,0: Atal'Byzal (the DungeonJournal picture's labels)")
-- Leatrix 1.60.42's raids: Hyjal Summit (Art6, 2048 x 2048); 1.60.43: Barrow Deeps (Art7, now 2048 x 2048).
-- The file size comes from the slice width: Art7 at 1024 x 1024 (1.60.42) still gives its key
for _, f in ipairs({ { 6, 2048, 0, 0, 2981 }, { 6, 2048, 1024, 0, "2981_2" }, { 6, 2048, 0, 684, "2981_3" }, { 6, 2048, 1024, 684, "2981_4" },
	{ 7, 2048, 0, 0, 3052 }, { 7, 2048, 1024, 0, "3052_2" }, { 7, 2048, 0, 684, "3052_3" }, { 7, 1024, 0, 0, 3052 } }) do
	local size, x, y, labels = f[2], f[3], f[4], ns.Maps[f[5]]
	canvas.art:SetTexture("Interface\\AddOns\\Leatrix_Maps\\Leatrix_Maps_Dungeon_Art" .. f[1])
	canvas.art:SetTexCoord((x + 0.5) / size, (x + 1024 - 0.5) / size, (y + 0.5) / size, (y + 683 - 0.5) / size)
	assert(mainFont(labels[#labels].text.koKR or labels[1].text.koKR), "Leatrix raid map " .. f[5])
	assert(mainFont(labels[1].text.koKR), "Leatrix raid map title " .. f[5])
end
showStratholme()

-- Too-wide label shrinks to the patch width
ns.Maps[317][3].mw = 10 / 1024 -- "상가" is 2 * 12 * 0.9 = 21.6 wide
showStratholme()
local market = assert(mainFont("상가"))
assert(math.abs(market:GetStringWidth() - 10) < 0.01 and market.size < 12, "too-wide label shrinks")

-- Language override: German keeps the original title (same name as English), translates the rest
slash("lang deDE")
assert(shownCount(patches()) == 6, "deDE: title stays original, 6 patches, got " .. shownCount(patches()))
assert(mainFont("KÖNIGSPLATZ"), "deDE text")
assert(mainFont("KÖNIGSPLATZ").font == "Fonts\\FRIZQT__.TTF", "latin default font")
-- A long one-line name that would shrink a lot is put on two lines
local king = ns.Maps[317][5]
king.mw = 60 / 1024 -- KÖNIGSPLATZ: 11 * 12 * 0.9 = 118.8 -> one line would be ~50%
king.text.deDE = "KÖNIGS PLATZ"
showStratholme()
assert(mainFont("KÖNIGS\nPLATZ"), "long label split to two lines")
slash("lang ruRU")
assert(mainFont("СТРАТХОЛЬМ"), "ruRU title")
slash("lang enUS")
assert(shownCount(patches()) == 0, "enUS: nothing to translate")
slash("lang auto")
assert(mainFont("스트라솔름"), "back to client language")

-- Zoom: canvas doubles, patches and fonts follow
showGnomeregan()
canvas:SetSize(2048, 1366); canvas.scripts.OnSizeChanged(canvas)
assert(math.abs(patches()[1].w - 448) < 0.5, "zoomed width")
assert(math.abs(mainFont("놈리건").size - 38) < 0.01, "zoomed font size")
-- after a re-layout the main (dark) text must still be the last one changed, i.e. on top of its outline copies
do
	local main = mainFont("톱니바퀴의\n전당")
	assert(math.abs(main.color[1] - 0.22) < 0.01, "zoomed: main text dark")
	for _, f in ipairs(canvas.fonts) do
		if f ~= main and f.shown and f.text == main.text then
			assert(f.touch < main.touch, "zoomed: outline copy drawn over the main text")
		end
	end
end

-- Fonts: missing files are not offered, choice applies to one style
printed = {}
slash("font")
local listing = table.concat(printed, "\n")
assert(listing:find("2002 굵게", 1, true) and not listing:find("K_Damage", 1, true), "font list hides missing fonts")
slash("font label 2") -- 2002 (regular)
assert(mainFont("놈리건").font == "Fonts\\2002B.TTF", "title font unchanged")
assert(mainFont("톱니바퀴의\n전당").font == "Fonts\\2002.TTF", "label font changed")
slash("font reset")
assert(mainFont("톱니바퀴의\n전당").font == "Fonts\\2002B.TTF", "font reset")

-- erase mode: patches only; toggle off hides all
slash("mode")
assert(shownCount(patches()) == 4 and shownCount(canvas.fonts) == 0, "erase mode")
slash("mode")
assert(mainFont("놈리건"), "back to text mode")
slash("")
assert(shownCount(patches()) == 0 and shownCount(canvas.fonts) == 0 and #titleBands() == 0, "off (bands hidden too)")
slash("")
assert(mainFont("놈리건"), "on again")

-- No font for the language (zhCN fonts missing, client is koKR): keep the English, erase nothing
printed = {}
slash("lang zhcn") -- case-insensitive
assert(ns.Locale() == "zhCN", "lang code normalised")
assert(shownCount(patches()) == 0 and shownCount(canvas.fonts) == 0, "no font -> English kept")
assert(table.concat(printed, "\n"):find("no font for zhCN", 1, true), "no-font message")
slash("lang xxXX")
assert(ns.Locale() == "zhCN", "unknown language code rejected")
slash("lang auto")

-- A label whose text fails to draw keeps its English; the labels after it still work
local gearsText = ns.Maps[226][2].text.koKR
ns.Maps[226][2].text.koKR = "BOOM"
showGnomeregan(); canvas.scripts.OnSizeChanged(canvas)
assert(not patches()[2].shown, "failed label: eraser not shown")
assert(shownCount(patches()) == 3 and mainFont("거주 지구"), "later labels still drawn")
ns.Maps[226][2].text.koKR = gearsText
canvas.scripts.OnSizeChanged(canvas)

-- Text also fits the patch height (two lines never spill past the eraser)
local gears = ns.Maps[226][2]
local gf = mainFont("톱니바퀴의\n전당")
assert(gf:GetStringHeight() <= gears.h * 1366 + 0.01, "two-line label fits patch height")

-- Secret size (combat): keep what is shown instead of hiding
local realIsSecret = issecretvalue
issecretvalue = function() return true end
canvas.scripts.OnSizeChanged(canvas)
assert(mainFont("놈리건"), "labels kept while sizes are secret")
issecretvalue = realIsSecret

-- Names from the game: the client's name for the label's area IDs comes first (client language only)
local AREA = {}
C_Map = { GetAreaInfo = function(id) return AREA[id] end }
AREA[133], AREA[721] = "놈리건 게임", "놈리건 게임"
slash("lang auto")
assert(mainFont("놈리건 게임") and not mainFont("놈리건"), "game name used")
AREA[721] = "다른 이름"
slash("lang auto")
assert(mainFont("놈리건"), "area IDs disagree: stored name")
AREA[721] = "놈리건 게임"
slash("lang deDE")
assert(not mainFont("놈리건 게임"), "other language than the client: stored names only")
AREA[133], AREA[721] = "Gnomeregan", "Gnomeregan"
slash("lang auto")
assert(not mainFont("놈리건") and not mainFont("Gnomeregan") and not patches()[1].shown, "game says the English name: original kept")
LOCALE = "ruRU" -- a capitals language, game name differs from the stored one
AREA[133], AREA[721] = "гномреган ёж", "гномреган ёж"
slash("lang auto")
assert(mainFont("ГНОМРЕГАН ЁЖ"), "game name in capitals (UTF-8)")
assert(ns.Upper("königsplatz à") == "KÖNIGSPLATZ À", "Latin-1 capitals")
LOCALE = "koKR"
C_Map = nil
slash("lang auto")
assert(mainFont("놈리건"), "no C_Map: stored names")

-- Leatrix hides its art: labels go away
canvas.art:Hide()
assert(shownCount(patches()) == 0, "hidden with the map art")

---------------------------------------------------------------- Dungeon Quest Atlas
-- Test data independent of the real labels: one label on a 1002-wide picture, in place of the labels of the
-- picture DQA's THANES is (Leatrix 3065), put back after this section
local thanesLabels = ns.Maps[3065]
ns.Maps[3065] = { iw = 1002, {
	id = "t", style = "label", x = 0.1, y = 0.1, w = 0.1, h = 0.05, cx = 0.15, cy = 0.125, mw = 0.094,
	e = ns.Maps[226][2].e, text = { koKR = "시험 지역" } } }

-- DQA world map overlay > viewport (padMain mark) > canvas with 12 BACKGROUND tiles, created later
local dqaTicker = TICKERS[1] -- the DQA source (initialised before Beester's, which watches with a ticker too)
assert(dqaTicker and not dqaTicker.cancelled, "DQA source polls for map views")
local dOverlay, dViewport, dCanvas = Region("Frame"), Region("Frame"), Region("Frame")
dViewport.padMain = "PAD_NEXT_FLOOR"
for _ = 1, 12 do dCanvas:CreateTexture(nil, "BACKGROUND") end
dOverlay.children = { dViewport }; dViewport.children = { dCanvas }
WorldMapFrame.children = { container, dOverlay }
WorldMapFrame:Show()
dqaTicker.fn()
local dTile = dCanvas.regions[1]
local function dqaLabelShown()
	for _, f in ipairs(dCanvas.fonts or {}) do
		if f.shown and f.text == "시험 지역" then return f end
	end
end
dCanvas:SetSize(1002, 668)
dTile:SetTexture("Interface\\AddOns\\DungeonQuestAtlas\\Art\\Maps\\THANES_1")
local dFont = assert(dqaLabelShown(), "DQA new-dungeon label shown")
assert(math.abs(dFont.size - 12) < 0.01, "DQA: style size in pixels of the 1002-wide picture")
-- a classic dungeon floor (client texture, already translated) shows nothing
dTile:SetTexture("interface\\worldmap\\gnomeregan\\gnomeregan1_1")
assert(not dqaLabelShown(), "DQA classic floor: no labels")
-- a new dungeon without label data shows nothing
dTile:SetTexture("Interface\\AddOns\\DungeonQuestAtlas\\Art\\Maps\\UNKNOWN_1")
assert(not dqaLabelShown(), "DQA unknown picture: no labels")
-- its own English copy of a game map (Onyxia's Lair, 4.11: always) -> the game map's labels
local onyxia = ns.Maps[248][1].text.koKR
local function dqaShows(text)
	for _, f in ipairs(dCanvas.fonts or {}) do if f.shown and f.text == text then return true end end
end
dTile:SetTexture("Interface\\AddOns\\DungeonQuestAtlas\\Art\\Maps\\248_1")
assert(dqaShows(onyxia), "DQA: its copy of the Onyxia's Lair map translated")
for n, key in pairs({ HYJAL = 2981, HYJAL2 = "2981_2", HYJAL3 = "2981_3", HYJAL4 = "2981_4" }) do -- raid maps (4.12)
	dTile:SetTexture("Interface\\AddOns\\DungeonQuestAtlas\\Art\\Maps\\" .. n .. "_1")
	assert(dqaShows(ns.Maps[key][2].text.koKR), "DQA " .. n)
end
-- a copy whose names are elsewhere than on the shared labels' picture has its own labels
dTile:SetTexture("Interface\\AddOns\\DungeonQuestAtlas\\Art\\Maps\\243_1")
assert(not dqaShows(onyxia) and dqaShows(ns.Maps["dqa:243"][1].text.koKR), "DQA: Blackrock Depths copy has its own labels")
for n, key in pairs({ ["226"] = 226, ["255"] = "dqa:255", ["279"] = "dqa:279", BARROW = 3052, BARROW2 = "3052_2", BARROW3 = "3052_3" }) do
	dTile:SetTexture("Interface\\AddOns\\DungeonQuestAtlas\\Art\\Maps\\" .. n .. "_1")
	assert(dqaShows(ns.Maps[key][2].text.koKR), "DQA " .. n)
end
-- zoom follows
dTile:SetTexture("Interface\\AddOns\\DungeonQuestAtlas\\Art\\Maps\\THANES_1")
dCanvas:SetSize(2004, 1336); dCanvas.scripts.OnSizeChanged(dCanvas)
assert(math.abs(dqaLabelShown().size - 24) < 0.01, "DQA zoom")
-- the same view is not hooked twice
dqaTicker.fn()
printed = {}
slash("status")
assert(table.concat(printed, "\n"):find("1 map view", 1, true), "one DQA view hooked")
-- the small map kept on screen (4.02): a view of its own, outside the world map
WorldMapFrame:Hide()
local mini, miniView, miniCanvas = Region("Frame"), Region("Frame"), Region("Frame")
miniView.padMain = "PAD_NEXT_FLOOR"
for _ = 1, 12 do miniCanvas:CreateTexture(nil, "BACKGROUND") end
mini.children = { miniView }; miniView.children = { miniCanvas }
miniCanvas:SetSize(501, 334)
_G.DungeonQuestAtlasMiniPlan = mini
mini:Show()
dqaTicker.fn()
miniCanvas.regions[1]:SetTexture("Interface\\AddOns\\DungeonQuestAtlas\\Art\\Maps\\THANES_1")
local miniFont
for _, f in ipairs(miniCanvas.fonts or {}) do if f.shown and f.text == "시험 지역" then miniFont = f end end
assert(miniFont and math.abs(miniFont.size - 6) < 0.01, "DQA small map: label shown")
mini:Hide()
ns.HideLabels(dCanvas); ns.HideLabels(miniCanvas)
ns.Maps[3065] = thanesLabels

---------------------------------------------------------------- DungeonJournal
local djHolder = djFrame.dungeonMapArtHolder
local function djShown(text)
	for _, f in ipairs(djHolder.fonts or {}) do
		if f.shown and f.text == text then return f end
	end
end
local djRender = ForeverDungeonJournal_NS.RenderCustomDungeonMap
local DJ = "Interface\\AddOns\\ForeverDungeonJournal\\Media\\"
-- the journal frame does not exist yet: nothing happens, no error
djRender(DJ .. "ZulFarrakMap")
assert(not djShown(ns.Maps[219][1].text.koKR), "no journal frame yet")
_G.ForeverDungeonJournalFrame = djFrame
-- Zul'Farrak picture = the same picture as Leatrix map 219
djRender(DJ .. "ZulFarrakMap", 1000, 667)
local zf = assert(djShown(ns.Maps[219][1].text.koKR), "DungeonJournal Zul'Farrak title shown")
assert(math.abs(zf.size - 19 * 1000 / 1024) < 0.01, "DungeonJournal: size scales with the holder")
-- game-map copy floor (Media\\Maps\\..., 1002 x 668 picture) -> Leatrix 310
djRender(DJ .. "Maps\\ShadowfangKeep1Fresh")
assert(djShown(ns.Maps[310][1].text.koKR) and not djShown(ns.Maps[219][1].text.koKR), "Shadowfang Keep floor, Zul'Farrak gone")
-- a picture with its own labels
djRender(DJ .. "UpperBlackrockSpireMap")
assert(djShown(ns.Maps["dj:UpperBlackrockSpireMap"][1].text.koKR), "dj: own labels")
djRender(DJ .. "Maps\\LowerBlackrockSpireUrok.blp") -- 3.0.11 names its pictures with ".blp"
assert(djShown(ns.Maps["dj:LowerBlackrockSpireUrok"][2].text.koKR), "DungeonJournal path ending in .blp")
djRender(DJ .. "HyjalSummitMap.blp")
assert(djShown(ns.Maps[2981][2].text.koKR), "DungeonJournal .blp path, Leatrix labels")
-- pictures that Leatrix 1.60.39 also shows: labels under the Leatrix key
djRender(DJ .. "AlcazPrisonMap2")
assert(djShown(ns.Maps["2994_2"][2].text.koKR), "DungeonJournal AlcazPrisonMap2 -> 2994_2")
djRender(DJ .. "DrownedCityAtalByzalMap")
assert(djShown(ns.Maps["2970_2"][2].text.koKR), "DungeonJournal DrownedCityAtalByzalMap -> 2970_2")
-- older versions of Leatrix' pictures have their own boxes
djRender(DJ .. "BlackmawHoldGroveMap")
for _, l in ipairs(ns.Maps["old:2974"]) do assert(djShown(l.text.koKR), "DungeonJournal Blackmaw Hold: " .. l.id) end
-- Lower Blackrock Spire (3.0.3): its own English pictures
for _, n in ipairs({ "Entrance", "3", "4", "Urok", "5", "6" }) do -- 3.0.10: Entrance (was 1 and 2), Urok new
	djRender(DJ .. "Maps\\LowerBlackrockSpire" .. n)
	assert(djShown(ns.Maps["dj:LowerBlackrockSpire" .. n][2].text.koKR), "DungeonJournal LowerBlackrockSpire" .. n)
end
-- Hyjal Summit raid (3.0.8): the same pictures as Leatrix 1.60.42
for n, key in pairs({ BarrowDeepsMap = 3052, BarrowDeepsVordanaarPrisonMap = "3052_2", BarrowDeepsShadowExpanseMap = "3052_3", HyjalSummitMap = 2981, HyjalSummitUndergroveMap = "2981_2", HyjalSummitEmeraldAntechamberMap = "2981_3", HyjalSummitDreamboundPinnacleMap = "2981_4" }) do
	djRender(DJ .. n)
	assert(djShown(ns.Maps[key][2].text.koKR), "DungeonJournal " .. n)
end
djRender(DJ .. "OnyxiasLairMap") -- 3.0.9
assert(djShown(ns.Maps[248][1].text.koKR), "DungeonJournal OnyxiasLairMap")
djRender(DJ .. "UpperBlackrockSpireMap")
-- zoom
djHolder:SetSize(1800, 1200); djHolder.scripts.OnSizeChanged(djHolder)
assert(math.abs(djShown(ns.Maps["dj:UpperBlackrockSpireMap"][1].text.koKR).size - 19 * 1800 / 1024) < 0.01, "DungeonJournal zoom")
-- a floor drawn with the client's own (translated) tiles: nothing
djRender(123456)
assert(not djShown(ns.Maps["dj:UpperBlackrockSpireMap"][1].text.koKR), "client tiles: no labels")
-- an unknown picture: nothing
djRender(DJ .. "SerpentStatue")
assert(shownCount(djHolder.fonts) == 0, "unknown picture: no labels")
-- the journal hides its art
djRender(DJ .. "ZulFarrakMap")
djFrame.dungeonMapArtTiles[1]:Hide()
assert(shownCount(djHolder.fonts) == 0, "art hidden: labels hidden")
printed = {}
slash("status")
assert(table.concat(printed, "\n"):find("DungeonJournal: hooked", 1, true), "DungeonJournal status")

---------------------------------------------------------------- Beester's Dungeon Maps
-- its view is made the first time a dungeon map is opened, and draws the first floor before we can hook it
WorldMapFrame:Show()
local bView, bArt = Region("Frame"), Region("Frame")
bView.Art = bArt
bView.Left = bArt:CreateTexture(nil, "ARTWORK")
bArt:SetSize(1500, 1000)
local BDM = "Interface\\AddOns\\BeestersDungeonMaps\\Media\\Maps\\"
bView.Left:SetTexture(BDM .. "hot1a"); bView.Left:Show()
local function bShown(text)
	for _, f in ipairs(bArt.fonts or {}) do
		if f.shown and f.text == text then return f end
	end
end
_G.BeestersDungeonMapsView = bView
for _, t in ipairs(TICKERS) do if not t.cancelled then t.fn() end end -- the source's watch ticker finds it
local thanes = ns.Maps[3065][1].text.koKR
local th = assert(bShown(thanes), "Beester's: picture already shown when hooked (Hall of Thanes = Leatrix 3065)")
assert(math.abs(th.size - 19 * 1500 / 1024) < 0.01, "Beester's: style size for the art width")
-- its own picture
bView.Left:SetTexture(BDM .. "st2a"); bView.Left:Show()
assert(bShown(ns.Maps["bdm:st2"][1].text.koKR) and not bShown(thanes), "Beester's own picture labels")
-- a classic floor (game tiles): Left is hidden
bView.Left:Hide()
assert(shownCount(bArt.fonts) == 0, "Beester's tiles floor: nothing")
-- zoom/resize
bView.Left:SetTexture(BDM .. "hot1a"); bView.Left:Show()
bArt:SetSize(750, 500); bArt.scripts.OnSizeChanged(bArt)
assert(math.abs(bShown(thanes).size - 19 * 750 / 1024) < 0.01, "Beester's resize")
printed = {}
slash("status")
assert(table.concat(printed, "\n"):find("Beester's Dungeon Maps: hooked", 1, true), "Beester's status")

---------------------------------------------------------------- Forever Dungeon Routes
local function fdrShown(text)
	local found
	for _, f in ipairs(fdrCanvas.fonts or {}) do
		if f.shown and f.text == text then found = f end -- the last one is the main text
	end
	return found
end
local function fdrLines()
	local out = {}
	for _, l in ipairs(fdrCanvas.lines or {}) do if l.shown then out[#out + 1] = l end end
	return out
end
local gnomeTitle = ns.Maps[226][1].text.koKR
-- classic floor drawn from tiles: the labels of the same game map (Leatrix picture 226), not turned
fdrView.floor = 226; fdrView:UpdateArt()
local gt = assert(fdrShown(gnomeTitle), "FDR Gnomeregan labels")
assert(math.abs(gt.size - 19 * 1002 / 1024) < 0.01, "FDR: size for the 1002-wide canvas")
assert(#fdrLines() == 0, "FDR tiles: plain patches, no turned ones")
-- the player chose the game's minimap pictures: no lettering there, nothing
fdrView.minimap = true; fdrView:UpdateArt()
assert(not fdrShown(gnomeTitle), "FDR minimap pictures: nothing")
fdrView.minimap = nil
-- Wailing Caverns: Leatrix's picture is a different (redrawn) map -> its own fdr: labels
fdrView.floor = 279; fdrView:UpdateArt()
assert(fdrShown(ns.Maps["fdr:279"][1].text.koKR), "FDR 279: own fdr: labels")
-- a picture floor turned by 90 degrees (Dalaran, an older version of Leatrix' 2959): patches turn with it, the text stays upright
fdrView.floor = 1029591; fdrView.angle = 90; fdrView:UpdateArt()
local dal = ns.Maps["old:2959"][1]
local dt = assert(fdrShown(dal.text.koKR), "FDR turned picture: labels shown")
local ex, ey = fdrView:ToCanvas(dal.cx, dal.cy)
local pt = dt.points[1]
assert(pt[2] == fdrCanvas and math.abs(pt[4] - ex) < 0.01 and math.abs(pt[5] + ey) < 0.01, "FDR: text at the turned spot")
assert(math.abs(dt.size - 19 * 1002 / 1024) < 0.01, "FDR turned: same text size")
local lines = fdrLines()
assert(#lines == #ns.Maps["old:2959"], "FDR turned: one turned patch per label, got " .. #lines)
local l1 = lines[1]
assert(math.abs(l1.start[1] - l1.stop[1]) < 0.01 and l1.start[2] > l1.stop[2], "FDR: patch runs down the screen (turned 90)")
assert(math.abs(l1.thickness - dal.h * 668) < 0.01, "FDR: patch thickness = its height on the map")
assert(math.abs((l1.start[2] - l1.stop[2]) - dal.w * 1002) < 0.01, "FDR: patch length = its width on the map")
assert(l1.tc[1] == dal.e[1], "FDR: turned patch uses the eraser texcoords")
for _, t in ipairs(fdrCanvas.regions) do
	assert(not (t.shown and t.layer == "BORDER" and t.sub == -3), "FDR turned: no plain patches")
end
assert(l1.layer == "BORDER" and l1.sub == -3, "FDR: patches below its BORDER room highlight")
-- the small map fades the map art: labels follow
fdrView.mapAlpha = 0.5; fdrView:UpdateMapAlpha()
assert(fdrShown(dal.text.koKR).alpha == 0.5 and fdrLines()[1].alpha == 0.5, "FDR: labels fade with the map")
fdrView.mapAlpha = 1; fdrView:UpdateMapAlpha()
-- English client: a steeply turned picture gets the English upright; a barely turned one keeps its art
LOCALE = "enUS"
slash("lang auto")
local de = assert(fdrShown("CITY OF DALARAN"), "FDR enUS: English redrawn upright on a turned map")
assert(de.font == "Fonts\\FRIZQT__.TTF", "FDR enUS: latin font")
assert(fdrShown("THE\nVIOLET CITADEL"), "FDR enUS: the art's wording (labels.json src)")
fdrView.floor = 1030651; fdrView.angle = 3; fdrView:UpdateArt()
assert(shownCount(fdrCanvas.fonts) == 0 and #fdrLines() == 0, "FDR enUS: barely turned map keeps its art")
fdrView.floor = 226; fdrView:UpdateArt()
assert(shownCount(fdrCanvas.fonts) == 0, "FDR enUS: tiles floor needs nothing")
LOCALE = "koKR"
slash("lang auto")
-- a barely turned picture in Korean: translated and turned patches
fdrView.floor = 1030651; fdrView:UpdateArt()
assert(fdrShown(ns.Maps[3065][1].text.koKR) and #fdrLines() > 0, "FDR koKR: slightly turned map translated")
-- turned by a fraction of a degree: plain patches at the picture's spot
fdrView.angle = 0.2; fdrView:UpdateArt()
assert(#fdrLines() == 0, "FDR: almost unturned picture gets plain patches")
local flat = 0
for _, t in ipairs(fdrCanvas.regions) do
	if t.shown and t.layer == "BORDER" and t.sub == -3 then flat = flat + 1 end
end
assert(flat == #ns.Maps[3065], "FDR: one plain patch per label, got " .. flat)
-- the raids (1.8.0): Santiago Reyes' maps = Leatrix Maps' pictures, turned like the other pictures
ForeverDungeonRoutes.Floors[1030521] = { image = { file = "maps\\raid_barrowdeeps" } }
ForeverDungeonRoutes.Floors[1029811] = { image = { file = "maps\\raid_hyjalsummit" } }
ForeverDungeonRoutes.Floors[1029813] = { image = { file = "maps\\raid_hyjalsummit_rootspire" } }
fdrView.angle = 0
fdrView.floor = 1030521; fdrView:UpdateArt()
assert(fdrShown(ns.Maps[3052][1].text.koKR) and #fdrLines() == 0, "FDR Barrow Deeps: Leatrix labels, plain patches")
fdrView.angle = 30
fdrView.floor = 1029813; fdrView:UpdateArt()
assert(fdrShown(ns.Maps["2981_3"][2].text.koKR) and #fdrLines() > 0, "FDR Rootspire floor: Emerald Antechamber labels, turned")
fdrView.angle = 0
-- Hyjal Summit: two names Babble has no translation for go by the game's name (area IDs in labels.json)
local savedMap = C_Map
C_Map = { GetAreaInfo = function(id) return id == 16587 and "남쪽봉우리게임" or nil end }
fdrView.floor = 1029811; fdrView:UpdateArt()
assert(fdrShown(ns.Maps[2981][1].text.koKR), "FDR Hyjal Summit title")
assert(fdrShown("남쪽봉우리게임"), "FDR Hyjal Summit: game name for an area Babble lacks")
C_Map = savedMap
fdrView.angle = 3
printed = {}
slash("status")
assert(table.concat(printed, "\n"):find("Forever Dungeon Routes: hooked", 1, true), "FDR status")
printed = {}
slash("dump")
assert(not table.concat(printed, "\n"):find("dump error", 1, true), "dump runs: " .. table.concat(printed, " / "):sub(1, 400))
assert(table.concat(printed, "\n"):find("turned", 1, true), "dump shows the turn")

---------------------------------------------------------------- NeedRoll
local function runTickers()
	for _, t in ipairs(TICKERS) do if not t.cancelled then t.fn() end end
end
local function nrShown(view, text)
	local found
	for _, f in ipairs(view.canvas.fonts or {}) do
		if f.shown and f.text == text then found = f end -- the last one is the main text
	end
	return found
end
local function nrPatches(view)
	local n = 0
	for _, t in ipairs(view.canvas.regions or {}) do
		if t.shown and t.layer == "ARTWORK" and t.sub == 6 then n = n + 1 end
	end
	return n
end
local NR = "Interface\\AddOns\\NeedRoll\\Media\\Maps\\"
local nrTile = nrView.tiles[1]
nrTile:SetSize(256, 256)
runTickers()
nrTile:SetTexture(NR .. "Classic\\gnomeregan\\gnomeregan1_1")
assert(not nrShown(nrView, gnomeTitle), "NeedRoll: no window yet, nothing hooked")
_G.NeedRollFrame = nrWindow
runTickers()
nrTile:SetTexture(NR .. "Classic\\gnomeregan\\gnomeregan1_1")
local g1 = ns.Maps[226][1]
local ng = assert(nrShown(nrView, gnomeTitle), "NeedRoll classic level: game map labels")
assert(math.abs(ng.size - 19 * 1002 / 1024) < 0.01, "NeedRoll: text size for the 1002-wide map")
-- drawn on the canvas itself (not a child frame over NeedRoll's route lines), at the map spot from its top left
assert(ng.points[1][2] == nrView.canvas and math.abs(ng.points[1][4] - g1.cx * 1002) < 0.01
	and math.abs(ng.points[1][5] + g1.cy * 668) < 0.01, "NeedRoll: text on the canvas at the map spot")
assert(nrPatches(nrView) == #ns.Maps[226] and not nrView.canvas.lines, "NeedRoll: plain ARTWORK patches on the canvas")
-- (only the title's gradient bands, clipping frames holding copies of the text, are child frames)
for _, f in ipairs(frames) do assert(f.parent ~= nrView.canvas or f.clips, "NeedRoll: no patch frame over the canvas") end
-- zoom: the tiles grow, the labels follow
nrTile:SetSize(512, 512)
assert(math.abs(ng.points[1][4] - g1.cx * 1002 * 2) < 0.01 and math.abs(ng.size - 2 * 19 * 1002 / 1024) < 0.01,
	"NeedRoll zoom: labels follow the tile size")
nrTile:SetSize(256, 256)
nrTile:SetTexture(NR .. "Classic\\zulfarrak\\zulfarrak1")
assert(nrShown(nrView, ns.Maps[219][1].text.koKR) and not nrShown(nrView, gnomeTitle), "NeedRoll: zulfarrak1 -> 219")
nrTile:SetTexture(NR .. "Classic\\wailingcaverns\\wailingcaverns1_1")
assert(nrShown(nrView, ns.Maps["fdr:279"][1].text.koKR), "NeedRoll: Wailing Caverns -> fdr:279")
nrTile:SetTexture(NR .. "Classic\\blackrockspire\\blackrockspire7_1")
assert(nrShown(nrView, ns.Maps["fdr:1002297"][1].text.koKR), "NeedRoll: Blackrock Stadium -> fdr:1002297")
nrTile:SetTexture(NR .. "HallOfThanes_1")
assert(nrShown(nrView, ns.Maps[3065][1].text.koKR), "NeedRoll: Santiago picture = Leatrix 3065")
nrTile:SetTexture(NR .. "UpperBlackrockSpire2_1")
assert(nrShown(nrView, ns.Maps["nr:UpperBlackrockSpire2"][2].text.koKR), "NeedRoll: its own picture")
-- the raids (v2.6.2): Leatrix Maps' pictures, no player position data
for name, key in pairs({ BarrowDeeps = 3052, BarrowDeepsPrison = "3052_2", BarrowDeepsShadowExpanse = "3052_3", HyjalSummit = 2981,
	HyjalSummitUndergrove = "2981_2", HyjalSummitAntechamber = "2981_3", HyjalSummitPinnacle = "2981_4" }) do
	nrTile:SetTexture(NR .. name .. "_1")
	local last = ns.Maps[key][#ns.Maps[key]] -- every floor has the same title: look at another label, too
	assert(nrShown(nrView, ns.Maps[key][1].text.koKR), "NeedRoll raid title: " .. name)
	assert(not last.text.koKR or nrShown(nrView, last.text.koKR), "NeedRoll raid room: " .. name)
end
nrTile:SetTexture(449580) -- the game's own tiles (client language)
assert(shownCount(nrView.canvas.fonts) == 0 and nrPatches(nrView) == 0, "NeedRoll game tiles: nothing")
-- the world map layer, made later
local nrLayer = NeedRollView()
container.children = { overlay, nrLayer }
WorldMapFrame:Show()
runTickers()
nrLayer.tiles[1]:SetSize(128, 128)
nrLayer.tiles[1]:SetTexture(NR .. "Classic\\stratholme\\stratholme1_1")
local ns1 = assert(nrShown(nrLayer, ns.Maps[317][1].text.koKR), "NeedRoll world map layer labels")
assert(math.abs(ns1.points[1][4] - ns.Maps[317][1].cx * 1002 * 0.5) < 0.01, "NeedRoll world map layer: half size")
runTickers() -- not hooked twice
printed = {}
slash("status")
assert(table.concat(printed, "\n"):find("NeedRoll: hooked, 2 map view(s) incl. world map", 1, true), "NeedRoll status")

---------------------------------------------------------------- OpenMap
-- its dungeon view is made the first time a dungeon map is opened, and draws the first floor before we can hook it
local omView, omPage = Region("Frame"), Region("Frame")
omView.page, omView.tiles = omPage, {}
for i = 1, 12 do omView.tiles[i] = omPage:CreateTexture(nil, "ARTWORK") end
local OM = "Interface\\AddOns\\OpenMap\\Media\\Textures\\Forever\\"
omView.floors = {
	{ tiles = { OM .. "MapDungeonDrawn\\3065_1" } },
	{ tiles = { OM .. "MapDungeonDrawn\\dalaran-the-underbelly_1" } },
	{ tiles = { OM .. "MapDungeonDrawn\\2974_1" } },
	{ tiles = { OM .. "MapDungeonMinimap\\3065_1_1" } },
	{ tiles = { 449580 } }, -- the game's own map (client language)
	{ blank = true },       -- no map of it
	{ tiles = { OM .. "MapDungeonDrawn\\some-new-dungeon_1" } },
	-- classic dungeons: OpenMap's own English copies of the game's map tiles
	{ tiles = { OM .. "MapTile\\455959" }, key = 225 },        -- Stormwind Stockade
	{ tiles = { OM .. "MapTile\\448454" }, key = "fdr:279" },  -- Wailing Caverns: not Leatrix' redrawn picture
	{ tiles = { OM .. "MapTile\\448190" }, key = "om:448190" }, -- Scholomance: the later game's map
	{ tiles = { OM .. "MapTile\\123456" } },                   -- not a dungeon we know
}
local function omFloor(i) -- as OpenMap's ShowFloor
	omView.floor = i
	local f = omView.floors[i]
	for k, t in ipairs(omView.tiles) do
		if f.tiles then t:SetTexture(f.tiles[k]) end
		t:SetShown(f.tiles and true or false)
	end
end
local function omShown(text)
	for _, f in ipairs(omPage.fonts or {}) do
		if f.shown and f.text == text then return f end
	end
end
omFloor(1)
omPage:SetSize(1002, 668)
WorldMapFrame:Show()
runTickers() -- no view yet
_G.OpenMapDungeonView = omView
runTickers()
local omThanes = ns.Maps[3065][1].text.koKR
local ot = assert(omShown(omThanes), "OpenMap: picture already shown when hooked (Hall of Thanes = Leatrix 3065)")
assert(math.abs(ot.size - 19 * 1002 / 1024) < 0.01, "OpenMap: text size for the 1002-wide page")
omPage:SetSize(2004, 1336); omPage.scripts.OnSizeChanged(omPage)
assert(math.abs(omShown(omThanes).size - 2 * 19 * 1002 / 1024) < 0.01, "OpenMap zoom: labels follow the page")
omFloor(2)
assert(omShown(ns.Maps["2959_2"][2].text.koKR) and not omShown(omThanes), "OpenMap floor change")
omFloor(3)
assert(#ns.Maps["old:2974"] == 5 and omShown(ns.Maps["old:2974"][3].text.koKR), "OpenMap: Blackmaw Hold's older picture")
for i = 4, 7 do
	omFloor(1)
	assert(omShown(omThanes), "OpenMap: labels back")
	omFloor(i)
	assert(shownCount(omPage.fonts) == 0, "OpenMap floor " .. i .. ": nothing to translate")
	for _, t in ipairs(omPage.regions) do assert(not (t.shown and t.sub == 6), "OpenMap floor " .. i .. ": no patch") end
end
for i = 8, 10 do
	omFloor(i)
	local key = omView.floors[i].key
	for _, l in ipairs(ns.Maps[key]) do assert(omShown(l.text.koKR), "OpenMap classic floor " .. tostring(key) .. ": " .. l.id) end
end
omFloor(11)
assert(shownCount(omPage.fonts) == 0, "OpenMap: unknown game map copy: nothing")
omFloor(1)
printed = {}
slash("status")
assert(table.concat(printed, "\n"):find("OpenMap: hooked, labels 3065", 1, true), "OpenMap status")
-- every picture name in the source has labels
local omSrc = assert(io.open("MiniDungeonMapTranslate/Sources/OpenMap.lua")):read("*a")
local omN = 0
for name, key in omSrc:match("local PICTURES = {(.-)\n}"):gmatch('%["([^"]+)"%] = ([^,]+),') do
	omN = omN + 1
	key = tonumber(key) or key:gsub('"', "")
	assert(ns.Maps[key], "OpenMap picture " .. name .. " has labels")
end
assert(omN == 15, "OpenMap: 15 pictures, got " .. omN)
omN = 0
for id in omSrc:match("local CLASSIC = {(.-)\n}"):gmatch("%[%d+%] = (%d+)") do
	omN = omN + 1
	assert(ns.GameMapKey(tonumber(id)), "OpenMap classic floor " .. id .. " has labels")
end
assert(omN == 59, "OpenMap: 59 classic floors, got " .. omN)

---------------------------------------------------------------- every picture our sources name has labels
for file, name in pairs({ DungeonQuestAtlas = "PICTURES", DungeonJournal = "SAME_AS", BeestersDungeonMaps = "SAME_AS", ForeverDungeonRoutes = "PICTURES", NeedRoll = "PICTURES" }) do
	local src = assert(io.open("MiniDungeonMapTranslate/Sources/" .. file .. ".lua")):read("*a")
	local body, n = src:match("local " .. name .. " = {(.-)\n}"):gsub("%-%-[^\n]*", ""), 0
	for pic, key in body:gmatch('([%w_]+)"?%]? = ("?[%w:_]+"?)') do
		n = n + 1
		key = tonumber(key) or key:gsub('"', "")
		assert(ns.Maps[key], file .. " picture " .. pic .. ": no labels " .. tostring(key))
	end
	assert(n >= 12, file .. ": only " .. n .. " pictures found")
end

---------------------------------------------------------------- player position (Position.lua)
-- A game inside an instance: no UnitPosition, but the distance to the tracked flight master (answered within the call)
local P = ns.Position
local CLOCK, INSTANCE, MOVING, COMBAT = 100, 90, false, false
local TRUE = {} -- where the player really stands (world: x north, y west, z)
function GetTime() return CLOCK end
function IsInInstance() return INSTANCE ~= nil end
function GetInstanceInfo() return "x", "party", 1, "", 5, 0, false, INSTANCE end
function UnitPosition() return nil end
function UnitFactionGroup() return "Alliance" end
function InCombatLockdown() return COMBAT end
function UnitAffectingCombat() return COMBAT end
function UnitIsDeadOrGhost() return false end
function IsPlayerMoving() return MOVING end
UIParent = Region("Frame")
Enum = { NavigationState = { Invalid = 0, Occluded = 1, InRange = 2, Disabled = 3 } }
local navAlpha = { [0] = 0, [1] = 0.6, [2] = 1, [3] = 0 }
SuperTrackedFrame = { navStateToTargetAlpha = navAlpha,
	SetTargetAlphaForState = function(self, state, a) navAlpha[state] = a end }
local QUEST_LOG = { [123] = true, [456] = true }
C_QuestLog = { GetLogIndexForQuestID = function(q) return QUEST_LOG[q] and 1 or nil end }
local track = { kind = 0, quest = 123 } -- the player tracks quest 123
local switches = 0
local function trackingChanged() P._events.scripts.OnEvent(P._events, "SUPER_TRACKING_CHANGED") end
C_SuperTrack = {
	GetHighestPrioritySuperTrackingType = function() return track.kind end,
	GetSuperTrackedMapPin = function() return track.pinType, track.pinID end,
	GetSuperTrackedQuestID = function() return track.quest or 0 end,
	IsSuperTrackingUserWaypoint = function() return false end,
	SetSuperTrackedMapPin = function(t, id) track.pinType, track.pinID, track.kind = t, id, 6; switches = switches + 1; trackingChanged() end,
	ClearSuperTrackedMapPin = function() track.pinType, track.pinID = nil, nil; track.kind = (track.quest or 0) > 0 and 0 or nil; trackingChanged() end,
	SetSuperTrackedQuestID = function(q) track.quest, track.kind, track.pinType, track.pinID = q, 0, nil, nil; trackingChanged() end,
}
local LAG, LAGGED = false, nil -- LAG: the game shows the distance of a switch only a frame later
local function trueDistance()
	if track.kind == 6 and track.pinType == 2 then
		local n = ns.TaxiNodes[track.pinID]
		return math.sqrt((n[2] - TRUE.x) ^ 2 + (n[3] - TRUE.y) ^ 2 + (n[4] - TRUE.z) ^ 2)
	end
	return 500 -- the quest's distance
end
C_Navigation = { GetDistance = function()
	if LAG then return LAGGED end
	return trueDistance()
end }
local function standAt(key, u, v, z) -- world place of picture point u, v of a classic floor
	local r = ns.PositionMaps[key].r
	TRUE.x, TRUE.y, TRUE.z = r[3] - v * (r[3] - r[1]), r[4] - u * (r[4] - r[2]), z or -60
end
local function tick(n, dt)
	for _ = 1, n or 1 do
		CLOCK = CLOCK + (dt or 0.05)
		LAGGED = trueDistance()
		P._Tick()
	end
end
local function markerOf(frame)
	for _, f in ipairs(frames) do
		if f.parent == frame and f.dot then return f end
	end
end

-- the calculation: six flight masters around Gnomeregan, exact distances -> the place within a fraction of a yard
standAt(226, 0.3, 0.6)
local list = {}
for _, id in ipairs({ 6, 8, 2, 7, 5, 4 }) do
	local n = ns.TaxiNodes[id]
	list[#list + 1] = { x = n[2], y = n[3], z = n[4], d = math.sqrt((n[2] - TRUE.x) ^ 2 + (n[3] - TRUE.y) ^ 2 + (n[4] - TRUE.z) ^ 2) }
end
local sx, sy, sz, misfit = P.Solve(list)
assert(math.abs(sx - TRUE.x) < 0.5 and math.abs(sy - TRUE.y) < 0.5 and misfit < 0.1, "position: least squares place")

-- Leatrix shows Gnomeregan (226) while the player is in Gnomeregan (instance 90)
canvas:SetSize(1024, 683)
canvas.art:Show()
showGnomeregan()
tick()
local fx = assert(P._Fix(), "position: a place from one round")
assert(math.abs(fx.x - TRUE.x) < 0.5 and math.abs(fx.y - TRUE.y) < 0.5, "position: the right place")
assert(P._Running() and navAlpha[2] == 0, "position: session runs, the game's navigation marker hidden")
local mk = assert(markerOf(canvas), "position: marker on the Leatrix canvas")
assert(mk.shown and mk.points[1][2] == canvas and math.abs(mk.points[1][4] - 0.3 * 1024) < 0.5
	and math.abs(mk.points[1][5] + 0.6 * 683) < 0.5, "position: marker at the map spot")
assert(mk.dot.shown and not mk.arrow.shown, "position: no direction yet: dot")
-- standing: once the place of the stand is found, no more switching
tick(20)
local before = switches
tick(20)
assert(switches == before, "position: standing with a place: no switching")
-- walking north: the arrow points up (north is up on the game's maps)
MOVING = true
for _ = 1, 10 do TRUE.x = TRUE.x + 2; tick(1, 0.3) end
assert(mk.arrow.shown and not mk.dot.shown and math.abs(mk.arrow.rotation) < 0.05, "position: walking north: arrow up")
for _ = 1, 10 do TRUE.y = TRUE.y + 2; tick(1, 0.3) end -- west
assert(math.abs(mk.arrow.rotation - math.pi / 2) < 0.05, "position: walking west: arrow left")
assert(switches > before, "position: walking: rounds again")
MOVING = false
tick(10)
-- the map closes: the quest comes back, the navigation marker too
canvas.art:Hide()
tick()
assert(not P._Running() and track.quest == 123 and track.kind == 0 and track.pinID == nil and navAlpha[2] == 1,
	"position: map closed: the player's tracking given back")

-- setting off: no session, no marker; on again
printed = {}
slash("pos leatrix")
assert(ns.db.position.leatrix == false and table.concat(printed, "\n"):find("off", 1, true), "position: /mdmt pos leatrix off")
canvas.art:Show(); showGnomeregan()
before = switches
tick(5)
assert(switches == before and not mk.shown and track.quest == 123, "position: setting off: nothing")
slash("pos leatrix")
assert(ns.db.position.leatrix == true, "position: /mdmt pos leatrix on")
tick()
assert(mk.shown and P._Running(), "position: setting on again")

-- the player tracks another quest meanwhile: that choice stays, no session for a while
C_SuperTrack.SetSuperTrackedQuestID(456)
assert(not P._Running() and track.quest == 456, "position: the player's new tracking stays")
before = switches
tick(5)
assert(switches == before, "position: backs off after the player's choice")
tick(1, 6)
assert(P._Running(), "position: measures again after the back-off")

-- another dungeon's map (the player is in Deadmines): no marker, no session
INSTANCE = 36
tick(2)
assert(not P._Running() and not mk.shown and track.quest == 456, "position: map of another instance: nothing")
INSTANCE = 90
tick(6) -- looks again every quarter second
assert(P._Running(), "position: back in Gnomeregan")

-- combat: the session stops, the last place stays faint
COMBAT = true
P._events.scripts.OnEvent(P._events, "PLAYER_REGEN_DISABLED")
tick()
assert(not P._Running() and mk.shown and mk.alpha < 1, "position: combat: no session, faint place")
COMBAT = false
tick(); tick(10)
assert(P._Running() and mk.alpha == 1, "position: after combat: measures again")

-- the quest details of the world map are open: no switching; the tracking comes back once they close
QuestMapFrame = { DetailsFrame = Region("Frame") }
before = switches
MOVING = true
tick(5, 0.3)
assert(switches == before, "position: quest details open: no switching")
canvas.art:Hide()
tick()
assert(track.pinType == 2 and not P._Running(), "position: quest details open: tracking given back later")
QuestMapFrame.DetailsFrame:Hide()
tick()
assert(track.quest == 456 and track.pinID == nil, "position: quest details closed: tracking given back")
QuestMapFrame, MOVING = nil, false

-- review 2026-12-03: a fight while the quest details are open, the fight ends (a session starts while the tracking
-- still waits to be given back), a second fight, then the details close: the player's quest comes back, not ours
QuestMapFrame = { DetailsFrame = Region("Frame") }
canvas.art:Show(); showGnomeregan()
MOVING = true
QuestMapFrame.DetailsFrame:Hide()
tick(3, 0.3) -- walking: rounds, a flight master of ours tracked
QuestMapFrame.DetailsFrame:Show()
tick(2, 0.3)
COMBAT = true
P._events.scripts.OnEvent(P._events, "PLAYER_REGEN_DISABLED")
tick()
assert(track.pinType == 2, "position: fight, details open: our flight master still tracked (waits)")
COMBAT = false
tick(6)
assert(P._Running(), "position: after the fight, details still open: session again")
COMBAT = true
P._events.scripts.OnEvent(P._events, "PLAYER_REGEN_DISABLED")
tick()
QuestMapFrame.DetailsFrame:Hide()
tick()
assert(track.quest == 456 and track.kind == 0 and track.pinID == nil, "position: the player's quest given back, not a flight master")
COMBAT, MOVING, QuestMapFrame = false, false, nil
canvas.art:Hide()
tick()

-- another addon's locator runs: ours does not, its place is shown
canvas.art:Show(); showGnomeregan()
ForeverDungeonRoutes.Locator = { Busy = function() return true end, Get = function() return TRUE.x + 30, TRUE.y, 90 end }
before = switches
tick(3)
assert(switches == before and math.abs(P._Fix().x - (TRUE.x + 30)) < 0.01, "position: Forever Dungeon Routes' place used")
ForeverDungeonRoutes.Locator = nil
tick(3)
assert(math.abs(P._Fix().x - TRUE.x) < 0.5, "position: own place again")

-- Leatrix's Wailing Caverns is redrawn (not the game map): no marker, even inside Wailing Caverns
INSTANCE = 43
standAt(279, 0.5, 0.5)
canvas.art:SetTexture("Interface\\AddOns\\Leatrix_Maps\\Leatrix_Maps_Dungeon_Art")
canvas.art:SetTexCoord((1024 + 0.5) / 4096, (2048 - 0.5) / 4096, (2752 + 0.5) / 4096, (3435 - 0.5) / 4096)
tick(3)
assert(not mk.shown and not P._Running(), "position: Leatrix's redrawn Wailing Caverns: no marker")
canvas.art:Hide()
INSTANCE = 90
standAt(226, 0.3, 0.6)
tick()

-- NeedRoll's window: the same floor through its placement (1002 x 668 map from the tiles' top left)
nrTile:SetSize(256, 256)
nrTile:SetTexture(NR .. "Classic\\gnomeregan\\gnomeregan1_1")
tick(3)
local nmk = assert(markerOf(nrView.canvas), "position: marker on NeedRoll's canvas")
assert(nmk.shown and math.abs(nmk.points[1][4] - 0.3 * 1002) < 0.5 and math.abs(nmk.points[1][5] + 0.6 * 668) < 0.5,
	"position: NeedRoll marker at the map spot")
slash("pos needroll")
tick()
assert(not nmk.shown, "position: NeedRoll setting off hides its marker")
slash("pos needroll")
-- an older version of a picture: the place is that of the picture itself
local realShow, oldPos = ns.Position.Show, nil
ns.Position.Show = function(frame, key, ...) if frame == nrView.canvas then oldPos = key end return realShow(frame, key, ...) end
nrTile:SetTexture(NR .. "BlackmawHold_1")
assert(oldPos == 2974 and ns.PositionMaps[2974], "position: NeedRoll's older Blackmaw Hold picture, got " .. tostring(oldPos))
ns.Position.Show = realShow
nrTile:SetTexture(NR .. "UpperBlackrockSpire2_1") -- its own picture: no floor data
tick()
assert(not nmk.shown, "position: NeedRoll's own picture: no marker")
printed = {}
slash("status")
assert(table.concat(printed, "\n"):find("Leatrix Maps on, NeedRoll on", 1, true), "position: status line")
nrTile:SetTexture(449580)
tick()
assert(not P._Running() and track.quest == 456, "position: no map: tracking given back")

-- a game that answers only a frame after the switch: two rounds without distances, then one flight master after the other
P._Reset()
LAG = true
standAt(226, 0.7, 0.3)
canvas.art:Show(); showGnomeregan()
tick(80)
local lf = P._Fix()
assert(lf and math.abs(lf.x - TRUE.x) < 1 and math.abs(lf.y - TRUE.y) < 1, "position: one after the other: the place")
assert(P.Status():find("one by one", 1, true), "position: one after the other in the status")
before = switches
tick(40)
assert(switches == before, "position: one after the other: standing with a place, no switching")
canvas.art:Hide()
tick()
assert(not P._Running() and track.quest == 456 and track.pinID == nil, "position: one after the other: tracking given back")
LAG = false

-- the game since build 71309: no distances inside instances, but where the navigation marker shows on the screen.
-- A simulated camera (pinhole, a frame of delay, markers off the screen held at its edge, 0.3 pixel noise).
P._Reset()
canvas.art:Hide()
tick()
local SW, SH = 1920, 1080
WorldFrame = Region("Frame")
WorldFrame:SetSize(SW, SH)
function WorldFrame:GetCenter() return SW / 2, SH / 2 end
function GetCVar(name) if name == "cameraFov" then return "90" end end
local FOCAL = SH / 2 / math.tan(math.rad(90) * 0.3) -- the game's: as the field of view setting gives it
local CAM = { yaw = 0, pitch = math.rad(-12), zoom = 12 }
function GetCameraZoom() return CAM.zoom end
local navFrame = Region("Frame")
local navShown = { x = SW / 2, y = SH / 2, valid = true, clamped = false }
local navNext = navShown
local noise = 0
local GLITCH
local function camera()
	local fx, fy, fz = math.cos(CAM.yaw) * math.cos(CAM.pitch), math.sin(CAM.yaw) * math.cos(CAM.pitch), math.sin(CAM.pitch)
	return { TRUE.x - fx * CAM.zoom, TRUE.y - fy * CAM.zoom, TRUE.z + 2 - fz * CAM.zoom, CAM.yaw, CAM.pitch, FOCAL }
end
local function navFor()
	local wx, wy, wz
	if track.kind == 6 and track.pinType == 2 then
		local n = ns.TaxiNodes[track.pinID]
		wx, wy, wz = n[2], n[3], n[4]
	else
		wx, wy, wz = TRUE.x + 300, TRUE.y + 900, TRUE.z -- the quest
	end
	-- off the screen: held at the edge as Forever Dungeon Routes 1.7.0 models it, 10 pixels in
	local g = P._Geometry()
	g.inset = 10
	local x, y = P.ShowPlace(camera(), wx, wy, wz, g)
	if math.abs(x) >= SW / 2 - 10.01 or math.abs(y) >= SH / 2 - 10.01 then
		return { x = SW / 2 + x, y = SH / 2 + y, valid = true, clamped = true }
	end
	noise = (noise * 7 + 3) % 11
	if GLITCH == track.pinID then x = x + 40 end -- a marker read wrong
	-- a game that says clamped for markers well inside the screen too (maybe so, 2026-12-12)
	return { x = SW / 2 + x + (noise - 5) * 0.06, y = SH / 2 + y + ((noise * 3) % 11 - 5) * 0.06, valid = true,
		clamped = noise % 2 == 0 }
end
function navFrame:GetCenter() return navShown.x, navShown.y end
C_Navigation = {
	GetFrame = function() return navFrame end,
	HasValidScreenPosition = function() return navShown.valid end,
	WasClampedToScreen = function() return navShown.clamped end,
}
local function stick(n, dt)
	for _ = 1, n or 1 do
		CLOCK = CLOCK + (dt or 0.02)
		navShown = navNext -- the game moves the marker a frame after a switch
		navNext = navFor()
		P._Tick()
	end
end
-- a way to look with many flight masters on the screen
standAt(226, 0.4, 0.55)
local bestYaw, bestN = 0, -1
for deg = 0, 355, 5 do
	CAM.yaw = math.rad(deg)
	local n = 0
	for _, node in pairs(ns.TaxiNodes) do
		if node[1] ~= 2 then
			local x, y = P.Project(camera(), node[2], node[3], node[4])
			if x and math.abs(x) < SW / 2 - 20 and math.abs(y) < SH / 2 - 20 then n = n + 1 end
		end
	end
	if n > bestN then bestYaw, bestN = deg, n end
end
CAM.yaw = math.rad(bestYaw)
assert(bestN >= 8, "screen test: flight masters on the screen " .. bestN)

-- the camera fit itself: exact marker places -> the camera, then the player's place
local exact = {}
for id, node in pairs(ns.TaxiNodes) do
	local x, y = P.Project(camera(), node[2], node[3], node[4])
	if x and node[1] ~= 2 and math.abs(x) < SW / 2 - 20 and math.abs(y) < SH / 2 - 20 then
		exact[#exact + 1] = { x = node[2], y = node[3], z = node[4], sx = x, sy = y }
	end
end
local c0 = camera()
local q, misfit = P.FitCamera({ c0[1] + 40, c0[2] - 30, c0[3] + 5, c0[4] + 0.05, c0[5] - 0.03, FOCAL * 0.95 }, exact, 6)
local px, py = P.PlayerOf(q, CAM.zoom)
assert(misfit < 0.01 and math.abs(px - TRUE.x) < 0.5 and math.abs(py - TRUE.y) < 0.5,
	("screen: camera fit (misfit %.3f, %.2f %.2f yd off)"):format(misfit, px - TRUE.x, py - TRUE.y))

-- in the game: Leatrix shows Gnomeregan, the player stands in it (one flight master's marker read wrong)
GLITCH = exact[3] and nil
for id, node in pairs(ns.TaxiNodes) do
	local x, y = P.Project(camera(), node[2], node[3], node[4])
	if not GLITCH and x and node[1] ~= 2 and math.abs(x) < SW / 2 - 60 and math.abs(y) < SH / 2 - 20 then GLITCH = id end
end
canvas.art:Show(); showGnomeregan()
local t0 = CLOCK
for _ = 1, 400 do
	stick()
	if P._Fix() then break end
end
local sf = P._Fix()
assert(sf, "screen: a place (" .. P.Status() .. ")")
local off = math.sqrt((sf.x - TRUE.x) ^ 2 + (sf.y - TRUE.y) ^ 2)
assert(off < 3, ("screen: the right place, %.1f yd off (%s)"):format(off, P.Status()))
assert(CLOCK - t0 < 2, ("screen: within two seconds (%.2f)"):format(CLOCK - t0))
-- (with it the misfit would be over 8 pixels)
assert(sf.misfit < 2, ("screen: the wrong marker left out (%s)"):format(P.Status()))
GLITCH = nil
assert(P.Status():find("measuring (screen)", 1, true), "screen: status")
assert(navAlpha[2] == 0, "screen: the game's navigation marker hidden")
local smk = assert(markerOf(canvas), "screen: marker")
assert(smk.shown, "screen: marker shown")
-- standing with the place: no switching
stick(40)
before = switches
stick(100)
assert(switches == before, "screen: standing with a place: no switching")
-- walking north, the camera behind: places follow
MOVING = true
P._events.scripts.OnEvent(P._events, "PLAYER_STARTED_MOVING")
local fixes, worst = 0, 0
local lastT = P._Fix().t
for _ = 1, 150 do
	TRUE.x = TRUE.x + 0.14 -- 7 yards a second
	stick()
	local f = P._Fix()
	if f.t ~= lastT then
		lastT, fixes = f.t, fixes + 1
		worst = math.max(worst, math.sqrt((f.x - TRUE.x) ^ 2 + (f.y - TRUE.y) ^ 2))
	end
end
assert(fixes >= 3 and worst < 8, ("screen: walking: %d places, worst %.1f yd off"):format(fixes, worst))
MOVING = false
P._events.scripts.OnEvent(P._events, "PLAYER_STOPPED_MOVING")
-- the player turns the camera while standing: the place still holds (no switching)
stick(60)
before = switches
CAM.yaw = CAM.yaw + 0.4
stick(60)
assert(switches == before and P._Fix(), "screen: camera turned standing: place holds")
-- walking again with the camera turned: a search finds the new camera
MOVING = true
P._events.scripts.OnEvent(P._events, "PLAYER_STARTED_MOVING")
CAM.yaw = math.rad(bestYaw)
lastT = P._Fix().t
local again
for _ = 1, 200 do
	TRUE.y = TRUE.y + 0.1
	stick()
	if P._Fix().t ~= lastT then again = P._Fix(); break end
end
assert(again and math.sqrt((again.x - TRUE.x) ^ 2 + (again.y - TRUE.y) ^ 2) < 8, "screen: a place again after walking on")
MOVING = false
P._events.scripts.OnEvent(P._events, "PLAYER_STOPPED_MOVING")
-- looking straight down: no flight master on the screen, no place, and the rounds slow down
P._Reset()
CAM.pitch = math.rad(-80)
stick(400)
assert(not P._Fix() and P.Status():find("too few on the screen", 1, true), "screen: looking down: no place (" .. P.Status() .. ")")
before = switches
stick(100) -- two seconds
assert(switches - before < 60, "screen: looking down: switching slows down, " .. (switches - before))
CAM.pitch = math.rad(-12)
-- the map closes: the player's tracking comes back
canvas.art:Hide()
stick()
assert(not P._Running() and track.quest == 456 and track.pinID == nil and navAlpha[2] == 1, "screen: tracking given back")
-- the game keeps the marker's place secret: the locator stops, no error
local realSecret = issecretvalue
issecretvalue = function(v) return v == navShown.x end
canvas.art:Show(); showGnomeregan()
stick(20)
assert(P.Status():find("secret", 1, true) and not P._Running(), "screen: secret marker place: stopped (" .. P.Status() .. ")")
issecretvalue = realSecret
canvas.art:Hide()
stick()

-- the player tracks a flight master of their own during a screen session: that is theirs, the session ends
P._Reset()
standAt(226, 0.4, 0.55)
canvas.art:Show(); showGnomeregan()
stick(20)
assert(P._Running() and track.pinType == 2, "screen: session switching")
local theirs
for id, node in pairs(ns.TaxiNodes) do
	if node[1] ~= 2 and id ~= track.pinID then theirs = id; break end
end
C_SuperTrack.SetSuperTrackedMapPin(2, theirs)
assert(not P._Running() and track.pinID == theirs, "screen: the player's own flight master stays")
canvas.art:Hide()
stick()
C_SuperTrack.SetSuperTrackedQuestID(456)

-- a game whose focal length is not the one of the setting: standing rounds learn it, places come right
P._Reset()
FOCAL = FOCAL * 1.03
canvas.art:Show(); showGnomeregan()
for _ = 1, 12 do -- walk a little, stop, stand a while
	MOVING = true
	P._events.scripts.OnEvent(P._events, "PLAYER_STARTED_MOVING")
	for _ = 1, 10 do TRUE.x = TRUE.x + 0.1; stick() end
	MOVING = false
	P._events.scripts.OnEvent(P._events, "PLAYER_STOPPED_MOVING")
	stick(250)
end
local learned = tonumber(P.Status():match("focal length ([%d%.]+) %%"))
assert(learned and math.abs(learned - 103) < 0.5, "screen: focal length learned (" .. P.Status() .. ")")
MOVING = true
P._events.scripts.OnEvent(P._events, "PLAYER_STARTED_MOVING")
for _ = 1, 10 do TRUE.x = TRUE.x + 0.1; stick() end
MOVING = false
P._events.scripts.OnEvent(P._events, "PLAYER_STOPPED_MOVING")
local lt = P._Fix() and P._Fix().t
for _ = 1, 300 do
	stick()
	if P._Fix() and P._Fix().t ~= lt and P._Fix().t > CLOCK - 0.05 then break end
end
local lf2 = P._Fix()
assert(lf2 and math.sqrt((lf2.x - TRUE.x) ^ 2 + (lf2.y - TRUE.y) ^ 2) < 3, "screen: right place with the learned focal length")
FOCAL = FOCAL / 1.03
canvas.art:Hide()
stick()

-- few flight masters on the screen, the rest held at its edges (in game 2026-12-12): markers at the edge count too
P._Reset()
local fewYaw, fewN = nil, 99
for deg = 0, 355, 5 do
	CAM.yaw = math.rad(deg)
	local n = 0
	for _, node in pairs(ns.TaxiNodes) do
		if node[1] ~= 2 then
			local x, y = P.Project(camera(), node[2], node[3], node[4])
			if x and math.abs(x) < SW / 2 - 20 and math.abs(y) < SH / 2 - 20 then n = n + 1 end
		end
	end
	if n >= 4 and n < fewN then fewYaw, fewN = deg, n end
end
CAM.yaw = math.rad(fewYaw)
canvas.art:Show(); showGnomeregan()
local tf, slowest = CLOCK, 0
for _ = 1, 600 do
	local c0 = os.clock()
	stick()
	slowest = math.max(slowest, os.clock() - c0)
	if P._Fix() then break end
end
local ff = P._Fix()
assert(ff and math.sqrt((ff.x - TRUE.x) ^ 2 + (ff.y - TRUE.y) ^ 2) < 5,
	("screen: %d on the screen: a place (%s)"):format(fewN, P.Status()))
realPrint(("  %d on the screen: %.1f yd off after %.1f s, slowest frame %.0f ms"):format(fewN,
	math.sqrt((ff.x - TRUE.x) ^ 2 + (ff.y - TRUE.y) ^ 2), CLOCK - tf, slowest * 1000))
CAM.yaw = math.rad(bestYaw)
canvas.art:Hide()
stick()

-- a game that tells distances again: back to the distance method
P._Reset()
C_Navigation.GetDistance = function() return trueDistance() end
canvas.art:Show(); showGnomeregan()
stick(40)
assert(P.Status():find("in call", 1, true) or P.Status():find("one by one", 1, true), "screen: distances again: distance method (" .. P.Status() .. ")")
C_Navigation.GetDistance = nil
canvas.art:Hide()
stick()
assert(track.quest == 456 and track.pinID == nil, "screen: tracking given back at the end")

realPrint("smoke test ok")
