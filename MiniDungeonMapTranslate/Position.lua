-- The player's position on the dungeon maps of map addons that show none (Leatrix Maps, NeedRoll; settings per
-- addon, on at first). Maps of other addons are left alone: they draw their own.
--
-- Inside instances the game gives addons no position (UnitPosition is nil and WoW: Forever has no dungeon maps of its
-- own). It still tells the distance to what the player tracks (C_Navigation.GetDistance). While such a map shows the
-- dungeon the player is in, a session has the game track a few flight masters in turn (a map pin of the kind
-- TaxiNode), reads the distance to each and works out the place from the distances and the flight masters' places
-- (least squares). The method is the one Forever Dungeon Routes (Checkov23, after Dungeon Maps Navigation by
-- Stiven_RS and OneForAll by Smoergi) and Dungeon Quest Atlas use; this file is written anew. The data (flight masters,
-- floor rectangles, picture frames) is Forever Dungeon Routes', MIT license (Data/Position.lua).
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

local function Supported()
	return C_SuperTrack and C_Navigation and type(C_SuperTrack.SetSuperTrackedMapPin) == "function"
		and type(C_SuperTrack.GetSuperTrackedMapPin) == "function" and type(C_Navigation.GetDistance) == "function"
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

-- world place of the picture's middle
local function Middle(entry)
	local r, f = entry.r, entry.f
	if r then return (r[1] + r[3]) / 2, (r[2] + r[4]) / 2 end
	local det = f[1] * f[5] - f[2] * f[4]
	if det == 0 then return nil end
	local du, dv = 0.5 - f[3], 0.5 - f[6]
	return (du * f[5] - f[2] * dv) / det, (f[1] * dv - du * f[4]) / det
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

-- A p = b for 3 x 3 (Gauss, pivoting); nil when singular
local function Solve3(A, b)
	local m = {}
	for i = 1, 3 do m[i] = { A[i][1], A[i][2], A[i][3], b[i] } end
	for c = 1, 3 do
		local p = c
		for r = c + 1, 3 do
			if math.abs(m[r][c]) > math.abs(m[p][c]) then p = r end
		end
		if math.abs(m[p][c]) < 1e-12 then return nil end
		m[c], m[p] = m[p], m[c]
		for r = c + 1, 3 do
			local k = m[r][c] / m[c][c]
			for j = c, 4 do m[r][j] = m[r][j] - k * m[c][j] end
		end
	end
	local out = {}
	for r = 3, 1, -1 do
		local s = m[r][4]
		for j = r + 1, 3 do s = s - m[r][j] * out[j] end
		out[r] = s / m[r][r]
	end
	return out
end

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

local function Stop(giveBack)
	local r = running
	if not r then return end
	running = nil
	if moving and fix then stale = true end
	if giveBack ~= false then
		if QuestDetailsShown() then -- giving back would close them: once they close
			-- (a session never starts while something waits to be given back: Begin takes it over)
			pending = pending or { saved = r.saved, anchors = r.anchors }
			return
		end
		GiveBack(r.saved, r.anchors)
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
	if (Plain(kind) == TAXI and Own(r.anchors, Plain(id))) or Same(NoteTracking(), r.start) then return true end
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

-- standing, with a place found after the stop: nothing to measure until the player moves
local function Holds()
	return not moving and fix ~= nil and not stale and fix.instance == running.instance
		and fix.t >= stillSince + SETTLE
end

local function Begin(instance, t)
	local anchors = PickAnchors(instance)
	local saved = anchors and #anchors >= MIN_READINGS and NoteTracking()
	if not saved then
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
	running = { anchors = anchors, saved = saved, start = NoteTracking(), instance = instance, mx = mx, my = my }
	readings, cur, lastValue, lastRound, tries = {}, 0, nil, 0, 0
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
	if blocked or not Supported() or not instance or gaveUp[instance] or not MapOfInstance(instance) then return false end
	local x, y = Call(UnitPosition, "player")
	if type(Plain(x)) == "number" and type(Plain(y)) == "number" then return false end -- the game tells it
	if InCombat() or Plain(Call(UnitIsDeadOrGhost, "player")) == true then return false end
	return true
end

local function SetMoving(on)
	if on == moving then return end
	moving = on
	if on then
		movingSince = Now()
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
			if not (Plain(kind) == TAXI and Own(r.anchors, Plain(id))) then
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

function P.Status()
	local parts = {}
	parts[#parts + 1] = ("Leatrix Maps %s, NeedRoll %s"):format(P.Enabled("leatrix") and "on" or "off",
		P.Enabled("needroll") and "on" or "off")
	if not Supported() then parts[#parts + 1] = "not available in this client" end
	if blocked then parts[#parts + 1] = "stopped (" .. blocked .. ")" end
	if other then parts[#parts + 1] = "uses " .. other .. "'s locator" end
	if running then parts[#parts + 1] = "measuring (" .. (inCall and "in call" or "one by one") .. ")" end
	if pending then parts[#parts + 1] = "gives the tracking back when the quest details close" end
	if fix then
		parts[#parts + 1] = ("place %.0f, %.0f, %.1f s old%s"):format(fix.x, fix.y, Now() - fix.t,
			fix.misfit and fix.n > 0 and (", misfit %.1f yd from %d distances"):format(fix.misfit, fix.n) or "")
	end
	if last then parts[#parts + 1] = ("last round: %d distances, %s"):format(last.n, last.why) end
	local inst = CurrentInstance()
	if inst and gaveUp[inst] then parts[#parts + 1] = "too few flight masters answer here" end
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
end
P._Tick, P._events = Tick, events
function P._Fix() return fix end
function P._Running() return running end
