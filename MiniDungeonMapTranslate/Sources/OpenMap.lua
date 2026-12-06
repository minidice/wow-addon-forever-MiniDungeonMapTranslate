-- Source: OpenMap (v0.8.17) dungeon maps on the world map.
-- Its view _G.OpenMapDungeonView (made the first time a dungeon map is opened, Map\Dungeons.lua) draws a floor as 4 x 3
-- tiles on view.page, a frame that is exactly the 1002 x 668 picture at the current zoom. view.floors[view.floor] is
-- the floor shown, its tiles[1] says which map it is:
--   ...\MapTile\<file ID>: OpenMap's own copy of the game's map of a classic dungeon (Data\Forever\Tiles.lua puts these
--     in place of the game's files), English on every client -> CLASSIC -> ns.GameMapKey (the same files as Forever
--     Dungeon Routes', checked 2026-12-07), or labels of its own: "om:<file ID>" (Scholomance: the later game's maps)
--   a file ID: the game's own map (the client's language): nothing to do
--   ...\MapDungeonDrawn\<name>_1: Santiago Reyes' maps of the new dungeons, the same pictures as Leatrix Maps'
--     (checked pixel by pixel 2026-12-07) but for Blackmaw Hold's first floor, an older version -> PICTURES
--   ...\MapDungeonMinimap\...: the game's minimap pictures (no lettering), and no tiles at all (blank page): nothing

local _, ns = ...

local PICTURES = { -- <name> -> labels
	["2959"] = 2959,
	["dalaran-the-underbelly"] = "2959_2",
	["the-drowned-city"] = 2970,
	["2974"] = "old:2974", -- an older version than Leatrix Maps' picture
	["blackmaw-hold-festering-grotto"] = "2974_2",
	["blackmaw-hold-depths-of-the-fallen-grove"] = "2974_3",
	["blackmaw-hold-depths-of-the-elders"] = "2974_4",
	["blackmaw-hold-depths-of-the-burrow"] = "2974_5",
	["blackmaw-hold-depths-of-forbidden-magic"] = "2974_6",
	["2998"] = 2998,
	["2999"] = 2999,
	["shapers-terrace"] = 3001,
	["prismatic-talus"] = "3001_2",
	["kroldok-stronghold"] = 3039,
	["3065"] = 3065,
}

local CLASSIC = { -- a floor's first tile -> game map ID
	[448226] = 310, [448238] = 311, [448250] = 312, [448262] = 313, [448274] = 314, [448286] = 315, [448298] = 316, -- Shadowfang Keep
	[455959] = 225, -- Stormwind Stockade
	[449591] = 291, [449603] = 292, -- Deadmines
	[448454] = 279, -- Wailing Caverns
	[448106] = 301, -- Razorfen Kraul
	[447578] = 221, [447590] = 222, [447602] = 223, -- Blackfathom Deeps
	[448430] = 230, [448442] = 231, -- Uldaman
	[449580] = 226, [449628] = 227, [449640] = 228, [449652] = 229, -- Gnomeregan
	[452514] = 220, -- Sunken Temple
	[448094] = 300, -- Razorfen Downs
	[449760] = 302, [449772] = 303, [449784] = 304, [449796] = 305, -- Scarlet Monastery
	[449820] = 219, -- Zul'Farrak
	[447662] = 250, [447674] = 251, [447686] = 252, [447698] = 253, [447710] = 254, [447722] = 255, [447734] = 1002297, -- Blackrock Spire
	[447638] = 242, [447650] = 243, -- Blackrock Depths
	[448070] = 248, -- Onyxia's Lair
	[515607] = 233, -- Zul'Gurub
	[448322] = 317, [448334] = 318, -- Stratholme
	[449676] = 280, [449688] = 281, -- Maraudon
	[449736] = 213, -- Ragefire Chasm
	[448058] = 232, -- Molten Core
	[449508] = 235, [449520] = 236, [449532] = 237, [449544] = 238, [449556] = 239, [449568] = 240, -- Dire Maul
	[447770] = 287, [447782] = 288, [447794] = 289, [447806] = 290, -- Blackwing Lair
	[449748] = 247, -- Ruins of Ahn'Qiraj
	[450110] = 319, [450122] = 320, [450134] = 321, -- Ahn'Qiraj Temple
}

local view, page, currentKey, ticker

-- the first tile of the floor shown: a path or a file ID, nil on a blank page
local function FloorTile()
	local floor = type(view.floors) == "table" and view.floor and view.floors[view.floor]
	local tiles = type(floor) == "table" and floor.tiles
	return type(tiles) == "table" and tiles[1] or nil
end

local function KeyFor(tile)
	if type(tile) ~= "string" then return nil end
	local path = tile:lower():gsub("/", "\\")
	local id = path:match("\\openmap\\.*\\maptile\\(%d+)$")
	if id then
		local own = "om:" .. id
		return ns.Maps[own] and own or ns.GameMapKey(CLASSIC[tonumber(id)])
	end
	local name = path:match("\\openmap\\.*\\mapdungeondrawn\\([^\\]+)_1$")
	local key = name and PICTURES[name]
	return key and ns.Maps[key] and key or nil
end

local function Refresh()
	if not page then return end
	local tile = FloorTile()
	currentKey = KeyFor(tile)
	ns.Debug("OpenMap floor", tostring(tile), "->", tostring(currentKey))
	if currentKey then
		ns.ShowLabels(page, currentKey)
	else
		ns.HideLabels(page)
	end
end

local function Hook()
	if page then return true end
	local v = _G.OpenMapDungeonView
	local p, tile = v and v.page, v and type(v.tiles) == "table" and v.tiles[1]
	if not (p and p.HookScript and tile and tile.GetObjectType and tile:GetObjectType() == "Texture") then return false end
	view, page = v, p
	-- a floor is shown: its tiles are set, then shown (hidden on a blank page)
	hooksecurefunc(tile, "SetTexture", function() pcall(Refresh) end)
	hooksecurefunc(tile, "SetShown", function() pcall(Refresh) end)
	page:HookScript("OnSizeChanged", function() pcall(ns.LayoutLabels, page) end) -- zoom
	local ev = CreateFrame("Frame") -- a layout skipped in combat (secret sizes) is redone afterwards
	ev:RegisterEvent("PLAYER_REGEN_ENABLED")
	ev:SetScript("OnEvent", function() pcall(ns.LayoutLabels, page) end)
	ns.Debug("hooked OpenMap dungeon view")
	pcall(Refresh) -- the first floor was drawn before the view could be hooked
	return true
end

-- the view appears the first time a dungeon map is opened: look while the world map is open
local function Watch()
	if page or ticker or not WorldMapFrame or not WorldMapFrame:IsShown() then return end
	ticker = C_Timer.NewTicker(0.2, function()
		if (pcall(Hook) and page) or not WorldMapFrame:IsShown() then
			ticker:Cancel()
			ticker = nil
		end
	end)
end

ns.RegisterSource({
	name = "OpenMap",
	Init = function()
		if C_AddOns and C_AddOns.IsAddOnLoaded and not C_AddOns.IsAddOnLoaded("OpenMap") then return end
		if pcall(Hook) and page then return end
		if WorldMapFrame then
			WorldMapFrame:HookScript("OnShow", function() pcall(Watch) end)
			pcall(Watch)
		end
	end,
	Refresh = function() pcall(Refresh) end,
	Status = function()
		if not page then return "not hooked yet (open a dungeon map on the world map)" end
		return "hooked, labels " .. tostring(currentKey)
	end,
})
