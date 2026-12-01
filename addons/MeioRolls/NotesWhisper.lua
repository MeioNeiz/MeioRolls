-- With "More warnings" on: a noted player's whispers carry their thumb (or a note icon) before
-- the text, and their first whisper each session one line with their record.
local _, R = ...
local ns = R.N

local NOTE_ICON = "|TInterface\\Icons\\INV_Misc_Note_01:12|t "
local told = {}

local function Filter(_, _, msg, author, ...)
    if not (ns.db and ns.db.doors and not ns.inert and ns.Plain(msg) and ns.Plain(author)) then
        return false
    end
    local key = ns.Key(author)
    local p = ns.Get(key)
    if not ns.Notable(p) then return false end
    -- filters run once per chat window showing whispers: one line per player per session
    if not told[key] then
        told[key] = true
        C_Timer.After(0, function()
            ns.Say(ns.Display(key) .. " whispered you: " .. ns.Summary(p))
        end)
    end
    local mark = p.thumb and ns.ThumbIcon(p.thumb, 12) or NOTE_ICON
    return false, mark .. msg, author, ...
end

local add = ChatFrameUtil and ChatFrameUtil.AddMessageEventFilter
    or ChatFrame_AddMessageEventFilter
if add then add("CHAT_MSG_WHISPER", Filter) end
