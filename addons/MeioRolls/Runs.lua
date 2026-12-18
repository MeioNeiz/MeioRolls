-- Runs: the history's drops grouped into the groups you rolled with, worked out from the
-- drops themselves (zone, time apart, who rolled) so saves from before still group. And each
-- player's roll luck over one run, for the window and for posting to the group's chat.
local _, ns = ...

local GAP = 30 * 60 -- drops further apart than this start a new run

-- the other players who rolled on a drop
local function Rollers(d)
    local out = {}
    for name in pairs(d.players) do
        if name ~= ns.Me() then out[name] = true end
    end
    return out
end

local function SameRun(run, d, prev)
    if (d.at or 0) - (prev.at or 0) > GAP then return false end
    if d.zone and run.zone and d.zone ~= run.zone then return false end
    local any, shared = false, false
    for name in pairs(Rollers(d)) do
        any = true
        if run.players[name] then shared = true break end
    end
    return shared or not any
end

-- oldest first: { { drops = { oldest..newest }, zone, start, last, players = { name = true } } }
function ns.Runs()
    local runs, run, prev = {}, nil, nil
    for _, d in ipairs(ns.db.drops) do
        if ns.Mine(d) then
            if not (run and SameRun(run, d, prev)) then
                run = { drops = {}, players = {}, start = d.at }
                runs[#runs + 1] = run
            end
            run.drops[#run.drops + 1] = d
            run.zone = run.zone or d.zone
            run.last = d.at
            for name in pairs(Rollers(d)) do run.players[name] = true end
            prev = d
        end
    end
    return runs
end

-- "Deadmines, 29 Nov 18:20" / "29 Nov 18:20" for saves without a zone
function ns.RunTitle(run)
    local when = run.start and date("%d %b %H:%M", run.start) or ""
    return run.zone and (run.zone .. ", " .. when) or when
end

-- "with Brom, Cael and 2 more"
function ns.RunWith(run, max)
    local names = {}
    for name in pairs(run.players) do names[#names + 1] = ns.Display(name) end
    table.sort(names)
    if #names == 0 then return "" end
    max = max or 4
    local shown = {}
    for i = 1, math.min(#names, max) do shown[i] = names[i] end
    local s = "with " .. table.concat(shown, ", ")
    if #names > max then s = s .. " and " .. (#names - max) .. " more" end
    return s
end

------------------------------------------------------------------------------- luck

-- Disenchant rolls in with Greed, as in Stats.lua
local TIER = { need = 1, transmog = 2, greed = 3, de = 3 }

-- per player over a run: { name, fairTries, fairWins, expected, chances, won, rollSum,
-- rollN, best, bestItem }
-- fair: nobody outranked their choice, so their chance was 1 in however many chose the same
function ns.RunLuck(run)
    local by = {}
    local function P(name)
        by[name] = by[name] or { name = name, fairTries = 0, fairWins = 0, expected = 0,
            chances = {}, won = 0, rollSum = 0, rollN = 0 }
        return by[name]
    end
    for _, d in ipairs(run.drops) do
        if d.winner then
            local top, same = 9, 0
            for _, pl in pairs(d.players) do
                local t = TIER[pl.choice]
                if t and t < top then top, same = t, 0 end
                if t and t == top then same = same + 1 end
            end
            for name, pl in pairs(d.players) do
                local t = TIER[pl.choice]
                if t then
                    local p = P(name)
                    local won = d.winner == name
                    if won then p.won = p.won + 1 end
                    if t == top then
                        p.fairTries, p.expected = p.fairTries + 1, p.expected + 1 / same
                        p.chances[#p.chances + 1] = 1 / same
                        if won then p.fairWins = p.fairWins + 1 end
                    end
                    if pl.roll then
                        p.rollSum, p.rollN = p.rollSum + pl.roll, p.rollN + 1
                    end
                    if pl.roll and (not p.best or pl.roll > p.best) then
                        p.best, p.bestItem = pl.roll, d.item
                    end
                end
            end
        end
    end
    local list = {}
    for _, p in pairs(by) do list[#list + 1] = p end
    -- luckiest first: most wins over what fair dice predict
    table.sort(list, function(a, b)
        local la, lb = a.fairWins - a.expected, b.fairWins - b.expected
        if la ~= lb then return la > lb end
        return a.name < b.name
    end)
    return list
end

-- names as other players see them: yours too, never "You"
local function Public(name)
    return name == ns.Me() and name or ns.Display(name)
end

local function Record(p)
    return ("%s won %d of %d (%.1f expected)"):format(Public(p.name), p.fairWins, p.fairTries,
        p.expected)
end

-- one or two chat lines for a run, each under the 255 the chat allows; nil with no rolls
function ns.ShareLines(run)
    local list = {}
    for _, p in ipairs(ns.RunLuck(run)) do
        if p.fairTries > 0 then list[#list + 1] = p end
    end
    if #list == 0 then return end
    local head = ("[MeioRolls] %s, %d drops: "):format(run.zone or "our rolls", #run.drops)
    local parts = {}
    if #list == 1 then
        parts[1] = Record(list[1])
    else
        parts[1] = Record(list[1]) .. ", luckiest"
        parts[2] = Record(list[#list]) .. ", unluckiest"
    end
    local best
    for _, p in ipairs(list) do
        if p.best and (not best or p.best > best.best) then best = p end
    end
    if best then parts[#parts + 1] = ("best roll %s %d"):format(Public(best.name), best.best) end
    local first = head .. table.concat(parts, " | ")
    if #list <= 2 then return { first } end
    local all = {}
    for _, p in ipairs(list) do
        all[#all + 1] = ("%s %d/%d"):format(Public(p.name), p.fairWins, p.fairTries)
    end
    local second = "Fair rolls won: " .. table.concat(all, ", ")
    if #second > 250 then second = second:sub(1, 247) .. "..." end
    return { first, second }
end

local function Channel()
    local instance = LE_PARTY_CATEGORY_INSTANCE
    if instance and IsInGroup(instance) then return "INSTANCE_CHAT" end
    if IsInRaid() then return "RAID" end
    if IsInGroup() then return "PARTY" end
end

local function Locked()
    return C_ChatInfo and C_ChatInfo.InChatMessagingLockdown
        and C_ChatInfo.InChatMessagingLockdown()
end

-- post a run's luck (the newest run without one) to the group, or show it to you alone
function ns.Share(run)
    if not run then
        local runs = ns.Runs()
        run = runs[#runs]
    end
    local lines = run and ns.ShareLines(run)
    if not lines then
        ns.Say("no finished rolls in this group yet")
        return
    end
    local channel = Channel()
    local locked = Locked()
    if not channel or locked then
        ns.Say(locked and "chat is locked during an encounter, only you see this:"
            or "not in a group, only you see this:")
        for _, l in ipairs(lines) do print("  " .. l) end
        return
    end
    for _, l in ipairs(lines) do
        local ok = pcall(SendChatMessage, l, channel)
        if not ok then
            ns.Say("could not post to the group: " .. l)
            return
        end
    end
end

------------------------------------------------------------------------------- callouts

-- After a win, one line to the group when someone's luck this run is unlikely with fair
-- dice: their roll average, or how many fair rolls they won (too many or too few). Off by
-- default: it talks in the group's chat.
local RARE = 1 / 25 -- chance at or below this is worth a line
local AGAIN = 5 -- the same player and kind again only once it is this many times rarer
local MIN_ROLLS, MIN_FAIR = 5, 3
local EXACT_ROLLS = 30 -- more rolls than this: the normal curve is close enough
local SAID_BY_OTHERS = 10 -- seconds another player's callout keeps ours quiet

-- chance that n fair 1-100 rolls total at least (high) or at most (low) sum
local function SumTail(n, sum, high)
    if n > EXACT_ROLLS then
        local z = (sum / n - 50.5) / (math.sqrt((100 * 100 - 1) / 12) / math.sqrt(n))
        return high and 1 - ns.Phi(z) or ns.Phi(z)
    end
    -- exact: sliding sum of the last 100 totals, one roll at a time
    local dist = { [0] = 1 }
    for i = 1, n do
        local nextDist, window = {}, 0
        for t = 0, 100 * i do
            window = window + (dist[t - 1] or 0) - (dist[t - 101] or 0)
            nextDist[t] = window / 100
        end
        dist = nextDist
    end
    local p = 0
    if high then
        for t = sum, 100 * n do p = p + (dist[t] or 0) end
    else
        for t = n, sum do p = p + (dist[t] or 0) end
    end
    return p
end

-- chance of winning at least (high) or at most (low) wins of these fair rolls
local function WinTail(chances, wins, high)
    local dist = { [0] = 1 }
    for n, p in ipairs(chances) do
        dist[n] = 0
        for k = n, 1, -1 do dist[k] = dist[k] * (1 - p) + dist[k - 1] * p end
        dist[0] = dist[0] * (1 - p)
    end
    local out = 0
    for k = high and wins or 0, high and #chances or wins do out = out + (dist[k] or 0) end
    return out
end

-- "1 in 40", "1 in 125", "1 in 2,400": two significant figures past 1000
function ns.OddsWords(p)
    local x = 1 / math.max(p, 1e-9)
    local unit = 1
    if x >= 1000 then
        while x / unit >= 100 do unit = unit * 10 end
    end
    local s = tostring(math.floor(math.floor(x / unit + 0.5) * unit))
    while true do
        local grouped, k = s:gsub("^(%d+)(%d%d%d)", "%1,%2")
        s = grouped
        if k == 0 then break end
    end
    return "1 in " .. s
end

-- a player's unlikely luck this run: { key, p, text } for each kind that is rare enough
function ns.CalloutsFor(p)
    local out = {}
    if p.rollN >= MIN_ROLLS then
        local high = p.rollSum / p.rollN > 50.5
        local chance = SumTail(p.rollN, p.rollSum, high)
        if chance <= RARE then
            out[#out + 1] = { key = Public(p.name) .. ":avg", p = chance,
                text = ("%s's rolls this run average %d over %d rolls: about a %s chance "
                    .. "with fair dice"):format(Public(p.name),
                    math.floor(p.rollSum / p.rollN + 0.5), p.rollN, ns.OddsWords(chance)) }
        end
    end
    if p.fairTries >= MIN_FAIR and p.fairWins ~= p.expected then
        local high = p.fairWins > p.expected
        local chance = WinTail(p.chances, p.fairWins, high)
        if chance <= RARE then
            out[#out + 1] = { key = Public(p.name) .. ":wins", p = chance,
                text = ("%s has won %d of %d fair rolls this run (%.1f expected): about "
                    .. "a %s chance with fair dice"):format(Public(p.name), p.fairWins,
                    p.fairTries, p.expected, ns.OddsWords(chance)) }
        end
    end
    return out
end

-- this character's callouts for the newest run: { run = start, said = { key = chance } }
local function Said(run)
    local db = ns.db
    db.calledOut = db.calledOut or {}
    local me = ns.MeKey()
    local c = db.calledOut[me]
    if not c or c.run ~= run.start then
        c = { run = run.start, said = {} }
        db.calledOut[me] = c
    end
    return c.said
end

-- the rarest line not yet said for the newest run (or now AGAIN times rarer), or nil
function ns.NextCallout()
    local runs = ns.Runs()
    local run = runs[#runs]
    if not run then return end
    local said, best = Said(run), nil
    for _, p in ipairs(ns.RunLuck(run)) do
        for _, c in ipairs(ns.CalloutsFor(p)) do
            local before = said[c.key]
            if (not before or c.p * AGAIN <= before * 1.0001) and (not best or c.p < best.p) then
                best = c
            end
        end
    end
    if best then best.said = said end
    return best
end

local othersAt = 0

local function PostCallout()
    if not ns.db.callout then return end
    local c = ns.NextCallout()
    if not c then return end
    if GetTime() - othersAt < SAID_BY_OTHERS then return end
    c.said[c.key] = c.p
    local line = "[MeioRolls] " .. c.text
    local channel = Channel()
    if not channel or Locked() then
        ns.Say(c.text)
        return
    end
    if not pcall(SendChatMessage, line, channel) then ns.Say(c.text) end
end

-- after a win: wait for the win line to settle, so the callout reads after it
function ns.Callout()
    if not (ns.db and ns.db.callout) then return end
    C_Timer.After(1 + math.random() * 2, function()
        local ok, err = pcall(PostCallout)
        if not ok then geterrorhandler()(err) end
    end)
end

-- another group member's MeioRolls said it first: count it as said, and stay quiet a moment
local function OnGroupChat(msg, sender)
    if type(msg) ~= "string" or msg:sub(1, 12) ~= "[MeioRolls] " then return end
    if ns.Norm(sender) == ns.Me() then return end
    local name, kind = msg:match("^%[MeioRolls%] (%S+)'s rolls this run average"), "avg"
    if not name then
        name, kind = msg:match("^%[MeioRolls%] (%S+) has won %d+ of"), "wins"
    end
    local odds = msg:match("about a 1 in ([%d,]+) chance")
    if not (name and odds) then return end
    othersAt = GetTime()
    local runs = ns.Runs()
    local run = runs[#runs]
    if run then Said(run)[name .. ":" .. kind] = 1 / tonumber((odds:gsub(",", ""))) end
end

local chat = CreateFrame("Frame")
for _, e in ipairs({ "CHAT_MSG_PARTY", "CHAT_MSG_PARTY_LEADER", "CHAT_MSG_RAID",
    "CHAT_MSG_RAID_LEADER", "CHAT_MSG_INSTANCE_CHAT", "CHAT_MSG_INSTANCE_CHAT_LEADER" }) do
    chat:RegisterEvent(e)
end
chat:SetScript("OnEvent", function(_, _, msg, sender)
    if not (ns.db and ns.db.callout) then return end
    local ok, err = pcall(OnGroupChat, msg, sender)
    if not ok then geterrorhandler()(err) end
end)
