-- MiniDungeonMapTranslate: translated place names on top of dungeon map addons.
-- Generic part: settings, slash command and the label renderer.
-- A source (Sources\*.lua) finds the frame where an addon draws a dungeon map image and calls
--   ns.ShowLabels(frame, mapID)  when that frame shows the map image of game map mapID (frame = whole image)
--   ns.LayoutLabels(frame)       when the frame changes size
--   ns.HideLabels(frame)         when the map image goes away
-- For each label we draw a text-free eraser patch over the English name and the translation with FontStrings.
-- If anything is not where a source expects it, that source stays silent and does nothing.

local ADDON, ns = ...

local ACCENT = "|cff66ccff"
local MAX_FONT = 200

-- Sizes and offsets are in map pixels of a 1024-wide map image; they scale with the frame.
-- layers are drawn behind the main text, back to front:
--   ring = copies all around the text at that radius (outline / halo), dirs = how many (default 8)
--   dx/dy = one offset copy (shadow / highlight). Positive dy is down.
-- gradient = main text colors from top to bottom, drawn as horizontal bands (clipped frames).
local STYLES = {
	title = {
		size = 19, color = { 0.96, 0.80, 0.33 },
		gradient = { { 1.00, 0.95, 0.62 }, { 0.99, 0.85, 0.40 }, { 0.94, 0.71, 0.23 }, { 0.82, 0.55, 0.14 } },
		layers = {
			{ color = { 0.12, 0.06, 0.00, 0.35 }, ring = 2.0, dirs = 16 }, -- soft outer edge
			{ color = { 0.08, 0.04, 0.00, 0.75 }, dx = 0.7, dy = 1.8 },    -- drop shadow
			{ color = { 0.22, 0.11, 0.02, 1.00 }, ring = 1.1 },             -- dark outline
			{ color = { 1.00, 0.96, 0.72, 0.55 }, dx = -0.45, dy = -0.55 }, -- light top-left rim (emboss)
		},
	},
	label = {
		size = 12, color = { 0.22, 0.14, 0.04 },
		glow = { color = { 0.96, 0.88, 0.55, 0.45 }, padX = 7, padY = 5 },
		layers = { -- yellow halo that follows the letters, like the original map labels
			{ color = { 1.00, 0.93, 0.60, 0.20 }, ring = 2.3, dirs = 16 },
			{ color = { 1.00, 0.93, 0.60, 0.35 }, ring = 1.4, dirs = 12 },
			{ color = { 0.99, 0.92, 0.60, 0.55 }, ring = 0.7 },
		},
	},
}

local function RingOffsets(n)
	local out = {}
	for k = 0, n - 1 do
		local a = 2 * math.pi * k / n
		out[#out + 1] = { math.cos(a), math.sin(a) }
	end
	return out
end

local sources = {}
ns.Sources = sources -- for /mdmt pos
local views = {} -- [frame] = { mapID = number|nil, widgets = {} }

function ns.Print(...)
	print(ACCENT .. "MiniDungeonMapTranslate|r", ...)
end

function ns.Debug(...)
	if ns.db and ns.db.debug then ns.Print(...) end
end

-- Frame sizes can be secret values in combat on this client (see Leatrix_Maps.lua IsSecret)
function ns.IsSecret(...)
	if not issecretvalue then return false end
	for i = 1, select("#", ...) do
		if issecretvalue((select(i, ...))) then return true end
	end
	return false
end
local IsSecret = ns.IsSecret

-- Languages with label data (LibBabble-SubZone locales)
ns.LOCALES = { "deDE", "esES", "esMX", "frFR", "itIT", "koKR", "ptBR", "ruRU", "zhCN", "zhTW" }

-- Language of the labels: /mdmt lang override, else the client language
function ns.Locale()
	return (ns.db and ns.db.locale) or GetLocale()
end

-- Labels for the game's own map art of game map id, as an addon draws it from English copies of the game's tiles
-- (Forever Dungeon Routes, NeedRoll): "fdr:<id>" where the game map differs from Leatrix Maps' copy (banners Leatrix
-- removed, other layouts), otherwise the labels of Leatrix Maps' picture of the same map. nil = none.
local NOT_GAME_MAP = { [279] = true } -- Leatrix pictures that are not the game map of that ID (Leatrix redrew it)
function ns.GameMapKey(id)
	if type(id) ~= "number" or not ns.Maps then return nil end
	local own = "fdr:" .. id
	if ns.Maps[own] then return own end
	if not NOT_GAME_MAP[id] and ns.Maps[id] then return id end
