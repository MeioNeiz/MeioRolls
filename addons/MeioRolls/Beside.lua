-- Beside each Blizzard roll window: who has chosen what so far, so you see "Tankguy needed"
-- before you click, with a verdict on a Need that looks wrong, and (self-check, off by
-- default) a line on your own Need: "You can't use mail - a Hunter here can". And the mover: shift-drag a roll window to move them all; the windows
-- are then anchored to our own frame instead of GroupLootContainer (which the alert
-- system places), re-applied after every GroupLootContainer_Update.
local _, ns = ...

local ROW, WIDTH, MAX_ROWS = 16, 230, 8
local ICON = {
    need = "Interface\\Buttons\\UI-GroupLoot-Dice-Up",
    greed = "Interface\\Buttons\\UI-GroupLoot-Coin-Up",
    de = "Interface\\Buttons\\UI-GroupLoot-DE-Up",
    transmog = "Interface\\Buttons\\UI-GroupLoot-Coin-Up",
    pass = "Interface\\Buttons\\UI-GroupLoot-Pass-Up",
}
ns.ICON = ICON

local panels = {}

local function Panel(frame)
    local p = panels[frame]
    if p then return p end
    p = CreateFrame("Frame", nil, frame, "BackdropTemplate")
    p:SetWidth(WIDTH)
    p:SetBackdrop({ bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 12,
        insets = { left = 3, right = 3, top = 3, bottom = 3 } })
    p:SetBackdropColor(0, 0, 0, 0.8)
    p:SetBackdropBorderColor(0.6, 0.6, 0.6)
    p.rows = {}
    p.mine = p:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
    p.mine:SetPoint("TOPLEFT", 6, -6)
    p.mine:SetWidth(WIDTH - 12)
    p.mine:SetJustifyH("LEFT")
    p.rest = p:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    p.rest:SetPoint("BOTTOMLEFT", 6, 7)
    panels[frame] = p
    return p
end

local function Row(p, i)
    local r = p.rows[i]
    if r then return r end
    r = CreateFrame("Frame", nil, p)
    r:SetSize(WIDTH - 12, ROW)
    r.icon = r:CreateTexture(nil, "ARTWORK")
    r.icon:SetSize(ROW - 2, ROW - 2)
    r.icon:SetPoint("LEFT")
    r.roll = r:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    r.roll:SetPoint("RIGHT")
    r.name = r:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    r.name:SetPoint("LEFT", r.icon, "RIGHT", 4, 0)
    r.name:SetPoint("RIGHT", r.roll, "LEFT", -4, 0)
    r.name:SetJustifyH("LEFT")
    r.name:SetWordWrap(false)
    r:SetScript("OnEnter", function(self)
        local row = self --[[@as table]]
        ns.PlayerTooltip(row, row.drop, row.player)
    end)
    r:SetScript("OnLeave", GameTooltip_Hide)
    p.rows[i] = r
    return r
end

-- right of the window and down, or whichever side has room: never over its buttons
local function PlacePanel(p, frame)
    local right, top = frame:GetRight(), frame:GetTop()
    local flip = right and right + 2 + WIDTH > UIParent:GetRight()
    local up = top and top - 4 < p:GetHeight()
    p:ClearAllPoints()
    p:SetPoint((up and "BOTTOM" or "TOP") .. (flip and "RIGHT" or "LEFT"), frame,
        (up and "BOTTOM" or "TOP") .. (flip and "LEFT" or "RIGHT"), flip and -2 or 2,
        up and 4 or -4)
end

-- your own window: what speaks against your Need, or nil
local function SelfLine(frame)
    if not (ns.db.selfcheck and frame.rollID and GetLootRollItemLink) then return end
    local link = GetLootRollItemLink(frame.rollID)
    return link and ns.N.SelfCheck(link)
end

