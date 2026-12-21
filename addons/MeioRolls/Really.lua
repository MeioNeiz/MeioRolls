-- Private run summary. Only flag a Need winner with an equipment restriction.
-- An item's stats alone cannot tell us who needed it.
local _, ns = ...

local function Escape(s) return (s:gsub("[%(%)%.%+%-%*%?%[%]%^%$%%]", "%%%0")) end

local function ClassTokens()
    local out = {}
    for _, list in ipairs({ LOCALIZED_CLASS_NAMES_MALE or {}, LOCALIZED_CLASS_NAMES_FEMALE or {} }) do
        for token, name in pairs(list) do out[name] = token end
    end
    return out
end

-- Explicit class restrictions from the item tooltip.
-- nil while the client has no data for it yet
local cache = {}
local function Read(link)
    if cache[link] then return cache[link] end
    if not (C_TooltipInfo and C_TooltipInfo.GetHyperlink) then return end
    local ok, data = pcall(C_TooltipInfo.GetHyperlink, link)
    if not (ok and type(data) == "table" and data.lines and #data.lines > 0) then return end
    local allowed = ITEM_CLASSES_ALLOWED
        and "^" .. Escape(ITEM_CLASSES_ALLOWED):gsub("%%%%s", "(.+)") .. "$"
    local out = {}
    for _, l in ipairs(data.lines) do
        local text = l.leftText
        if type(text) == "string" and ns.N.Plain(text) then
            local list = allowed and text:match(allowed)
            if list then
                local tokens = ClassTokens()
                out.classes = {}
                for name in list:gmatch("[^,]+") do
                    local token = tokens[strtrim(name)]
                    if not token then return end -- cannot read the full class list
                    out.classes[token] = true
                end
            end
        end
    end
    cache[link] = out
    return out
end

-- nil when the class has a use for the item, else why not ("can't use plate")
local function Unfit(class, link, tip)
    if tip.classes and not tip.classes[class] then return "a class item" end
    local classID, subID, sub = ns.N.ItemKind(link)
    if classID and not ns.N.CanUse(class, classID, subID) then return "can't use " .. sub end
end

local function ClassOfName(name)
    if name == ns.Me() then
        local _, class = UnitClass("player")
        return class
    end
    local key = ns.N.Key(name)
    return key and ns.N.ClassOf(key)
end

local WANTED = { need = 1, greed = 2 }
ns.REALLY_RULES = 2

-- { cls, fits, why } when the drop went to the wrong class; false when it didn't; nil when
-- it can't be told (unknown class, item data not loaded yet). old: a verdict from before
-- these rules, for the classes it saw when the players themselves are gone
function ns.Really(d, old)
    local winner = d.winner and d.players and d.players[d.winner]
    if not (winner and winner.choice and d.item) then return end
    if winner.choice ~= "need" then return false end
    local classID, _, _, equipLoc = ns.N.ItemKind(d.item)
    if not classID then return end
    if not equipLoc or equipLoc == "" then return false end
    local cls = ClassOfName(d.winner) or old and old.cls
    if not cls or not ns.N.KnownClass(cls) then return end
    local tip = Read(d.item)
    if not tip then return end
    local why = Unfit(cls, d.item, tip)
    if not why then return false end
    -- the class that should have had it: someone who rolled for it, Need before Greed
    local best, bestRank
    for name, pl in pairs(d.players) do
        local rank = WANTED[pl.choice]
        local c = rank and name ~= d.winner and ClassOfName(name)
        if c and c ~= cls and ns.N.KnownClass(c) and not Unfit(c, d.item, tip)
            and (not bestRank or rank < bestRank) then
            best, bestRank = c, rank
        end
    end
    if not best and old and old.fits and old.fits ~= cls and ns.N.KnownClass(old.fits)
        and not Unfit(old.fits, d.item, tip) then
        best = old.fits
    end
    if not best then return false end
    return { cls = cls, fits = best, why = why }
end

-- the stored verdict, worked out now for drops from before it existed
function ns.ReallyOf(d)
    if not ns.db.really or not d.winner then return end
    -- Older verdicts included Greed rolls, guesses from stats and too few weapons: judged
    -- again, and not shown until that works
    if d.really == nil or d.reallyRules ~= ns.REALLY_RULES then
        local r = ns.Really(d, type(d.really) == "table" and d.really or nil)
        if r == nil then return end
        d.really, d.reallyRules = r, ns.REALLY_RULES
    end
    return d.really or nil
end

local function Article(word) return word:find("^[AEIOUaeiou]") and "an " or "a " end

local function ClassWord(token) return ns.N.ClassName(token) end

-- "really for a Warrior", or ""
function ns.ReallyTag(d, colour)
    local r = ns.ReallyOf(d)
    if not r then return "" end
    local word = ClassWord(r.fits)
    local s = "really for " .. Article(word) .. word
    return colour and (" |cffff8080" .. s .. "|r") or s
end

-- "[Sharp Axe] went to Bob (Mage): really for a Warrior"
function ns.ReallyLine(d)
    local r = ns.ReallyOf(d)
    if not r then return end
    return ("%s went to %s (%s): %s"):format(d.item, ns.Display(d.winner), ClassWord(r.cls),
        ns.ReallyTag(d))
end

-- hover detail: "Bob is a Mage: can't use axes. A Warrior rolled for it."
function ns.ReallyDetail(d)
    local r = ns.ReallyOf(d)
    if not r then return end
    local who = d.winner == ns.Me() and "You are " or ns.Display(d.winner) .. " is "
    local cls, fits = ClassWord(r.cls), ClassWord(r.fits)
    local them = Article(fits) .. fits
    return ("%s%s%s: %s. %s rolled for it."):format(who, Article(cls), cls, r.why,
        them:sub(1, 1):upper() .. them:sub(2))
end

------------------------------------------------------------------------------- run card

-- the run's card: a header and one line per drop that went to the wrong class
function ns.CardLines(run)
    local lines, won, unknown = {}, 0, 0
    for _, d in ipairs(run.drops) do
        if d.winner == ns.Me() then won = won + 1 end
        if not d.winner then unknown = unknown + 1 end
        local l = ns.ReallyLine(d)
        if l then lines[#lines + 1] = "  " .. l end
    end
    local n = #run.drops
    local head = ("%s - %d drop%s, you won %d"):format(run.zone or "your group", n,
        n == 1 and "" or "s", won)
    if unknown > 0 then head = head .. (", %d with no recorded winner"):format(unknown) end
    if #lines > 0 then
        head = head .. (". %d went to another class:"):format(#lines)
    end
    table.insert(lines, 1, head)
    return lines, #lines - 1
end

function ns.PrintCard(run, quietIfClean)
    if not run then
        local runs = ns.Runs()
        run = runs[#runs]
    end
    if not run then
        ns.Say("no group rolls yet")
        return
    end
    local lines, bad = ns.CardLines(run)
    if quietIfClean and bad == 0 then return end
    ns.Say(lines[1])
    for i = 2, #lines do print(lines[i]) end
end

local CARD_FRESH = 3 * 3600 -- a run older than this is not the one you just left

-- leaving the dungeon: its card, once, when a drop in it went to the wrong class
local function OnZone()
    local db = ns.db
    if not (db and db.really) then return end
    local runs = ns.Runs()
    local run = runs[#runs]
    local last = run and run.drops[#run.drops]
    if not (last and last.inst and time() - (last.at or 0) < CARD_FRESH) then return end
    local here = ns.Zone()
    if not here or here == run.zone then return end
    db.carded = db.carded or {}
    local me, mark = ns.MeKey(), run.start .. ":" .. #run.drops
    if db.carded[me] == mark then return end
    db.carded[me] = mark
    ns.PrintCard(run, true)
end

local f = CreateFrame("Frame")
f:RegisterEvent("ZONE_CHANGED_NEW_AREA")
f:RegisterEvent("PLAYER_ENTERING_WORLD")
f:SetScript("OnEvent", function()
    local ok, err = pcall(OnZone)
    if not ok then geterrorhandler()(err) end
end)
