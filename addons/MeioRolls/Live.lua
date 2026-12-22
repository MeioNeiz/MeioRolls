-- Live board: the rolls still going on once your roll window has closed (it closes as soon
-- as you choose), each with who chose what, their numbers, who the group still waits for,
-- and the winner for a few seconds after. Off by default (/rolls live on). Shift-drag moves
-- it; /rolls reset puts it back.
local _, ns = ...

local WIDTH, LINE, MAX_SHOWN = 250, 16, 4
local MAX_AGE = 180 -- an open drop this old missed its win line: stop showing it
local LINGER = 10 -- seconds a finished drop stays up, so you see who won
local MUTED = "|cff999999"
local GOOD = CreateColor(0.5, 1, 0.5)

local ended = setmetatable({}, { __mode = "k" })
function ns.Ended(d) ended[d] = GetTime() end

-- "1st", "2nd", "3rd", "11th"
local function Ordinal(n)
    local tens, last = n % 100, n % 10
    local suffix = "th"
    if tens < 11 or tens > 13 then
        suffix = last == 1 and "st" or last == 2 and "nd" or last == 3 and "rd" or "th"
    end
    return n .. suffix
end

-- one board refresh asks for every row: work the runs out once per frame
local runs, runsAt
local function Runs()
    if runsAt ~= GetTime() then runs, runsAt = ns.Runs(), GetTime() end
    return runs
end

-- in the run holding d, up to and including d: { need, seen, won } for name
function ns.GroupRecord(d, name)
    local rec = { need = 0, seen = 0, won = 0 }
    for _, run in ipairs(Runs()) do
        for _, x in ipairs(run.drops) do
            if x == d then
                for _, y in ipairs(run.drops) do
                    local pl = y.players[name]
                    if pl then
                        rec.seen = rec.seen + 1
                        if pl.choice == "need" then rec.need = rec.need + 1 end
                        if y.winner == name then rec.won = rec.won + 1 end
                    end
                    if y == d then return rec end
                end
            end
        end
    end
    return rec
end

-- " (3rd need)" after a Need from someone who needed before in this group
function ns.NeedTag(d, name, choice)
    if choice ~= "need" or name == ns.Me() then return "" end
    local n = ns.GroupRecord(d, name).need
    if n < 2 then return "" end
    return " " .. MUTED .. "(" .. Ordinal(n) .. " need)|r"
end

-- hover on a name: how they rolled in this group, and in every group of yours since
function ns.PlayerTooltip(owner, d, name)
    if not (d and name) or name == ns.Me() then return end
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    GameTooltip:AddLine(ns.Display(name))
    local g = ns.GroupRecord(d, name)
    GameTooltip:AddDoubleLine("This group", ("needed %d of %d, won %d"):format(g.need,
        g.seen, g.won), NORMAL_FONT_COLOR.r, NORMAL_FONT_COLOR.g, NORMAL_FONT_COLOR.b, 1, 1, 1)
    local need, seen, won = 0, 0, 0
    for _, x in ipairs(ns.db.drops) do
        local pl = ns.Mine(x) and x.players[name]
        if pl then
            seen = seen + 1
            if pl.choice == "need" then need = need + 1 end
            if x.winner == name then won = won + 1 end
        end
    end
    if seen > g.seen then
        GameTooltip:AddDoubleLine("All your groups", ("needed %d of %d, won %d"):format(need,
            seen, won), NORMAL_FONT_COLOR.r, NORMAL_FONT_COLOR.g, NORMAL_FONT_COLOR.b, 1, 1, 1)
    end
    -- the player record: your note and thumb, verdicts, kicks (needs with you are above)
    local rec = ns.N.db and ns.N.db.tooltip and ns.N.Get(ns.N.Key(name))
    if rec then ns.N.AddTooltipLines(GameTooltip, rec, true) end
    GameTooltip:Show()
end

------------------------------------------------------------------------------- group

