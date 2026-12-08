-- Offline tests for the jimmied-sao Paladin module (Lua 5.1, no game client). Run from repo root: lua5.1 tests/test_paladin.lua
-- Loads the real project constants, class files, defaults and DB code against stubbed WoW APIs. See DETAILS.md.

local failures, passes = 0, 0
local function check(cond, msg)
    if cond then
        passes = passes + 1
    else
        failures = failures + 1
        print("FAIL: " .. msg)
    end
end

-- ---------- minimal WoW API stubs ----------
local function band(a, b) -- Lua 5.1 has no bit library
    local r, bitv = 0, 1
    while a > 0 and b > 0 do
        if a % 2 == 1 and b % 2 == 1 then r = r + bitv end
        a, b, bitv = math.floor(a / 2), math.floor(b / 2), bitv * 2
    end
    return r
end
bit = { band = band }
WOW_PROJECT_ID, WOW_PROJECT_CLASSIC, WOW_PROJECT_MAINLINE = 18, 2, 1
function GetBuildInfo() return "1.60.1", "70000", "Dec 1 2026", 16001 end
function strsplit(sep, s)
    local out = {}
    for piece in string.gmatch(s, "([^" .. sep .. "]+)") do out[#out + 1] = piece end
    return unpack(out)
end
function CopyTable(t)
    local c = {}
    for k, v in pairs(t) do c[k] = type(v) == "table" and CopyTable(v) or v end
    return c
end
local frameStub = setmetatable({}, { __index = function() return function() end end })
function CreateFrame() return frameStub end
tinsert = table.insert

local now = 100
function GetTime() return now end
local timers = {}
C_Timer = { After = function(delay, fn) timers[#timers + 1] = { delay = delay, fn = fn } end }

local playerAuras, knownSpells, cooldowns, inCombat = {}, {}, {}, false
function IsPlayerSpell(id) return knownSpells[id] == true end
function UnitAffectingCombat() return inCombat end
C_Spell = {
    GetSpellCooldown = function(id)
        local cd = cooldowns[id]
        if not cd then return { startTime = 0, duration = 0, isEnabled = true } end
        return { startTime = cd[1], duration = cd[2], isEnabled = true }
    end,
}

-- ---------- SAO namespace: real constants + recorded effects ----------
local SAO = {}
local function load(path)
    local chunk = assert(loadfile(path))
    chunk("SpellActivationOverlay", SAO)
end

load("components/project.lua")
check(SAO.IsForever(), "project.lua should detect Forever with WOW_PROJECT_ID 18")

local effects = {}
function SAO:CreateEffect(name, project, spellID, class, props)
    if self.IsProject(project) then
        effects[name] = { name = name, spellID = spellID, class = class, props = props }
    end
end
function SAO:HashNameFromStacks(n) return "aura_stacks=" .. tostring(n) end
function SAO:HasPlayerAuraBySpellID(id) return playerAuras[id] == true end
local overlayOptions = {}
function SAO:GetOverlayOptions(id) return overlayOptions[id] end
function SAO:CreateStringVariants(optionType, id, index, values)
    return { variantType = "string", optionType = optionType, id = id, index = index, values = values }
end
function SAO:IsSpellLearned(id) return knownSpells[id] == true end
local noop = function() end
SAO.VariableHelpers = { custom = setmetatable({}, { __index = function() return function() return {} end end }) }
setmetatable(SAO, { __index = function(_, key)
    if type(key) == "string" and key:match("^[A-Z]") then return noop end -- e.g. SAO:CreateInsightEffect
end })

-- ---------- class files ----------
local classFiles = {}
for line in io.lines("SpellActivationOverlay.toc") do
    local f = line:match("^classes\\(.+)%.lua")
    if f then classFiles[#classFiles + 1] = f end
end
check(#classFiles == 2 and classFiles[1] == "common" and classFiles[2] == "paladin",
    "TOC should load only classes\\common.lua and classes\\paladin.lua, got: " .. table.concat(classFiles, ", "))

load("classes/common.lua")
load("classes/paladin.lua")
local classNames = {}
for k in pairs(SAO.Class) do if k ~= "__SHARED" then classNames[#classNames + 1] = k end end
check(#classNames == 1 and classNames[1] == "PALADIN", "only PALADIN should be registered, got: " .. table.concat(classNames, ", "))

SAO.Class.PALADIN.Register(SAO)

-- ---------- sound dropdown helper ----------
local function checkSoundOption(label, overlay, spellID, index)
    local opt = overlay.option
    check(type(opt) == "table" and type(opt.variants) == "table", label .. ": option should have a sound dropdown")
    if type(opt) == "table" and type(opt.variants) == "table" then
        local v = opt.variants
        check(v.id == spellID and v.index == index and v.values[1].value == "sound" and v.values[2].value == "silent",
            label .. ": dropdown should offer sound/silent on option [" .. index .. "] of " .. spellID)
    end
    check(type(overlay.sound) == "function", label .. ": overlay sound should follow the option")
    if type(overlay.sound) == "function" then
        overlayOptions = { [spellID] = { [index] = "sound" } }
        check(overlay.sound() == true, label .. ": 'sound' -> plays")
        overlayOptions = { [spellID] = { [index] = "silent" } }
        check(overlay.sound() == false, label .. ": 'silent' -> no sound")
        overlayOptions = {}
    end
end

-- ---------- Unsealed Wrath ----------
local function checkEchoEffect(name, spellID, wantRed)
    local e = effects[name]
    check(e ~= nil, name .. " effect should exist on Forever")
    if not e then return end
    check(e.spellID == spellID, name .. " should be keyed on spell " .. spellID)
    check(e.props.talent == 1310735, name .. " should require the Unsealed Wrath talent")
    local byStacks, options = {}, {}
    for _, o in ipairs(e.props.overlays or {}) do
        byStacks[o.stacks] = byStacks[o.stacks] or {}
        byStacks[o.stacks][o.position] = o
        if o.option ~= false then options[o.stacks] = (options[o.stacks] or 0) + 1 end
        check(o.pulse == false, name .. ": no overlay may pulse (stacks " .. o.stacks .. ", " .. o.position .. ")")
        local c = o.color or {}
        if wantRed then
            check(c[1] == 255 and c[2] < 100 and c[3] < 100, name .. ": should be red")
        else
            check(c[1] > 200 and c[2] > 180 and c[3] < 120, name .. ": should be yellow")
        end
    end
    for n = 1, 3 do
        local top = byStacks[n] and byStacks[n]["Top"]
        check(top ~= nil, name .. ": top bar at " .. n .. " echo(es)")
        check(top and top.sound == false, name .. ": top bar never plays a sound (" .. n .. ")")
        check(options[n] == 1, name .. ": exactly one option for stage " .. n)
    end
    check(not (byStacks[1] or {})["Left + Right (Flipped)"] and not (byStacks[2] or {})["Left + Right (Flipped)"], name .. ": no sides below 3 echoes")
    local sides = byStacks[3] and byStacks[3]["Left + Right (Flipped)"]
    check(sides ~= nil, name .. ": sides at 3 echoes")
    if sides then
        check(sides.soundKit ~= nil, name .. ": sides use the short soundkit, not the Spell Alert sound")
        check(type(sides.sound) == "function", name .. ": sides sound follows the stage-3 option")
        overlayOptions = { [spellID] = { [3] = "sound" } }
        check(sides.sound() == true, name .. ": stage 3 'sound' -> plays")
        overlayOptions = { [spellID] = { [3] = "silent" } }
        check(sides.sound() == false, name .. ": stage 3 'silent' -> quiet")
        overlayOptions = {}
    end
    if byStacks[3] and byStacks[3]["Top"] then
        local opt = byStacks[3]["Top"].option
        check(type(opt) == "table" and type(opt.variants) == "table" and opt.variants.index == 3, name .. ": stage 3 option has the sound dropdown")
    end
end
checkEchoEffect("unsealed_wrath_command", 1311703, true)
checkEchoEffect("unsealed_wrath", 1311701, false)
check(#(effects["unsealed_wrath"] and effects["unsealed_wrath"].props.aka or {}) == 4, "other echoes should list the 4 remaining echo buffs as aka")

-- ---------- Hammer of Wrath ----------
local how = effects["how"]
check(how ~= nil and how.class == "counter" and how.spellID == 24275, "Hammer of Wrath counter effect should exist")
if how then
    local o = how.props and how.props.overlay
    check(o ~= nil, "Hammer of Wrath should have an overlay on Forever")
    if o then
        check(o.position == "Top" and o.pulse == false, "Hammer of Wrath: steady top overlay")
        check(o.color[1] == 255 and o.color[2] == 255 and o.color[3] == 255, "Hammer of Wrath: white")
        check((o.outer or 0) > 0, "Hammer of Wrath: above the Unsealed Wrath top bar")
        checkSoundOption("Hammer of Wrath", o, 24275, 0)
    end
end

-- ---------- Righteous Fury missing ----------
local rf = effects["righteous_fury_missing"]
check(rf ~= nil, "righteous_fury_missing effect should exist on Forever")
if rf then
    check(rf.class == "custom" and rf.spellID == 25780, "righteous_fury_missing should be a custom effect on spell 25780")
    check(rf.props.talent == 1328544, "righteous_fury_missing should require the Shieldsworn talent (1328544)")
    local isActivated = rf.props.custom.isActivated
    playerAuras = { [25780] = true }
    check(isActivated({}, {}) == false, "RF present -> no warning")
    playerAuras = {}
    check(isActivated({}, {}) == true, "RF missing -> warning")
    local o = rf.props.overlays[1]
    check(o.color[1] == 255 and o.color[2] < 64 and o.color[3] < 64 and o.pulse == true, "RF warning should be a pulsing red")
    checkSoundOption("Righteous Fury", o, 25780, 0)
    check(type(rf.props.overlays[2].sound) == "function" and rf.props.overlays[2].option == false, "RF top/bottom follows the same sound option")
end

-- ---------- Holy Shield missing ----------
local hs = effects["holy_shield_missing"]
check(hs ~= nil, "holy_shield_missing effect should exist on Forever")
if hs then
    check(hs.class == "custom" and hs.props.talent == 1328544, "holy_shield_missing should be custom and require Shieldsworn")
    check((hs.props.overlay.outer or 0) > 0 and (hs.props.overlay.scale or 1) > 1, "Holy Shield arc should be larger and outside the normal alerts")
    checkSoundOption("Holy Shield", hs.props.overlay, 20925, 0)
    local c = hs.props.overlay.color
    check(c[3] > c[1] and c[3] > 200, "Holy Shield warning should be blue-ish")
    local isActivated = hs.props.custom.isActivated
    local bucket = { custom = hs.props.custom, setCustom = function(self, v) self.lastCustom = v end }

    knownSpells = { [20925] = true, [20927] = true }
    playerAuras, cooldowns = {}, {}
    check(isActivated(bucket, { inCombat = false }) == false, "out of combat -> no warning")
    check(isActivated(bucket, { inCombat = true }) == true, "in combat, no buff, off cooldown -> warning")
    playerAuras = { [20927] = true }
    check(isActivated(bucket, { inCombat = true }) == false, "Holy Shield buff present -> no warning")
    playerAuras = {}
    knownSpells = {}
    check(isActivated(bucket, { inCombat = true }) == false, "Holy Shield not learned -> no warning")

    knownSpells = { [20925] = true, [20927] = true }
    cooldowns = { [20927] = { now - 1, 1.5 } }
    check(isActivated(bucket, { inCombat = true }) == true, "only the global cooldown -> warning")

    timers = {}
    cooldowns = { [20927] = { now - 4, 10 } }
    local state = { inCombat = true }
    check(isActivated(bucket, state) == false, "on cooldown -> no warning yet")
    check(#timers == 1 and math.abs(timers[1].delay - 6.05) < 0.001, "a re-check should be scheduled when the cooldown ends")
    cooldowns = {}
    if timers[1] then timers[1].fn() end
    check(bucket.lastCustom == true, "timer re-check should raise the warning once the cooldown is over")

    inCombat = true
    check(isActivated(bucket, {}) == true, "combat state falls back to UnitAffectingCombat")
    inCombat = false
end

-- ---------- option defaults ----------
load("options/defaults.lua")
local defClasses = {}
for k in pairs(SAO.defaults.classes) do defClasses[#defClasses + 1] = k end
check(#defClasses == 1 and defClasses[1] == "PALADIN", "defaults should only hold PALADIN, got: " .. table.concat(defClasses, ", "))
local alert = SAO.defaults.classes.PALADIN.alert
for _, id in ipairs({ 1311703, 1311701 }) do
    check(alert[id] and alert[id][1] == true and alert[id][2] == true and alert[id][3] == "sound" and alert[id][0] == nil,
        "echo " .. id .. " defaults: stages 1 and 2 on, stage 3 with sound")
end
check(alert[24275] and alert[24275][0] == "silent", "Hammer of Wrath default: on, silent")
check(alert[25780] and alert[25780][0] == "sound", "Righteous Fury warning on with sound by default")
check(alert[20925] and alert[20925][0] == "sound", "Holy Shield warning on with sound by default")

-- ---------- saved-variable migration of the old Unsealed Wrath [3] option ----------
SAO.RegisterEventHandler = noop
SAO.migratedOptions = noop
load("options/db.lua")
SpellActivationOverlayDB = {
    version = 30103, -- upstream 3.1.3
    alert = { enabled = true, opacity = 1, offset = 0, scale = 1, countdown = { visual = 1, text = 0 }, sound = 1 },
    glow = { enabled = true },
    classes = { PALADIN = { alert = { [1311703] = { [3] = true } }, glow = {} } },
    questions = {},
}
SAO.CurrentClass, SAO.SharedClass = false, false -- not nil: the stub metatable would answer for nil keys
SAO:LoadDB()
local migrated = SpellActivationOverlayDB.classes.PALADIN.alert[1311703]
check(migrated[3] == "sound", "an enabled upstream [3] option should become \"sound\"")
check(migrated[1] == true and migrated[2] == true, "stages 1 and 2 come from defaults")

print(string.format("%d passed, %d failed", passes, failures))
os.exit(failures == 0 and 0 or 1)
