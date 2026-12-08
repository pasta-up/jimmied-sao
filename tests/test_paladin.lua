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
local usableSpells, talentGroup = {}, 1
local target = { exists = false, dead = false, hostile = true, health = 100, maxHealth = 100 }
function UnitExists(unit) return unit == "target" and target.exists end
function UnitIsDead() return target.dead end
function UnitCanAttack() return target.hostile end
function UnitHealth() return target.health end
function UnitHealthMax() return target.maxHealth end
function GetActiveTalentGroup() return talentGroup end
C_Spell = {
    IsSpellUsable = function(id) return usableSpells[id] == true end,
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

-- ---------- options needed by the class file (HUD, spec roles) ----------
SAO.OptionIndexAliases = {}
load("options/defaults.lua")
load("options/db.lua")
load("options/specroles.lua")
load("SpellActivationOverlay.lua")

-- ---------- class files ----------
local classFiles = {}
for line in io.lines("jimmysao.toc") do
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

local function setRoles(ret1, ret2, prot1, prot2)
    SpellActivationOverlayDB = { specRoles = { retribution = { ret1, ret2 }, protection = { prot1, prot2 } } }
end

-- ---------- HUD rings ----------
local R = SAO.Rings
check(R and R.inner and R.outer, "SAO.Rings should define inner and outer")
if R and R.inner and R.outer then
    check(R.inner.thickness > R.outer.thickness, "inner ring is thicker than the outer ring")
    check(R.inner.alpha > R.outer.alpha and R.outer.alpha < 1, "outer ring is more translucent")
    for _, gap in ipairs({ SAO.HUD.gap.min, SAO.HUD.gap.default, SAO.HUD.gap.max }) do
        local innerThick, _, innerOut = SAO.RingPlacement("inner", 204.8, 102.4, gap)
        local _, _, outerOut = SAO.RingPlacement("outer", 204.8, 102.4, gap)
        check(innerOut == 0, "inner ring sits on the frame edge")
        check(outerOut >= innerThick + gap and outerOut > innerThick, "outer ring starts outside the inner ring (gap " .. gap .. ")")
    end
end
check(SAO.HUD.gap.min > 0, "minimum ring gap keeps the rings apart")
check(SAO.HUD.distance.default < 0 and SAO.HUD.distance.max >= 400, "distance: close by default, can go far")

-- ---------- sound dropdown helper ----------
local function checkSoundOption(label, overlay, spellID, index, wantLabel)
    local opt = overlay.option
    check(type(opt) == "table" and type(opt.variants) == "table", label .. ": option should have a sound dropdown")
    if type(opt) == "table" and type(opt.variants) == "table" then
        local v = opt.variants
        check(v.id == spellID and v.index == index and v.values[1].value == "sound" and v.values[2].value == "silent",
            label .. ": dropdown should offer sound/silent on option [" .. index .. "] of " .. spellID)
        if wantLabel then check(opt.label == wantLabel, label .. ": menu label should be '" .. wantLabel .. "', got " .. tostring(opt.label)) end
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
local function checkEchoEffect(name, spellID, label, wantRed)
    local e = effects[name]
    check(e ~= nil, name .. " effect should exist on Forever")
    if not e then return end
    check(e.spellID == spellID and e.class == "aura", name .. " should be an aura effect on " .. spellID)
    check(e.props.talent == 1310735, name .. " should require the Unsealed Wrath talent")
    local byStacks, options = {}, {}
    for _, o in ipairs(e.props.overlays or {}) do
        byStacks[o.stacks] = byStacks[o.stacks] or {}
        byStacks[o.stacks][o.position] = o
        check(o.ring == "inner", name .. ": inner ring (" .. o.stacks .. ", " .. o.position .. ")")
        if o.option ~= false then options[#options + 1] = o end
        local c = o.color or {}
        if wantRed then
            check(c[1] == 255 and c[2] < 100 and c[3] < 100, name .. ": should be red")
        else
            check(c[1] > 230 and c[2] > 220 and c[3] > 120 and c[3] < 200, name .. ": should be pale yellow")
        end
    end
    for n = 1, 3 do
        local top = byStacks[n] and byStacks[n]["Top"]
        check(top ~= nil and top.pulse == false, name .. ": steady top bar at " .. n .. " echo(es)")
    end
    check(not (byStacks[1] or {})["Left + Right (Flipped)"] and not (byStacks[2] or {})["Left + Right (Flipped)"], name .. ": warmup has no sides")
    local sides = byStacks[3] and byStacks[3]["Left + Right (Flipped)"]
    check(sides ~= nil and sides.pulse == true, name .. ": max stage adds flashing sides")
    check(#options == 2, name .. ": exactly two options (warmup, max), got " .. #options)
    check(byStacks[1] and byStacks[1]["Top"] and type(byStacks[1]["Top"].option) == "table", name .. ": warmup option on the 1-echo top bar")
    if byStacks[1] and byStacks[1]["Top"] then checkSoundOption(name .. " warmup", byStacks[1]["Top"], spellID, 1, label .. ": warmup") end
    if byStacks[3] and byStacks[3]["Top"] and type(byStacks[3]["Top"].option) == "table" then
        local opt = byStacks[3]["Top"].option
        check(opt.label == label .. ": max" and opt.variants.index == 3, name .. ": max option label and sound dropdown")
    end
    if sides then
        check(sides.soundKit ~= nil, name .. ": short soundkit")
        overlayOptions = { [spellID] = { [3] = "sound" } }
        check(sides.sound() == true, name .. ": max 'sound' -> plays")
        overlayOptions = { [spellID] = { [3] = "silent" } }
        check(sides.sound() == false, name .. ": max 'silent' -> quiet")
        overlayOptions = {}
    end
    check(byStacks[2] and byStacks[2]["Top"] and byStacks[2]["Top"].sound == false, name .. ": no extra sound going from 1 to 2 echoes")
    check(byStacks[3] and byStacks[3]["Top"] and byStacks[3]["Top"].sound == false, name .. ": max sound comes from the sides only")
    check(SAO.OptionIndexAliases[spellID] and SAO.OptionIndexAliases[spellID][2] == 1, name .. ": 2 echoes use the warmup option")
    check(SAO.SpecRoleBySpell[spellID] == "retribution", name .. ": Retribution specs only")
end
checkEchoEffect("unsealed_wrath_command", 1311703, "Unsealed Wrath (Command)", true)
checkEchoEffect("unsealed_wrath", 1311701, "Unsealed Wrath (Other)", false)
local akas = effects["unsealed_wrath"] and effects["unsealed_wrath"].props.aka or {}
check(#akas == 4, "other echoes should list the 4 remaining echo buffs as aka")
for _, id in ipairs(akas) do
    check(SAO.SpecRoleBySpell[id] == "retribution" and SAO.OptionIndexAliases[id] and SAO.OptionIndexAliases[id][2] == 1, "aka " .. id .. " shares role and warmup alias")
end

-- ---------- spec roles ----------
setRoles(true, false, false, true)
talentGroup = 1
check(SAO:IsSpecRoleActive("retribution") and not SAO:IsSpecRoleActive("protection"), "primary = Retribution only")
check(SAO:SpecRoleAllowsSpell(1311703) and SAO:SpecRoleAllowsSpell(12345), "Retribution spec allows echoes; unlisted spells always allowed")
talentGroup = 2
check(not SAO:IsSpecRoleActive("retribution") and SAO:IsSpecRoleActive("protection"), "secondary = Protection only")
check(not SAO:SpecRoleAllowsSpell(1311703), "Protection-only spec blocks Unsealed Wrath")
setRoles(true, true, true, true)
check(SAO:IsSpecRoleActive("retribution") and SAO:IsSpecRoleActive("protection"), "roles are not exclusive")
SpellActivationOverlayDB = nil
talentGroup = 1
check(SAO:IsSpecRoleActive("retribution") and not SAO:IsSpecRoleActive("protection"), "default: primary is Retribution")
talentGroup = 2
check(SAO:IsSpecRoleActive("protection") and not SAO:IsSpecRoleActive("retribution"), "default: secondary is Protection")
talentGroup = 1

-- ---------- Hammer of Wrath ready ----------
local how = effects["how"]
check(how ~= nil and how.class == "custom" and how.spellID == 24275, "Hammer of Wrath should be a custom effect on Forever")
if how then
    local o = how.props.overlay
    check(o and o.position == "Top" and o.ring == "outer" and o.pulse == false, "Hammer of Wrath: outer ring, top only, steady")
    check(o and o.color[1] == 255 and o.color[2] == 255 and o.color[3] == 255, "Hammer of Wrath: white")
    if o then checkSoundOption("Hammer of Wrath", o, 24275, 0, "Hammer of Wrath ready") end
    check(how.props.button == 24275, "Hammer of Wrath button still glows")
    local ready = how.props.custom.isActivated
    local bucket = { custom = how.props.custom, setCustom = function(self, v) self.lastCustom = v end }
    knownSpells = { [24275] = true, [24274] = true }
    usableSpells = { [24274] = true }
    target = { exists = true, dead = false, hostile = true, health = 15, maxHealth = 100 }
    cooldowns = {}
    check(ready(bucket, { inCombat = true }) == true, "in combat, target at 15%, usable, off cooldown -> ready")
    check(ready(bucket, { inCombat = false }) == false, "out of combat -> not ready")
    target.health = 20
    check(ready(bucket, { inCombat = true }) == true, "exactly 20% counts")
    target.health = 21
    check(ready(bucket, { inCombat = true }) == false, "target above 20% -> not ready")
    target.health = 10
    target.exists = false
    check(ready(bucket, { inCombat = true }) == false, "no target -> not ready")
    target.exists = true
    target.hostile = false
    check(ready(bucket, { inCombat = true }) == false, "friendly target -> not ready")
    target.hostile = true
    usableSpells = {}
    check(ready(bucket, { inCombat = true }) == false, "not usable -> not ready")
    usableSpells = { [24274] = true }
    cooldowns = { [24274] = { now - 1, 1.5 } }
    check(ready(bucket, { inCombat = true }) == true, "only the global cooldown -> ready")
    timers = {}
    cooldowns = { [24274] = { now - 2, 6 } }
    local state = { inCombat = true }
    check(ready(bucket, state) == false, "on cooldown -> not ready yet")
    check(#timers == 1 and math.abs(timers[1].delay - 4.05) < 0.001, "re-check scheduled when the cooldown ends")
    cooldowns = {}
    if timers[1] then timers[1].fn() end
    check(bucket.lastCustom == true, "timer re-check raises the alert once ready")
    knownSpells, usableSpells, cooldowns = {}, {}, {}
end

-- ---------- Righteous Fury missing ----------
local rf = effects["righteous_fury_missing"]
check(rf ~= nil and rf.class == "custom" and rf.spellID == 25780, "righteous_fury_missing should be a custom effect on 25780")
if rf then
    check(rf.props.talent == nil, "RF no longer depends on the Shieldsworn talent")
    local o = rf.props.overlay
    check(o and o.ring == "outer" and o.position == "Left + Right (Flipped)", "RF: outer ring, sides only")
    check(o and o.color[3] > 200 and o.color[3] > o.color[1], "RF: blue")
    if o then checkSoundOption("Righteous Fury", o, 25780, 0, "Righteous Fury missing") end
    local missing = rf.props.custom.isActivated
    setRoles(false, false, true, false)
    playerAuras = {}
    check(missing({}, { inCombat = true }) == true, "Protection, in combat, no RF -> warning")
    check(missing({}, { inCombat = false }) == false, "out of combat -> no warning")
    playerAuras = { [25780] = true }
    check(missing({}, { inCombat = true }) == false, "RF present -> no warning")
    playerAuras = {}
    setRoles(true, false, false, false)
    check(missing({}, { inCombat = true }) == false, "spec not marked Protection -> no warning")
    inCombat = true
    setRoles(false, false, true, false)
    check(missing({}, {}) == true, "combat state falls back to UnitAffectingCombat")
    inCombat = false
end

-- ---------- Holy Shield missing ----------
local hs = effects["holy_shield_missing"]
check(hs ~= nil and hs.class == "custom", "holy_shield_missing should be a custom effect")
if hs then
    local o = hs.props.overlay
    check(o and o.ring == "outer" and o.position ~= "Left + Right (Flipped)", "Holy Shield: outer ring, not on the RF sides")
    if o then checkSoundOption("Holy Shield", o, 20925, 0, "Holy Shield missing") end
    local isActivated = hs.props.custom.isActivated
    local bucket = { custom = hs.props.custom, setCustom = function(self, v) self.lastCustom = v end }
    setRoles(false, false, true, false)
    knownSpells = { [20925] = true, [20927] = true }
    playerAuras, cooldowns = {}, {}
    check(isActivated(bucket, { inCombat = false }) == false, "out of combat -> no warning")
    check(isActivated(bucket, { inCombat = true }) == true, "in combat, no buff, off cooldown -> warning")
    playerAuras = { [20927] = true }
    check(isActivated(bucket, { inCombat = true }) == false, "Holy Shield buff present -> no warning")
    playerAuras = {}
    setRoles(true, false, false, false)
    check(isActivated(bucket, { inCombat = true }) == false, "spec not marked Protection -> no warning")
    setRoles(false, false, true, false)
    timers = {}
    cooldowns = { [20927] = { now - 4, 10 } }
    local state = { inCombat = true }
    check(isActivated(bucket, state) == false, "on cooldown -> no warning yet")
    check(#timers == 1 and math.abs(timers[1].delay - 6.05) < 0.001, "a re-check should be scheduled when the cooldown ends")
    cooldowns = {}
    if timers[1] then timers[1].fn() end
    check(bucket.lastCustom == true, "timer re-check should raise the warning once the cooldown is over")
    knownSpells = {}
end
SpellActivationOverlayDB = nil

-- ---------- option defaults ----------
local defClasses = {}
for k in pairs(SAO.defaults.classes) do defClasses[#defClasses + 1] = k end
check(#defClasses == 1 and defClasses[1] == "PALADIN", "defaults should only hold PALADIN, got: " .. table.concat(defClasses, ", "))
local alert = SAO.defaults.classes.PALADIN.alert
for _, id in ipairs({ 1311703, 1311701 }) do
    check(alert[id] and alert[id][1] == "silent" and alert[id][3] == "sound" and alert[id][2] == nil and alert[id][0] == nil,
        "echo " .. id .. " defaults: warmup silent, max with sound")
end
check(alert[24275] and alert[24275][0] == "silent", "Hammer of Wrath default: on, silent")
check(alert[25780] and alert[25780][0] == "sound", "Righteous Fury warning on with sound by default")
check(alert[20925] and alert[20925][0] == "sound", "Holy Shield warning on with sound by default")

-- ---------- DB load: new settings and the old Unsealed Wrath [3] option ----------
SpellActivationOverlayDB = {
    version = 30103, -- upstream 3.1.3
    alert = { enabled = true, opacity = 1, scale = 1, countdown = { visual = 1, text = 0 }, sound = 1 },
    glow = { enabled = true },
    classes = { PALADIN = { alert = { [1311703] = { [3] = true } }, glow = {} } },
    questions = {},
}
SAO.migratedOptions = noop
SAO.CurrentClass, SAO.SharedClass = false, false -- not nil: the stub metatable would answer for nil keys
SAO:LoadDB()
local db = SpellActivationOverlayDB
check(db.alert.offset == SAO.HUD.distance.default and db.alert.ringGap == SAO.HUD.gap.default, "new DB gets default ring distance and gap")
check(db.specRoles and db.specRoles.retribution[1] == true and db.specRoles.protection[2] == true, "new DB gets default spec roles")
local migrated = db.classes.PALADIN.alert[1311703]
check(migrated[3] == "sound", "an enabled upstream [3] option should become \"sound\"")
check(migrated[1] == "silent", "warmup comes from defaults")

print(string.format("%d passed, %d failed", passes, failures))
os.exit(failures == 0 and 0 or 1)
