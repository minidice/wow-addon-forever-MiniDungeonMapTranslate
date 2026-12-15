-- Source: DungeonJournal by Exehn (ForeverDungeonJournal 3.0.10) dungeon map.
-- The journal draws a floor in _G.ForeverDungeonJournalFrame.dungeonMapArtHolder (also moved onto the world map
-- by its world map overlay). Floors with the game's own map use the client's tiles, which are already in the
-- client's language; floors with an addon picture (Forever dungeons, Zul'Farrak, Sunken Temple, ...) show it in
-- dungeonMapArtTiles[1] stretched over the whole holder (FDJ.RenderCustomDungeonMap, floorData.texture).
-- We read that picture's file name and show the labels for it on the holder (= the whole picture).

local _, ns = ...

-- DungeonJournal picture -> labels key of the SAME picture in Leatrix Maps (tools/check_pictures.py, 2026-12-07;
-- "old:" = an older version than Leatrix Maps')
local SAME_AS = {
	HallOfThanesMap = 3065, RuinsOfLordaeronMap = "old:2999", DalaranUnderbellyMap = "2959_2", DalaranCityMap = "old:2959",
	DrownedCityMap = 2970, KroldokMap = 3039, AlcazPrisonMap = 2994, ShapersTerraceMap = "old:3001",
	ExcavationSiteMap = 2998, AlcazPrisonMap2 = "2994_2", DrownedCityAtalByzalMap = "2970_2", ZulFarrakMap = 219, WailingCavernsFull = 279,
	ShadowfangKeep1Fresh = 310, ShadowfangKeep6Fresh = 315,
	BlackmawHoldGroveMap = "old:2974", BlackmawHoldFesteringGrottoMap = "2974_2", BlackmawHoldFallenGroveMap = "2974_3",
	BlackmawHoldEldersMap = "2974_4", BlackmawHoldBurrowMap = "2974_5", BlackmawHoldForbiddenMagicMap = "2974_6",
	HyjalSummitMap = 2981, HyjalSummitUndergroveMap = "2981_2", HyjalSummitEmeraldAntechamberMap = "2981_3", HyjalSummitDreamboundPinnacleMap = "2981_4",
	OnyxiasLairMap = 248,
	BarrowDeepsMap = 3052, BarrowDeepsVordanaarPrisonMap = "3052_2", BarrowDeepsShadowExpanseMap = "3052_3", -- Leatrix 1.60.43
}
-- other pictures have their own labels: "dj:<file name>" (e.g. dj:UpperBlackrockSpireMap)

local lookup -- lower-case file name -> labels key

local function BuildLookup()
	lookup = {}
	for name, key in pairs(SAME_AS) do lookup[name:lower()] = key end
	for key in pairs(ns.Maps or {}) do
		if type(key) == "string" and key:sub(1, 3) == "dj:" then lookup[key:sub(4):lower()] = key end
	end
end

-- "Interface\\AddOns\\ForeverDungeonJournal\\Media\\Maps\\ShadowfangKeep1Fresh" -> labels key (nil for other textures)
local function KeyFor(texture)
	if type(texture) ~= "string" then return nil end
	local s = texture:lower():gsub("/", "\\"):gsub("%.%a+$", "")
	local name = s:match("\\foreverdungeonjournal\\media\\maps\\([%w_]+)$")
		or s:match("\\foreverdungeonjournal\\media\\([%w_]+)$")
	if not name then return nil end
	if not lookup then BuildLookup() end
	return lookup[name]
end

local journal, holder, tile, lastTexture, currentKey

local function Refresh()
	if not holder then return end
	currentKey = nil
	local t = journal.dungeonMapArtTiles and journal.dungeonMapArtTiles[1]
	if not t or t ~= tile or not t:IsShown() then ns.HideLabels(holder) return end
	local key = KeyFor(lastTexture or t:GetTexture())
	ns.Debug("DungeonJournal picture", tostring(lastTexture or t:GetTexture()), "->", tostring(key))
	if key and ns.Maps and ns.Maps[key] then
		currentKey = key
		ns.ShowLabels(holder, key)
	else
		ns.HideLabels(holder)
	end
end

-- the first art tile is created by the journal the first time a map is drawn; hook it once
local function HookTile()
	local t = journal.dungeonMapArtTiles and journal.dungeonMapArtTiles[1]
	if not t or t == tile then return end
	if tile then return end -- the journal keeps its tiles; a new first tile would be unexpected
	tile = t
	hooksecurefunc(t, "SetTexture", function(_, texture) lastTexture = texture end)
	hooksecurefunc(t, "Hide", function() pcall(ns.HideLabels, holder) end)
	hooksecurefunc(t, "Show", function() pcall(Refresh) end)
	hooksecurefunc(t, "SetShown", function() pcall(Refresh) end)
	ns.Debug("hooked DungeonJournal map art")
end

local function OnRender()
	if not holder then
		local j = _G.ForeverDungeonJournalFrame
		local h = j and j.dungeonMapArtHolder
		if not h or not h.HookScript then return end
		journal, holder = j, h
		holder:HookScript("OnSizeChanged", function() pcall(ns.LayoutLabels, holder) end)
		local ev = CreateFrame("Frame") -- a layout skipped in combat (secret sizes) is redone afterwards
		ev:RegisterEvent("PLAYER_REGEN_ENABLED")
		ev:SetScript("OnEvent", function() pcall(ns.LayoutLabels, holder) end)
	end
	HookTile()
	Refresh()
end

ns.RegisterSource({
	name = "DungeonJournal",
	Init = function()
		if C_AddOns and C_AddOns.IsAddOnLoaded and not C_AddOns.IsAddOnLoaded("ForeverDungeonJournal") then return end
		local FDJ = _G.ForeverDungeonJournal_NS
		if type(FDJ) ~= "table" or type(FDJ.RenderCustomDungeonMap) ~= "function" then
			ns.Debug("DungeonJournal map renderer not found (changed version?); staying inactive")
			return
		end
		hooksecurefunc(FDJ, "RenderCustomDungeonMap", function() pcall(OnRender) end)
		pcall(OnRender)
	end,
	Refresh = function() lookup = nil; pcall(Refresh) end,
	Status = function()
		if not holder then return "not hooked (open a dungeon map in /dj)" end
		return "hooked, map " .. tostring(currentKey)
	end,
})
