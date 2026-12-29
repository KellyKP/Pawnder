-- Pawnder: your hawks, beside the pet frame. Summon Hawk (Beast Mastery) sends up to two hawks
-- at a time, 18 seconds each. Each gets a small round picture with its time running out on it;
-- in a fight, a hawk you could still send shows as a faint, empty place.
-- The game tracks hawks the way it tracks totems, and in combat it keeps the details to itself:
-- an addon may hand a hawk's picture and timer to a texture and a cooldown, but not read them.
-- So nothing here looks inside them. Whether there's a timer at all is all it needs to know.
local _, NS = ...
local A = NS.api
local pf = _G.PawnderPetFrame
if not A or not pf or not GetTotemInfo then return end
if select(2, UnitClass("player")) ~= "HUNTER" then return end
local IsSecret = A.IsSecret
local SUMMON_HAWK, MAX_HAWKS, SIZE = 1293241, 2, 22
local CIRCLE = "Interface\\CharacterFrame\\TempPortraitAlphaMask"

local places = {}
for i = 1, MAX_HAWKS do
    local f = CreateFrame("Frame", nil, pf)
    f:SetSize(SIZE, SIZE)
    f:SetPoint("LEFT", pf, "RIGHT", 3, (i == 1 and 1 or -1) * (SIZE / 2 + 1))
    f:EnableMouse(false)
    local function Round(layer, inset)
        local t = f:CreateTexture(nil, layer)
        t:SetPoint("TOPLEFT", inset, -inset); t:SetPoint("BOTTOMRIGHT", -inset, inset)
        local m = f:CreateMaskTexture()
        m:SetTexture(CIRCLE, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        m:SetAllPoints(t); t:AddMaskTexture(m)
        return t
    end
    f.edge = Round("BACKGROUND", 0)
    f.icon = Round("ARTWORK", 1.5)
    f.cd = CreateFrame("Cooldown", nil, f, "CooldownFrameTemplate")
    f.cd:SetPoint("TOPLEFT", 1.5, -1.5); f.cd:SetPoint("BOTTOMRIGHT", -1.5, 1.5)
    f.cd:SetSwipeTexture(CIRCLE); f.cd:SetSwipeColor(0, 0, 0, 0.7)
    f.cd:SetReverse(true); f.cd:SetDrawEdge(false); f.cd:SetDrawBling(false)
    f.cd:EnableMouse(false)
    f:Hide()
    places[i] = f
end

local function Known()
    if IsPlayerSpell and IsPlayerSpell(SUMMON_HAWK) then return true end
    -- (a higher rank: the game only finds a spell by name if you have it)
    local name = C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(SUMMON_HAWK)
    return name ~= nil and C_Spell.GetSpellInfo ~= nil and C_Spell.GetSpellInfo(name) ~= nil
end

-- the timer of whatever's in a slot; nil when it's empty
local function Timer(slot)
    if GetTotemDuration then
        local d = GetTotemDuration(slot)
        if not d then return nil end
        -- (out of combat an empty slot can still answer, with no time on it)
        local _, _, _, secs = GetTotemInfo(slot)
        if not IsSecret(secs) and (secs or 0) <= 0 then return nil end
        return d
    end
    local _, _, start, secs = GetTotemInfo(slot)
    if IsSecret(secs) or IsSecret(start) or (secs or 0) <= 0 then return nil end
    return start, secs
end

local function Update()
    local db = A.db()
    if not db then return end
    local n = 0
    local editing = NS.edit and NS.edit.Active()
    if db.hawks ~= false then
        for slot = 1, (GetNumTotemSlots and GetNumTotemSlots()) or MAX_TOTEMS or 4 do
            local timer, secs = Timer(slot)
            if timer and n < MAX_HAWKS then
                n = n + 1
                local f = places[n]
                local _, _, _, _, icon = GetTotemInfo(slot)
                f.icon:SetTexture(icon); f.icon:SetDesaturated(false); f.icon:SetAlpha(1)
                f.edge:SetColorTexture(1, 0.82, 0.3, 1)
                if secs then f.cd:SetCooldown(timer, secs) else f.cd:SetCooldownFromDurationObject(timer) end
                f.cd:Show(); f:Show()
            end
        end
    end
    -- empty places: in a fight (hawks you could send), and in Edit Mode so you can see where they go
    local empty = db.hawks ~= false and (editing or (InCombatLockdown() or UnitAffectingCombat("player")) and Known())
    for i = n + 1, MAX_HAWKS do
        local f = places[i]
        f.cd:Clear(); f.cd:Hide()
        if empty then
            f.icon:SetTexture(C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(SUMMON_HAWK) or 134400)
            f.icon:SetDesaturated(true); f.icon:SetAlpha(0.45)
            f.edge:SetColorTexture(0.1, 0.08, 0.12, 0.6)
        end
        f:SetShown(empty and true or false)
    end
end
NS.hawks = { Update = Update, places = places }

local ev = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_TOTEM_UPDATE", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "PLAYER_ENTERING_WORLD" }) do
    pcall(ev.RegisterEvent, ev, e)
end
ev:SetScript("OnEvent", function() Update(); C_Timer.After(0.2, Update) end)
for _, f in ipairs(places) do f.cd:SetScript("OnCooldownDone", function() C_Timer.After(0.1, Update) end) end
if NS.edit then NS.edit.On("enter", Update); NS.edit.On("exit", Update) end
