-- Font choices for the translated labels.
-- Default: a game font of the label language (has the right letters). The user can pick another
-- game font or any LibSharedMedia font (/mdmt font). Paths that do not load on this client are left out.
-- If no font known to cover the language loads, Get() returns nil and the English is kept.

local _, ns = ...
local Fonts = {}
ns.Fonts = Fonts

-- Writing system of each label language
local SCRIPT = { koKR = "ko", zhCN = "zhCN", zhTW = "zhTW", ruRU = "cyr" }
local function Script(locale)
	return SCRIPT[locale] or "latin"
end

-- Game fonts per writing system, best default first. Not every path exists on every client: List() checks them.
local GAME_FONTS = {
	ko = {
		{ "Fonts\\2002B.TTF", "2002 굵게 (고딕)" },
		{ "Fonts\\2002.TTF", "2002 (고딕)" },
		{ "Fonts\\K_Pagetext.TTF", "K_Pagetext (명조)" },
		{ "Fonts\\K_Damage.TTF", "K_Damage" },
	},
	zhCN = {
		{ "Fonts\\ARHei.ttf", "ARHei" },
		{ "Fonts\\ARKai_T.ttf", "ARKai_T" },
		{ "Fonts\\ARKai_C.ttf", "ARKai_C" },
	},
	zhTW = {
		{ "Fonts\\bHEI00M.ttf", "bHEI00M" },
		{ "Fonts\\bKAI00M.ttf", "bKAI00M" },
		{ "Fonts\\bLEI00D.ttf", "bLEI00D" },
	},
	cyr = {
		{ "Fonts\\FRIZQT___CYR.TTF", "Friz Quadrata (CYR)" },
		{ "Fonts\\MORPHEUS_CYR.TTF", "Morpheus (CYR)" },
		{ "Fonts\\SKURRI_CYR.TTF", "Skurri (CYR)" },
	},
	latin = {
		{ "Fonts\\FRIZQT__.TTF", "Friz Quadrata" },
		{ "Fonts\\MORPHEUS.TTF", "Morpheus" },
		{ "Fonts\\ARIALN.TTF", "Arial Narrow" },
		{ "Fonts\\SKURRI.TTF", "Skurri" },
	},
}

local tester
local loadable = {} -- [path] = true (loads) / false (did not load; retried after Reset)

local function FileName(path)
	return type(path) == "string" and path:lower():gsub("/", "\\"):match("([^\\]+)$") or nil
end

-- A fresh FontString has no font until SetFont succeeds. Accept a path only if SetFont did not report
-- failure and GetFont then names the same file (so a client default font is not mistaken for it).
function Fonts.CanLoad(path)
	if type(path) ~= "string" or path == "" then return false end
	if loadable[path] == nil then
		tester = tester or CreateFrame("Frame")
		local fs = tester:CreateFontString()
		local ok, res = pcall(fs.SetFont, fs, path, 12, "")
		local got = ok and res ~= false and fs:GetFont()
		loadable[path] = (got and FileName(got) == FileName(path)) and true or false
	end
	return loadable[path]
end

local function ClientDefault()
	local obj = _G.GameFontNormal
	local path = obj and obj.GetFont and obj:GetFont()
	return path or _G.STANDARD_TEXT_FONT
end

-- Ordered list of { id, path, name, safe } usable for this language.
-- safe = known to have the letters of that language (game fonts of its script, or the client's
-- own default font when the client uses the same script).
function Fonts.List(locale)
	local list, seen = {}, {}
	local function add(id, path, name, safe)
		if path and not seen[path] and Fonts.CanLoad(path) then
			seen[path] = true
			list[#list + 1] = { id = id, path = path, name = name, safe = safe }
		end
	end
	local script = Script(locale)
	for _, f in ipairs(GAME_FONTS[script]) do add(f[1], f[1], f[2], true) end
	add("default", ClientDefault(), "게임 기본 / Game default", Script(GetLocale()) == script)
	local LSM = _G.LibStub and _G.LibStub("LibSharedMedia-3.0", true)
	if LSM then
		for _, name in ipairs(LSM:List("font")) do
			add("lsm:" .. name, LSM:Fetch("font", name), name .. " (SharedMedia)", false)
		end
	end
	return list
end

local chosen, warned = {}, {}

-- Forget cached choices and failed loads (after /mdmt font or a language change)
function Fonts.Reset()
	chosen = {}
	for path, ok in pairs(loadable) do
		if not ok then loadable[path] = nil end
	end
end

-- Font path for a style ("title" / "label"): the user's choice if it loads, else the first font known
-- to cover the language. nil when there is none (the caller keeps the English).
function Fonts.Get(style, locale)
	local key = style .. "|" .. tostring(locale)
	if chosen[key] ~= nil then return chosen[key] or nil end
	local list = Fonts.List(locale)
	local want = ns.db and ns.db.fonts and ns.db.fonts[style]
	local path
	for _, f in ipairs(list) do
		if want and f.id == want then path = f.path break end
	end
	if not path then
		for _, f in ipairs(list) do
			if f.safe then path = f.path break end
		end
	end
	if not path and not warned[locale] then
		warned[locale] = true
		ns.Print(("%s 글꼴을 찾지 못해 영문을 그대로 둡니다 / no font for %s, keeping the English names"):format(tostring(locale), tostring(locale)))
	end
	chosen[key] = path or false
	return path
end
