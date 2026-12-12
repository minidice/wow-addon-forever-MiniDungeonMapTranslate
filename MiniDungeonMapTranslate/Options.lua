-- Settings panel (game menu > Options > AddOns > MiniDungeonMapTranslate) and its /mdmt commands.
-- For now only the player position on the maps of Leatrix Maps and NeedRoll (Position.lua), on at first.
-- Without the game's Settings API the commands still work: /mdmt pos leatrix, /mdmt pos needroll.

local ADDON, ns = ...

local O = {}
ns.Options = O

O.POSITION = {
	{ key = "leatrix", name = "Leatrix Maps",
		label = "Leatrix Maps 던전 지도에 내 위치 표시 / Show my position on Leatrix Maps' dungeon maps" },
	{ key = "needroll", name = "NeedRoll",
		label = "NeedRoll 던전 지도에 내 위치 표시 / Show my position on NeedRoll's dungeon maps" },
}

local checks = {}
local category

function O.SetPosition(key, on)
	ns.db.position = ns.db.position or {}
	ns.db.position[key] = on and true or false
	if ns.Position then ns.Position.Refresh() end
	for _, cb in ipairs(checks) do
		if cb.key == key then cb:SetChecked(on and true or false) end
	end
end

local function Build()
	if category or not Settings or type(Settings.RegisterCanvasLayoutCategory) ~= "function" then return end
	local panel = CreateFrame("Frame")
	panel:Hide()
	local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
	title:SetPoint("TOPLEFT", 16, -16)
	title:SetText("MiniDungeonMapTranslate")
	local note = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	note:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -8)
	note:SetPoint("RIGHT", panel, "RIGHT", -16, 0)
	note:SetJustifyH("LEFT")
	note:SetText("던전 안에서는 게임이 위치를 알려 주지 않아, 비행 조련사까지의 거리로 계산합니다(지도가 열려 있고 "
		.. "전투 중이 아닐 때만). 그동안 퀘스트 추적 표시가 잠시 바뀌었다가 지도를 닫으면 돌아옵니다. 다른 애드온의 "
		.. "지도에는 관여하지 않습니다.\nInside dungeons the game gives no position: it is worked out from the distances "
		.. "to flight masters (only while the map is open, out of combat). Your tracked quest comes back when the map "
		.. "closes. Other addons' maps are left alone.")
	local anchor = note
	for _, opt in ipairs(O.POSITION) do
		local cb = CreateFrame("CheckButton", nil, panel, "UICheckButtonTemplate")
		cb.key = opt.key
		cb:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", anchor == note and -2 or 0, anchor == note and -14 or -4)
		local label = cb:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
		label:SetPoint("LEFT", cb, "RIGHT", 4, 1)
		label:SetText(opt.label)
		cb:SetScript("OnClick", function(self) O.SetPosition(self.key, self:GetChecked()) end)
		checks[#checks + 1] = cb
		anchor = cb
	end
	panel:SetScript("OnShow", function()
		for _, cb in ipairs(checks) do cb:SetChecked(ns.Position.Enabled(cb.key)) end
	end)
	category = Settings.RegisterCanvasLayoutCategory(panel, "MiniDungeonMapTranslate")
	Settings.RegisterAddOnCategory(category)
end

function O.Init()
	local ok, err = pcall(Build)
	if not ok then ns.Debug("settings panel:", tostring(err)) end
end

function O.Open()
	if category and Settings and type(Settings.OpenToCategory) == "function" then
		local id = category.GetID and category:GetID() or category.ID
		if pcall(Settings.OpenToCategory, id) then return true end
	end
	return false
end

-- /mdmt pos [leatrix|needroll]
function O.Command(which)
	which = (which or ""):lower()
	for _, opt in ipairs(O.POSITION) do
		if opt.key == which then
			local on = not ns.Position.Enabled(opt.key)
			O.SetPosition(opt.key, on)
			ns.Print(opt.name, "내 위치 / my position:", on and "켜짐 (on)" or "꺼짐 (off)")
			return
		end
	end
	ns.Print("내 위치 / my position:")
	for part in (ns.Position.Status() .. "; "):gmatch("(.-); ") do print("  " .. part) end
	for _, src in ipairs(ns.Sources or {}) do
		if src.name == "Leatrix Maps" or src.name == "NeedRoll" then
			local ok, text = pcall(src.Status or function() return "?" end)
			print("  " .. src.name .. ": " .. tostring(ok and text or "?"))
		end
	end
	print("  /mdmt pos leatrix, /mdmt pos needroll  켜기/끄기 (on/off), /mdmt config  설정 창 (settings)")
end