local function Fill(frame)
    local p = Panel(frame)
    local d = ns.db.beside and ns.DropForRoll(frame.rollID)
    local list, rest = {}, nil
    if d then list, rest = ns.TopRolls(d, MAX_ROWS) end
    local mine = SelfLine(frame)
    if #list == 0 and not mine then p:Hide() return end
    local top = 6
    p.mine:SetShown(mine ~= nil)
    if mine then
        p.mine:SetText(mine)
        top = top + p.mine:GetStringHeight() + 4
    end
    for i, pl in ipairs(list) do
        local r = Row(p, i)
        r:SetPoint("TOPLEFT", 6, -top - (i - 1) * ROW)
        r.icon:SetTexture(ICON[pl.choice] or ICON.pass)
        r.icon:SetDesaturated(pl.choice == "pass")
        r.name:SetText(ns.NotesMark(pl.name) .. ns.Display(pl.name)
            .. ns.NeedTag(d, pl.name, pl.choice) .. ns.VerdictTag(d, pl.name, pl.choice))
        r.drop, r.player = d, pl.name
        r.roll:SetText(pl.roll or "")
        local c = pl.choice == "pass" and GRAY_FONT_COLOR or HIGHLIGHT_FONT_COLOR
        r.name:SetTextColor(c:GetRGB())
        r:Show()
    end
    for i = #list + 1, #p.rows do p.rows[i]:Hide() end
    p.rest:SetText(rest or "")
    p:SetHeight(top + 6 + (#list + (rest and 1 or 0)) * ROW)
    PlacePanel(p, frame)
    p:Show()
end

local function Frames()
    local out = {}
    for i = 1, NUM_GROUP_LOOT_FRAMES or 4 do
        local frame = _G["GroupLootFrame" .. i]
        if frame then out[#out + 1] = frame end
    end
    return out
end

function ns.RefreshBeside()
    for _, frame in ipairs(Frames()) do
        if frame:IsShown() then Fill(frame) elseif panels[frame] then panels[frame]:Hide() end
    end
end

------------------------------------------------------------------------------- mover

local anchor = CreateFrame("Frame", "MeioRollsAnchor", UIParent)
anchor:SetSize(256, 1)
anchor:SetMovable(true)
anchor:SetClampedToScreen(true)

local function Reanchor()
    local c = GroupLootContainer --[[@as table]]
    if not ns.db or not ns.db.pos or not c or not c.rollFrames then return end
    local size = c.reservedSize or 100
    for i = 1, c.maxIndex or #c.rollFrames do
        local frame = c.rollFrames[i]
        if frame then
            frame:ClearAllPoints()
            frame:SetPoint("CENTER", anchor, "BOTTOM", 0, size * (i - 0.5))
        end
    end
end

local function PlaceAnchor()
    local pos = ns.db.pos
    anchor:ClearAllPoints()
    anchor:SetPoint("BOTTOM", UIParent, "BOTTOMLEFT", pos.x, pos.y)
end

local function SavePos()
    local x, y = anchor:GetCenter(), anchor:GetBottom()
    if x and y then ns.db.pos = { x = x, y = y } end
end

function ns.ResetPosition()
    ns.db.pos = nil
    if GroupLootContainer and GroupLootContainer_Update then
        GroupLootContainer_Update(GroupLootContainer)
    end
end

local function OnMouseDown(frame, button)
    if button ~= "LeftButton" or not IsShiftKeyDown() or not ns.db.move then return end
    if not ns.db.pos then
        local c = GroupLootContainer
        local x, y = c:GetCenter(), c:GetBottom()
        if not x or not y then return end
        ns.db.pos = { x = x, y = y }
    end
    PlaceAnchor()
    Reanchor()
    anchor:StartMoving()
    anchor.moving = true
end

local function OnMouseUp()
    if not anchor.moving then return end
    anchor:StopMovingOrSizing()
    anchor.moving = nil
    SavePos()
    PlaceAnchor()
end

local hooked
local function Hook()
    if hooked or not GroupLootContainer_Update then return end
    hooked = true
    hooksecurefunc("GroupLootContainer_Update", function()
        Reanchor()
        ns.RefreshBeside()
    end)
    for _, frame in ipairs(Frames()) do
        frame:EnableMouse(true)
        frame:HookScript("OnMouseDown", OnMouseDown)
        frame:HookScript("OnMouseUp", OnMouseUp)
        frame:HookScript("OnShow", function(self) Fill(self) end)
        -- your window closes when you choose: the live board takes the drop over
        frame:HookScript("OnHide", function() C_Timer.After(0, ns.RefreshLive) end)
    end
    if ns.db.pos then PlaceAnchor() end
end

local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_LOGIN")
f:SetScript("OnEvent", function()
    local ok, err = pcall(Hook)
    if not ok then geterrorhandler()(err) end
end)