local function Key(unit)
    local name, realm = UnitName(unit)
    if not name or not canaccessvalue(name) then return end
    if not realm or not canaccessvalue(realm) or realm == "" then return name end
    return ns.Norm(name .. "-" .. realm)
end

local function Group()
    local out = {}
    if not IsInGroup() then return out end
    local raid = IsInRaid()
    local n = raid and GetNumGroupMembers() or GetNumSubgroupMembers()
    for i = 1, n do
        local key = Key(raid and "raid" .. i or "party" .. i)
        if key and key ~= ns.Me() then out[#out + 1] = key end
    end
    return out
end

-- "Waiting for Cael, Ann and 3 more"; nil when nobody is left
local function WaitingLine(d, group)
    local names = {}
    for _, key in ipairs(group) do
        if not d.players[key] then names[#names + 1] = ns.Display(key) end
    end
    if #names == 0 then return end
    table.sort(names)
    local shown = {}
    for i = 1, math.min(#names, 3) do shown[i] = names[i] end
    local s = "Waiting for " .. table.concat(shown, ", ")
    if #names > 3 then s = s .. " and " .. (#names - 3) .. " more" end
    return s
end

------------------------------------------------------------------------------- board

local board = CreateFrame("Frame", "MeioRollsLive", UIParent, "BackdropTemplate")
board:SetSize(WIDTH, 40)
board:SetMovable(true)
board:SetClampedToScreen(true)
board:EnableMouse(true)
board:SetFrameStrata("MEDIUM")
board:SetBackdrop({ bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 12,
    insets = { left = 3, right = 3, top = 3, bottom = 3 } })
board:SetBackdropColor(0, 0, 0, 0.8)
board:SetBackdropBorderColor(0.6, 0.6, 0.6)
board:Hide()
board.lines = {}

local function Place()
    board:ClearAllPoints()
    local pos = ns.db and ns.db.livePos
    if pos then
        board:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", pos.x, pos.y)
    else
        board:SetPoint("BOTTOMLEFT", UIParent, "BOTTOM", 320, 200)
    end
end

function ns.ResetLive()
    if ns.db then ns.db.livePos = nil end
    Place()
end

local function OnMouseDown(_, button)
    if button ~= "LeftButton" or not IsShiftKeyDown() then return end
    board:StartMoving()
    board.moving = true
end

local function OnMouseUp()
    if not board.moving then return end
    board:StopMovingOrSizing()
    board.moving = nil
    local x, y = board:GetLeft(), board:GetTop()
    if x and y then ns.db.livePos = { x = x, y = y } end
    Place()
end
board:SetScript("OnMouseDown", OnMouseDown)
board:SetScript("OnMouseUp", OnMouseUp)

local function Line(i)
    local l = board.lines[i]
    if l then return l end
    l = CreateFrame("Frame", nil, board) --[[@as table]]
    l:SetSize(WIDTH - 12, LINE)
    l:EnableMouse(true)
    l.icon = l:CreateTexture(nil, "ARTWORK")
    l.icon:SetSize(LINE - 2, LINE - 2)
    l.icon:SetPoint("LEFT")
    l.right = l:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    l.right:SetPoint("RIGHT")
    l.left = l:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    l.left:SetPoint("RIGHT", l.right, "LEFT", -4, 0)
    l.left:SetJustifyH("LEFT")
    l.left:SetWordWrap(false)
    l:SetScript("OnMouseDown", OnMouseDown)
    l:SetScript("OnMouseUp", OnMouseUp)
    l:SetScript("OnEnter", function(frame)
        local self = frame --[[@as table]]
        if self.link then
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetHyperlink(self.link)
            GameTooltip:Show()
        elseif self.name then
            ns.PlayerTooltip(self, self.drop, self.name)
        end
    end)
    l:SetScript("OnLeave", GameTooltip_Hide)
    board.lines[i] = l
    return l
end

-- one line: icon (nil: none, text starts at the edge), left text, right text, colour
local function Put(n, icon, left, right, color)
    local l = Line(n)
    l:SetPoint("TOPLEFT", 6, -6 - (n - 1) * LINE)
    l.icon:SetShown(icon ~= nil)
    if icon then l.icon:SetTexture(icon) end
    l.left:ClearAllPoints()
    l.left:SetPoint("LEFT", icon and l.icon or l, icon and "RIGHT" or "LEFT", icon and 4 or 0, 0)
    l.left:SetPoint("RIGHT", l.right, "LEFT", -4, 0)
    l.left:SetText(left)
    l.right:SetText(right or "")
    l.left:SetTextColor((color or HIGHLIGHT_FONT_COLOR):GetRGB())
    l.icon:SetDesaturated(false)
    l.link, l.name, l.drop = nil, nil, nil
    l:Show()
    return l
end

-- the drops whose roll window is showing already have the names beside them
local function Covered()
    local out = {}
    if not ns.db.beside then return out end
    for i = 1, NUM_GROUP_LOOT_FRAMES or 4 do
        local frame = _G["GroupLootFrame" .. i]
        if frame and frame:IsShown() and frame.rollID then out[frame.rollID] = true end
    end
    return out
end

-- newest first: open drops past your window, and drops won in the last few seconds
local function Drops()
    local out, now, covered = {}, time(), Covered()
    for i = #ns.db.drops, 1, -1 do
        local d = ns.db.drops[i]
        if now - (d.at or 0) > MAX_AGE then break end
        local show
        if d.done then
            show = ended[d] and GetTime() - ended[d] < LINGER
        else
            show = next(d.players) ~= nil and not (d.rollID and covered[d.rollID])
        end
        if show and ns.Mine(d) then out[#out + 1] = d end
        if #out == MAX_SHOWN then break end
    end
    return out
end

function ns.RefreshLive()
    if not ns.db then return end
    local drops = ns.db.live and Drops() or {}
    if #drops == 0 then
        board:Hide()
        return
    end
    local group, n = Group(), 0
    for di, d in ipairs(drops) do
        if di > 1 then n = n + 1 Put(n, nil, " ") end
        local icon = C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(d.itemID)
        n = n + 1
        Put(n, icon, d.item).link = d.item
        if d.done then
            n = n + 1
            local really = ns.ReallyTag(d, true)
            Put(n, nil, ns.Headline(d) .. (really ~= "" and "," .. really or ""), nil, GOOD)
        end
        local list, rest = ns.TopRolls(d, math.min(12, math.floor(24 / #drops)))
        for _, p in ipairs(list) do
            n = n + 1
            local text = ns.NotesMark(p.name) .. ns.Display(p.name)
                .. ns.NeedTag(d, p.name, p.choice) .. ns.VerdictTag(d, p.name, p.choice)
            local won = p.name == d.winner
            local color = won and GOOD or p.choice == "pass" and GRAY_FONT_COLOR
            local l = Put(n, ns.ICON[p.choice] or ns.ICON.pass, text,
                p.choice ~= "pass" and p.roll or "", color)
            l.icon:SetDesaturated(p.choice == "pass")
            l.name, l.drop = p.name, d
        end
        if rest then
            n = n + 1
            Put(n, nil, rest, nil, GRAY_FONT_COLOR)
        end
        local waiting = not d.done and WaitingLine(d, group)
        if waiting then
            n = n + 1
            Put(n, nil, waiting, nil, GRAY_FONT_COLOR)
        end
    end
    for i = n + 1, #board.lines do board.lines[i]:Hide() end
    board:SetHeight(12 + n * LINE)
    if not board:IsShown() then Place() end
    board:Show()
end

-- lingering winners and stale drops leave without a new chat line
local since = 0
board:SetScript("OnUpdate", function(_, elapsed)
    since = since + elapsed
    if since < 1 then return end
    since = 0
    ns.RefreshLive()
end)

local f = CreateFrame("Frame")
f:RegisterEvent("GROUP_ROSTER_UPDATE")
f:SetScript("OnEvent", function() ns.RefreshLive() end)
