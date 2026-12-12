-- The player's position on the dungeon maps of map addons that show none (Leatrix Maps, NeedRoll; settings per
-- addon, on at first). Maps of other addons are left alone: they draw their own.
--
-- Inside instances the game gives addons no position (UnitPosition is nil and WoW: Forever has no dungeon maps of its
-- own). While such a map shows the dungeon the player is in, a session has the game track flight masters in turn (a
-- map pin of the kind TaxiNode) and works out the place from what the game shows of each:
--   screen (since the game's build 71309, 2026-12-05, which gives no distances inside instances any more): where the
--     navigation marker shows on the screen (C_Navigation.GetFrame). From the markers of a round, those on the screen
--     and those the game holds at its edge (most of them: the flight masters beside and behind the camera), the camera
--     follows, a pinhole camera fitted by least squares: its place and the way it looks (yaw, pitch); the focal length
--     comes from the field of view setting. The player stands GetCameraZoom yards in front of it.
--   distance (clients without C_Navigation.GetFrame): the distance to each (C_Navigation.GetDistance), the place from
--     the distances and the flight masters' places (least squares).
-- The methods are the ones Forever Dungeon Routes (Checkov23, after Dungeon Maps Navigation by Stiven_RS and OneForAll
-- by Smoergi) and Dungeon Quest Atlas use; this file is written anew, except the way the game holds markers at the
-- screen's edge (ShowPlace), which is Forever Dungeon Routes 1.7.0's (Projection.lua, © Checkov23, GNU GPL v3 or
-- later; this addon is under the same license since 2026-12-12, LICENSE.txt). The data (flight masters, floor
-- rectangles, picture frames) is Forever Dungeon Routes 1.6.1's, MIT license (Data/Position.lua).
--
-- The player's own tracking (quest, map pin, waypoint) is noted when a session starts and given back when it ends
-- (map closed, a fight, death, leaving, setting off). While a session runs the game's navigation marker is hidden.
-- No switching while a tooltip is shown or the quest details of the world map are open (each change of the tracking
-- closes them); a change of the tracking by the player (or another addon) ends the session and keeps that choice.
-- While Forever Dungeon Routes' or Dungeon Quest Atlas' locator runs, ours does not and their place is shown.
-- Should the game stop answering, the locator stops for the game session, without errors.
--
-- Sources call ns.Position.Show(frame, key, place, source) / ns.Position.Hide(frame): key = label key (Data/Labels.lua)
-- of the picture the frame shows, place as for ns.ShowLabels (nil: the frame is the whole picture).

local _, ns = ...

local P = {}
ns.Position = P

local TAXI = (Enum and Enum.SuperTrackingMapPinType and Enum.SuperTrackingMapPinType.TaxiNode) or 2
local TYPE = (Enum and Enum.SuperTrackingType)
	or { Quest = 0, UserWaypoint = 1, Corpse = 2, Scenario = 3, Content = 4, PartyMember = 5, MapPin = 6, Vignette = 7 }

local ANCHORS = 6         -- flight masters in a round
local MIN_READINGS = 4    -- distances the calculation needs
local FIX_READINGS = 5    -- distances for a place found standing
local SAME = 3            -- yards: a distance that changed less after a switch is still the old target's
local MISFIT = 4          -- yards: distances of one moment that disagree more give no place
local MISFIT_STEP = 12    -- yards: distances read one after the other while walking (a moment apart)
local ROUND_GAP = 0.25    -- seconds between rounds while the place does not hold
local SETTLE = 0.3        -- seconds standing before a place counts as the place of the stand (then no switching)
local STEP_WAIT = 0.1     -- one after the other: seconds after a switch before the distance is read
local STEP_TIMEOUT = 0.7  -- one after the other: seconds without a distance, then the next flight master
local AGE_MOVING, AGE_STILL = 1.2, 6 -- one after the other: seconds a distance counts
local WALK_SLACK, WALK_SPEED = 3, 14 -- yards, yards a second the player can have walked
local SILENT = 36         -- switches in a row without a distance: the game no longer answers
local BACK_OFF = 5        -- seconds without a session after the tracking was changed by someone else
local REST = 5            -- seconds without switching after a stand gave no place
local MIN_STEP = 5        -- yards walked before the way the player walks turns the arrow
local FRESH = 3           -- seconds a place counts as current while the player walks
local IDLE = 0.25         -- seconds between two looks whether a session may run
local MARGIN = 0.03       -- a place this far outside the picture still shows (at its edge)
local MARKER = 26         -- marker size on the screen (UI units)
local FAINT = 0.45        -- alpha of an old place
local OTHER_FLOOR = 0.35  -- alpha where the game names another floor of the dungeon
local NAV_ALPHA = { Occluded = 0.6, InRange = 1.0 } -- the navigation marker's alphas when the game's are unknown
-- screen
local SCREEN_MIN = 6          -- marker places a camera needs
local SCREEN_ROUND, SCREEN_ROUND_MOVING = 12, 8 -- marker places a round takes, standing (on the screen) / walking
local SCREEN_WAIT = 2         -- frames after a switch before the marker is read (the game moves it a frame later)
local SCREEN_GIVE_UP, SCREEN_GIVE_UP_TIME = 6, 0.15 -- frames and seconds without a new marker place: not on the screen
local SCREEN_ROUND_TIME = 4   -- seconds a marker place counts in a round (the camera moves meanwhile)
local SCREEN_ERROR, SCREEN_ERROR_MOVING = 3, 8 -- root mean square misfit a camera may have (pixels of a 1080 high screen)
local SCREEN_ERROR_EDGE, SCREEN_ERROR_EDGE_MOVING = 6, 10 -- the same with markers held at the edge (a rough model)
local SCREEN_FREE_MOVING = 3 -- markers on the screen a walking round wants at least (standing: SCREEN_ROUND)
local SCREEN_REST, SCREEN_REST_MAX = 2, 10 -- seconds without switching after a standing round gave no place (grows)
local SCREEN_NOISE = 0.5      -- pixels the game's marker places are off at least (for how sure a place is)
local SCREEN_SPREAD, SCREEN_SPREAD_MOVING = 5, 10 -- yards a place may be unsure (standard deviation)
local BOX_MARGIN = 150        -- yards around the instance's floors and pictures a place may be
local FOCAL_SPREAD = 0.01     -- a standing fit of the focal length counts when it is this sure (relative)
local FOCAL_TRIES, FOCAL_AGREE = 5, 0.005 -- that many fits agreeing this closely change the focal length in use
local EYE = 2                 -- yards from the feet up to the point the camera looks at
local YAWS = 36               -- the camera search: directions all around
local PITCHES = { -60, -50, -40, -30, -20, -10, 0, 10, 20, 30, 40, 50, 60 } -- and up and down (degrees)
local YAWS_PER_FRAME = 9      -- the search goes on over a few frames
local ARROW = "Interface\\Minimap\\MinimapArrow"
local OWN = "Interface\\AddOns\\MiniDungeonMapTranslate\\Textures\\"

local atan2 = math.atan2 or math.atan

local users = {}          -- [frame] = { key, place, source, marker, dx, dy (shown place, world) }
local markers = {}        -- [frame] = the marker frame, kept while the map is hidden (made once per frame)
local fix                 -- { x, y, z, instance, t, misfit, n, borrowed }
local heading, ref        -- way the player walks (unit vector, world: x north, y west), and where it was measured from
local moving, stillSince, movingSince, stale = false, 0, 0, false
local running             -- { anchors, saved, start, instance, mx, my }
local pending             -- tracking to give back once the quest details close: { saved, anchors, key }
local leftover            -- a flight master of ours the game kept tracked after the giving back
local readings, cur, switchedAt, lastValue, lastRound = {}, 0, 0, nil, 0
local inCall = true       -- the game answers within the switching call (else: one after the other)
local failedRounds = 0
local refused, refusedFor, gaveUp, anchorsFor = {}, {}, {}, {} -- refused: flight masters the game did not track here
local silent, tries, restUntil, waitUntil = 0, 0, 0, 0
local blocked             -- why the locator stopped for this game session
local navSaved            -- the navigation marker's alphas while hidden
local other               -- name of another addon whose locator runs
local last                -- the last round, for /mdmt status
local idle                -- why no session runs (for /mdmt pos)
local focalLast           -- the last standing fit with the focal length: ratio to the setting's, spread, misfit
local pose                -- screen: the last camera { x, y, z, yaw, pitch, focal }
local focalRatio, focalFov, focalTries = nil, nil, {} -- screen: the focal length learned (FocalLength)
local distancesWork       -- the game told distances in a screen session: the distance method from now on
local seenAt = {}         -- screen: flight master -> when its marker last showed on the screen
local screenFails = 0     -- screen: standing rounds in a row without a place

local function Pack(ok, ...)
	if ok then return ... end
end
local function Call(fn, ...)
	if type(fn) ~= "function" then return nil end
	return Pack(pcall(fn, ...))
end
local function Plain(v)
	if ns.IsSecret(v) then return nil end
	return v
end
local function Now() return GetTime and GetTime() or 0 end

function P.Enabled(source)
	local pos = ns.db and ns.db.position
	return not pos or pos[source] ~= false
end

-- the game tells where the navigation marker is on the screen (else: distances)
local function ScreenMode()
	return C_Navigation ~= nil and type(C_Navigation.GetFrame) == "function" and not distancesWork
end

local function Supported()
	return C_SuperTrack and C_Navigation and type(C_SuperTrack.SetSuperTrackedMapPin) == "function"
		and type(C_SuperTrack.GetSuperTrackedMapPin) == "function"
		and (ScreenMode() or type(C_Navigation.GetDistance) == "function")
		and ns.TaxiNodes ~= nil
end

local function CurrentInstance()
	if Plain(Call(IsInInstance)) ~= true then return nil end
	local id = Plain((select(8, Call(GetInstanceInfo))))
	return type(id) == "number" and id or nil
end

local function InCombat()
	return Plain(Call(InCombatLockdown)) == true or Plain(Call(UnitAffectingCombat, "player")) == true
end

---------------------------------------------------------------- map geometry

-- world (x north, y west) -> u, v on the picture of key
local function ToMap(entry, x, y)
	local r, f = entry.r, entry.f
	if r then return (r[4] - y) / (r[4] - r[2]), (r[3] - x) / (r[3] - r[1]) end
	return f[1] * x + f[2] * y + f[3], f[4] * x + f[5] * y + f[6]
end

-- world place of picture point u, v
local function WorldOf(entry, u, v)
	local r, f = entry.r, entry.f
	if r then return r[3] - v * (r[3] - r[1]), r[4] - u * (r[4] - r[2]) end
	local det = f[1] * f[5] - f[2] * f[4]
	if det == 0 then return nil end
	local du, dv = u - f[3], v - f[6]
	return (du * f[5] - f[2] * dv) / det, (f[1] * dv - du * f[4]) / det
end

-- world place of the picture's middle
local function Middle(entry)
	return WorldOf(entry, 0.5, 0.5)
end

local function InstanceMiddle(instance)
	local sx, sy, n = 0, 0, 0
	for _, entry in pairs(ns.PositionMaps or {}) do
		if entry[1] == instance then
			local x, y = Middle(entry)
			if x then sx, sy, n = sx + x, sy + y, n + 1 end
		end
	end
	if n == 0 then return nil end
	return sx / n, sy / n
end

-- Flight masters of the player's side around the instance: the nearest in each of ANCHORS directions (distances from
-- all sides fix a place best), then a few spares for the ones the game refuses.
local function PickAnchors(instance)
	local faction = Plain(Call(UnitFactionGroup, "player"))
	local side = faction == "Alliance" and 1 or faction == "Horde" and 2 or 3
	local cacheKey = instance .. ":" .. side
	if anchorsFor[cacheKey] then return anchorsFor[cacheKey] end
	local mx, my = InstanceMiddle(instance)
	if not mx then return nil end
	local best, rest = {}, {}
	for id, node in pairs(ns.TaxiNodes) do
		if node[1] == 3 or side == 3 or node[1] == side then
			local dx, dy = node[2] - mx, node[3] - my
			local entry = { id = id, d = math.sqrt(dx * dx + dy * dy) }
			local s = math.floor((atan2(dy, dx) + math.pi) / (2 * math.pi) * ANCHORS) % ANCHORS + 1
			if not best[s] or entry.d < best[s].d then
				if best[s] then rest[#rest + 1] = best[s] end
				best[s] = entry
			else
				rest[#rest + 1] = entry
			end
		end
	end
	local list = {}
	for s = 1, ANCHORS do
		if best[s] then list[#list + 1] = best[s].id end
	end
	table.sort(rest, function(a, b) return a.d < b.d end)
	for _, entry in ipairs(rest) do
		if #list >= ANCHORS + 3 then break end
		list[#list + 1] = entry.id
	end
	anchorsFor[cacheKey] = list
	return list
end

---------------------------------------------------------------- the calculation

-- A p = b, n x n (Gauss, pivoting); nil when singular
local function SolveN(A, b, n)
	local m = {}
	for i = 1, n do
		m[i] = {}
		for j = 1, n do m[i][j] = A[i][j] end
		m[i][n + 1] = b[i]
	end
	for c = 1, n do
		local p = c
		for r = c + 1, n do
			if math.abs(m[r][c]) > math.abs(m[p][c]) then p = r end
		end
		if not (math.abs(m[p][c]) >= 1e-12) then return nil end
		m[c], m[p] = m[p], m[c]
		for r = c + 1, n do
			local k = m[r][c] / m[c][c]
			for j = c, n + 1 do m[r][j] = m[r][j] - k * m[c][j] end
		end
	end
	local out = {}
	for r = n, 1, -1 do
		local s = m[r][n + 1]
		for j = r + 1, n do s = s - m[r][j] * out[j] end
		out[r] = s / m[r][r]
	end
	return out
end
local function Solve3(A, b) return SolveN(A, b, 3) end

-- Gauss-Newton from x, y, z: the place and the root mean square misfit (yards)
local function Refine(list, x, y, z)
	for _ = 1, 25 do
		local N = { { 1e-6, 0, 0 }, { 0, 1e-6, 0 }, { 0, 0, 1e-6 } }
		local g = { 0, 0, 0 }
		for _, r in ipairs(list) do
			local dx, dy, dz = x - r.x, y - r.y, z - r.z
			local range = math.sqrt(dx * dx + dy * dy + dz * dz)
			if range < 1e-6 then return nil end
			local j = { dx / range, dy / range, dz / range }
			local e = range - r.d
			for a = 1, 3 do
				g[a] = g[a] + j[a] * e
				for b = 1, 3 do N[a][b] = N[a][b] + j[a] * j[b] end
			end
		end
		local step = Solve3(N, g)
		if not step then return nil end
		x, y, z = x - step[1], y - step[2], z - step[3]
		if x ~= x or y ~= y or z ~= z then return nil end
		if math.abs(step[1]) + math.abs(step[2]) + math.abs(step[3]) < 1e-4 then break end
	end
	local sum = 0
	for _, r in ipairs(list) do
		sum = sum + (math.sqrt((x - r.x) ^ 2 + (y - r.y) ^ 2 + (z - r.z) ^ 2) - r.d) ^ 2
	end
	return x, y, z, math.sqrt(sum / #list)
end

-- The flight masters stand at much the same height, so a place below them fits nearly as well as its mirror image
-- above them: start from several heights around theirs, from a straight-line guess of x and y, and keep the best fit.
local HEIGHTS = { -900, -300, 300, 900 }
function P.Solve(list, startX, startY)
	if #list < MIN_READINGS then return nil end
	local mz = 0
	for _, r in ipairs(list) do mz = mz + r.z end
	mz = mz / #list
	-- differences of the squared distance equations, z taken as mz: two linear equations in x and y
	local a, q1 = list[1], nil
	q1 = a.x * a.x + a.y * a.y + (a.z - mz) ^ 2
	local s11, s12, s22, v1, v2 = 0, 0, 0, 0, 0
	for i = 2, #list do
		local r = list[i]
		local ax, ay = r.x - a.x, r.y - a.y
		local rhs = (a.d * a.d - r.d * r.d + r.x * r.x + r.y * r.y + (r.z - mz) ^ 2 - q1) / 2
		s11, s12, s22, v1, v2 = s11 + ax * ax, s12 + ax * ay, s22 + ay * ay, v1 + ax * rhs, v2 + ay * rhs
	end
	local det = s11 * s22 - s12 * s12
	local sx, sy = startX or 0, startY or 0
	if math.abs(det) > 1e-9 then
		local gx, gy = (v1 * s22 - s12 * v2) / det, (s11 * v2 - v1 * s12) / det
		if gx == gx and gy == gy then sx, sy = gx, gy end
	end
	local best
	for _, dz in ipairs(HEIGHTS) do
		local x, y, z, misfit = Refine(list, sx, sy, mz + dz)
		if x and (not best or misfit < best[4]) then best = { x, y, z, misfit } end
	end
	if best then return best[1], best[2], best[3], best[4] end
end

local function SetFix(x, y, z, misfit, n, instance, borrowed)
	if fix and fix.instance ~= instance then heading, ref = nil, nil end
	fix = { x = x, y = y, z = z, instance = instance, t = Now(), misfit = misfit, n = n, borrowed = borrowed }
	stale, tries = false, 0
	if not ref then
		ref = { x = x, y = y }
	else
		local dx, dy = x - ref.x, y - ref.y
		local d = math.sqrt(dx * dx + dy * dy)
		if d >= MIN_STEP then
			heading, ref = { x = dx / d, y = dy / d }, { x = x, y = y }
		end
	end
end

---------------------------------------------------------------- the game's tracking

local function Distance()
	local d = Plain(Call(C_Navigation.GetDistance))
	if type(d) == "number" and d > 0 and d < 1e6 then return d end
end

local function Own(anchors, id)
	for _, a in ipairs(anchors or {}) do
		if a == id then return true end
	end
	return false
end

-- the flight master id is what the game tracks (as Forever Dungeon Routes checks it, which works in the game)
local function TrackedIs(id)
	local kind, pin = Call(C_SuperTrack.GetSuperTrackedMapPin)
	return Plain(kind) == TAXI and Plain(pin) == id
end

local function NoteTracking()
	local st = C_SuperTrack
	local s = {}
	s.kind = Call(st.GetHighestPrioritySuperTrackingType)
	s.pinType, s.pinID = Call(st.GetSuperTrackedMapPin)
	s.quest = Call(st.GetSuperTrackedQuestID)
	s.waypoint = Call(st.IsSuperTrackingUserWaypoint)
	s.contentType, s.contentID = Call(st.GetSuperTrackedContent)
	s.vignette = Call(st.GetSuperTrackedVignette)
	for _, v in pairs(s) do
		if ns.IsSecret(v) then return nil end
	end
	return s
end

local function Same(a, b)
	return a and b and a.kind == b.kind and a.pinType == b.pinType and a.pinID == b.pinID and a.quest == b.quest
		and a.waypoint == b.waypoint and a.contentType == b.contentType and a.contentID == b.contentID
		and a.vignette == b.vignette
end

-- one of the flight masters in anchors is what the game tracks
local function TracksOwn(anchors)
	local kind, id = Call(C_SuperTrack.GetSuperTrackedMapPin)
	return Plain(kind) == TAXI and Own(anchors, Plain(id))
end

local function GiveBack(s, anchors)
	local st = C_SuperTrack
	if s then
		local quest = type(s.quest) == "number" and s.quest > 0 and s.quest or nil
		-- a quest that left the log meanwhile is not tracked again
		if quest and C_QuestLog and type(C_QuestLog.GetLogIndexForQuestID) == "function"
			and Plain(Call(C_QuestLog.GetLogIndexForQuestID, quest)) == nil then
			quest = nil
		end
		if s.kind == TYPE.MapPin and s.pinType and s.pinID then
			Call(st.SetSuperTrackedMapPin, s.pinType, s.pinID)
		else
			Call(st.ClearSuperTrackedMapPin)
			if s.waypoint == true and (s.kind == nil or s.kind == TYPE.UserWaypoint) then
				Call(st.SetSuperTrackedUserWaypoint, true)
			elseif s.kind == TYPE.Content and s.contentType and s.contentID then
				Call(st.SetSuperTrackedContent, s.contentType, s.contentID)
			elseif s.kind == TYPE.Vignette and s.vignette then
				Call(st.SetSuperTrackedVignette, s.vignette)
			elseif quest then
				Call(st.SetSuperTrackedQuestID, quest)
			end
		end
	end
	local kind, id = Call(st.GetSuperTrackedMapPin)
	kind, id = Plain(kind), Plain(id)
	leftover = kind == TAXI and Own(anchors, id) and id or nil
	if leftover and s and s.kind == TYPE.MapPin and s.pinType == TAXI and s.pinID == leftover then leftover = nil end
end

-- whether the game's navigation marker is hidden now (another addon's locator holds the tracking)
local function NavHidden()
	local nav, states = SuperTrackedFrame, Enum and Enum.NavigationState
	local alphas = nav and type(nav.navStateToTargetAlpha) == "table" and nav.navStateToTargetAlpha
	return not navSaved and alphas and states and states.InRange and alphas[states.InRange] == 0 or false
end

-- The game's navigation marker jumps from flight master to flight master during a session: hidden meanwhile.
-- Hidden alphas found (another locator's) are not kept: the game's own values come back.
local function ShowNav(shown)
	local nav, states = SuperTrackedFrame, Enum and Enum.NavigationState
	if not nav or not states or type(nav.SetTargetAlphaForState) ~= "function" then return end
	if not shown then
		if navSaved then return end
		navSaved = {}
		for name, state in pairs(states) do
			local a = type(nav.navStateToTargetAlpha) == "table" and nav.navStateToTargetAlpha[state]
			navSaved[name] = (type(a) == "number" and a > 0 and a) or NAV_ALPHA[name] or 0
			Call(nav.SetTargetAlphaForState, nav, state, 0)
		end
	elseif navSaved then
		for name, a in pairs(navSaved) do
			if states[name] then Call(nav.SetTargetAlphaForState, nav, states[name], a) end
		end
		navSaved = nil
	end
end

local function QuestDetailsShown()
	local q = _G.QuestMapFrame
	local d = q and q.DetailsFrame
	return d ~= nil and type(d.IsVisible) == "function" and d:IsVisible() == true
end

local function TooltipShown()
	return GameTooltip ~= nil and GameTooltip:IsShown() == true
end

-- the flight masters a session counts as its own: a screen session all of its side, so only the one it switched to
-- last (one the player or another addon tracks is theirs)
local function OursOf(r)
	if r.screen then return { r.lastTracked } end
	return r.anchors
end

local function Stop(giveBack)
	local r = running
	if not r then return end
	running = nil
	if moving and fix then stale = true end
	if giveBack ~= false then
		if QuestDetailsShown() then -- giving back would close them: once they close
			-- (a session never starts while something waits to be given back: Begin takes it over)
			pending = pending or { saved = r.saved, anchors = OursOf(r) }
			return
		end
		GiveBack(r.saved, OursOf(r))
	end
	ShowNav(true)
end

local function GivePendingBack()
	if not pending or QuestDetailsShown() then return end
	local p = pending
	pending = nil
	GiveBack(p.saved, p.anchors)
	ShowNav(true)
end

-- still our tracking (or still the player's, before the game took the first switch)? Else someone chose something.
local function StillOurs(r)
	local kind, id = Call(C_SuperTrack.GetSuperTrackedMapPin)
	if (Plain(kind) == TAXI and Own(OursOf(r), Plain(id))) or Same(NoteTracking(), r.start) then return true end
	Stop(false)
	waitUntil = Now() + BACK_OFF
	return false
end

local function Track(id)
	Call(C_SuperTrack.SetSuperTrackedMapPin, TAXI, id)
end

local function Usable(r)
	local n = 0
	for _, id in ipairs(r.anchors) do
		if not refused[id] then n = n + 1 end
	end
	return n
end

local function Reading(id, d)
	local n = ns.TaxiNodes[id]
	return { x = n[2], y = n[3], z = n[4], d = d, id = id }
end

-- A whole round within one frame, where the game answers within the call: switch to each flight master and read its
-- distance at once (it jumps away from the one before).
local function Round(r, t)
	if not StillOurs(r) then return end
	lastRound = t
	local list, before = {}, Distance()
	for _, id in ipairs(r.anchors) do
		if #list >= ANCHORS then break end
		if not refused[id] then
			Track(id)
			if running ~= r then return end -- the event handler ended the session
			local after = Distance()
			if after and TrackedIs(id) and (not before or math.abs(after - before) > SAME) then
				list[#list + 1] = Reading(id, after)
				before = after
			end
		end
	end
	local x, y, z, misfit = P.Solve(list, r.mx, r.my)
	local good = x and #list >= FIX_READINGS and misfit <= MISFIT
	last = { n = #list, misfit = misfit, why = good and "place" or (x and "misfit") or "too few", mode = "in call" }
	if good then
		SetFix(x, y, z, misfit, #list, r.instance)
		silent, failedRounds = 0, 0
	else
		failedRounds = failedRounds + 1
		silent = silent + (#list == 0 and ANCHORS or 0)
		if failedRounds >= 2 then -- the game answers later: one after the other from now on
			inCall, cur = false, 0
		end
	end
end

local function SwitchNext(r, t)
	if not StillOurs(r) then return end
	for _ = 1, #r.anchors do
		cur = cur % #r.anchors + 1
		local id = r.anchors[cur]
		if not refused[id] then
			lastValue = Distance()
			Track(id)
			switchedAt = t
			return
		end
	end
end

local function SolveRecent(r, t)
	local since = moving and t - AGE_MOVING or math.max(stillSince, t - AGE_STILL)
	local list = {}
	for _, id in ipairs(r.anchors) do
		local rd = readings[id]
		if rd and rd.t >= since then list[#list + 1] = Reading(id, rd.d) end
	end
	local need = moving and MIN_READINGS or math.max(FIX_READINGS, math.min(ANCHORS, Usable(r)))
	if #list < need then return end
	local x, y, z, misfit = P.Solve(list, r.mx, r.my)
	local good = x and misfit <= (moving and MISFIT_STEP or MISFIT)
	-- four distances fit wrong places too: only near a fresh place, as far as the player can have walked since
	if good and #list < FIX_READINGS then
		good = fix ~= nil and not stale and fix.instance == r.instance
			and math.sqrt((x - fix.x) ^ 2 + (y - fix.y) ^ 2) <= WALK_SLACK + WALK_SPEED * (t - fix.t)
	end
	last = { n = #list, misfit = misfit, why = good and "place" or (x and "misfit") or "too few", mode = "one by one" }
	if good then SetFix(x, y, z, misfit, #list, r.instance) end
end

-- One after the other: the distance of the tracked flight master once it shows, else the next one.
local function Step(r, t)
	if cur == 0 then SwitchNext(r, t) return end
	if t - switchedAt < STEP_WAIT then return end
	local id = r.anchors[cur]
	local d = Distance()
	if d and d ~= lastValue and TrackedIs(id) then
		readings[id] = { d = d, t = t }
		silent = 0
		SolveRecent(r, t)
		tries = tries + 1
		-- standing, a whole round without a place: rest (switching on and on makes the game stutter)
		if not moving and (not fix or fix.t < stillSince) and tries >= math.min(ANCHORS, Usable(r)) then
			tries, restUntil = 0, t + REST
			return
		end
		SwitchNext(r, t)
		return
	end
	if t - switchedAt >= STEP_WAIT + STEP_TIMEOUT then
		if not StillOurs(r) then return end
		if not TrackedIs(id) then refused[id] = true end
		silent = silent + 1
		if silent >= SILENT then
			blocked = "the game gives no distances"
			Stop()
			return
		end
		if Usable(r) < FIX_READINGS then
			gaveUp[r.instance] = true
			Stop()
			return
		end
		SwitchNext(r, t)
	end
end

---------------------------------------------------------------- the screen

-- the screen in pixels: its middle, size, the field of view setting and the focal length it gives
-- (the vertical half angle is 0.3 of the setting; a different focal length the game shows is learned, FocalLength)
local function Geometry()
	local wf = WorldFrame
	if not wf then return nil end
	local w, h = Call(wf.GetSize, wf)
	local cx, cy = Call(wf.GetCenter, wf)
	local s = Plain(Call(wf.GetEffectiveScale, wf)) or 1
	w, h, cx, cy = Plain(w), Plain(h), Plain(cx), Plain(cy)
	if type(w) ~= "number" or type(h) ~= "number" or w <= 0 or h <= 0 or type(s) ~= "number" or s <= 0 then return nil end
	if type(cx) ~= "number" or type(cy) ~= "number" then cx, cy = w / 2, h / 2 end
	local fov = tonumber(Plain(Call(GetCVar, "cameraFov"))) or 90
	if not (fov >= 30 and fov <= 150) then fov = 90 end
	local g = { cx = cx * s, cy = cy * s, w = w * s, h = h * s, fov = fov,
		f0 = h * s / 2 / math.tan(math.rad(fov) * 0.3), px = 1080 / (h * s) }
	-- where the game holds markers of flight masters off the screen (ShowPlace): the angles beside the camera from
	-- which on a marker slides down the side edge, reaches the bottom corner, slides along the bottom
	local side = 0.3 * math.rad(fov) * g.w / g.h
	g.front, g.back = side - math.rad(10), math.rad(160) - side
	g.blend, g.pull = math.rad(5), math.rad(20)
	g.sideSpan, g.blendStart = g.back - g.front, g.back - g.blend
	g.blendSpan = math.pi - g.blendStart
	g.inset = 8 * g.h / 768 -- pixels from the edge to a held marker's middle until markers at the edge tell it
	return g
end
P._Geometry = Geometry

-- where the navigation marker shows (pixels), nil when the game has no place for it; second value true when the game
-- keeps its place secret; third true when it is held at the screen's edge (the flight master is off the screen), fourth
-- its pixels from the nearest edge. The edge is told by the place, not by the game's WasClampedToScreen (it says true
-- for markers inside the screen too, in game 2026-12-12); only without a screen size the flag decides. In game the
-- held markers' middles were 8 pixels from the edge of a 768 high screen.
local function ScreenPoint(geo)
	local nav = Call(C_Navigation.GetFrame)
	if not nav then return nil end
	if Plain(Call(C_Navigation.HasValidScreenPosition)) == false then return nil end
	local x, y = Call(nav.GetCenter, nav)
	if ns.IsSecret(x) or ns.IsSecret(y) then return nil, true end
	local s = Plain(Call(nav.GetEffectiveScale, nav)) or 1
	if type(x) ~= "number" or type(y) ~= "number" or type(s) ~= "number" then return nil end
	x, y = x * s, y * s
	local edge, inset
	if geo then
		local size = Plain(Call(nav.GetWidth, nav))
		size = type(size) == "number" and size > 0 and size * s or 0
		local left, bottom = geo.cx - geo.w / 2, geo.cy - geo.h / 2
		inset = math.min(x - left, left + geo.w - x, y - bottom, bottom + geo.h - y)
		edge = inset <= math.max(size / 2, 0.012 * geo.h) + 2
	else
		edge = Plain(Call(C_Navigation.WasClampedToScreen)) == true
	end
	return x, y, false, edge, inset
end

-- the camera's forward, right and up (world: x north, y west, z up; yaw 0 = north, toward west; pitch up)
local function Axes(yaw, pitch)
	local cy, sy, cp, sp = math.cos(yaw), math.sin(yaw), math.cos(pitch), math.sin(pitch)
	return cy * cp, sy * cp, sp, sy, -cy, 0, -cy * sp, -sy * sp, cp
end

-- screen place (pixels from the middle, y up) of a world place for camera q = { x, y, z, yaw, pitch, focal }; nil behind
local function Project(q, px, py, pz)
	local fx, fy, fz, rx, ry, _, ux, uy, uz = Axes(q[4], q[5])
	local dx, dy, dz = px - q[1], py - q[2], pz - q[3]
	local depth = dx * fx + dy * fy + dz * fz
	if depth < 1 then return nil end
	return (dx * rx + dy * ry) * q[6] / depth, (dx * ux + dy * uy + dz * uz) * q[6] / depth
end
P.Project = Project

-- Where the game shows the marker of world place p for camera q, held at the screen's edge when p is off the screen
-- (pixels from the middle; g from Geometry, its inset from the markers at the edge). The way markers are held is that
-- of Forever Dungeon Routes 1.7.0 (Projection.lua, © Checkov23, GNU GPL v3), changed to this file's camera: a place
-- above or below the screen goes to the top or bottom edge on the line to the middle; one beside the camera slides down
-- the side edge as it goes round, reaches the bottom corner, and behind the camera slides along the bottom edge to its
-- middle.
local function ShowPlace(q, px, py, pz, g)
	local cyw, syw = math.cos(q[4]), math.sin(q[4])
	local cp, sp = math.cos(q[5]), -math.sin(q[5]) -- sp: sine of the pitch down
	local dx, dy, dz = px - q[1], py - q[2], pz - q[3]
	local level = dx * cyw + dy * syw
	local right = dx * syw - dy * cyw
	local up = level * sp + dz * cp
	local ahead = level * cp - dz * sp
	local depth = math.max(math.abs(ahead), 1e-6)
	local w, h, f, half = g.w, g.h, q[6], g.inset
	local mark = 2 * half
	local cx, cy = w / 2, h / 2
	local x, y = cx + right * f / depth, cy + up * f / depth
	local rightLine, topLine = w - half, h - half
	if y < half then
		x = x + (cx - x) * (half - y) / (cy + half - y)
		y = half
	elseif y > topLine then
		x = x + (cx - x) * (topLine - y) / (cy - half - y)
		y = topLine
	end
	x = math.max(half, math.min(rightLine, x))
	local side, across = 1, right
	if right < 0 then side, across = -1, -right end
	local round = math.atan2(across, ahead)
	if round > g.front then
		local edgeX = cx + side * (w / 2 - half)
		if round < g.back then
			local beyond = round - g.front
			local level2 = math.cos(beyond) * level + side * math.sin(beyond) * right
			local depth2 = math.abs(level2 * cp - dz * sp)
			local top = h - mark
			if depth2 > 1e-6 then top = math.min(top, cy + (level2 * sp + dz * cp) * f / depth2 + half) end
			top = math.max(mark, top)
			top = top - (top - mark) * math.min(beyond / g.sideSpan, 1)
			local pull = math.min(beyond / g.pull, 1)
			x = x + (edgeX - x) * pull
			y = y + (top - half - y) * pull
		else
			x, y = edgeX, half
		end
	end
	if round > g.blendStart then
		local target = half + ((1 - (round - g.blendStart) / g.blendSpan) * side + 1) / 2 * (w - mark)
		local pull = round < g.back and (round - g.blendStart) / g.blend or 1
		x = x + (target - x) * pull
		y = y + (half - y) * pull * pull
	end
	return x - cx, y - cy
end
P.ShowPlace = ShowPlace

-- the screen the fits work with (ShowPlace), set by the search; without it markers off the screen are not modelled
local view
function P._SetView(g) view = g end

local BEHIND = 1e4 -- misfit of a flight master the camera has behind it (pixels), without a view
local function Residuals(q, samples, out)
	local fx, fy, fz, rx, ry, _, ux, uy, uz = Axes(q[4], q[5])
	local cx, cy, cz, f = q[1], q[2], q[3], q[6]
	for i = 1, #samples do
		local s = samples[i]
		if view then
			local x, y = ShowPlace(q, s.x, s.y, s.z, view)
			out[2 * i - 1], out[2 * i] = x - s.sx, y - s.sy
		else
			local dx, dy, dz = s.x - cx, s.y - cy, s.z - cz
			local depth = dx * fx + dy * fy + dz * fz
			if depth >= 1 then
				out[2 * i - 1] = (dx * rx + dy * ry) * f / depth - s.sx
				out[2 * i] = (dx * ux + dy * uy + dz * uz) * f / depth - s.sy
			else
				out[2 * i - 1], out[2 * i] = BEHIND, BEHIND
			end
		end
	end
	return out
end

local function SumSq(r)
	local sum = 0
	for i = 1, #r do sum = sum + r[i] * r[i] end
	return sum
end

-- For a given way of looking and focal length the camera's place is linear: each marker place puts the flight master
-- on a line through the camera (two equations). Least squares, markers on the screen only (nil with fewer than 3).
local function CameraFor(samples, yaw, pitch, focal)
	local fx, fy, fz, rx, ry, rz, ux, uy, uz = Axes(yaw, pitch)
	local A = { { 0, 0, 0 }, { 0, 0, 0 }, { 0, 0, 0 } }
	local b = { 0, 0, 0 }
	local free = 0
	for _, s in ipairs(samples) do
		if not s.edge then free = free + 1 end
		for k = s.edge and 3 or 1, 2 do
			local a1, a2, a3
			if k == 1 then
				a1, a2, a3 = s.sx * fx - focal * rx, s.sx * fy - focal * ry, s.sx * fz - focal * rz
			else
				a1, a2, a3 = s.sy * fx - focal * ux, s.sy * fy - focal * uy, s.sy * fz - focal * uz
			end
			local a, v = { a1, a2, a3 }, a1 * s.x + a2 * s.y + a3 * s.z
			for i = 1, 3 do
				b[i] = b[i] + a[i] * v
				for j = 1, 3 do A[i][j] = A[i][j] + a[i] * a[j] end
			end
		end
	end
	if free < 3 then return nil end
	local c = Solve3(A, b)
	if not c or c[1] ~= c[1] then return nil end
	return { c[1], c[2], c[3], yaw, pitch, focal }
end

-- normal equations J'J, J'r of the misfit over the first n values of q (numeric derivatives)
local DELTA = { 0.5, 0.5, 0.5, 1e-4, 1e-4, 0.5 }
local function Normal(q, samples, n, r)
	local m = 2 * #samples
	local J, r2 = {}, {}
	for k = 1, n do
		local keep = q[k]
		q[k] = keep + DELTA[k]
		Residuals(q, samples, r2)
		q[k] = keep
		local col = {}
		for i = 1, m do col[i] = (r2[i] - r[i]) / DELTA[k] end
		J[k] = col
	end
	local N, g = {}, {}
	for a = 1, n do
		N[a], g[a] = {}, 0
		for i = 1, m do g[a] = g[a] + J[a][i] * r[i] end
		for b = 1, n do
			local sum = 0
			for i = 1, m do sum = sum + J[a][i] * J[b][i] end
			N[a][b] = sum
		end
	end
	return N, g
end

-- Levenberg-Marquardt from q over the first n values (5: the focal length kept, 6: fitted too): the camera and its
-- root mean square misfit (pixels)
function P.FitCamera(q, samples, n)
	q = { q[1], q[2], q[3], q[4], q[5], q[6] }
	local r = Residuals(q, samples, {})
	local cost = SumSq(r)
	local lambda = 1e-3
	for _ = 1, 50 do
		local N, g = Normal(q, samples, n, r)
		local better = false
		for _ = 1, 8 do
			local D = {}
			for a = 1, n do
				D[a] = {}
				for b = 1, n do D[a][b] = N[a][b] end
				D[a][a] = N[a][a] * (1 + lambda) + 1e-9
			end
			local step = SolveN(D, g, n)
			if step then
				local t = { q[1], q[2], q[3], q[4], q[5], q[6] }
				for a = 1, n do t[a] = t[a] - step[a] end
				local rt = Residuals(t, samples, {})
				local ct = SumSq(rt)
				if ct < cost then -- (false for nan)
					local gain = cost - ct
					q, r, cost, lambda, better = t, rt, ct, math.max(lambda / 3, 1e-7), true
					if gain < cost * 1e-9 + 1e-9 then return q, math.sqrt(cost / #samples) end
					break
				end
			end
			lambda = lambda * 4
		end
		if not better then break end
	end
	return q, math.sqrt(cost / #samples)
end

-- How far off the fitted values can be (standard deviations) for markers misread by sigma pixels: of the camera's
-- place (yards, x and y together) and of the focal length (relative)
function P.CameraSpread(q, samples, n, sigma)
	local N = Normal({ q[1], q[2], q[3], q[4], q[5], q[6] }, samples, n, Residuals(q, samples, {}))
	local e1, e2, e6 = {}, {}, {}
	for i = 1, n do e1[i], e2[i], e6[i] = i == 1 and 1 or 0, i == 2 and 1 or 0, i == 6 and 1 or 0 end
	local a, b = SolveN(N, e1, n), SolveN(N, e2, n)
	if not a or not b then return math.huge, math.huge end
	local place = sigma * sigma * (a[1] + b[2])
	local focal = 0
	if n >= 6 then
		local c = SolveN(N, e6, n)
		focal = c and sigma * sigma * c[6] or math.huge
	end
	if not (place >= 0) or not (focal >= 0) then return math.huge, math.huge end
	return math.sqrt(place), math.sqrt(focal) / q[6]
end

-- where the player stands: zoom yards in front of the camera, below the point it looks at
local function PlayerOf(q, zoom)
	local fx, fy, fz = Axes(q[4], q[5])
	return q[1] + fx * zoom, q[2] + fy * zoom, q[3] + fz * zoom - EYE
end
P.PlayerOf = PlayerOf

-- The focal length: the one of the field of view setting, or the one standing fits found again and again (the
-- camera's place hangs on it: with flight masters this far away 1 % of focal length is tens of yards).
local function FocalLength(geo)
	if focalFov ~= geo.fov then focalFov, focalRatio, focalTries = geo.fov, nil, {} end
	return geo.f0 * (focalRatio or 1)
end

local function LearnFocal(q, s, sigma)
	-- from markers on the screen only (the edge model is rough)
	local free = {}
	for _, smp in ipairs(s.samples) do if not smp.edge then free[#free + 1] = smp end end
	if #free < SCREEN_ROUND_MOVING then return end
	local q6, misfit = P.FitCamera(q, free, 6)
	if not (misfit <= SCREEN_ERROR / s.geo.px) then focalLast = { q6[6] / s.geo.f0, nil, misfit * s.geo.px } return end
	local _, spread = P.CameraSpread(q6, free, 6, sigma)
	focalLast = { q6[6] / s.geo.f0, spread }
	if not (spread <= FOCAL_SPREAD) then return end
	focalTries[#focalTries + 1] = q6[6] / s.geo.f0
	if #focalTries > FOCAL_TRIES then table.remove(focalTries, 1) end
	if #focalTries < FOCAL_TRIES then return end
	local sorted = {}
	for i, v in ipairs(focalTries) do sorted[i] = v end
	table.sort(sorted)
	local median = sorted[math.floor(#sorted / 2) + 1]
	local dev = {}
	for i, v in ipairs(sorted) do dev[i] = math.abs(v - median) end
	table.sort(dev)
	local mad = dev[math.floor(#dev / 2) + 1]
	-- found again and again (agreeing within half a percent) and not the one in use: use it
	if mad <= FOCAL_AGREE and math.abs(median - (focalRatio or 1)) > FOCAL_AGREE then
		focalRatio, focalTries = median, {}
	end
end

-- box of the instance's floors and pictures in the world (x, y), nil if none
local boxes = {}
local function InstanceBox(instance)
	if boxes[instance] ~= nil then return boxes[instance] or nil end
	local b
	for _, entry in pairs(ns.PositionMaps or {}) do
		if entry[1] == instance then
			for _, uv in ipairs({ { 0, 0 }, { 1, 0 }, { 0, 1 }, { 1, 1 } }) do
				local x, y = WorldOf(entry, uv[1], uv[2])
				if x then
					b = b or { x, y, x, y }
					b[1], b[2], b[3], b[4] = math.min(b[1], x), math.min(b[2], y), math.max(b[3], x), math.max(b[4], y)
				end
			end
		end
	end
	boxes[instance] = b or false
	return b
end

-- Flight masters of the player's side, all of them (only those on the screen count, which depends on the camera)
local function ScreenAnchors(instance)
	local faction = Plain(Call(UnitFactionGroup, "player"))
	local side = faction == "Alliance" and 1 or faction == "Horde" and 2 or 3
	local cacheKey = "screen:" .. instance .. ":" .. side
	if anchorsFor[cacheKey] then return anchorsFor[cacheKey] end
	local list = {}
	for id, node in pairs(ns.TaxiNodes) do
		if node[1] == 3 or side == 3 or node[1] == side then list[#list + 1] = id end
	end
	table.sort(list)
	anchorsFor[cacheKey] = list
	return list
end

-- The flight masters of a round: those the last camera has on the screen first, then those seen lately, the rest after
local function ScreenQueue(r, t)
	local g = r.geo
	local list = {}
	for i, id in ipairs(r.anchors) do
		if not refused[id] then
			local n = ns.TaxiNodes[id]
			local score = 0
			if pose then
				local x, y = Project(pose, n[2], n[3], n[4])
				if x and math.abs(x) < g.w * 0.45 and math.abs(y) < g.h * 0.45 then score = 2 end
			end
			if score == 0 and seenAt[id] and t - seenAt[id] < 60 then score = 1 end
			list[#list + 1] = { id = id, score = score, seen = seenAt[id] or 0, i = i }
		end
	end
	table.sort(list, function(a, b)
		if a.score ~= b.score then return a.score > b.score end
		if a.seen ~= b.seen then return a.seen > b.seen end
		return a.i < b.i
	end)
	local ids = {}
	for k, e in ipairs(list) do ids[k] = e.id end
	return ids
end

local function EdgeCount(samples)
	local n = 0
	for _, smp in ipairs(samples) do if smp.edge then n = n + 1 end end
	return n
end

local function ScreenNoPlace(t, s, why, misfit)
	last = { n = #s.samples, misfit = misfit and misfit * s.geo.px, why = why, mode = "screen",
		edges = EdgeCount(s.samples) }
	if not moving then
		screenFails = screenFails + 1
		restUntil = t + math.min(SCREEN_REST * screenFails, SCREEN_REST_MAX)
	end
end

-- The camera from a round's marker places: from the last camera if it still fits, else a search all around, then the
-- fit with the focal length kept; markers read wrong are left out. A place counts when the camera fits within a few
-- pixels, its place is sure within a few yards, and the player stands in the instance. One piece of work a frame.
local function ScreenSearch(r, t)
	local s = r.search
	view = s.geo
	if not s.stage then
		s.f = FocalLength(s.geo)
		-- markers held at the edge: how far in the game holds them (as seen), and a looser limit (the model is rough)
		local insets, edges = {}, 0
		for _, smp in ipairs(s.samples) do
			if smp.edge then
				edges = edges + 1
				if smp.inset then insets[#insets + 1] = smp.inset end
			end
		end
		if #insets > 0 then
			table.sort(insets)
			s.geo.inset = math.max(1, insets[math.floor(#insets / 2) + 1])
		end
		s.limit = (edges > 0 and (s.moving and SCREEN_ERROR_EDGE_MOVING or SCREEN_ERROR_EDGE)
			or (s.moving and SCREEN_ERROR_MOVING or SCREEN_ERROR)) / s.geo.px
		s.stage = "grid"
		if s.hint then
			local q, misfit = P.FitCamera({ s.hint[1], s.hint[2], s.hint[3], s.hint[4], s.hint[5], s.f }, s.samples, 5)
			if misfit <= s.limit then s.bestQ, s.bestMisfit, s.stage = q, misfit, "learn" end
			return
		end
	end
	if s.stage == "grid" then
		for _ = 1, YAWS_PER_FRAME do
			if s.yi >= YAWS then break end
			local yaw = s.yi / YAWS * 2 * math.pi - math.pi
			s.yi = s.yi + 1
			for _, deg in ipairs(PITCHES) do
				local q = CameraFor(s.samples, yaw, math.rad(deg), s.f)
				if q then
					local misfit = SumSq(Residuals(q, s.samples, {}))
					local best = s.best
					if misfit == misfit and (#best < 3 or misfit < best[#best].misfit) then
						best[#best + 1] = { q = q, misfit = misfit }
						table.sort(best, function(x, y) return x.misfit < y.misfit end)
						best[4] = nil
					end
				end
			end
		end
		if s.yi >= YAWS then s.stage, s.ci = "fit", 0 end
		return
	end
	if s.stage == "fit" then -- the best few of the search, one a frame
		s.ci = s.ci + 1
		local c = s.best[s.ci]
		if c then
			local q, misfit = P.FitCamera(c.q, s.samples, 5)
			if misfit == misfit and (not s.bestMisfit or misfit < s.bestMisfit) then s.bestQ, s.bestMisfit = q, misfit end
			return
		end
		s.stage = "trim"
	end
	if s.stage == "trim" then
		-- a marker read wrong (the camera moved, a late frame) spoils the fit: leave out the worst while enough stay
		if s.bestQ and not (s.bestMisfit <= s.limit) and #s.samples > SCREEN_MIN then
			local r2 = Residuals(s.bestQ, s.samples, {})
			local worst, worstE = 1, -1
			for i = 1, #s.samples do
				local e = r2[2 * i - 1] ^ 2 + r2[2 * i] ^ 2
				if e > worstE then worst, worstE = i, e end
			end
			table.remove(s.samples, worst)
			s.bestQ, s.bestMisfit = P.FitCamera(s.bestQ, s.samples, 5)
			return
		end
		s.stage = "learn"
	end
	local sigma = math.max(s.bestMisfit or 0, SCREEN_NOISE / s.geo.px)
	if s.stage == "learn" then
		s.stage = "accept"
		if not s.moving and s.bestQ then
			LearnFocal(s.bestQ, s, sigma)
			return
		end
	end
	r.search = nil
	local q, misfit = s.bestQ, s.bestMisfit
	if not q or not (misfit <= s.limit) then return ScreenNoPlace(t, s, "misfit", misfit) end
	if not (math.abs(q[5]) <= 1.5) then return ScreenNoPlace(t, s, "unlikely camera", misfit) end
	local spread = P.CameraSpread(q, s.samples, 5, sigma)
	if not (spread <= (s.moving and SCREEN_SPREAD_MOVING or SCREEN_SPREAD)) then
		return ScreenNoPlace(t, s, "unsure", misfit)
	end
	local x, y, z = PlayerOf(q, s.zoom)
	local box = InstanceBox(r.instance)
	if box and not (x >= box[1] - BOX_MARGIN and x <= box[3] + BOX_MARGIN and y >= box[2] - BOX_MARGIN
		and y <= box[4] + BOX_MARGIN) then
		return ScreenNoPlace(t, s, "outside the dungeon", misfit)
	end
	pose = q
	screenFails = 0
	last = { n = #s.samples, misfit = misfit * s.geo.px, why = "place", mode = "screen", spread = spread,
		edges = EdgeCount(s.samples) }
	SetFix(x, y, z, misfit * s.geo.px, #s.samples, r.instance)
end

-- One step of a round: read the marker of the flight master switched to a few frames ago, then switch to the next;
-- once the round has enough marker places (or has gone through all), the camera.
local function ScreenStep(r, t)
	if r.search then return ScreenSearch(r, t) end
	if not r.queue then
		r.geo = Geometry()
		if not r.geo then
			blocked = "the game gives no screen size"
			Stop()
			return
		end
		if Usable(r) < SCREEN_MIN then
			gaveUp[r.instance] = true
			Stop()
			return
		end
		r.queue, r.qi, r.samples, r.cur = ScreenQueue(r, t), 0, {}, nil
	end
	local cur = r.cur
	if cur then
		cur.frames = cur.frames + 1
		local late = cur.frames >= SCREEN_GIVE_UP and t - cur.at >= SCREEN_GIVE_UP_TIME
		if cur.frames < SCREEN_WAIT then return end
		if not TrackedIs(cur.id) then
			if not StillOurs(r) then return end
			if late then
				refused[cur.id] = true
				r.count.refused = r.count.refused + 1
				r.cur = nil
			end
			return
		end
		local x, y, _, edge, inset = ScreenPoint(r.geo)
		if x == nil and y == true then
			blocked = "the game keeps the marker's place secret"
			Stop()
			return
		end
		-- the game tells distances again (a client where it does): the distance method is the surer one
		if Distance() then
			r.distances = (r.distances or 0) + 1
			if r.distances >= 4 then
				distancesWork = true
				Stop()
				return
			end
		end
		local b = cur.before
		local moved = x and (not b or math.abs(x - b[1]) + math.abs(y - b[2]) > 1)
		if moved or late then
			local log = r.log or {}
			r.log = log
			table.insert(log, 1, x and ("%d %.0f,%.0f%s%s"):format(cur.id, x, y, edge and " edge" or "",
				Plain(Call(C_Navigation.WasClampedToScreen)) == true and " c" or "") or (cur.id .. " none"))
			log[6] = nil
		end
		-- a marker held at the edge may stay where the last one was held (both far behind the camera): taken when late
		if moved or (late and x and edge) then
			local n = ns.TaxiNodes[cur.id]
			local zoom = Plain(Call(GetCameraZoom))
			r.samples[#r.samples + 1] = { id = cur.id, x = n[2], y = n[3], z = n[4], t = t, edge = edge or nil,
				inset = edge and inset or nil, sx = x - r.geo.cx, sy = y - r.geo.cy,
				zoom = type(zoom) == "number" and zoom or 0 }
			if edge then
				r.count.edge = r.count.edge + 1
			else
				seenAt[cur.id] = t
				r.count.read = r.count.read + 1
			end
			r.cur = nil
		elseif late then
			if x then r.count.same = r.count.same + 1 else r.count.gone = r.count.gone + 1 end
			r.cur = nil
		else
			return
		end
	end
	-- marker places from before the player stopped, or from long ago, show another camera
	local keep = {}
	for _, smp in ipairs(r.samples) do
		if smp.t >= t - SCREEN_ROUND_TIME and (moving or smp.t >= stillSince) then keep[#keep + 1] = smp end
	end
	r.samples = keep
	local free = 0
	for _, smp in ipairs(keep) do if not smp.edge then free = free + 1 end end
	-- standing: as many on the screen as a round takes (or all flight masters tried); walking: soon
	local enough
	if moving then enough = #r.samples >= SCREEN_ROUND_MOVING and free >= SCREEN_FREE_MOVING
	else enough = free >= SCREEN_ROUND end
	if enough or r.qi >= #r.queue then
		local samples = r.samples
		r.queue = nil
		local s = { samples = samples, geo = r.geo, yi = 0, best = {}, moving = moving, hint = pose,
			zoom = samples[#samples] and samples[#samples].zoom or 0 }
		-- the search around needs 3 on the screen; from the last camera fewer do
		if #samples < SCREEN_MIN or free < (pose and 1 or 3) then return ScreenNoPlace(t, s, "too few on the screen") end
		r.search = s
		return
	end
	if not StillOurs(r) then return end
	r.qi = r.qi + 1
	local id = r.queue[r.qi]
	local x, y = ScreenPoint(r.geo)
	r.cur = { id = id, frames = 0, at = t, before = x and { x, y } or nil }
	r.lastTracked = id -- before the switch: the game tells of it at once (SUPER_TRACKING_CHANGED)
	r.count.switch = r.count.switch + 1
	Track(id)
end

-- standing, with a place found after the stop: nothing to measure until the player moves
local function Holds()
	return not moving and fix ~= nil and not stale and fix.instance == running.instance
		and fix.t >= stillSince + SETTLE
end

local function Begin(instance, t)
	local screen = ScreenMode()
	local anchors
	if screen then anchors = ScreenAnchors(instance) else anchors = PickAnchors(instance) end
	local enough = anchors and #anchors >= (screen and SCREEN_MIN or MIN_READINGS)
	local saved = enough and NoteTracking()
	if not saved then
		idle = not enough and ("only %d flight masters with data"):format(anchors and #anchors or 0)
			or "the game keeps the tracking secret"
		waitUntil = t + BACK_OFF
		return
	end
	if pending then
		-- the tracking of the last session still waits to be given back (quest details open): that is the player's,
		-- not the flight master of ours tracked now
		saved = pending.saved
		pending = nil
	else
		-- a flight master tracked while the navigation marker is hidden belongs to another addon's locator
		if saved.kind == TYPE.MapPin and saved.pinType == TAXI and NavHidden() then
			idle = "another addon's locator tracks a flight master"
			waitUntil = t + BACK_OFF
			return
		end
		-- a flight master of an earlier session the game kept is not the player's choice
		if saved.kind == TYPE.MapPin and saved.pinType == TAXI and leftover ~= nil and saved.pinID == leftover then
			saved.kind, saved.pinType, saved.pinID = nil, nil, nil
		end
	end
	leftover = nil
	refusedFor[instance] = refusedFor[instance] or {}
	refused = refusedFor[instance]
	local mx, my = InstanceMiddle(instance)
	running = { anchors = anchors, saved = saved, start = NoteTracking(), instance = instance, mx = mx, my = my,
		screen = screen, count = { switch = 0, read = 0, edge = 0, gone = 0, same = 0, refused = 0 } }
	idle = nil
	readings, cur, lastValue, lastRound, tries = {}, 0, nil, 0, 0
	restUntil, screenFails = 0, 0
	ShowNav(false)
end

---------------------------------------------------------------- who wants a place

-- another addon's locator that runs (or, Forever Dungeon Routes', wants to run: it does not look for others, so ours
-- gives way): its name and its place (x, y), if it has one. While the world map is open Forever Dungeon Routes'
-- session pauses, so its place does not follow then.
local function OtherLocator()
	local dr = _G.ForeverDungeonRoutes
	local L = type(dr) == "table" and type(dr.Locator) == "table" and dr.Locator
	if L and ((type(L.Busy) == "function" and Call(L.Busy, L) == true)
		or (type(L.Wanted) == "function" and Call(L.Wanted, L) == true)) then
		local x, y = Call(L.Get, L)
		return "Forever Dungeon Routes", Plain(x), Plain(y)
	end
	local dqa = _G.DungeonQuestAtlas
	L = type(dqa) == "table" and type(dqa.Locator) == "table" and dqa.Locator
	if L and type(L.IsRunning) == "function" and Call(L.IsRunning) == true then
		local x, y = Call(L.Get)
		return "Dungeon Quest Atlas", Plain(x), Plain(y)
	end
end

local function Visible(frame)
	return Call(frame.IsVisible, frame) == true
end

-- a shown map of the instance the player is in, from an addon whose setting is on
local function MapOfInstance(instance)
	for frame, u in pairs(users) do
		local entry = ns.PositionMaps[u.key]
		if entry and entry[1] == instance and P.Enabled(u.source) and Visible(frame) then return true end
	end
	return false
end

local function Wanted(instance)
	if blocked or not Supported() then idle = nil return false end
	if not instance then idle = "not in a dungeon" return false end
	if gaveUp[instance] then idle = nil return false end
	if not MapOfInstance(instance) then
		idle = ("no map of this dungeon (%s) shown"):format(tostring(instance))
		return false
	end
	local x, y = Call(UnitPosition, "player")
	if type(Plain(x)) == "number" and type(Plain(y)) == "number" then idle = "the game tells the place" return false end
	if InCombat() then idle = "in combat" return false end
	if Plain(Call(UnitIsDeadOrGhost, "player")) == true then idle = "dead" return false end
	idle = nil
	return true
end

local function SetMoving(on)
	if on == moving then return end
	moving = on
	if running and running.screen then -- a round's marker places were of another camera
		running.queue, running.cur, running.search = nil, nil, nil
	end
	if on then
		movingSince, restUntil, screenFails = Now(), 0, 0
		if fix and not running then stale = true end
	else
		stillSince, tries, restUntil = Now(), 0, 0
	end
end

---------------------------------------------------------------- the marker

local function SetArrowTexture(tex)
	if tex:SetTexture(ARROW) == false then tex:SetTexture(OWN .. "PlayerArrow") end
end

local function Marker(frame, u)
	if u.marker then return u.marker end
	if markers[frame] then
		u.marker = markers[frame]
		return u.marker
	end
	local m = CreateFrame("Frame", nil, frame)
	m:SetFrameLevel((frame:GetFrameLevel() or 1) + 30)
	if m.EnableMouse then m:EnableMouse(false) end
	m.dot = m:CreateTexture(nil, "OVERLAY")
	m.dot:SetTexture(OWN .. "PlayerDot")
	m.dot:SetPoint("CENTER")
	m.arrow = m:CreateTexture(nil, "OVERLAY", nil, 1)
	SetArrowTexture(m.arrow)
	m.arrow:SetPoint("CENTER")
	m:Hide()
	u.marker, markers[frame] = m, m
	return m
end

-- size in the frame's units for MARKER on the screen (the world map zooms its canvas with scale)
local function MarkerSize(frame)
	local fs, us = Call(frame.GetEffectiveScale, frame), UIParent and Call(UIParent.GetEffectiveScale, UIParent)
	if type(Plain(fs)) ~= "number" or type(Plain(us)) ~= "number" or fs <= 0 then return MARKER end
	return MARKER * us / fs
end

-- frame position of a world place; free: not held to the picture (for the arrow's direction)
local function FramePoint(frame, u, x, y, free)
	local mu, mv = ToMap(ns.PositionMaps[u.key], x, y)
	if not free then
		if mu < -MARGIN or mu > 1 + MARGIN or mv < -MARGIN or mv > 1 + MARGIN then return nil end
		mu, mv = math.max(0, math.min(1, mu)), math.max(0, math.min(1, mv))
	end
	if u.place then return u.place.ToFrame(mu, mv) end
	local w, h = frame:GetSize()
	if ns.IsSecret(w, h) or not w or w <= 0 then
		w, h = u.w, u.h -- sizes can be secret in combat: the last known one
		if not w then return nil end
	else
		u.w, u.h = w, h
	end
	return mu * w, mv * h
end

-- the game's floor: where it names another floor of this dungeon than the one shown, the marker is faint
local function OtherFloor(key)
	local entry = ns.PositionMaps[key]
	if not entry.r or not C_Map then return false end
	local best = Plain(Call(C_Map.GetBestMapForUnit, "player"))
	local other = type(best) == "number" and ns.PositionMaps[best]
	return other and best ~= key and other.r ~= nil and other[1] == entry[1] or false
end

local function UpdateMarker(frame, u, instance, t, dt)
	local m = u.marker
	local entry = ns.PositionMaps[u.key]
	if not fix or not instance or fix.instance ~= instance or entry[1] ~= instance or not P.Enabled(u.source) then
		if m then m:Hide() end
		u.dx = nil
		return
	end
	-- glide to a new place (a few yards of noise), jump over long ways
	if not u.dx or math.abs(fix.x - u.dx) + math.abs(fix.y - u.dy) > 40 then
		u.dx, u.dy = fix.x, fix.y
	else
		local k = math.min(1, dt * 8)
		u.dx, u.dy = u.dx + (fix.x - u.dx) * k, u.dy + (fix.y - u.dy) * k
	end
	local ok, x, y = pcall(FramePoint, frame, u, u.dx, u.dy)
	if not ok or not x then
		if m then m:Hide() end
		return
	end
	m = Marker(frame, u)
	local size = MarkerSize(frame)
	m:SetSize(size, size)
	m.dot:SetSize(size * 0.55, size * 0.55)
	m.arrow:SetSize(size, size)
	m:ClearAllPoints()
	m:SetPoint("CENTER", frame, "TOPLEFT", x, -y)
	-- which way: the game's facing where it tells it, else the way the player walks
	local hx, hy
	local facing = Plain(Call(GetPlayerFacing))
	if type(facing) == "number" then
		hx, hy = math.cos(facing), math.sin(facing)
	elseif heading then
		hx, hy = heading.x, heading.y
	end
	local angle
	if hx then
		local ok1, x1, y1 = pcall(FramePoint, frame, u, u.dx, u.dy, true)
		local ok2, x2, y2 = pcall(FramePoint, frame, u, u.dx + hx * 10, u.dy + hy * 10, true)
		if ok1 and ok2 and x1 and x2 and (x2 ~= x1 or y2 ~= y1) then angle = atan2(-(x2 - x1), -(y2 - y1)) end
	end
	m.arrow:SetShown(angle ~= nil)
	m.dot:SetShown(angle == nil)
	if angle and m.arrow.SetRotation then m.arrow:SetRotation(angle) end
	local old = stale or InCombat() or (moving and t - fix.t > FRESH)
	local alpha = old and FAINT or 1
	if OtherFloor(u.key) then alpha = math.min(alpha, OTHER_FLOOR) end
	m:SetAlpha(alpha)
	m:Show()
end

---------------------------------------------------------------- driver

-- Runs once a source showed a map (the map addons hide and show their frames without telling): with no such map in
-- view and nothing to give back it only looks for one.
local driver = CreateFrame("Frame")
local nextLook, lastFrame = 0, 0

local function AnyVisible()
	for frame in pairs(users) do
		if Visible(frame) then return true end
	end
	return false
end

local function Tick()
	local t = Now()
	local dt = math.max(0, math.min(1, t - lastFrame))
	lastFrame = t
	if not running and not pending and not AnyVisible() then return end
	local m = Plain(Call(IsPlayerMoving))
	if type(m) == "boolean" then SetMoving(m) end
	GivePendingBack()
	local instance = CurrentInstance()
	if fix and fix.instance ~= instance then fix, heading, ref = nil, nil, nil end

	if t >= nextLook and t >= waitUntil then
		nextLook = 0
		local name, ox, oy = OtherLocator()
		other = name
		if name then
			Stop()
			if type(ox) == "number" and type(oy) == "number" and instance
				and (not fix or fix.x ~= ox or fix.y ~= oy) then
				SetFix(ox, oy, nil, 0, 0, instance, true)
			end
		elseif not Wanted(instance) then
			Stop()
			nextLook = t + IDLE
		else
			if running and running.instance ~= instance then Stop() end
			if not running then Begin(instance, t) end
			if running and not TooltipShown() and not QuestDetailsShown() then
				if Holds() then
					-- the place holds while the player stands: no switching
				elseif ScreenMode() then
					if t >= restUntil then ScreenStep(running, t) end
				elseif inCall then
					if t - lastRound >= ROUND_GAP then Round(running, t) end
				elseif t >= restUntil then
					Step(running, t)
				end
			end
		end
	end

	for frame, u in pairs(users) do
		if Visible(frame) then
			UpdateMarker(frame, u, instance, t, dt)
		elseif u.marker then
			u.marker:Hide()
		end
	end
end

local broken
driver:SetScript("OnUpdate", function()
	if broken then return end
	local ok, err = pcall(Tick)
	if not ok then
		-- never an error to the player: everything stops for this game session, the reason for /mdmt status
		broken, blocked = true, "error: " .. tostring(err)
		pcall(Stop)
		for _, m in pairs(markers) do pcall(m.Hide, m) end
		ns.Debug("position", blocked)
	end
end)
driver:Hide()

local QUEST_OFFER = (Enum and Enum.SuperTrackingMapPinType and Enum.SuperTrackingMapPinType.QuestOffer) or 1

local events = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_REGEN_DISABLED", "PLAYER_LEAVING_WORLD", "PLAYER_DEAD", "SUPER_TRACKING_CHANGED",
	"PLAYER_STARTED_MOVING", "PLAYER_STOPPED_MOVING", "QUEST_ACCEPTED", "QUEST_WATCH_LIST_CHANGED" }) do
	pcall(events.RegisterEvent, events, e)
end
events:SetScript("OnEvent", function(_, event, a1, a2)
	if event == "SUPER_TRACKING_CHANGED" then
		local r = running
		if r then
			local kind, id = Call(C_SuperTrack.GetSuperTrackedMapPin)
			if not (Plain(kind) == TAXI and Own(OursOf(r), Plain(id))) then
				-- the player (or another addon) tracks something else: that stays, no session for a while
				pcall(Stop, false)
				waitUntil = Now() + BACK_OFF
			end
		end
		-- waiting to give back and the player tracks something else (no flight master of ours any more): that stays
		if pending and not TracksOwn(pending.anchors) then
			pending = nil
			pcall(ShowNav, true)
		end
	elseif event == "PLAYER_STARTED_MOVING" or event == "PLAYER_STOPPED_MOVING" then
		SetMoving(event == "PLAYER_STARTED_MOVING")
	elseif event == "QUEST_ACCEPTED" or event == "QUEST_WATCH_LIST_CHANGED" then
		-- what the game's own upkeep of the tracking would have done to the player's tracking (it does nothing while a
		-- flight master of ours is tracked): a quest taken from its offer pin replaces the pin, a new quest is tracked
		-- when nothing else is, a quest no longer watched is let go
		local s = running and running.saved or (pending and pending.saved)
		local q = Plain(a1)
		if not s or type(q) ~= "number" or q <= 0 then return end
		if event == "QUEST_ACCEPTED" then
			if s.kind == TYPE.MapPin and s.pinType == QUEST_OFFER and s.pinID == q then
				s.kind, s.pinType, s.pinID = nil, nil, nil
			end
			if s.kind == nil and not s.waypoint and not (type(s.quest) == "number" and s.quest > 0) then
				s.kind, s.quest = TYPE.Quest, q
			end
		elseif Plain(a2) == false and s.quest == q then
			s.quest = 0
			if s.kind == TYPE.Quest then s.kind = nil end
		end
	else
		pcall(Stop)
		if event == "PLAYER_REGEN_DISABLED" then
			if fix then stale = true end -- the last place stays on the map, faint, until the next one
		else
			fix, heading, ref, stale = nil, nil, nil, false
		end
	end
end)

---------------------------------------------------------------- for the sources

function P.Show(frame, key, place, source)
	if not frame then return end
	if key == nil or not ns.PositionMaps or not ns.PositionMaps[key] then
		P.Hide(frame)
		return
	end
	local u = users[frame]
	if not u then
		u = {}
		users[frame] = u
	end
	if u.key ~= key then u.dx = nil end
	u.key, u.place, u.source = key, place, source
	lastFrame, nextLook = Now(), 0 -- a map just shown: look at once
	driver:Show()
end

function P.Hide(frame)
	local u = frame and users[frame]
	if not u then return end
	if u.marker then u.marker:Hide() end
	users[frame] = nil
end

-- a setting changed: markers follow at once (the driver looks again)
function P.Refresh()
	nextLook = 0
	for frame, u in pairs(users) do
		if u.marker and not P.Enabled(u.source) then u.marker:Hide() end
	end
end

-- what the game gives the locator (for /mdmt pos)
function P.GameInfo()
	local nav = C_Navigation
	local g = Geometry()
	local bits = {}
	bits[#bits + 1] = ("cameraFov %s"):format(tostring(Plain(Call(GetCVar, "cameraFov"))))
	if g then bits[#bits + 1] = ("screen %.0fx%.0f"):format(g.w, g.h) end
	bits[#bits + 1] = ("instance %s"):format(tostring(CurrentInstance()))
	if nav then
		bits[#bits + 1] = "GetFrame " .. (type(nav.GetFrame) == "function" and (Call(nav.GetFrame) and "yes" or "nil") or "missing")
		local d = Call(nav.GetDistance)
		bits[#bits + 1] = "distance " .. (ns.IsSecret(d) and "secret" or tostring(d))
		local valid, clamped = Call(nav.HasValidScreenPosition), Call(nav.WasClampedToScreen)
		bits[#bits + 1] = ("valid %s, clamped %s"):format(ns.IsSecret(valid) and "secret" or tostring(valid),
			ns.IsSecret(clamped) and "secret" or tostring(clamped))
		local x, y, _, edge = ScreenPoint(g)
		bits[#bits + 1] = x and ("marker %.0f, %.0f%s"):format(x, y, edge and " (edge)" or "")
			or (y == true and "marker secret" or "no marker")
	else
		bits[#bits + 1] = "no C_Navigation"
	end
	local st = C_SuperTrack and NoteTracking()
	bits[#bits + 1] = not C_SuperTrack and "no C_SuperTrack" or st and ("tracking %s %s %s"):format(tostring(st.kind), tostring(st.pinType), tostring(st.pinID))
		or "tracking secret"
	return "game: " .. table.concat(bits, ", ")
end

function P.Status()
	local parts = {}
	parts[#parts + 1] = ("Leatrix Maps %s, NeedRoll %s"):format(P.Enabled("leatrix") and "on" or "off",
		P.Enabled("needroll") and "on" or "off")
	if not Supported() then parts[#parts + 1] = "not available in this client" end
	if blocked then parts[#parts + 1] = "stopped (" .. blocked .. ")" end
	if other then parts[#parts + 1] = "uses " .. other .. "'s locator" end
	if running then
		parts[#parts + 1] = "measuring (" .. (ScreenMode() and "screen" or inCall and "in call" or "one by one") .. ")"
		local c = running.count
		if running.screen and c then
			parts[#parts + 1] = ("switches %d: on the screen %d, at the edge %d, no marker %d, did not move %d, not tracked %d"):format(
				c.switch, c.read, c.edge, c.gone, c.same, c.refused)
			if running.log then parts[#parts + 1] = "recent markers: " .. table.concat(running.log, " / ") end
		end
	elseif idle then
		parts[#parts + 1] = "waits: " .. idle
	end
	if pending then parts[#parts + 1] = "gives the tracking back when the quest details close" end
	if fix then
		local unit = ScreenMode() and "px from %d marker places" or "yd from %d distances"
		parts[#parts + 1] = ("place %.0f, %.0f, %.1f s old%s"):format(fix.x, fix.y, Now() - fix.t,
			fix.misfit and fix.n > 0 and (", misfit %.1f " .. unit):format(fix.misfit, fix.n) or "")
	end
	if last then
		parts[#parts + 1] = ("last round: %d %s, %s%s%s"):format(last.n, last.mode == "screen"
			and ("marker places (%d at the edge)"):format(last.edges or 0) or "distances",
			last.why, last.mode == "screen" and last.misfit and last.misfit < 1e3 and (" (%.1f px)"):format(last.misfit) or "",
			last.spread and (", sure within %.1f yd"):format(last.spread) or "")
	end
	if ScreenMode() and focalRatio then
		parts[#parts + 1] = ("focal length %.1f %% of the setting's"):format(focalRatio * 100)
	end
	if ScreenMode() and focalLast then
		parts[#parts + 1] = ("focal fit %.1f %%%s"):format(focalLast[1] * 100,
			focalLast[2] and (" +-%.1f %%"):format(focalLast[2] * 100)
			or focalLast[3] and (" (misfit %.1f px)"):format(focalLast[3]) or "")
	end
	local inst = CurrentInstance()
	if inst and gaveUp[inst] then parts[#parts + 1] = "too few flight masters answer here" end
	local maps = {}
	for frame, u in pairs(users) do
		local entry = ns.PositionMaps[u.key]
		maps[#maps + 1] = ("%s %s (%s, dungeon %s%s)"):format(u.source or "?", tostring(u.key),
			Visible(frame) and "shown" or "hidden", entry and tostring(entry[1]) or "?",
			P.Enabled(u.source) and "" or ", off")
	end
	parts[#parts + 1] = "maps: " .. (#maps > 0 and table.concat(maps, ", ") or "none handed over")
	parts[#parts + 1] = P.GameInfo()
	return table.concat(parts, "; ")
end

-- for the tests
function P._Reset()
	pcall(Stop)
	pending, leftover, fix, heading, ref, stale = nil, nil, nil, nil, nil, false
	inCall, failedRounds, refused, refusedFor, gaveUp, anchorsFor = true, 0, {}, {}, {}, {}
	broken = nil
	silent, tries, restUntil, waitUntil, nextLook, blocked, other, last = 0, 0, 0, 0, 0, nil, nil, nil
	moving, stillSince, movingSince = false, 0, 0
	pose, seenAt, screenFails, distancesWork, focalLast, idle = nil, {}, 0, nil, nil, nil
	focalRatio, focalFov, focalTries = nil, nil, {}
end
P._Tick, P._events = Tick, events
function P._Fix() return fix end
function P._Running() return running end
