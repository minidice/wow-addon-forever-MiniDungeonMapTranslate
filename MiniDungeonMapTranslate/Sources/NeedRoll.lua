-- Source: NeedRoll by mikebvs (v2.6.2) dungeon and raid maps.
-- NeedRoll keeps everything in its own namespace, so its map views are found by their shape: a frame with .clip,
-- .canvas, .pins and .tiles (12 textures, UI\Overview.lua ns.UI.CreateMapLayer). There is one in its window
-- (global NeedRollFrame / NeedRollNativeFrame / NeedRollDarkFrame / NeedRollElvUIFrame, one per skin) and one laid
-- over the game's world map in dungeons (a child of WorldMapFrame.ScrollContainer, made the first time it shows).
-- A level is drawn as 4 x 3 tiles of 256 from the canvas' top left; the map is the top left 1002 x 668 of them.
-- Tile 1's texture says which map it is:
--   ...\NeedRoll\Media\Maps\Classic\<dungeon>\<name><level>_1 (or <name>1): its copies of the game's classic map
--     tiles (English on every client) -> the game map ID -> ns.GameMapKey (same game files as Forever Dungeon Routes',
--     matched by file ID 2026-12-02)
--   ...\NeedRoll\Media\Maps\<Name>_1: Santiago Reyes' maps (most the same pictures as Leatrix Maps', checked pixel by
--     pixel) and two Upper Blackrock Spire levels of its own -> PICTURES
--   a file ID: the game's own tiles (the client's language): nothing to do
-- The labels are regions of the canvas itself (not a child frame, which would draw over NeedRoll's route and area
-- lines, OVERLAY regions of the canvas): patches in ARTWORK over the ARTWORK tiles, placed through a placement
-- (ns.ShowLabels place) at the tiles' scale (tile size / 256), laid out again when the tiles are resized.
-- NeedRoll shows no player position on its dungeon maps: Position.lua draws it on the canvas (setting "needroll"),
-- for its copies of the game maps and the pictures the floor data fits (not its own pictures).

local _, ns = ...

local CLASSIC = { -- <name><level> -> game map ID
	ahnqiraj1 = 319, ahnqiraj2 = 320, ahnqiraj3 = 321, blackfathomdeeps1 = 221, blackfathomdeeps2 = 222,
	blackfathomdeeps3 = 223, blackrockdepths1 = 242, blackrockdepths2 = 243, blackrockspire1 = 250,
	blackrockspire2 = 251, blackrockspire3 = 252, blackrockspire4 = 253, blackrockspire5 = 254,
	blackrockspire6 = 255, blackrockspire7 = 1002297, blackwinglair1 = 287, blackwinglair2 = 288, blackwinglair3 = 289,
	blackwinglair4 = 290, diremaul1 = 235, diremaul2 = 236, diremaul3 = 237, diremaul4 = 238, diremaul5 = 239,
	diremaul6 = 240, gnomeregan1 = 226, gnomeregan2 = 227, gnomeregan3 = 228, gnomeregan4 = 229, maraudon1 = 280,
	maraudon2 = 281, moltencore1 = 232, naxxramas1 = 162, naxxramas2 = 163, naxxramas3 = 164, naxxramas4 = 165,
	naxxramas5 = 166, naxxramas6 = 167, onyxiaslair1 = 248, ragefire1 = 213, razorfendowns1 = 300,
	razorfenkraul1 = 301, ruinsofahnqiraj = 247, scarletmonastery1 = 302, scarletmonastery2 = 303,
	scarletmonastery3 = 304, scarletmonastery4 = 305, scholomanceold1 = 306, scholomanceold2 = 307,
	scholomanceold3 = 308, scholomanceold4 = 309, shadowfangkeep1 = 310, shadowfangkeep2 = 311,
	shadowfangkeep3 = 312, shadowfangkeep4 = 313, shadowfangkeep5 = 314, shadowfangkeep6 = 315,
	shadowfangkeep7 = 316, stratholme1 = 317, stratholme2 = 318, thedeadmines1 = 291, thedeadmines2 = 292,
	thestockade1 = 225, thetempleofatalhakkar1 = 220, uldaman1 = 230, uldaman2 = 231, wailingcaverns1 = 279,
	zulfarrak = 219, zulgurub = 233,
}

local PICTURES = { -- Media\Maps\<Name> (lower case) -> labels
	hallofthanes = 3065,
	ruinsoflordaeron = 2999,
	excavationsite = "nr:ExcavationSite", -- another version than Leatrix Maps' picture
	cityofdalaran = "old:2959", -- an older version than Leatrix Maps' picture
	dalaransewers = "2959_2",
	blackmawhold = "old:2974", -- (the same)
	blackmawholdgrotto = "2974_2",
	blackmawhold1 = "2974_3",
	blackmawhold2 = "2974_4",
	blackmawhold3 = "2974_5",
	blackmawhold4 = "2974_6",
	upperblackrockspire1 = "nr:UpperBlackrockSpire1",
	upperblackrockspire2 = "nr:UpperBlackrockSpire2",
	-- the raids (v2.6.2)
	barrowdeeps = 3052, barrowdeepsprison = "3052_2", barrowdeepsshadowexpanse = "3052_3",
	hyjalsummit = 2981, hyjalsummitundergrove = "2981_2", hyjalsummitantechamber = "2981_3", hyjalsummitpinnacle = "2981_4",
}

