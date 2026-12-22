-- Pawnder: pets your pet has met: pets of other Pawnder users in your group
-- introduce themselves (name,
-- family, personality) over the addon channel, and the more time your pets
-- spend grouped together, the closer they get. They show under "Pets you
-- met" in the Pawnder window.
local _, NS = ...
local A, EV = NS.api, NS.events
if not A or not EV then return end
local hooks, Say, E = A.hooks, EV.Say, EV.E
local function Str(v) return type(v) == "string" and not A.IsSecret(v) and v or nil end
local function DB() return A.db() end
local IsMe, Petted

local PREFIX = "PAWNDER"
local DAILY_MAX = 3
local TIERS = { { 25, "best", "Best buddies" }, { 10, "friend", "Friends" }, { 3, "known", "Know each other" } }
local function Tier(m)
    for _, t in ipairs(TIERS) do if (m.score or 0) >= t[1] then return t[2], t[3] end end
    return "met", "Met"
end

E.buddyNew = { group = "social", chance = 1, cd = 60, icons = { "m_question2", "m_eye" },
    lines = { "*circles %x, sniffing.*", "*bumps noses with %x.*", "*sizes up %x, then sniffs %x's ear.*" } }
E.buddyNear = { group = "social", chance = 0.9, cd = 300, icons = { "m_twohearts", "m_sparklepaw" },
    lines = { "*trots over to %x.*", "*bumps noses with %x.*", "*pounces playfully at %x.*", "*sits down next to %x.*" } }
E.buddyBest = { group = "social", chance = 1, cd = 300, icons = { "m_twohearts", "m_sparkleheart" },
    lines = { "*bounds over to %x and flops down beside it.*", "*rolls around in the grass with %x.*" } }

-- your pet's list of pets it met. Not a hunter: the hunters' pets *you* know
-- (you make friends with them yourself: petting them, grouping with them)
local function Hunter() return NS.isHunter and NS.isHunter() end
local function Met(create)
    if not Hunter() then
        local db = DB()
        if not db then return nil, nil end
        db.friends = db.friends or {}
        local char = EV.CharKey()
        db.friends[char] = db.friends[char] or { met = {}, moments = {} }
        local s = db.friends[char]
        return s.met, s
    end
    local s = UnitExists("pet") and EV.Stats()
    if not s then return nil, nil end
    s.met = s.met or {}
    return s.met, s
end

local function Gain(m, amount)
    local today = date("%Y-%m-%d")
    if m.day ~= today then m.day, m.today = today, 0 end
    local add = math.min(amount, DAILY_MAX - m.today)
    if add <= 0 then return end
    local before = Tier(m)
    m.score, m.today = (m.score or 0) + add, m.today + add
    local after, label = Tier(m)
    if after ~= before and (after == "friend" or after == "best") then
        local _, s = Met()
        local who = m.owner and (m.owner .. "'s " .. (m.nick or m.name)) or (m.nick or m.name)
        EV.Moment(s, after == "best" and "m_sparkleheart" or "m_twohearts", (after == "best" and "Best buddies with " or "Became friends with ") .. who)
        A.Print(("%s and %s: %s."):format(Hunter() and (Str(UnitName("pet")) or "Your pet") or "You", who, label:lower()))
    end
    if hooks.windowChanged then pcall(hooks.windowChanged) end
end

-- pets of other players without Pawnder aren't kept (only Pawnder pets can
-- get to know yours); clear out any noted by older versions
hooks.metPet = nil

---------------------------------------------------------------------------
-- Pawnder users in your group: "H|pet|family|personality"
---------------------------------------------------------------------------
local function Channel()
    if IsInGroup and LE_PARTY_CATEGORY_INSTANCE and IsInGroup(LE_PARTY_CATEGORY_INSTANCE) then return "INSTANCE_CHAT" end
    if IsInRaid and IsInRaid() then return "RAID" end
    if IsInGroup and IsInGroup() then return "PARTY" end
