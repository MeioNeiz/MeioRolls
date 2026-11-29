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

-- per player over a run: { name, fairTries, fairWins, expected, won, best, bestItem }
-- fair: nobody outranked their choice, so their chance was 1 in however many chose the same
function ns.RunLuck(run)
    local by = {}
    local function P(name)
        by[name] = by[name] or { name = name, fairTries = 0, fairWins = 0, expected = 0, won = 0 }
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
                        if won then p.fairWins = p.fairWins + 1 end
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
    local locked = C_ChatInfo and C_ChatInfo.InChatMessagingLockdown
        and C_ChatInfo.InChatMessagingLockdown()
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
