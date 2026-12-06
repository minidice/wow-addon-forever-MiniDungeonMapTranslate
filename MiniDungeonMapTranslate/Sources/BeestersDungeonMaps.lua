-- Source: Beester's Dungeon Maps by beest_er (1.9.0) dungeon map on the world map.
-- Its view _G.BeestersDungeonMapsView (made the first time a dungeon map is opened) draws a floor in view.Art
-- (3:2, the whole map). Classic floors use the game's own map tiles by file ID (in the client's language already);
-- the other floors are a 1536 x 1024 picture in two textures, view.Left = Media\Maps\<name>a (1024 wide) and
-- view.Right = <name>b (512). We read the picture name from view.Left and show its labels on view.Art.

local _, ns = ...

-- picture -> labels key of the same picture elsewhere (tools/check_pictures.py, 2026-12-07; "old:" = an older
-- version than Leatrix Maps'), or its own "bdm:<name>"
local SAME_AS = {
	alcaz1 = 2994, alcaz2 = "2994_2",
	blackmaw1 = "old:2974", blackmaw2 = "2974_2", blackmaw3 = "2974_3", blackmaw4 = "2974_4", blackmaw5 = "2974_5",
	blackmaw6 = "2974_6",
	dal1 = "old:2959", dal2 = "2959_2", drowned1 = "old:2970", drowned2 = "2970_2",
	exc1 = 2998, hot1 = 3065, kroldok1 = 3039, rol1 = 2999, shaper1 = "old:3001",
	st2 = "bdm:st2",
}

local view, left, art, lastTexture, currentKey, ticker

local function KeyFor(texture)
	if type(texture) ~= "string" then return nil end
	local name = texture:lower():gsub("/", "\\"):gsub("%.%a+$", ""):match("\\beestersdungeonmaps\\media\\maps\\([%w_]+)a$")
	return name and SAME_AS[name]
end

local function Refresh()
	if not art then return end
	currentKey = nil
	if not left:IsShown() then ns.HideLabels(art) return end
	local texture = lastTexture or left:GetTexture()
	local key = KeyFor(texture)
	ns.Debug("Beester's Dungeon Maps picture", tostring(texture), "->", tostring(key))
	if key and ns.Maps and ns.Maps[key] then
		currentKey = key
		ns.ShowLabels(art, key)
	else
		ns.HideLabels(art)
	end
end

local function Hook()
	if art then return true end
	local v = _G.BeestersDungeonMapsView
	local l, a = v and v.Left, v and v.Art
	if not (l and a and l.GetObjectType and l:GetObjectType() == "Texture" and a.HookScript) then return false end
	view, left, art = v, l, a
	hooksecurefunc(left, "SetTexture", function(_, texture) lastTexture = texture end)
	hooksecurefunc(left, "Show", function() pcall(Refresh) end)
	hooksecurefunc(left, "Hide", function() pcall(ns.HideLabels, art) end)
	hooksecurefunc(left, "SetShown", function() pcall(Refresh) end)
	art:HookScript("OnSizeChanged", function() pcall(ns.LayoutLabels, art) end)
	local ev = CreateFrame("Frame") -- a layout skipped in combat (secret sizes) is redone afterwards
	ev:RegisterEvent("PLAYER_REGEN_ENABLED")
	ev:SetScript("OnEvent", function() pcall(ns.LayoutLabels, art) end)
	ns.Debug("hooked Beester's Dungeon Maps view")
	pcall(Refresh) -- the first floor was drawn before the view could be hooked
	return true
end

-- the view appears the first time a dungeon map is opened from the world map: look while the world map is open
local function Watch()
	if art or ticker or not WorldMapFrame or not WorldMapFrame:IsShown() then return end
	ticker = C_Timer.NewTicker(0.5, function()
		if (pcall(Hook) and art) or not WorldMapFrame:IsShown() then
			ticker:Cancel()
			ticker = nil
		end
	end)
end

ns.RegisterSource({
	name = "Beester's Dungeon Maps",
	Init = function()
		if C_AddOns and C_AddOns.IsAddOnLoaded and not C_AddOns.IsAddOnLoaded("BeestersDungeonMaps") then return end
		if pcall(Hook) and art then return end
		if WorldMapFrame then
			WorldMapFrame:HookScript("OnShow", function() pcall(Watch) end)
			pcall(Watch)
		end
	end,
	Refresh = function() pcall(Refresh) end,
	Status = function()
		if not art then return "not hooked yet (open a dungeon map on the world map)" end
		return "hooked, labels " .. tostring(currentKey)
	end,
})
