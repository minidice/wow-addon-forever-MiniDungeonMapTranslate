-- Source: Leatrix Maps (1.60.43) dungeon maps.
-- Leatrix draws them on its own unnamed frames:
--   WorldMapFrame.ScrollContainer > overlay (has .bg) > canvas (has .art texture)
-- canvas.art shows a 1024 x h slice of Leatrix_Maps_Dungeon_Art{"",2,...,7}.blp chosen with SetTexCoord
-- (texture coordinates are fractions of the file: 4096 x 4096, Art5 to Art7 2048 x 2048 in 1.60.43, Leatrix artSizes).
-- The file size is worked out from the slice width (1024 pixels), so a file Leatrix makes bigger still gives the right key.
-- We hook canvas.art SetTexture/SetTexCoord, work out "<suffix>:<x>:<y>", look up the game map ID
-- in ns.LeatrixKeys and hand the canvas (= the whole map image) to the renderer.
-- Leatrix shows no player position on these maps: Position.lua draws it on the canvas (setting "leatrix").

local _, ns = ...

local ART_SIZE = 4096
local ART_SIZES = { ["5"] = 2048, ["6"] = 2048, ["7"] = 2048 } -- files that are not 4096 x 4096 (square), if the width test fails

-- Leatrix: left = (x + 0.5) / size, right = (x + 1024 - 0.5) / size -> size = 1023 / (right - left)
local function FileSize(left, right, suffix)
	if right and not ns.IsSecret(right) and right > left then
		local size = 1023 / (right - left)
		for _, s in ipairs({ 1024, 2048, 4096, 8192 }) do
			if math.abs(size - s) < s * 0.01 then return s end
		end
	end
	return ART_SIZES[suffix] or ART_SIZE
end
local MAX_TRIES = 10

local canvas, art, lastTexture, currentKey
local tries, pending = 0, false

-- "Interface\\AddOns\\Leatrix_Maps\\Leatrix_Maps_Dungeon_Art2" -> "2", other textures -> nil
local function ArtSuffix(texture)
	if type(texture) ~= "string" then return nil end
	local s = texture:lower():gsub("/", "\\"):gsub("%.blp$", "")
	if not s:find("leatrix_maps\\leatrix_maps_dungeon_art", 1, true) then return nil end
	return s:match("leatrix_maps_dungeon_art(%d?)$")
end

local function HideAll()
	ns.HideLabels(canvas)
	ns.Position.Hide(canvas)
end

local function Refresh()
	if not canvas then return end
	currentKey = nil
	if not art:IsShown() then HideAll() return end
	local suffix = ArtSuffix(lastTexture or art:GetTexture())
	if not suffix then HideAll() return end
	local left, top, _, _, right = art:GetTexCoord() -- ULx, ULy, LLx, LLy, URx
	if ns.IsSecret(left, top) or not left then HideAll() return end
	-- Leatrix uses (x + 0.5) / size for the left/top edge
	local size = FileSize(left, right, suffix)
	currentKey = string.format("%s:%d:%d", suffix, math.floor(left * size), math.floor(top * size))
	local mapID = ns.LeatrixKeys and ns.LeatrixKeys[currentKey]
	ns.Debug("Leatrix key", currentKey, "map", tostring(mapID))
	if mapID then
		ns.ShowLabels(canvas, mapID)
	else
		ns.HideLabels(canvas)
	end
	-- Leatrix's Wailing Caverns is redrawn (not the game map the floor rectangle belongs to): no position there
	ns.Position.Show(canvas, mapID ~= 279 and mapID or nil, nil, "leatrix")
end

-- Find Leatrix's canvas by structure (it has no global name)
local function FindCanvas()
	local sc = WorldMapFrame and WorldMapFrame.ScrollContainer
	if not sc then return nil end
	for _, overlay in ipairs({ sc:GetChildren() }) do
		local bg = overlay.bg
		if bg and bg.GetObjectType and bg:GetObjectType() == "Texture" and overlay.GetChildren then
			for _, child in ipairs({ overlay:GetChildren() }) do
				local a = child.art
				if a and a.GetObjectType and a:GetObjectType() == "Texture" then
					return child, a
				end
			end
		end
	end
end

local function Hook()
	if canvas then return true end
	local ok, c, a = pcall(FindCanvas)
	if not ok or not c then return false end
	canvas, art = c, a
	hooksecurefunc(art, "SetTexture", function(_, texture) lastTexture = texture end)
	hooksecurefunc(art, "SetTexCoord", function() pcall(Refresh) end)
	hooksecurefunc(art, "Show", function() pcall(Refresh) end)
	hooksecurefunc(art, "Hide", function() pcall(HideAll) end)
	hooksecurefunc(art, "SetShown", function() pcall(Refresh) end)
	canvas:HookScript("OnSizeChanged", function() pcall(ns.LayoutLabels, canvas) end)
	-- a layout skipped in combat (secret sizes) is redone when combat ends
	local ev = CreateFrame("Frame")
	ev:RegisterEvent("PLAYER_REGEN_ENABLED")
	ev:SetScript("OnEvent", function() pcall(ns.LayoutLabels, canvas) end)
	ns.Debug("hooked Leatrix Maps canvas")
	pcall(Refresh)
	return true
end

local function TryHook()
	pending = false
	if Hook() then return end
	tries = tries + 1
	if tries < MAX_TRIES then
		pending = true
		C_Timer.After(1, TryHook)
	else
		ns.Debug("Leatrix Maps dungeon canvas not found (not installed, option off or Leatrix changed); staying inactive")
	end
end

ns.RegisterSource({
	name = "Leatrix Maps",
	Init = function()
		if C_AddOns and C_AddOns.IsAddOnLoaded and not C_AddOns.IsAddOnLoaded("Leatrix_Maps") then return end
		TryHook()
		if WorldMapFrame then
			WorldMapFrame:HookScript("OnShow", function()
				if not canvas and not pending then tries = 0; TryHook() end
			end)
		end
	end,
	Refresh = Refresh,
	Status = function()
		if not canvas then return "not hooked" end
		return "hooked, key " .. tostring(currentKey) .. ", map " .. tostring(currentKey and ns.LeatrixKeys and ns.LeatrixKeys[currentKey])
	end,
})