local WINDOWS = { "NeedRollFrame", "NeedRollNativeFrame", "NeedRollDarkFrame", "NeedRollElvUIFrame" }
local MAP_W, MAP_H, TILE = 1002, 668, 256

local hooked = {}       -- [view] = { canvas, tile, place, path, key, k }
local searched = {}     -- [window] = true once its map view was found
local worldLayer        -- the view on the game's world map, once found
local lastKey

-- the labels' key, and the picture's key for the player position (game map ID or Leatrix picture key)
local function KeyFor(path)
	if type(path) ~= "string" then return nil end -- a file ID: the game's own (translated) tiles
	local p = path:lower():gsub("/", "\\")
	local name = p:match("\\needroll\\media\\maps\\classic\\[^\\]+\\([^\\]+)$")
	if name then
		-- tile 1: gnomeregan1_1 -> gnomeregan1, zulfarrak1 -> zulfarrak
		local level = name:match("^(.-)_1$") or name:match("^(.-)1$")
		local id = level and CLASSIC[level]
		return ns.GameMapKey(id), id
	end
	name = p:match("\\needroll\\media\\maps\\([^\\]+)_1$")
	local key = name and PICTURES[name]
	-- its own pictures (nr:) have no floor data; an older version (old:) of a picture has the picture's
	local pos = key
	if type(key) == "string" then
		if key:find("^nr:") then pos = nil end
		local base = key:match("^old:(.+)$")
		if base then pos = tonumber(base) or base end
	end
	if key and ns.Maps[key] then return key, pos end
	return nil, pos
end

local function IsMapView(f)
	return type(f) == "table" and type(f.tiles) == "table" and #f.tiles == 12 and type(f.canvas) == "table"
		and type(f.clip) == "table" and type(f.pins) == "table" and type(f.tiles[1]) == "table"
		and type(f.tiles[1].SetTexture) == "function"
end

-- Frame pixels per pixel of the map (tile size / 256); nil while unknown
local function TileScale(st)
	local w = st.tile:GetWidth()
	if ns.IsSecret(w) or not w or w <= 0 then return nil end
	return w / TILE
end

local function Update(st)
	local key, pos = KeyFor(st.path)
	st.key = key
	ns.Position.Show(st.canvas, pos, st.place, "needroll")
	ns.Debug("NeedRoll map", tostring(st.path), "->", tostring(key))
	if key then
		lastKey = key
		st.k = TileScale(st)
		ns.ShowLabels(st.canvas, key, st.place)
	else
		ns.HideLabels(st.canvas)
	end
end

-- The world map's eased zoom resizes the tiles every frame (ns.UI.PlaceMapArt) and only redraws the level once it
-- settles: follow the size, laying out again only when it really changed.
local function Resize(st)
	if not st.key then return end
	local k = TileScale(st)
	if not k or k == st.k then return end
	st.k = k
	ns.LayoutLabels(st.canvas)
end

local function Hook(view)
	if hooked[view] then return end
	local tile = view.tiles[1]
	local st = { canvas = view.canvas, tile = tile }
	-- the map is the top left MAP_W x MAP_H of the tiles, which start at the canvas' top left (ns.UI.PlaceMapArt)
	st.place = { ToFrame = function(u, v)
		local k = TileScale(st)
		if not k then return nil end
		return u * MAP_W * k, v * MAP_H * k
	end }
	hooked[view] = st
	hooksecurefunc(tile, "SetTexture", function(_, path)
		st.path = path
		pcall(Update, st)
	end)
	hooksecurefunc(tile, "SetSize", function() pcall(Resize, st) end)
	-- already drawn before we found it
	local ok, path = pcall(tile.GetTextureFilePath, tile)
	if not ok or type(path) ~= "string" then ok, path = pcall(tile.GetTexture, tile) end
	if ok and type(path) == "string" then
		st.path = path
		pcall(Update, st)
	end
end

-- Frames below `frame` (a few levels deep) that look like a NeedRoll map view
local function Search(frame, depth)
	if IsMapView(frame) then
		Hook(frame)
		return true
	end
	if depth <= 0 or not frame.GetChildren then return false end
	local found = false
	for _, child in ipairs({ frame:GetChildren() }) do
		if Search(child, depth - 1) then found = true end
	end
	return found
end

local function Find()
	local wm = _G.WorldMapFrame
	if not worldLayer and wm and wm:IsShown() and wm.ScrollContainer then
		for _, child in ipairs({ wm.ScrollContainer:GetChildren() }) do
			if IsMapView(child) then
				worldLayer = child
				Hook(child)
			end
		end
	end
	for _, name in ipairs(WINDOWS) do
		local window = _G[name]
		if type(window) == "table" and not searched[window] and window.IsShown and window:IsShown() then
			if Search(window, 8) then searched[window] = true end
		end
	end
end

ns.RegisterSource({
	name = "NeedRoll",
	Init = function()
		if C_AddOns and C_AddOns.IsAddOnLoaded and not C_AddOns.IsAddOnLoaded("NeedRoll") then return end
		if not C_Timer or not C_Timer.NewTicker then return end
		C_Timer.NewTicker(0.5, function() pcall(Find) end)
	end,
	Refresh = function()
		for _, st in pairs(hooked) do pcall(Update, st) end
	end,
	Status = function()
		local n = 0
		for _ in pairs(hooked) do n = n + 1 end
		if n == 0 then return "not hooked yet (open a dungeon map in NeedRoll)" end
		return ("hooked, %d map view(s)%s, labels %s"):format(n, worldLayer and " incl. world map" or "", tostring(lastKey))
	end,
})
