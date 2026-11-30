-- Source: Forever Dungeon Routes by Checkov23 (1.4.0) dungeon map.
-- One map view (DR.MapView, shown in its window and in its small map) draws a floor on view.canvas, a
-- 1002 x 668 frame that is zoomed with SetScale. Classic floors use the addon's own copies of the game's map
-- tiles (tiles/<file ID>.blp, English, on every client) in view.tiles[1..12]; the floor is view.floor (game map ID).
-- After View:UpdateArt we show the labels for that floor on the canvas (= the whole map picture):
--   "fdr:<ID>" where the game map differs from Leatrix Maps' copy (banners Leatrix removed, other layouts),
--   otherwise the labels of Leatrix Maps' picture of the same map (the same game map, checked 2026-11-30).
-- Forever dungeon pictures (view.picture) are turned north up and the game's minimap pictures have no
-- lettering, so those floors get nothing.

local _, ns = ...

-- Leatrix pictures that are NOT the game map of that ID (Leatrix redrew it)
local NOT_GAME_MAP = { [279] = true }

local view, currentKey

local function KeyFor(floor)
	if type(floor) ~= "number" then return nil end
	local own = "fdr:" .. floor
	if ns.Maps[own] then return own end
	if not NOT_GAME_MAP[floor] and ns.Maps[floor] then return floor end
end

local function Refresh()
	if not view or not view.canvas then return end
	currentKey = nil
	local DR = _G.ForeverDungeonRoutes
	local info = DR and DR.Floors and DR.Floors[view.floor]
	local tile = view.tiles and view.tiles[1]
	if not info or not info.tiles or not tile or not tile:IsShown() then
		ns.HideLabels(view.canvas)
		return
	end
	local key = KeyFor(view.floor)
	ns.Debug("Forever Dungeon Routes floor", tostring(view.floor), "->", tostring(key))
	if key then
		currentKey = key
		ns.ShowLabels(view.canvas, key)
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
		if V.canvas and V.floor then
			view = V
			pcall(Refresh)
		end
	end,
	Refresh = function() pcall(Refresh) end,
	Status = function()
		if not view then return "not hooked yet (open a dungeon map)" end
		return "hooked, floor " .. tostring(view.floor) .. ", labels " .. tostring(currentKey)
	end,
})
