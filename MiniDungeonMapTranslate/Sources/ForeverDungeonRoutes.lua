-- Source: Forever Dungeon Routes by Checkov23 (1.6.1) dungeon map.
-- One map view (DR.MapView, shown in its window and in its small map) draws a floor on view.canvas, a
-- 1002 x 668 frame that is zoomed with SetScale. View:UpdateArt sets view.artSource:
--   "tiles"    classic floors from the addon's own copies of the game's map tiles (tiles/<file ID>.blp, English on
--              every client) in view.tiles[1..12]: the canvas is the whole map, not turned (labels: ns.GameMapKey).
--   "picture"  the new Forever dungeons, Santiago Reyes' maps (maps\<name>.blp, the same pictures as Leatrix Maps' or
--              an older version of them, "old:", tools/check_pictures.py 2026-12-07), turned north up (since FDR 1.3.7) through
--              View:ToCanvas. The patches turn with the map and the names are written upright; on maps turned
--              10 degrees or more the English is redrawn upright too (Core.lua PreparePlace). Since 1.7.0 also the
--              raids The Barrow Deeps and Hyjal Summit (since 1.8.0 Santiago Reyes' maps, Leatrix Maps' pictures).
--   "gametiles" the game's own tiles (the client's language) and "minimap" the game's minimap pictures (no
--              lettering): nothing to do.
-- The small map fades the map art (View:UpdateMapAlpha): the labels follow (ns.SetLabelsAlpha).
-- The map art is in the canvas' BACKGROUND layer and the room highlight a BORDER line (MapView.lua), so the patches
-- go in BORDER below it (ns.SetLabelsLayer), not over it.

local _, ns = ...

-- maps\<name> -> the labels of the same picture
local PICTURES = {
	alcazprison = 2994,
	alcazprison_maximumsecurity = "2994_2",
	blackmawhold = "old:2974",
	blackmawhold_festeringgrotto = "2974_2",
	blackmawhold_fallengrove = "2974_3",
	blackmawhold_elders = "2974_4",
	blackmawhold_burrow = "2974_5",
	blackmawhold_forbiddenmagic = "2974_6",
	dalaran = "old:2959",
	dalaran_underbelly = "2959_2",
	drownedcity = "old:2970",
	drownedcity_atalbyzal = "2970_2",
	excavationsite = 2998,
	hallofthanes = 3065,
	kroldok = 3039,
	ruinsoflordaeron = 2999,
	shapersterrace = "old:3001",
	-- the raids: Santiago Reyes' maps since 1.8.0 (Leatrix Maps' pictures), turned north up like the others
	-- (1.7.x drew its own, with "fdr:<picture>" labels until MiniDungeonMapTranslate 1.2.6)
	raid_barrowdeeps = 3052, raid_barrowdeeps_prison = "3052_2", raid_barrowdeeps_shadowexpanse = "3052_3",
	raid_hyjalsummit = 2981, raid_hyjalsummit_undergrove = "2981_2",
	raid_hyjalsummit_rootspire = "2981_3", -- "The Rootspire" floor shows the Emerald Antechamber picture
	raid_hyjalsummit_pinnacle = "2981_4",
}

local view, currentKey, currentPlace

local function PictureKey(info)
	local file = info and info.image and info.image.file
	if type(file) ~= "string" then return nil end
	local name = file:lower():match("([^\\/]+)$")
	local key = name and PICTURES[name]
	if key and ns.Maps[key] then return key end
end

local function UpdateAlpha()
	if not view or not view.canvas then return end
	local art = (view.artSource == "picture" and view.picture) or (view.tiles and view.tiles[1])
	if art and art.GetAlpha then ns.SetLabelsAlpha(view.canvas, art:GetAlpha()) end
end

local function Refresh()
	if not view or not view.canvas then return end
	currentKey, currentPlace = nil, nil
	local DR = _G.ForeverDungeonRoutes
	local info = DR and DR.Floors and DR.Floors[view.floor]
	local key, place
	if view.artSource == "tiles" then
		key = ns.GameMapKey(view.floor)
	elseif view.artSource == "picture" and type(view.ToCanvas) == "function" then
		key = PictureKey(info)
		local v = view
		place = { ToFrame = function(u, w) return v:ToCanvas(u, w) end }
	end
	ns.Debug("Forever Dungeon Routes floor", tostring(view.floor), tostring(view.artSource), "->", tostring(key))
	if key then
		currentKey, currentPlace = key, place
		-- the map art is in BACKGROUND and the room highlight a BORDER line: patches go between them
		ns.SetLabelsLayer(view.canvas, "BORDER")
		UpdateAlpha()
		ns.ShowLabels(view.canvas, key, place)
	else
		ns.HideLabels(view.canvas)
	end
end

ns.RegisterSource({
	name = "Forever Dungeon Routes",
	Init = function()
		if C_AddOns and C_AddOns.IsAddOnLoaded and not C_AddOns.IsAddOnLoaded("ForeverDungeonRoutes") then return end
		local DR = _G.ForeverDungeonRoutes
		local V = type(DR) == "table" and DR.MapView
		if type(V) ~= "table" or type(V.UpdateArt) ~= "function" then
			ns.Debug("Forever Dungeon Routes map view not found (changed version?); staying inactive")
			return
		end
		hooksecurefunc(V, "UpdateArt", function(self)
			view = self
			pcall(Refresh)
		end)
		if type(V.UpdateMapAlpha) == "function" then
			hooksecurefunc(V, "UpdateMapAlpha", function(self)
				if self == view then pcall(UpdateAlpha) end
			end)
		end
		if V.canvas and V.floor then
			view = V
			pcall(Refresh)
		end
	end,
	Refresh = function() pcall(Refresh) end,
	Status = function()
		if not view then return "not hooked yet (open a dungeon map)" end
		local turn = currentPlace and currentPlace.angle and (", turned %.1f"):format(currentPlace.angle) or ""
		return "hooked, floor " .. tostring(view.floor) .. " (" .. tostring(view.artSource) .. "), labels "
			.. tostring(currentKey) .. turn
	end,
})