end

-- Sources register { name = "...", Init = fn, Refresh = fn, Status = fn -> string }
function ns.RegisterSource(src)
	sources[#sources + 1] = src
end

---------------------------------------------------------------- widgets

local function GetView(frame)
	local v = views[frame]
	if not v then
		v = { widgets = {} }
		views[frame] = v
	end
	return v
end

local function GetWidget(frame, v, i)
	local wdg = v.widgets[i]
	if wdg then return wdg end
	wdg = { fonts = {} }
	-- regions of the map frame, below its child frames (boss/entrance pins). Textures go in ARTWORK above
	-- the map texture (ARTWORK sublevel 0), text in OVERLAY, so text is always drawn over patch and glow.
	wdg.patch = frame:CreateTexture(nil, "ARTWORK", nil, 6)
	wdg.glow = frame:CreateTexture(nil, "ARTWORK", nil, 7)
	v.widgets[i] = wdg
	return wdg
end

local function NewFont(frame, sub)
	local fs = frame:CreateFontString(nil, "OVERLAY")
	fs:SetDrawLayer("OVERLAY", sub)
	fs:SetJustifyH("CENTER")
	-- no SetWordWrap(false): a non-wrapping FontString shows only the first line of "a\nb" as "a...".
	-- No width is set, so text only breaks at our "\n".
	if fs.SetShadowOffset then fs:SetShadowOffset(0, 0) end
	return fs
end

-- { main = FontString, color, copies = { { fs, dx, dy, color, sub }, ... } } for this style, created once.
-- In game, FontStrings that were changed last get drawn on top regardless of their draw sublevel, and a
-- font change can reset the text color. So every layout updates the copies first and the main text last,
-- and reapplies color and draw layer each time.
local MAIN_SUB = 6
local function GetFonts(frame, wdg, styleName)
	local set = wdg.fonts[styleName]
	if set then return set end
	local st = STYLES[styleName] or STYLES.label
	set = { copies = {} }
	for li, layer in ipairs(st.layers or {}) do
		local offsets = layer.ring and RingOffsets(layer.dirs or 8) or { { layer.dx or 0, layer.dy or 0 } }
		local r = layer.ring or 1
		local sub = math.min(1 + li, 5)
		for _, o in ipairs(offsets) do
			local fs = NewFont(frame, sub)
			table.insert(set.copies, { fs = fs, dx = o[1] * r, dy = o[2] * r, color = layer.color, sub = sub })
		end
	end
	set.main = NewFont(frame, MAIN_SUB)
	set.color = st.color
	-- gradient: one clipping frame per horizontal band, each holding a copy of the main text in its color.
	-- Child frames draw above the map frame's own regions (patch, outline), so the bands sit on top.
	if st.gradient and frame.SetClipsChildren then
		set.bands = {}
		for _, color in ipairs(st.gradient) do
			local clip = CreateFrame("Frame", nil, frame)
			clip:SetClipsChildren(true)
			clip:SetFrameLevel(frame:GetFrameLevel() + 1)
			clip:Hide()
			table.insert(set.bands, { clip = clip, fs = NewFont(clip, MAIN_SUB), color = color })
		end
	end
	wdg.fonts[styleName] = set
	return set
end

local function HideWidget(wdg)
	wdg.patch:Hide()
	if wdg.line then wdg.line:Hide() end
	wdg.glow:Hide()
	for _, set in pairs(wdg.fonts) do
		set.main:Hide()
		for _, c in ipairs(set.copies) do c.fs:Hide() end
		for _, b in ipairs(set.bands or {}) do
			b.fs:Hide()
			b.clip:Hide()
		end
	end
end

local function HideView(v)
	for _, wdg in ipairs(v.widgets) do HideWidget(wdg) end
end

-- The strength of a label's patch, glow and text: a map addon that fades its map pictures (ns.SetLabelsAlpha)
local function ApplyAlpha(wdg, a)
	wdg.patch:SetAlpha(a)
	if wdg.line then wdg.line:SetAlpha(a) end
	wdg.glow:SetAlpha(a)
	for _, set in pairs(wdg.fonts) do
		set.main:SetAlpha(a)
		for _, c in ipairs(set.copies) do c.fs:SetAlpha(a) end
		for _, b in ipairs(set.bands or {}) do b.fs:SetAlpha(a) end
	end
end

---------------------------------------------------------------- layout

local function SetFontSize(fs, path, size)
	fs:SetFont(path, math.max(1, math.min(MAX_FONT, size)), "")
end

-- "a b c d" -> "a b\nc d" at the space nearest the middle (nil if there is no space)
local function SplitTwo(text)
	if text:find("\n", 1, true) then return nil end
	local best, mid = nil, #text / 2
	for i in text:gmatch("() ") do
		if not best or math.abs(i - mid) < math.abs(best - mid) then best = i end
	end
	if best then return text:sub(1, best - 1) .. "\n" .. text:sub(best + 1) end
end

-- Width (widest line, measured line by line so it does not depend on how the client
-- measures "\n") and height of text in fs. Leaves fs showing text. nil if a value is secret.
local function Measure(fs, text)
	local w = 0
	for line in (text .. "\n"):gmatch("(.-)\n") do
		fs:SetText(line)
		local lw = fs:GetStringWidth()
		if IsSecret(lw) or not lw then return nil end
		if lw > w then w = lw end
	end
	fs:SetText(text)
	local th = fs:GetStringHeight()
	if IsSecret(th) or not th then return nil end
	return w, th
end

local MIN_ONE_LINE = 0.75 -- shrink a one-line label below this and two lines are tried

-- Largest size <= base at which text fits maxw x maxh. Returns size, width, height (nil on secret values).
local function Fit(fs, path, text, base, maxw, maxh)
	local size = math.min(base, MAX_FONT)
	for _ = 1, 3 do -- font sizes snap to pixels, so correct up to twice
		SetFontSize(fs, path, size)
		local tw, th = Measure(fs, text)
		if not tw then return nil end
		local k = 1
		if tw > maxw and tw > 0 then k = maxw / tw end
		if th > maxh and th > 0 then k = math.min(k, maxh / th) end
		if k >= 0.999 then return size, tw, th end
		size = size * k
	end
	SetFontSize(fs, path, size)
	local tw, th = Measure(fs, text)
	if not tw then return nil end
	return size, tw, th
end

-- Where one label goes in the frame (pixels from its top left, y down):
--   cx, cy = text center, maxw/maxh = room for the text, s = frame pixels per pixel of the map image,
--   patch = { x, y, w, h } (not turned) or { cx, cy, w, h, dx, dy } (turned: center, size along the picture's
--   axes and the direction of its x axis in the frame)
-- Without a placement the frame is the whole picture. With one (a map addon that turns the picture, see
-- ns.ShowLabels) place.ToFrame(u, v) gives the frame position of the picture point u, v (fractions of it).
local function Geometry(lab, w, h, iw, place)
	if not place then
		return { cx = lab.cx * w, cy = lab.cy * h, maxw = lab.mw * w, maxh = lab.h * h, s = w / iw,
			patch = { lab.x * w, lab.y * h, lab.w * w, lab.h * h } }
	end
	local pw, ph, ux, uy = place.pw, place.ph, place.ux, place.uy
	local cx, cy = place.ToFrame(lab.cx, lab.cy)
	if place.flat then -- (almost) not turned: a plain patch at the picture's position in the frame
		local x0, y0 = place.ToFrame(lab.x, lab.y)
		return { cx = cx, cy = cy, maxw = lab.mw * pw, maxh = lab.h * ph, s = pw / iw,
			patch = { x0, y0, lab.w * pw, lab.h * ph } }
	end
	local px, py = place.ToFrame(lab.x + lab.w / 2, lab.y + lab.h / 2)
	return { cx = cx, cy = cy, maxw = lab.mw * pw, maxh = lab.h * ph, s = pw / iw,
		patch = { px, py, lab.w * pw, lab.h * ph, ux, uy }, turned = true }
end

-- Draws the translated text of one label. Returns true when it is on screen.
local function LayoutText(frame, wdg, lab, text, locale, g)
	local st = STYLES[lab.style] or STYLES.label
	local path = ns.Fonts.Get(lab.style == "title" and "title" or "label", locale)
	if not path then return false end -- no font for this language: keep the English
	local set = GetFonts(frame, wdg, lab.style)
	local s = g.s -- style sizes are in pixels of the map image
	local main = set.main
	local base = st.size * (lab.size or 1) * s
	local maxw, maxh = g.maxw, g.maxh
	-- measure on a hidden FontString so the visible ones are only touched once, in drawing order
	-- (shown with alpha 0 while measuring, in case a hidden FontString does not report its size)
	local m = wdg.measure
	if not m then
		m = frame:CreateFontString(nil, "BACKGROUND")
		m:SetAlpha(0)
		wdg.measure = m
	end
	m:Show()
	m:SetSpacing(s)
	-- too big for the patch: shrink, or use two lines if one line would get much smaller
	local size, tw, th = Fit(m, path, text, base, maxw, maxh)
	local two = size and size < base * MIN_ONE_LINE and SplitTwo(text)
	if two then
		local size2, tw2, th2 = Fit(m, path, two, base, maxw, maxh)
		if size2 and size2 > size then
			text, size, tw, th = two, size2, tw2, th2
		end
	end
	m:Hide()
	if not size then return false end

	local cx, cy = g.cx, -g.cy -- frame coordinates for SetPoint (y up)
	local function Apply(fs, color, sub, x, y)
		SetFontSize(fs, path, size)
		fs:SetSpacing(s)
		fs:SetText(text)
		fs:SetTextColor(unpack(color))
		fs:SetDrawLayer("OVERLAY", sub)
		fs:ClearAllPoints()
		fs:SetPoint("CENTER", frame, "TOPLEFT", x, y)
		fs:Show()
	end
	for _, c in ipairs(set.copies) do
		Apply(c.fs, c.color, c.sub, cx + c.dx * s, cy - c.dy * s)
	end
	Apply(main, set.color, MAIN_SUB, cx, cy) -- last, so it is drawn on top

	-- gradient bands over the main text: band i shows the text clipped to the i-th horizontal slice
	if set.bands then
		local n = #set.bands
		local pad = 3 * s + 2
		local top, bh = cy + th / 2, th / n -- frame coordinates, y grows upward
		for i, b in ipairs(set.bands) do
			Apply(b.fs, b.color, MAIN_SUB, cx, cy)
			local extraTop = (i == 1) and pad or 0
			local extraBottom = (i == n) and pad or 0
			b.clip:ClearAllPoints()
			b.clip:SetPoint("TOPLEFT", frame, "TOPLEFT", cx - tw / 2 - pad, top - (i - 1) * bh + extraTop)
			b.clip:SetSize(tw + 2 * pad, bh + extraTop + extraBottom)
			b.clip:Show()
		end
	end

	if st.glow and ns.Glow then
		local g = st.glow
		wdg.glow:SetTexture(ns.GlowPath)
		wdg.glow:SetTexCoord(unpack(ns.Glow))
		wdg.glow:SetVertexColor(unpack(g.color))
		wdg.glow:ClearAllPoints()
		wdg.glow:SetPoint("CENTER", frame, "TOPLEFT", cx, cy)
		wdg.glow:SetSize(tw + 2 * g.padX * s, th + 2 * g.padY * s)
		wdg.glow:Show()
	end
	return true
end

-- Draw layer of the patch and glow (ns.SetLabelsLayer). ARTWORK: above a map texture in ARTWORK sublevel 0.
-- BORDER: for a map addon whose picture is in BACKGROUND and that draws its own highlights in BORDER (sublevel 0),
-- which then stay visible over the patches.
local PATCH_LAYERS = {
	ARTWORK = { patch = 6, glow = 7 },
	BORDER = { patch = -3, glow = -2 },
}

-- One label: the text first, and the eraser only once the translation is on screen
-- (so a failure never leaves the English erased with nothing in its place)
local function LayoutLabel(frame, v, i, lab, text, locale, eraseOnly, atlas, g)
	local wdg = GetWidget(frame, v, i)
	if not eraseOnly and not LayoutText(frame, wdg, lab, text, locale, g) then
		HideWidget(wdg)
		return false
	end
	local layer = PATCH_LAYERS[v.layer] or PATCH_LAYERS.ARTWORK
	wdg.patch:SetDrawLayer(v.layer or "ARTWORK", layer.patch)
	wdg.glow:SetDrawLayer(v.layer or "ARTWORK", layer.glow)
	if wdg.line then wdg.line:SetDrawLayer(v.layer or "ARTWORK", layer.patch) end
	local p = g.patch
	if g.turned then
		-- a turned patch: a Line region is drawn along start -> end with its texture's x axis that way, so the
		-- parchment turns with the picture (the text stays upright)
		local line = wdg.line
		if not line then
			line = frame:CreateLine(nil, v.layer or "ARTWORK", nil, layer.patch)
			wdg.line = line
		end
		wdg.patch:Hide()
		local hx, hy = p[5] * p[3] / 2, p[6] * p[3] / 2
		line:SetTexture(atlas)
		line:SetTexCoord(unpack(lab.e))
		line:SetThickness(p[4])
		line:SetStartPoint("TOPLEFT", frame, p[1] - hx, -(p[2] - hy))
		line:SetEndPoint("TOPLEFT", frame, p[1] + hx, -(p[2] + hy))
		line:Show()
		return true
	end
	if wdg.line then wdg.line:Hide() end
	local tex = wdg.patch
	tex:SetTexture(atlas)
	tex:SetTexCoord(unpack(lab.e))
	tex:ClearAllPoints()
	tex:SetPoint("TOPLEFT", frame, "TOPLEFT", p[1], -p[2])
	tex:SetSize(p[3], p[4])
	tex:Show()
	return true
end

-- A map addon that turns the picture: the size of the picture's axes in the frame, the direction of its x axis
-- and its angle (degrees, counter-clockwise on screen). nil when the frame position cannot be worked out.
local ENGLISH_MIN_TURN = 10 -- pictures turned at least this much get the English redrawn upright too
-- below this the patch is drawn as a plain texture: half a 600 px title off by under 3 px, inside the patch margin
local FLAT_TURN = 0.5
local function PreparePlace(place)
	local x0, y0 = place.ToFrame(0, 0)
	local x1, y1 = place.ToFrame(1, 0)
	local x2, y2 = place.ToFrame(0, 1)
	if IsSecret(x0, y0, x1, y1, x2, y2) or not (x0 and y0 and x1 and y1 and x2 and y2) then return nil end
	local ax, ay, bx, by = x1 - x0, y1 - y0, x2 - x0, y2 - y0
	local pw, ph = math.sqrt(ax * ax + ay * ay), math.sqrt(bx * bx + by * by)
	if not (pw > 0 and ph > 0) then return nil end
	place.pw, place.ph, place.ux, place.uy = pw, ph, ax / pw, ay / pw
	place.angle = math.deg((math.atan2 or math.atan)(-ay, ax)) -- WoW's Lua 5.1 has atan2
	place.english = math.abs(place.angle) >= ENGLISH_MIN_TURN
	place.flat = math.abs(place.angle) < FLAT_TURN
	return place
end

---------------------------------------------------------------- names from the game

-- UTF-8 capitals for the Latin-1 and Cyrillic letters the uppercase languages use (string.upper is ASCII only)
local function Upper(s)
	return (s:gsub("[%z\1-\127\194-\244][\128-\191]*", function(c)
		if #c == 1 then return c:upper() end
		if #c ~= 2 then return nil end
		local cp = (c:byte(1) - 0xC0) * 64 + (c:byte(2) - 0x80)
		if (cp >= 0xE0 and cp <= 0xFE and cp ~= 0xF7) or (cp >= 0x430 and cp <= 0x44F) then
			cp = cp - 0x20
		elseif cp >= 0x450 and cp <= 0x45F then
			cp = cp - 0x50
		else
			return nil
		end
		return string.char(0xC0 + math.floor(cp / 64), 0x80 + cp % 64)
	end))
end
ns.Upper = Upper

-- The client's own name for the label's area IDs (all IDs must agree), cached; false = none
local gameNames = {}
local function GameName(lab)
	local cached = gameNames[lab]
	if cached ~= nil then return cached or nil end
	local name
	if lab.area and C_Map and C_Map.GetAreaInfo then
		for _, id in ipairs(lab.area) do
			local ok, res = pcall(C_Map.GetAreaInfo, id)
			if ok and type(res) == "table" then res = res.name end
			if ok and type(res) == "string" and res ~= "" then
				if name and name ~= res then name = nil; break end
				name = res
			end
		end
	end
	gameNames[lab] = name or false
	return name
end

-- Text for a label: the game's own name when the label language is the client language,
-- otherwise (or when the game has none) the name stored at build time (Babble / unofficial).
-- nil = keep the original art (no name, or the same as the English).
local function LabelText(lab, locale)
	local stored = lab.text and lab.text[locale]
	if locale ~= GetLocale() then return stored end
	local name = GameName(lab)
	if not name or not lab.en then return stored end
	if name:lower() == lab.en:lower() then return nil end -- the game says the English name: keep the art
	if ns.UpperLocales and ns.UpperLocales[locale] then name = Upper(name) end
	if stored and stored:gsub("\n", " ") == name then return stored end -- same name: keep the build's line break
	if (lab.lines or 1) > 1 then name = SplitTwo(name) or name end
	return name
end
ns.LabelText = LabelText

local function Layout(frame, v)
	local labels = v.mapID and ns.Maps and ns.Maps[v.mapID]
	if not labels or not ns.db or not ns.db.enabled then
		HideView(v)
		return
	end
	local w, h, place
	if v.place then -- the placement gives every position, the frame's size is not used
		local ok, res = pcall(PreparePlace, v.place)
		place = ok and res or nil
		if not place then return end -- picture whose position is unknown right now: keep what is shown
	else
		w, h = frame:GetSize()
		-- size unknown (secret in combat, or not laid out yet): keep what is shown, the next resize lays out again
		if IsSecret(w, h) or not w or w <= 0 or not h or h <= 0 then return end
	end
	HideView(v)
	local locale = ns.Locale()
	local eraseOnly = ns.db.mode == "erase"
	local atlas = ns.AtlasPages[labels.page or 1] -- this map's eraser atlas page
	local iw = labels.iw or 1024
	for i, lab in ipairs(labels) do
		local text = LabelText(lab, locale)
		-- a steeply turned picture: names without a translation (English clients too) are redrawn upright in English
		local textLocale = locale
		if not text and place and place.english and lab.src then
			text, textLocale = lab.src, "enUS"
		end
		if text then
			local ok, res = pcall(function()
				return LayoutLabel(frame, v, i, lab, text, textLocale, eraseOnly, atlas, Geometry(lab, w, h, iw, place))
			end)
			if not ok or not res then
				if v.widgets[i] then HideWidget(v.widgets[i]) end
				ns.Debug("label", lab.id, "skipped", not ok and tostring(res) or "")
			else
				ApplyAlpha(v.widgets[i], v.alpha or 1)
			end
		end
	end
end

-- A map addon that fades its map pictures: the labels on frame at the same strength (0..1)
function ns.SetLabelsAlpha(frame, a)
	if IsSecret(a) or type(a) ~= "number" then return end
	local v = GetView(frame)
	v.alpha = a
	for _, wdg in ipairs(v.widgets) do ApplyAlpha(wdg, a) end
end

-- The draw layer of the patches on frame: "ARTWORK" (default) or "BORDER" (see PATCH_LAYERS)
function ns.SetLabelsLayer(frame, layer)
	if not PATCH_LAYERS[layer] then return end
	local v = GetView(frame)
	v.layer = layer
	if v.mapID then Layout(frame, v) end
end

-- place (optional): the map addon draws the picture turned; place.ToFrame(u, v) -> x, y gives the frame position
-- (pixels from its top left, y down) of the picture point u, v (0..1 across and down the picture). The eraser
-- patches then turn with the picture and the text is written upright.
function ns.ShowLabels(frame, mapID, place)
	local v = GetView(frame)
	if v.mapID ~= mapID then HideView(v) end -- never keep another map's labels (Layout may skip)
	v.mapID = mapID
	v.place = place
	Layout(frame, v)
	ns.Debug("map", mapID, ns.Maps and ns.Maps[mapID] and "labels" or "no labels",
		place and place.angle and ("turned %.1f"):format(place.angle) or "")
end

function ns.LayoutLabels(frame)
	local v = views[frame]
	if v and v.mapID then Layout(frame, v) end
end

function ns.HideLabels(frame)
	local v = views[frame]
	if v then
		v.mapID, v.place = nil, nil
		HideView(v)
	end
end

local function RefreshAll()
	ns.Fonts.Reset()
	for k in pairs(gameNames) do gameNames[k] = nil end
	for frame, v in pairs(views) do
		if v.mapID then pcall(Layout, frame, v) end
	end
	for _, src in ipairs(sources) do
		if src.Refresh then pcall(src.Refresh) end
	end
end

---------------------------------------------------------------- startup

local f = CreateFrame("Frame")
f:RegisterEvent("ADDON_LOADED")
f:RegisterEvent("PLAYER_LOGIN")
f:SetScript("OnEvent", function(_, event, name)
	if event == "ADDON_LOADED" and name == ADDON then
		MiniDungeonMapTranslateDB = MiniDungeonMapTranslateDB or {}
		ns.db = MiniDungeonMapTranslateDB
		if ns.db.enabled == nil then ns.db.enabled = true end
		ns.db.fonts = ns.db.fonts or {}
		ns.db.position = ns.db.position or {} -- [map addon] = false: no player position on its maps (Position.lua)
	elseif event == "PLAYER_LOGIN" then
		if ns.Options then pcall(ns.Options.Init) end
		for _, src in ipairs(sources) do
			if src.Init then pcall(src.Init) end
		end
	end
end)

---------------------------------------------------------------- /mdmt

local function PrintFonts()
	local locale = ns.Locale()
	local list = ns.Fonts.List(locale)
	local cur = { title = ns.Fonts.Get("title", locale), label = ns.Fonts.Get("label", locale) }
	ns.Print("글꼴 목록 / fonts (" .. locale .. "):")
	for i, fnt in ipairs(list) do
		local mark = (fnt.path == cur.title and " [title]" or "") .. (fnt.path == cur.label and " [label]" or "")
		print(("  %d. %s%s%s"):format(i, fnt.name, fnt.safe and "" or " *", mark))
	end
	print("  * 이 언어 글자가 없을 수 있음 / may lack letters for this language")
	print("  /mdmt font title <번호>, /mdmt font label <번호>, /mdmt font reset")
end

local function Help()
	ns.Print("명령어 / commands:")
	print("  /mdmt  켜기/끄기 (on/off)")
	print("  /mdmt font  글꼴 목록·변경 (fonts)")
	print("  /mdmt lang <deDE|frFR|...|auto>  표시 언어 (label language)")
	print("  /mdmt mode  text/erase 전환 (erase = 지우개만, for tuning)")
	print("  /mdmt pos [leatrix|needroll]  던전 안 내 위치 표시 켜기/끄기 (player position on/off)")
	print("  /mdmt config  설정 창 (settings)")
	print("  /mdmt status, /mdmt debug, /mdmt dump")
end

SLASH_MINIDUNGEONMAPTRANSLATE1 = "/mdmt"
SlashCmdList.MINIDUNGEONMAPTRANSLATE = function(msg)
	local db = ns.db
	local args = {}
	for word in (msg or ""):gmatch("%S+") do args[#args + 1] = word end
	local cmd = (args[1] or ""):lower()
	if cmd == "" then
		db.enabled = not db.enabled
		ns.Print(db.enabled and "켜짐 (on)" or "꺼짐 (off)")
		RefreshAll()
	elseif cmd == "debug" then
		db.debug = not db.debug
		ns.Print("debug", db.debug and "on" or "off")
	elseif cmd == "mode" then
		if db.mode == "erase" then db.mode = nil else db.mode = "erase" end
		ns.Print("mode", db.mode or "text")
		RefreshAll()
	elseif cmd == "lang" then
		local want = (args[2] or "auto"):lower()
		local found = want == "auto" and "auto" or want == "enus" and "enUS" -- enUS = show the original
		for _, loc in ipairs(ns.LOCALES) do
			if loc:lower() == want then found = loc end
		end
		if not found then
			ns.Print("언어 코드 / language codes: auto, enUS, " .. table.concat(ns.LOCALES, ", "))
			return
		end
		db.locale = (found ~= "auto") and found or nil
		ns.Print("language", ns.Locale())
		RefreshAll()
	elseif cmd == "font" then
		local which = (args[2] or ""):lower()
		if which == "reset" then
			db.fonts = {}
			RefreshAll()
			ns.Print("글꼴 기본값 (fonts reset)")
		elseif (which == "title" or which == "label") and tonumber(args[3]) then
			local fnt = ns.Fonts.List(ns.Locale())[tonumber(args[3])]
			if fnt then
				db.fonts[which] = fnt.id
				RefreshAll()
				ns.Print(which, "->", fnt.name)
			else
				PrintFonts()
			end
		else
			PrintFonts()
		end
	elseif cmd == "dump" then
		-- what is actually on screen, for bug reports
		local ok, err = pcall(function()
			for _, v in pairs(views) do
				ns.Print("map", tostring(v.mapID), "language", ns.Locale(),
					v.place and v.place.angle and ("turned %.1f, English upright: %s"):format(v.place.angle,
						tostring(v.place.english)) or "")
				for _, lab in ipairs(v.mapID and ns.Maps[v.mapID] or {}) do
					if lab.unofficial and lab.unofficial[ns.Locale()] then
						print(("  %s: 임시 번역 / unofficial name (%s)"):format(lab.id, tostring(lab.text[ns.Locale()]):gsub("\n", " ")))
					end
					if lab.area then
						print(("  %s: 게임 지명 / game name (area %s): %s"):format(lab.id, table.concat(lab.area, ","),
							tostring(GameName(lab))))
					end
				end
				for i, wdg in ipairs(v.widgets) do
					for style, set in pairs(wdg.fonts) do
						local m = set.main
						if m:IsShown() then
							local file, size = m:GetFont()
							local r, g, b, a = m:GetTextColor()
							local layer, sub = m:GetDrawLayer()
							print(("  %d %s [%s] %s %.1f  rgba %.2f %.2f %.2f %.2f  %s %s  alpha %.2f"):format(
								i, style, (m:GetText() or ""):gsub("\n", "/"), tostring(file), size or 0,
								r or -1, g or -1, b or -1, a or -1, tostring(layer), tostring(sub), m:GetEffectiveAlpha()))
						end
					end
					print(("  %d patch %s turned patch %s glow %s"):format(i, tostring(wdg.patch:IsShown()),
						tostring(wdg.line and wdg.line:IsShown() or false), tostring(wdg.glow:IsShown())))
				end
			end
		end)
		if not ok then ns.Print("dump error", tostring(err)) end
	elseif cmd == "pos" or cmd == "position" then
		ns.Options.Command(args[2])
	elseif cmd == "config" or cmd == "options" then
		if not ns.Options.Open() then ns.Options.Command() end
	elseif cmd == "status" then
		ns.Print("on:", tostring(db.enabled), "language:", ns.Locale(), "mode:", db.mode or "text")
		for _, src in ipairs(sources) do
			print("  " .. src.name .. ": " .. (src.Status and src.Status() or "?"))
		end
		if ns.Position then print("  내 위치 / position: " .. ns.Position.Status()) end
	else
		Help()
	end
end
