-- Source: Dungeon Quest Atlas (4.02) dungeon maps.
-- Its classic dungeons use the client's own (already translated) Blizzard map textures, so only the
-- new WoW Forever dungeons, drawn for that addon with English names, need labels.
-- Each map view ("plan", UI/DungeonMap.lua CreatePlan) is:
--   viewport (clips; field padMain = "PAD_NEXT_FLOOR") > canvas (the whole 1002 x 668 picture)
--   canvas has 12 BACKGROUND tile textures, the first created first; pins are child frames.
-- Plans are created lazily (world map overlay, main window, raid panel, the small map kept on screen), so we
-- look for them while those windows are open and hook the first tile's SetTexture:
--   "...\DungeonQuestAtlas\Art\Maps\ALCAZ_1" -> labels "dqa:ALCAZ"; anything else -> no labels.

local _, ns = ...

local ADDON_NAME = "DungeonQuestAtlas"
local VIEWPORT_MARK = "PAD_NEXT_FLOOR"
local MAX_PLANS = 4

local canvases = {} -- [canvas] = last texture of its first tile
local found = 0
local ticker

-- "Interface\\AddOns\\DungeonQuestAtlas\\Art\\Maps\\ALCAZ_1" -> "dqa:ALCAZ"; game textures -> nil
local function MapKey(texture)
	if type(texture) ~= "string" then return nil end
	local s = texture:lower():gsub("/", "\\"):gsub("%.%a+$", "")
	local key = s:match("\\dungeonquestatlas\\art\\maps\\(%w+)_1$")
	return key and ("dqa:" .. key:upper()) or nil
end

local function Update(canvas)
	local id = MapKey(canvases[canvas])
	if id and ns.Maps and ns.Maps[id] then
		ns.ShowLabels(canvas, id)
	else
		ns.HideLabels(canvas)
	end
end

local function HookCanvas(canvas)
	if not canvas or canvases[canvas] ~= nil then return end
	local tile = canvas.GetRegions and (canvas:GetRegions())
	if not (tile and tile.GetObjectType and tile:GetObjectType() == "Texture" and tile:GetDrawLayer() == "BACKGROUND") then
		return
	end
	canvases[canvas] = false
	found = found + 1
	hooksecurefunc(tile, "SetTexture", function(_, texture)
		canvases[canvas] = texture or false
		pcall(Update, canvas)
	end)
	canvas:HookScript("OnSizeChanged", function() pcall(ns.LayoutLabels, canvas) end)
	-- a map already on screen: use its current texture if the client reports it as a path
	local current = tile.GetTextureFilePath and tile:GetTextureFilePath() or tile:GetTexture()
	if type(current) == "string" then
		canvases[canvas] = current
		pcall(Update, canvas)
	end
	ns.Debug("hooked Dungeon Quest Atlas map", found)
end

-- Depth-limited search for plan viewports below root
local function Scan(root, depth)
	if not root or not root.GetChildren then return end
	for _, child in ipairs({ root:GetChildren() }) do
		if child.padMain == VIEWPORT_MARK then
			HookCanvas((child:GetChildren()))
		elseif depth > 0 then
			Scan(child, depth - 1)
		end
	end
end

local function Tick()
	if found >= MAX_PLANS then
		if ticker then ticker:Cancel() ticker = nil end
		return
	end
	if WorldMapFrame and WorldMapFrame:IsShown() then Scan(WorldMapFrame, 2) end
	local main = _G.DungeonQuestAtlasFrame
	if main and main:IsShown() then Scan(main, 8) end
	local mini = _G.DungeonQuestAtlasMiniPlan -- "Keep on screen" (4.02)
	if mini and mini:IsShown() then Scan(mini, 1) end
end

ns.RegisterSource({
	name = "Dungeon Quest Atlas",
	Init = function()
		local loaded = C_AddOns and C_AddOns.IsAddOnLoaded
		if loaded and not loaded(ADDON_NAME) then return end
		if not C_Timer or not C_Timer.NewTicker then return end
		ticker = C_Timer.NewTicker(1, function() pcall(Tick) end)
	end,
	Refresh = function()
		for canvas in pairs(canvases) do pcall(Update, canvas) end
	end,
	Status = function()
		return ("%d map view(s) hooked"):format(found)
	end,
})