end
local lastHello = 0
local function Hello(force)
    local ch = Channel()
    if not ch then return end
    local send = (C_ChatInfo and C_ChatInfo.SendAddonMessage) or SendAddonMessage
    -- not a hunter: no pet to introduce, just ask the Pawnder pets around to say hello
    if not Hunter() then
        if not force and GetTime() - lastHello < 30 then return end
        lastHello = GetTime()
        if send then pcall(send, PREFIX, "Q|-|-|-|" .. (Str(UnitGUID("player")) or "-"), ch) end
        return
    end
    if not UnitExists("pet") then return end
    if not force and GetTime() - lastHello < 30 then return end
    lastHello = GetTime()
    local name = Str(UnitName("pet"))
    if not name then return end
    local _, key = EV.Personality()
    local s = EV.Stats()
    local msg = ("H|%s|%s|%s|%s"):format(name:gsub("|", ""), (Str(UnitCreatureFamily("pet")) or "?"):gsub("|", ""),
        (s and s.revealed and key) or "-", Str(UnitGUID("player")) or "-")
    if send then pcall(send, PREFIX, msg, ch) end
end

-- your companion says hello too (to anyone in the group with Pawnder): "C|name|kind|personality|guid",
-- name being "Its Name=Nickname" when you've given it one (the real name matches it when they /pet it)
-- (its personality once you know it, like hunter pets')
local lastCompHello = 0
local function CompanionHello(force)
    local ch = Channel()
    local C = NS.companions
    local name = ch and C and C.Current()
    if not name then return end
    if not force and GetTime() - lastCompHello < 30 then return end
    lastCompHello = GetTime()
    local c = C.Get(name)
    local send = (C_ChatInfo and C_ChatInfo.SendAddonMessage) or SendAddonMessage
    local pers = c and c.revealed and c.personality or "-"
    local nick = C.Nick and C.Nick(name)
    local shown = name:gsub("[|=]", "") .. (nick and ("=" .. nick:gsub("[|=]", "")) or "")
    local msg = ("C|%s|%s|%s|%s"):format(shown, (c and c.kind or "other"):gsub("|", ""), pers, Str(UnitGUID("player")) or "-")
    if send then pcall(send, PREFIX, msg, ch) end
end
do -- a new nickname: say hello again, so friends nearby hear it
    local prevR = hooks.companionRenamed
    hooks.companionRenamed = function(name)
        if prevR then pcall(prevR, name) end
        CompanionHello(true)
    end
end
do -- when you take one out
    local prev = hooks.companionOut
    hooks.companionOut = function(name)
        if prev then prev(name) end
        C_Timer.After(2, function() CompanionHello(true) end)
    end
end

-- your own messages come back to you too: names may arrive as "Cletus",
-- "Cletus Everglade" or "Cletus Everglade-Realm"
IsMe = function(who)
    if type(who) == "string" and UnitIsUnit and select(2, pcall(UnitIsUnit, who, "player")) == true then return true end
    who = (who or ""):gsub("%-.*$", "")
    local me = Str(UnitName("player")) or ""
    local full = (GetUnitName and Str(GetUnitName("player", false))) or me
    if who == "" or me == "" then return false end
    return who == me or who == full or who:find("^" .. me:gsub("%p", "%%%0") .. " ") ~= nil
        or me:find("^" .. who:gsub("%p", "%%%0") .. " ") ~= nil
end

local nearby = {} -- met key -> owner, while they're in your group with a Pawnder pet (or companion)
local function OnHello(sender, petName, family, pers)
    local met, s = Met()
    if not met then return end
    local owner = sender:gsub("%-.*$", "")
    local key = owner .. "|" .. petName
    local m = met[key]
    -- you may have met this pet before without knowing it had Pawnder
    local loose = met[petName .. "|" .. family]
    if not m and loose then m = loose; met[petName .. "|" .. family] = nil; met[key] = m end
    local first = not m
    if not m then m = { first = time(), score = 0, count = 0 } ; met[key] = m end
    m.name, m.family, m.owner, m.pawnder = petName, family ~= "?" and family or m.family, owner, true
    if pers ~= "-" then m.personality = pers end
    local wasNear = nearby[key] == owner
    nearby[key] = owner
    m.last = time()
    if not wasNear then
        m.count = (m.count or 0) + 1
        if not Hunter() then
            if first then
                EV.Moment(s, "m_pawprints", "Met " .. owner .. "'s " .. petName)
                A.Print(("you met %s's %s. Give it a /pet now and then and you'll be friends."):format(owner, petName))
            end
        elseif first then
            EV.Moment(s, "m_pawprints", "Met " .. owner .. "'s " .. petName)
            C_Timer.After(2, function() Say("buddyNew", { x = petName }) end)
        else
            local t = Tier(m)
            C_Timer.After(2, function() Say(t == "best" and "buddyBest" or "buddyNear", { x = petName }) end)
        end
    end
    if hooks.windowChanged then pcall(hooks.windowChanged) end
end

-- Not a hunter: "/pet", "/hug"... at a hunter's pet. Pawnder pets you know
-- get a little closer (a few times a day); pets you haven't met through
-- Pawnder yet are noted quietly, and show up once their owner says hello.
local pettedAt = {}
Petted = function(text)
    if not text or not text:find("^You ") then return end
    local verb, rest = text:match("^You (%a+) (.+)$")
    local mood = verb and NS.companions and NS.companions.VerbMood and NS.companions.VerbMood(verb)
    if mood ~= "nice" or not UnitExists("target") then return end
    if UnitIsPlayer("target") then return end
    local isComp = Str(UnitCreatureType("target")) == "Non-combat Pet"
    if not isComp and not (UnitPlayerControlled and UnitPlayerControlled("target")) then return end
    local petName = Str(UnitName("target"))
    if not petName or not rest:find(petName, 1, true) then return end
    -- someone else's companion
    if Str(UnitCreatureType("target")) == "Non-combat Pet" then
        if NS.companions and petName == NS.companions.Current() then return end -- (yours: that's care)
        local owner
        if C_TooltipInfo and C_TooltipInfo.GetUnit then
            local ok, data = pcall(C_TooltipInfo.GetUnit, "target")
            for _, line in ipairs(ok and type(data) == "table" and data.lines or {}) do
                local who = Str(line.leftText) and Str(line.leftText):match("^(.+)'s Companion$")
                if who then owner = who break end
            end
        end
        if not owner or IsMe(owner) then return end
        local met = Met()
        if not met then return end
        local key = owner .. "|" .. petName
        local m = met[key]
        if not m then
            m = { first = time(), score = 0, count = 0, name = petName, owner = owner, companion = true }
            met[key] = m
        end
        m.pets = (m.pets or 0) + 1
        m.last = time()
        if pettedAt[key] and GetTime() - pettedAt[key] < 30 then return end
        pettedAt[key] = GetTime()
        if m.pawnder then Gain(m, 1) end
        if hooks.windowChanged then pcall(hooks.windowChanged) end
        return
    end
    local family = Str(UnitCreatureFamily("target"))
    if not family then return end -- hunter pets have a family; demons and the like don't count
    -- whose is it? (only knowable for people in your group)
    local owner
    local n = (GetNumGroupMembers and GetNumGroupMembers()) or 0
    local prefix = (IsInRaid and IsInRaid()) and "raid" or "party"
    for i = 1, n do
        local u = prefix .. i
        if UnitExists(u .. "pet") and UnitIsUnit(u .. "pet", "target") then owner = Str(UnitName(u)) end
    end
    -- not in your group: its tooltip says "Kelly's Pet"
    if not owner and C_TooltipInfo and C_TooltipInfo.GetUnit then
        local ok, data = pcall(C_TooltipInfo.GetUnit, "target")
        for _, line in ipairs(ok and type(data) == "table" and data.lines or {}) do
            local who = Str(line.leftText) and Str(line.leftText):match("^(.+)'s Pet$")
            if who then owner = who break end
        end
    end
    local met = Met()
    if not met then return end
    local key = owner and (owner .. "|" .. petName) or nil
    local m = key and met[key]
    if not m then
        for k, mm in pairs(met) do if mm.name == petName and mm.family == family and (not owner or mm.owner == owner) then m, key = mm, k end end
    end
    if not m then
        key = petName .. "|" .. family
        m = { first = time(), score = 0, count = 0, name = petName, family = family, owner = owner }
        met[key] = m
    end
    m.pets = (m.pets or 0) + 1
    m.last = time()
    if pettedAt[key] and GetTime() - pettedAt[key] < 30 then return end
    pettedAt[key] = GetTime()
    if m.pawnder then Gain(m, 1) end
    if hooks.windowChanged then pcall(hooks.windowChanged) end
end

-- someone's companion said hello
local function OnCompanionHello(sender, name, kind, pers)
    if Hunter() then return end
    local nick
    name, nick = name:match("^([^=]+)=?(.*)$")
    if not name then return end
    nick = NS.companions and NS.companions.CleanNick and NS.companions.CleanNick(nick) or nil
    local met, s = Met()
    if not met then return end
    local owner = sender:gsub("%-.*$", "")
    local key = owner .. "|" .. name
    local m = met[key]
    local first = not m
    if not m then m = { first = time(), score = 0, count = 0 }; met[key] = m end
    m.name, m.owner, m.pawnder, m.companion = name, owner, true, true
    m.nick = nick
    m.kind = kind ~= "" and kind ~= "-" and kind or m.kind
    if pers and pers ~= "" and pers ~= "-" then m.personality = pers end
    m.last = time()
    if nearby[key] ~= owner then
        nearby[key] = owner
        m.count = (m.count or 0) + 1
        if first then
            local called = nick and (nick .. " the " .. name) or name
            EV.Moment(s, "m_pawprints", "Met " .. owner .. "'s " .. called)
            A.Print(("you met %s's %s. Give it a /pet now and then and you'll be friends."):format(owner, called))
        end
    end
    if hooks.windowChanged then pcall(hooks.windowChanged) end
end

local f = CreateFrame("Frame")
if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then pcall(C_ChatInfo.RegisterAddonMessagePrefix, PREFIX)
elseif RegisterAddonMessagePrefix then pcall(RegisterAddonMessagePrefix, PREFIX) end
for _, e in ipairs({ "CHAT_MSG_ADDON", "GROUP_ROSTER_UPDATE", "UNIT_PET", "PLAYER_ENTERING_WORLD", "CHAT_MSG_TEXT_EMOTE" }) do pcall(f.RegisterEvent, f, e) end
f:SetScript("OnEvent", function(_, e, a1, a2, a3, a4)
    local db = DB()
    if not db or (not db.enabled and Hunter()) then return end
    if e == "CHAT_MSG_ADDON" then
        if a1 ~= PREFIX then return end
        local msg, sender = Str(a2), Str(a4)
        if not msg or not sender then return end
        if IsMe(sender) then return end
        local kind, pet, fam, pers, guid = msg:match("^(%a)|([^|]+)|([^|]*)|([^|]*)|?([^|]*)$")
        if guid and guid ~= "" and guid == Str(UnitGUID("player")) then return end -- our own hello, echoed back
        -- someone without a hunter pet asking who's around: say hello
        if kind == "Q" then
            C_Timer.After(1 + math.random() * 2, function()
                if Hunter() then Hello(false) end
                CompanionHello(false)
            end)
            return
        end
        if kind == "C" then
            pcall(OnCompanionHello, sender, pet, fam, pers)
            C_Timer.After(1 + math.random() * 2, function() CompanionHello(false) end)
            return
        end
        -- your own pet under any name you might go by
        local myPet = Hunter() and Str(UnitName("pet"))
        if myPet and pet == myPet and fam == (Str(UnitCreatureFamily("pet")) or "?") then return end
        if kind == "H" then
            pcall(OnHello, sender, pet, fam, pers)
            -- say hello back, once in a while, so both sides know
            C_Timer.After(1 + math.random() * 2, function()
                if Hunter() then Hello(false) end
                CompanionHello(false)
            end)
        end
    elseif e == "CHAT_MSG_TEXT_EMOTE" then
        if not Hunter() then pcall(Petted, Str(a1)) end
    elseif e == "GROUP_ROSTER_UPDATE" then
        -- forget who left
        for key, owner in pairs(nearby) do
            if not (UnitInParty and UnitInParty(owner)) and not (UnitInRaid and UnitInRaid(owner)) then nearby[key] = nil end
        end
        C_Timer.After(3, function() Hello(false); CompanionHello(false) end)
    elseif e == "UNIT_PET" and a1 == "player" and Hunter() then
        C_Timer.After(3, function() Hello(true) end)
    elseif e == "PLAYER_ENTERING_WORLD" then
        C_Timer.After(8, function() Hello(true); CompanionHello(true) end)
    end
end)

-- every minute grouped with a Pawnder pet brings them a little closer
local acc = 0
f:SetScript("OnUpdate", function(_, elapsed)
    acc = acc + elapsed
    if acc < 60 then return end
    acc = 0
    if (Hunter() and not UnitExists("pet")) or not next(nearby) then return end
    local met = Met()
    if not met then return end
    for key, owner in pairs(nearby) do
        local m = met[key]
        if m then
            m.together = (m.together or 0) + 1
            if m.together % 15 == 0 then Gain(m, 1) end
        end
    end
end)

NS.social = {
    List = function(s)
        local list = {}
        for key, m in pairs(s and s.met or {}) do
            local mine = IsMe(m.owner) or (Hunter() and m.name == Str(UnitName("pet")) and m.family == Str(UnitCreatureFamily("pet")))
            if m.pawnder and not mine then
                list[#list + 1] = { key = key, m = m }
            elseif s.met and Hunter() then -- (non-hunters keep pets they petted, for when their owner says hello)
                s.met[key] = nil
                -- and the "met" moments it left behind
                for i = #(s.moments or {}), 1, -1 do
                    local t = s.moments[i].text or ""
                    if m.name and (t:find("'s " .. m.name, 1, true)) and (t:find("^Met ") or t:find("friends with") or t:find("buddies with")) then
                        table.remove(s.moments, i)
                    end
                end
            end
        end
        table.sort(list, function(a, b)
            if (a.m.score or 0) ~= (b.m.score or 0) then return (a.m.score or 0) > (b.m.score or 0) end
            return (a.m.last or a.m.first or 0) > (b.m.last or b.m.first or 0)
        end)
        return list
    end,
    Tier = Tier,
    -- whose list the Others' Pets tab shows: your hunter pet's, or (not a hunter) yours
    Container = function() local _, s = Met(); return s end,
}

-- Nicknames on tooltips: hover over a companion (yours, or one whose owner's Pawnder said hello with a
-- nickname) and the tooltip shows the nickname, with its own name in grey under it. The name over its
-- head is the game's own and can't be changed; nameplates are left alone too (off for companions by default).
local function NickTooltip(tt)
    if not tt or not tt.GetUnit then return end
    local _, unit = tt:GetUnit()
    if not unit or Str(UnitCreatureType(unit)) ~= "Non-combat Pet" then return end
    local name = Str(UnitName(unit))
    if not name then return end
    local ttName = tt.GetName and tt:GetName()
    if not ttName then return end
    -- whose is it? ("<Cletus's Companion>")
    local owner
    for i = 2, math.min(tt:NumLines() or 0, 6) do
        local fs = _G[ttName .. "TextLeft" .. i]
        local t = fs and Str(fs:GetText())
        local who = t and t:match("^<?(.-)'s Companion>?$")
        if who then owner = who break end
    end
    if not owner then return end
    local nick
    local me, C = Str(UnitName("player")), NS.companions
    if me and owner:find(me, 1, true) then
        nick = C and C.Nick and C.Nick(name)
    else
        local met = Met()
        for _, m in pairs(met or {}) do
            if m.companion and m.nick and m.name == name and m.owner and owner:find(m.owner, 1, true) then nick = m.nick break end
        end
    end
    if not nick or nick == name then return end
    local first = _G[ttName .. "TextLeft1"]
    if first then first:SetText(nick) end
    tt:AddLine(name, 0.62, 0.62, 0.62)
    tt:Show() -- (to fit the new line)
end
if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType and Enum.TooltipDataType.Unit then
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Unit, function(tt) pcall(NickTooltip, tt) end)
elseif GameTooltip and GameTooltip.HookScript then
    GameTooltip:HookScript("OnTooltipSetUnit", function(tt) pcall(NickTooltip, tt) end)
end
