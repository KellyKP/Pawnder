-- Pawnder's frames in the game's Edit Mode, through LibEditMode (Libs/LibEditMode, by p3lim).
-- The library draws the outlines, drags and snaps the frames, and shows their settings, the way
-- the game's own frames work. This file remembers where each frame goes: one place per Edit Mode
-- layout, so switching layouts moves Pawnder's frames too.
--   NS.edit.Add(key, frame, { name, default, get, load, moved, settings, buttons })
--       default   where "Reset position" puts it: { point, x, y }
--       get()     its saved place; load(place) puts it there; moved(point, x, y) after a drag
--   NS.edit.Save(key, place)   remember a place for the current layout
--   NS.edit.On(event, fn)      "enter" and "exit"
--   NS.edit.Active()           are we in Edit Mode?
local _, NS = ...
local lib = NS.LibEditMode
if lib and not lib.AddFrame then lib = nil end
local items = {}
NS.edit = { lib = lib }
local edit = NS.edit
local function DB() return NS.api and NS.api.db() end

local function Places(layout)
    local db = DB()
    if not db or not layout then return nil end
    db.layouts = db.layouts or {}
    db.layouts[layout] = db.layouts[layout] or {}
    return db.layouts[layout]
end
edit.Save = function(key, place)
    local at = lib and Places(lib:GetActiveLayoutName())
    if at then at[key] = place end
end
edit.Active = function() return lib ~= nil and lib:IsInEditMode() end
edit.On = function(event, fn) if lib then lib:RegisterCallback(event, fn) end end
-- let go of whatever's selected (the library's own signal for it)
edit.Deselect = function()
    if lib and EventRegistry and EventRegistry.TriggerEvent then EventRegistry:TriggerEvent("EditModeExternal.hideDialog") end
end

-- this layout's place for a frame; a layout it hasn't seen keeps the frame where it is
local function Follow(key, layout)
    local at, item = Places(layout), items[key]
    if not at or not item then return end
    if at[key] then item.load(at[key]) else at[key] = item.get() end
end
edit.Add = function(key, frame, item)
    if not lib or items[key] then return end
    items[key] = item
    lib:AddFrame(frame, function(_, _, point, x, y) item.moved(point, x, y) end, item.default, item.name)
    if item.settings then lib:AddFrameSettings(frame, item.settings) end
    if item.buttons then lib:AddFrameSettingsButtons(frame, item.buttons) end
    Follow(key, lib:GetActiveLayoutName())
end
if lib then
    lib:RegisterCallback("layout", function(layout) for key in pairs(items) do Follow(key, layout) end end)
    -- copied, renamed and deleted layouts take their places along
    lib:RegisterCallback("create", function(new, _, from)
        local db = DB()
        if db and db.layouts and from and db.layouts[from] then db.layouts[new] = CopyTable(db.layouts[from]) end
    end)
    lib:RegisterCallback("rename", function(old, new)
        local db = DB()
        if db and db.layouts then db.layouts[new], db.layouts[old] = db.layouts[old], nil end
    end)
    lib:RegisterCallback("delete", function(name)
        local db = DB()
        if db and db.layouts then db.layouts[name] = nil end
    end)
end

-- settings, in the library's words
local T = lib and lib.SettingType or {}
edit.Percent = function(name, get, set)
    return { kind = T.Slider, name = name, default = 100, minValue = 50, maxValue = 200, valueStep = 5,
             formatter = function(v) return math.floor(v + 0.5) .. "%" end,
             get = function() return math.floor((get() or 1) * 100 + 0.5) end,
             set = function(_, v) set(math.floor(v + 0.5) / 100) end }
end
edit.Check = function(name, desc, default, get, set)
    return { kind = T.Checkbox, name = name, desc = desc, default = default,
             get = function() return get() and true or false end, set = function(_, v) set(v and true or false) end }
end
-- a few named choices, stepped through with the slider's arrows. Not a dropdown: with Forever's
-- controller UI on, a game menu opened by an addon taints the controller code, and the game then
-- blames the addon ("Pawnder has been blocked from an action..."). So no game menus anywhere.
-- options: { { text, value }, ... }; keep the texts short, there's little room beside the slider
edit.Steps = function(name, desc, default, options, get, set)
    local At
    At = function(value)
        for i, o in ipairs(options) do if o[2] == value then return i end end
        return value ~= default and At(default) or 1
    end
    return { kind = T.Slider, name = name, desc = desc, default = At(default), minValue = 1, maxValue = #options, valueStep = 1,
             formatter = function(i) local o = options[math.floor(i + 0.5)]; return o and o[1] or "" end,
             get = function() return At(get()) end,
             set = function(_, i) local o = options[math.floor(i + 0.5)]; if o and o[2] ~= get() then set(o[2]) end end }
end
-- which layer a frame sits on: the same choice for each of Pawnder's frames
local LAYERS = { { "Bottom", "BACKGROUND" }, { "Low", "LOW" }, { "Medium", "MEDIUM" }, { "High", "HIGH" }, { "Top", "DIALOG" } }
edit.IsLayer = function(v)
    for _, o in ipairs(LAYERS) do if o[2] == v then return true end end
    return false
end
edit.Layer = function(default, get, set)
    return edit.Steps("Layer", "What it sits in front of. Lower layers go behind the game's windows and other frames.", default, LAYERS, get, set)
end
