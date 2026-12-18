-- Your roll luck, kept for good (the history keeps only 30 drops): wins against what fair
-- dice predict, your average roll, and the party's average winning roll.
-- A "fair roll" is one where nobody outranked your choice (a Need beats every Greed): there
-- your chance is 1 in however many chose the same, so wins can be weighed against chance.
local _, ns = ...

-- Disenchant rolls in with Greed
local TIER = { need = 1, transmog = 2, greed = 3, de = 3 }
local AVG, SD = 50.5, math.sqrt((100 * 100 - 1) / 12) -- one 1-100 roll
local MIN_FAIR = 5

-- this character's: the saves are account-wide
local function Stats()
    local db = ns.db
    db.statsBy = db.statsBy or {}
    local key = ns.MeKey()
    db.statsBy[key] = db.statsBy[key] or {}
    local s = db.statsBy[key]
    for _, k in ipairs({ "drops", "won", "fairTries", "fairWins", "fairExpected", "rollSum",
        "rollN", "winRollSum", "winRollN", "myWinSum", "myWinN" }) do
        s[k] = s[k] or 0
    end
    s.bySize = s.bySize or {}
    s.need = s.need or { tries = 0, wins = 0 }
    s.greed = s.greed or { tries = 0, wins = 0 }
    s.since = s.since or time()
    return s
end

-- called once per finished drop (someone won); passes and drops you sat out only feed the
-- party's winning roll
function ns.Tally(d)
    if d.counted or not d.winner then return end
    d.counted = true
    local s = Stats()
    local winner = d.players[d.winner] or {}
    if winner.roll then
        s.winRollSum, s.winRollN = s.winRollSum + winner.roll, s.winRollN + 1
    end
    local mine = d.players[ns.Me()]
    if not mine or not TIER[mine.choice] then return end
    local won = d.winner == ns.Me()
    s.drops = s.drops + 1
    if won then s.won = s.won + 1 end
    if mine.roll then
        s.rollSum, s.rollN = s.rollSum + mine.roll, s.rollN + 1
        if won then s.myWinSum, s.myWinN = s.myWinSum + mine.roll, s.myWinN + 1 end
    end
    local top, same = 9, 0
    for _, pl in pairs(d.players) do
        local t = TIER[pl.choice]
        if t and t < top then top, same = t, 0 end
        if t and t == top then same = same + 1 end
    end
    if TIER[mine.choice] ~= top or same < 1 then return end
    s.fairTries, s.fairExpected = s.fairTries + 1, s.fairExpected + 1 / same
    if won then s.fairWins = s.fairWins + 1 end
    local size = s.bySize[same] or { tries = 0, wins = 0 }
    s.bySize[same] = size
    size.tries = size.tries + 1
    if won then size.wins = size.wins + 1 end
    local by = s[mine.choice == "need" and "need" or "greed"]
    by.tries = by.tries + 1
    if won then by.wins = by.wins + 1 end
end

-- share of players with fair dice who would win fewer fair rolls than you (half of those
-- who tie): exact, from the chances of every fair roll
function ns.WinLuck(s)
    local dist = { [0] = 1 }
    local n = 0
    for size, t in pairs(s.bySize) do
        local p = 1 / size
        for _ = 1, t.tries do
            n = n + 1
            dist[n] = 0
            for k = n, 1, -1 do dist[k] = dist[k] * (1 - p) + dist[k - 1] * p end
            dist[0] = dist[0] * (1 - p)
        end
    end
    local below = 0
    for k = 0, s.fairWins - 1 do below = below + (dist[k] or 0) end
    return below + (dist[s.fairWins] or 0) / 2
end

local function Phi(z)
    -- Abramowitz and Stegun 7.1.26
    local x = math.abs(z) / math.sqrt(2)
    local t = 1 / (1 + 0.3275911 * x)
    local erf = 1 - (((((1.061405429 * t - 1.453152027) * t) + 1.421413741) * t
        - 0.284496736) * t + 0.254829592) * t * math.exp(-x * x)
    return z >= 0 and (1 + erf) / 2 or (1 - erf) / 2
end
ns.Phi = Phi

-- share of players whose average over as many fair 1-100 rolls would be lower than yours
function ns.RollLuck(s)
    if s.rollN == 0 then return end
    return Phi((s.rollSum / s.rollN - AVG) / (SD / math.sqrt(s.rollN)))
end

local GOOD, BAD, MUTED = "|cff80ff80", "|cffff8080", "|cff999999"

-- "luckier than 78% of players" / "unluckier than 64% of players"
function ns.LuckWords(share)
    local pct = math.floor(share * 100 + 0.5)
    if pct >= 50 then return GOOD .. "luckier than " .. pct .. "% of players|r" end
    return BAD .. "unluckier than " .. (100 - pct) .. "% of players|r"
end

local function Avg(sum, n) return n > 0 and tostring(math.floor(sum / n + 0.5)) or "-" end

-- two short lines for the history window; nil before your first roll
function ns.LuckLines()
    local s = Stats()
    if not s or (s.drops or 0) == 0 and (s.winRollN or 0) == 0 then return end
    local first
    if s.fairTries >= MIN_FAIR then
        first = ("won %d of %d fair rolls (%.1f expected), %s"):format(s.fairWins,
            s.fairTries, s.fairExpected, ns.LuckWords(ns.WinLuck(s)))
    else
        first = ("won %d of %d drops you rolled on %s(luck shows after %d fair rolls)|r")
            :format(s.won, s.drops, MUTED, MIN_FAIR)
    end
    local second = ("Your average roll %s (fair dice: 50.5) | Party's winning roll %s")
        :format(Avg(s.rollSum, s.rollN), Avg(s.winRollSum, s.winRollN))
    return first, second
end

-- the detail, for the tooltip and /rolls stats: { label, value }
function ns.LuckDetail()
    local s = Stats()
    local rows = {}
    local function Row(label, value) rows[#rows + 1] = { label, value } end
    Row("Drops you rolled on", ("%d, won %d"):format(s.drops, s.won))
    Row("Fair rolls", ("%d, won %d, %.1f expected"):format(s.fairTries, s.fairWins,
        s.fairExpected))
    if s.fairTries > 0 then Row("Win luck", ns.LuckWords(ns.WinLuck(s))) end
    Row("Need", ("%d fair, won %d"):format(s.need.tries, s.need.wins))
    Row("Greed", ("%d fair, won %d"):format(s.greed.tries, s.greed.wins))
    Row("Your average roll", ("%s over %d rolls (fair dice: 50.5)"):format(
        Avg(s.rollSum, s.rollN), s.rollN))
    local rl = ns.RollLuck(s)
    if rl then Row("Roll luck", ns.LuckWords(rl)) end
    Row("Your winning rolls", Avg(s.myWinSum, s.myWinN) .. " average")
    Row("Party's winning roll", ("%s average over %d drops"):format(
        Avg(s.winRollSum, s.winRollN), s.winRollN))
    Row("Counting since", date("%d %b %Y", s.since))
    return rows
end

function ns.PrintStats()
    ns.Say("your roll luck")
    for _, r in ipairs(ns.LuckDetail()) do print("  " .. r[1] .. ": " .. r[2]) end
    print("  " .. MUTED .. "Fair roll: nobody outranked your choice, so your chance was 1 in "
        .. "however many chose the same|r")
end

function ns.ClearStats()
    if ns.db.statsBy then ns.db.statsBy[ns.MeKey()] = nil end
    Stats()
end
ns.MyStats = Stats
