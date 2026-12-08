local AddonName, SAO = ...
local Module = "paladin"

local avengersShield = 31935;
local divineLight = 82326;
local divineStorm = SAO.IsSoD() and 407778 or 53385;
local eternalFlame = 114163;
local exorcism = 879;
local flashOfLight = 19750;
local holyLight = 635;
local holyRadiance = 82327;
local holyShock = 20473;
local how = 24275;
local inquisition = 84963;
local lightOfDawn = 85222;
local prayForLight = 1298728;
local righteousness = 1299090;
local shieldOfTheRighteous = 53600;
local templarsVerdict = 85256;
local wordOfGlory = 85673;
local zealotry = 85696;

--[[
    jimmied-sao: per-alert sound toggle. The alert's option stores "sound" or "silent" (a dropdown next to its
    checkbox in /sao) instead of true; the overlay's 'sound' function reads it when the alert shows. See DETAILS.md.
]]
local soundVariantValues = {
    { value = "sound", text = "With sound", width = 10 },
    { value = "silent", text = "Silent", width = 6 },
};

local function soundOption(spellID, optionIndex, option)
    option = option or {};
    option.variants = SAO:CreateStringVariants("alert", spellID, optionIndex, soundVariantValues);
    return option;
end

local function soundIsOn(spellID, optionIndex)
    return function()
        local options = SAO:GetOverlayOptions(spellID);
        return type(options) == 'table' and options[optionIndex] == "sound";
    end
end

--[[
    jimmied-sao: helpers shared by the custom alerts (Hammer of Wrath, Righteous Fury, Holy Shield).
]]
local gcdThreshold = 1.5; -- A cooldown this short is only the global cooldown
local executeThreshold = 0.2; -- Hammer of Wrath: target at 20% health or less
local howRanks = { 24275, 24274, 24239 };

local function refreshCustom(bucket, state)
    bucket:setCustom(bucket.custom.isActivated(bucket, state));
end

local function isInCombat(state)
    if state.inCombat == nil then
        state.inCombat = UnitAffectingCombat("player") and true or false;
    end
    return state.inCombat;
end

-- Adds combat tracking and spec switch events to a custom effect's event table
local function combatEvents(events)
    events["PLAYER_REGEN_DISABLED"] = function(bucket, state) state.inCombat = true; refreshCustom(bucket, state); end;
    events["PLAYER_REGEN_ENABLED"] = function(bucket, state) state.inCombat = false; refreshCustom(bucket, state); end;
    events["PLAYER_ENTERING_WORLD"] = function(bucket, state) state.inCombat = nil; refreshCustom(bucket, state); end;
    events["PLAYER_TALENT_UPDATE"] = refreshCustom;
    return events;
end

local function hasPlayerAuraFromList(spellIDs)
    for _, spellID in ipairs(spellIDs) do
        if SAO:HasPlayerAuraBySpellID(spellID) then
            return true;
        end
    end
    return false;
end

local function highestKnownRank(spellIDs)
    for i = #spellIDs, 1, -1 do
        if IsPlayerSpell(spellIDs[i]) then -- Exact rank (SAO:IsSpellLearned matches any rank by name)
            return spellIDs[i];
        end
    end
    return nil;
end

-- Seconds until the spell is off cooldown; 0 if it is ready or only on the global cooldown
local function cooldownRemaining(spellID)
    local start, duration;
    if C_Spell and C_Spell.GetSpellCooldown then
        local info = C_Spell.GetSpellCooldown(spellID);
        if info then
            start, duration = info.startTime, info.duration;
        end
    else
        start, duration = GetSpellCooldown(spellID);
    end
    if type(start) ~= 'number' or type(duration) ~= 'number' or duration <= gcdThreshold then
        return 0;
    end
    return math.max(0, start + duration - GetTime());
end

-- True if off cooldown; otherwise schedules a re-check for when the cooldown ends (a newer timer replaces older ones)
local function isOffCooldown(spellID, bucket, state)
    local remaining = cooldownRemaining(spellID);
    if remaining <= 0 then
        return true;
    end
    state.timerToken = (state.timerToken or 0) + 1;
    local token = state.timerToken;
    C_Timer.After(remaining + 0.05, function()
        if state.timerToken == token then
            refreshCustom(bucket, state);
        end
    end);
    return false;
end

local function isSpellUsable(spellID)
    if C_Spell and C_Spell.IsSpellUsable then
        return C_Spell.IsSpellUsable(spellID) and true or false;
    end
    return IsUsableSpell(spellID) and true or false;
end

local function isTargetInExecuteRange()
    if not UnitExists("target") or UnitIsDead("target") or not UnitCanAttack("player", "target") then
        return false;
    end
    local health, maxHealth = UnitHealth("target"), UnitHealthMax("target");
    if type(health) ~= 'number' or type(maxHealth) ~= 'number' or maxHealth <= 0 then
        return false;
    end
    return health / maxHealth <= executeThreshold;
end

SAO.JimmiedPaladin = {
    soundIsOn = soundIsOn,
    howRanks = howRanks,
    executeThreshold = executeThreshold,

    isHammerOfWrathReady = function(bucket, state)
        if not isInCombat(state) or not isTargetInExecuteRange() then
            return false;
        end
        local rank = highestKnownRank(howRanks);
        if not rank or not isSpellUsable(rank) then
            return false;
        end
        return isOffCooldown(rank, bucket, state);
    end,
};

local handlerTruncateTo3HolyPower = {
    [SAO.MOP_AND_ONWARD] = {
        onAboutToApplyHash = function(hashCalculator)
            local holyPower = hashCalculator:getHolyPower();
            if type(holyPower) == 'number' and holyPower > 3 then
                -- Virtually cap holy power at 3
                hashCalculator:setHolyPower(3);
            end
        end
    },
}

local function useHolyPowerTracker()
    local holyPower = 85247; -- Not a real aura or action, but the game client has it

    local overlays = {}
    for hp=1,3 do
        local texture = "surge_of_light";
        local scale = 0.4 + 0.1*hp; -- 50%, 60%, 70%
        local pulse = hp == 3;
        tinsert(overlays, { holyPower = hp, texture = texture, position = "Left (vFlipped)", level = 4, scale = scale, pulse = pulse });
        tinsert(overlays, { holyPower = hp, texture = texture, position = "Right (180)",     level = 4, scale = scale, pulse = pulse, option = false });
    end

    SAO:CreateEffect(
        "holy_power_tracker",
        SAO.CATA_AND_ONWARD,
        holyPower,
        "generic",
        {
            useHolyPower = true,
            overlays = overlays,

            handlers = handlerTruncateTo3HolyPower,
        }
    );
end

local function useHammerOfWrath()
    if false
    or SAO.IsProject(SAO.MOP_AND_ONWARD - SAO.RETAIL) -- Keep this comment for isNative = true
    then
        SAO:CreateEffect(
            "how",
            SAO.MOP_AND_ONWARD - SAO.RETAIL, -- Already glowing natively by the game client in Mists of Pandaria and onward
            how,
            "counter",
            {
                buttonOption = { isNative = true }, -- Button already glowing natively by the game client
            }
        );
    elseif SAO.IsForever() then
        -- jimmied-sao: "Hammer of Wrath ready" on the outer HUD ring, top only, white, never pulses.
        -- In combat + usable + off cooldown + target at 20% health or less. Silent unless its option says "With sound".
        SAO:CreateEffect(
            "how",
            SAO.FOREVER,
            how,
            "custom",
            {
                custom = {
                    isActivated = function(bucket, state) return SAO.JimmiedPaladin.isHammerOfWrathReady(bucket, state) end,
                    events = combatEvents({
                        ["PLAYER_TARGET_CHANGED"] = refreshCustom,
                        [{ "UNIT_HEALTH", "target" }] = refreshCustom,
                        ["SPELL_UPDATE_COOLDOWN"] = refreshCustom,
                        ["SPELL_UPDATE_USABLE"] = refreshCustom,
                        ["SPELLS_CHANGED"] = refreshCustom,
                    }),
                },
                overlay = {
                    texture = "generictop_01", position = "Top", ring = "outer", color = { 255, 255, 255 }, desaturate = true, pulse = false,
                    sound = soundIsOn(how, 0), option = soundOption(how, 0, { label = "Hammer of Wrath ready" }),
                },
                button = how,
            }
        );
    else
        SAO:CreateEffect(
            "how",
            SAO.ALL_PROJECTS - SAO.MOP_AND_ONWARD - SAO.FOREVER,
            how,
            "counter",
            {}
        );
    end
end

local function useHolyShock()
    SAO:CreateEffect(
        "holy_shock",
        SAO.ALL_PROJECTS,
        holyShock,
        "counter",
        { combatOnly = true }
    );
end

local function useExorcism()
    SAO:CreateEffect(
        "exorcism",
        SAO.ALL_PROJECTS - SAO.RETAIL,
        exorcism,
        "counter",
        {
            combatOnly = true,

            -- For Era and TBC, Exorcism can only be cast on Undead or Demon targets
            useCustom = SAO.IsProject(SAO.FOREVER + SAO.ERA + SAO.TBC),
            custom = SAO.VariableHelpers.custom.createPropForExorcim(),
        }
    );
end

local function useHolySpender(name, spellID, project)
    SAO:CreateEffect(
        name,
        project or SAO.CATA_AND_ONWARD,
        spellID,
        "counter",
        {
            useHolyPower = true,
            holyPower = 3,

            handlers = handlerTruncateTo3HolyPower,
        }
    );
end

local function useDivineStorm()
    if SAO.IsProject(SAO.MOP_AND_ONWARD) then
        useHolySpender("divine_storm", divineStorm);
    else
        SAO:CreateEffect(
            "divine_storm",
            SAO.SOD + SAO.WRATH + SAO.CATA,
            divineStorm,
            "counter",
            { combatOnly = true }
        );
    end
end

local function useJudgementsOfThePure()
    local judgementOfLight, judgementOfWisdom, judgementOfJustice = 20271, 53408, 53407; -- Spells for Wrath
    local judgement = 20271; -- Unique spell for Cataclysm
    local judgementsOfThePureBuff = 53657;
    local judgementsOfThePureTalent = 53671;

    SAO:CreateEffect(
        "jotp",
        SAO.WRATH + SAO.CATA,
        judgementsOfThePureBuff,
        "aura",
        {
            talent = judgementsOfThePureTalent,
            requireTalent = true,
            combatOnly = true,
            buttons = {
                default = { stacks = -1 }, -- -1 means 'buff missing'
                [SAO.WRATH] = { judgementOfLight, judgementOfWisdom, judgementOfJustice },
                [SAO.CATA] = judgement,
            }
        }
    );
end

local function useInfusionOfLight()
    if SAO.IsProject(SAO.MOP_AND_ONWARD) then
        local infusionOfLightBuff = 54149;
        local infusionOfLightTalent = 53576;

        SAO:CreateEffect(
            "infusion_of_light",
            SAO.MOP_AND_ONWARD,
            infusionOfLightBuff,
            "aura",
            {
                talent = infusionOfLightTalent,
                overlay = { texture = "daybreak", position = "Left + Right (Flipped)" },
                buttons = { holyLight, divineLight, holyRadiance, default = { option = { isNative = true } } }, -- Buttons already glowing natively by the game client
            }
        );
    else
        local infusionOfLightBuff1 = 53672;
        local infusionOfLightBuff2 = 54149;
        local infusionOfLightTalent = 53569;

        SAO:CreateLinkedEffects(
            "infusion_of_light",
            SAO.WRATH_AND_ONWARD,
            { infusionOfLightBuff1, infusionOfLightBuff2 },
            "aura",
            {
                talent = infusionOfLightTalent,
                overlays = {
                    [SAO.WRATH] = { texture = "daybreak", position = "Left + Right (Flipped)" },
                    [SAO.CATA]  = { texture = "denounce", position = "Top" },
                },
                buttons = {
                    [SAO.WRATH] = { flashOfLight, holyLight },
                    [SAO.CATA]  = { flashOfLight, holyLight, divineLight, holyRadiance },
                },
            }
        );

        SAO:CreateEffect(
            "infusion_of_light",
            SAO.FOREVER,
            infusionOfLightBuff1, -- @todo Check spell ID
            "aura",
            {
                aka = 437063, -- @todo Check if this is the correct fallback for Infusion of Light (buff) in Forever
                overlay = { texture = "daybreak", position = "Left + Right (Flipped)" },
                -- button = holyLight,
            }
        );
    end
end

local function useDaybreak()
    SAO:CreateEffect(
        "daybreak",
        SAO.CATA_AND_ONWARD - SAO.RETAIL,
        88819, -- Daybreak (buff)
        "aura",
        {
            talent = { -- Daybreak (talent)
                [SAO.CATA] = 88820,
                [SAO.MOP_AND_ONWARD] = 88821,
            },
            action = holyShock,
            actionUsable = true,
            overlays = {
                [SAO.CATA] = { texture = "daybreak", position = "Left + Right (Flipped)" },
                [SAO.MOP_AND_ONWARD] = { texture = "eclipse_sun", position = "Top (CW)", scale = 0.8, level = 2 },
            },
            buttons = {
                [SAO.CATA] = holyShock,
                [SAO.MOP_AND_ONWARD] = { spellID = holyShock, option = { isNative = true } }, -- Button already glowing natively by the game client
            }
        }
    );
end

local function usePrayForLight()
    SAO:CreateEffect(
        "pray_for_light",
        SAO.TITAN,
        righteousness,
        "aura",
        {
            action = prayForLight,
            actionUsable = true,
            button = { stacks = 5, spellID = prayForLight },
        }
    );
end

local function useGrandCrusader()
    SAO:CreateEffect(
        "grand_crusader",
        SAO.CATA_AND_ONWARD,
        85416, -- Grand Crusader (buff)
        "aura",
        {
            talent = { -- Grand Crusader (talent)
                [SAO.CATA] = 75806,
                [SAO.MOP_AND_ONWARD] = 85043,
            },
            overlay = { texture = "grand_crusader", position = "Left + Right (Flipped)" },
            buttons = {
                [SAO.CATA] = avengersShield,
                [SAO.MOP_AND_ONWARD] = { spellID = avengersShield, option = { isNative = true } }, -- Button already glowing natively by the game client
            },
        }
    );
end

local function useCrusade()
    SAO:CreateEffect(
        "crusade",
        SAO.CATA,
        94686, -- Crusader (buff)
        "aura",
        {
            talent = 31866, -- Crusade (talent),
            button = holyLight
        }
    );
end

local function useDivinePurpose()
    SAO:CreateEffect(
        "divine_purpose",
        SAO.CATA_AND_ONWARD - SAO.RETAIL,
        90174, -- Divine Purpose (buff)
        "aura",
        {
            talent = {
                [SAO.CATA] = 85117, -- Divine Purpose (talent)
                [SAO.MOP_AND_ONWARD] = 86172, -- Divine Purpose (passive)
            },
            overlay = { texture = "hand_of_light", position = "Top" },
            buttons = {
                [SAO.CATA]           = { wordOfGlory, templarsVerdict, inquisition, zealotry },
                [SAO.MOP_AND_ONWARD] = { wordOfGlory, templarsVerdict, inquisition,           lightOfDawn, shieldOfTheRighteous, divineStorm, eternalFlame },
            },
        }
    );
end

local function useDivineCrusader()
    SAO:CreateEffect(
        "divine_crusader",
        SAO.MOP,
        144595, -- Divine Crusader (buff)
        "aura",
        {
            overlay = { texture = "white_tiger", position = "Left + Right (Flipped)", scale = 1.4, level = 6 },
            button = divineStorm,
        }
    );
end

local function registerArtOfWar(name, project, buff, glowingButtons, defaultOverlay, defaultButton)
    SAO:CreateEffect(
        name,
        project,
        buff,
        "aura",
        {
            talent = 53486, -- The Art of War (talent)
            overlays = {
                default = defaultOverlay,
                [project] = { texture = "art_of_war", position = "Left + Right (Flipped)" },
            },
            buttons = {
                default = defaultButton,
                [project] = glowingButtons,
            },
        }
    );
end

local function useArtOfWar()
    if SAO.IsWrath() then
        local artOfWarBuff1 = 53489;
        local artOfWarBuff2 = 59578;

        SAO:AddOverlayLink(artOfWarBuff2, artOfWarBuff1);
        SAO:AddGlowingLink(artOfWarBuff2, artOfWarBuff1);

        -- 1/2 talent point: smaller, does not pulse, no options (because linked to higher rank)
        registerArtOfWar("art_of_war_low", SAO.WRATH, artOfWarBuff1, { flashOfLight, exorcism }, { scale = 0.6, pulse = false, option = false }, { option = false });

        -- 2/2 talent points
        registerArtOfWar("art_of_war_high", SAO.WRATH, artOfWarBuff2, { flashOfLight, exorcism });
    elseif SAO.IsCata() then
        SAO:CreateEffect(
            "art_of_war",
            SAO.CATA,
            59578, -- The Art of War (buff)
            "aura",
            {
                talent = 53486, -- The Art of War (talent)
                overlay = { texture = "art_of_war", position = "Left + Right (Flipped)" },
                button = exorcism,
            }
        );
    elseif SAO.IsProject(SAO.MOP_AND_ONWARD - SAO.RETAIL) then
        SAO:CreateEffect(
            "art_of_war",
            SAO.MOP_AND_ONWARD - SAO.RETAIL,
            59578, -- The Art of War (buff)
            "native",
            {
                talent = 87138, -- The Art of War (passive)
                overlay = { texture = "art_of_war", position = "Left + Right (Flipped)" },
                button = { spellID = exorcism, option = { isNative = true } }, -- Button already glowing natively by the game client
            }
        );
    end
end

--[[
    jimmied-sao: Unsealed Wrath echoes, inner HUD ring, only in specs marked Retribution (options/specroles.lua).
    - Warmup (1-2 echoes): top bar only, never pulses, shrinks with the echo buff's timer.
    - Max (3 echoes): the top bar stays and both sides flash.
    - Echo of Command is red, every other echo pale yellow; each has a warmup and a max option with its own sound dropdown
      (default: silent warmup, max with sound).
    Details: DETAILS.md
]]
local unsealedWrathTalent = 1310735;
local echoOfCommand = 1311703;
local otherEchoes = {
    1311701, -- Echo of Fury (represents the other echoes)
    1311704, -- Echo of Righteousness
    1311705, -- Echo of Justice
    1328198, -- Echo of Light
    1328206, -- Echo of Wisdom
};
local echoSoundKit = SOUNDKIT and SOUNDKIT.MAP_PING or 3175; -- Short, soft ping
local WARMUP, MAX = 1, 3; -- Option indexes; 2 echoes share the warmup option (SAO.OptionIndexAliases)

local function createUnsealedWrathEffect(name, label, spellID, aka, color)
    for _, id in ipairs({ spellID, unpack(aka or {}) }) do
        SAO.SpecRoleBySpell[id] = "retribution";
        SAO.OptionIndexAliases[id] = { [2] = WARMUP };
    end
    local function top(stacks, sound, option)
        return { stacks = stacks, texture = "denounce", position = "Top", ring = "inner", color = color, desaturate = true,
                 pulse = false, sound = sound, soundKit = echoSoundKit, option = option or false };
    end
    SAO:CreateEffect(
        name,
        SAO.FOREVER,
        spellID,
        "aura",
        {
            aka = aka,
            talent = unsealedWrathTalent,
            overlays = {
                top(1, soundIsOn(spellID, WARMUP), soundOption(spellID, WARMUP, { setupHash = SAO:HashNameFromStacks(1), label = label..": warmup" })),
                top(2, false),
                top(3, false, soundOption(spellID, MAX, { setupHash = SAO:HashNameFromStacks(3), label = label..": max" })),
                { stacks = 3, texture = "art_of_war", position = "Left + Right (Flipped)", ring = "inner", color = color, desaturate = true,
                  pulse = true, sound = soundIsOn(spellID, MAX), soundKit = echoSoundKit, option = false },
            },
        }
    );
end

local function useUnsealedWrath()
    createUnsealedWrathEffect("unsealed_wrath_command", "Unsealed Wrath (Command)", echoOfCommand, nil, { 255, 48, 40 });
    createUnsealedWrathEffect("unsealed_wrath", "Unsealed Wrath (Other)", otherEchoes[1],
        { otherEchoes[2], otherEchoes[3], otherEchoes[4], otherEchoes[5] }, { 255, 240, 160 });
end

--[[
    jimmied-sao: Protection warnings on the outer HUD ring, only in combat and in specs marked Protection.
    - Righteous Fury missing: blue, sides.
    - Holy Shield missing while it is off cooldown: cyan, bottom.
    Details: DETAILS.md
]]
local righteousFury = 25780;
local holyShieldRanks = { 20925, 20927, 20928 }; -- Buff IDs are the spell IDs

SAO.JimmiedPaladin.righteousFury = righteousFury;
SAO.JimmiedPaladin.holyShieldRanks = holyShieldRanks;
SAO.JimmiedPaladin.echoOfCommand = echoOfCommand;
SAO.JimmiedPaladin.otherEchoes = otherEchoes;

function SAO.JimmiedPaladin.isRighteousFuryMissing(bucket, state)
    return SAO:IsSpecRoleActive("protection") and isInCombat(state) and not SAO:HasPlayerAuraBySpellID(righteousFury);
end

function SAO.JimmiedPaladin.isHolyShieldMissing(bucket, state)
    if not SAO:IsSpecRoleActive("protection") or not isInCombat(state) then
        return false;
    end
    local rank = highestKnownRank(holyShieldRanks);
    if not rank or hasPlayerAuraFromList(holyShieldRanks) then
        return false;
    end
    return isOffCooldown(rank, bucket, state);
end

local function useRighteousFuryWarning()
    SAO:CreateEffect(
        "righteous_fury_missing",
        SAO.FOREVER,
        righteousFury,
        "custom",
        {
            custom = {
                isActivated = function(bucket, state) return SAO.JimmiedPaladin.isRighteousFuryMissing(bucket, state) end,
                events = combatEvents({
                    [{ "UNIT_AURA", "player" }] = refreshCustom,
                }),
            },
            overlay = { texture = "genericarc_05", position = "Left + Right (Flipped)", ring = "outer", color = { 48, 112, 255 }, level = 9, pulse = true,
                        sound = soundIsOn(righteousFury, 0), option = soundOption(righteousFury, 0, { label = "Righteous Fury missing" }) },
        }
    );
end

local function useHolyShieldWarning()
    SAO:CreateEffect(
        "holy_shield_missing",
        SAO.FOREVER,
        holyShieldRanks[1],
        "custom",
        {
            custom = {
                isActivated = function(bucket, state) return SAO.JimmiedPaladin.isHolyShieldMissing(bucket, state) end,
                events = combatEvents({
                    [{ "UNIT_AURA", "player" }] = refreshCustom,
                    ["SPELL_UPDATE_COOLDOWN"] = refreshCustom,
                    ["SPELLS_CHANGED"] = refreshCustom,
                }),
            },
            overlay = { texture = "generictop_01", position = "Bottom (Flipped)", ring = "outer", color = { 64, 220, 255 }, desaturate = true, level = 3, pulse = true,
                        sound = soundIsOn(holyShieldRanks[1], 0), option = soundOption(holyShieldRanks[1], 0, { label = "Holy Shield missing" }) },
        }
    );
end

local function useSupplication()
    SAO:CreateEffect(
        "supplication",
        SAO.MOP,
        94686, -- Supplication (buff)
        "aura",
        {
            button = flashOfLight,
        }
    );
end

local function useSelflessHealer()
    if false
    or SAO.IsProject(SAO.MOP_AND_ONWARD - SAO.RETAIL) -- Keep this comment for isNative = true
    then
        SAO:CreateEffect(
            "selfless_healer",
            SAO.MOP_AND_ONWARD - SAO.RETAIL,
            114250, -- Selfless Healer (buff)
            "aura",
            {
                talent = 85804, -- Selfless Healer (talent)
                button = { spellID = flashOfLight, stacks = 3, option = { isNative = true } }, -- Button already glowing natively by the game client
            }
        );
    end
end

local function registerClass(self)
    -- Holy Power tracking
    useHolyPowerTracker();

    -- Counters
    useHammerOfWrath();
    useHolyShock();
    useExorcism();
    useDivineStorm(); -- Holy Power spender in Mists of Pandaria

    -- Holy Power spenders
    useHolySpender("word_of_glory", wordOfGlory);
    useHolySpender("light_of_dawn", lightOfDawn); -- Holy only
    useHolySpender("shield_of_the_righteous", shieldOfTheRighteous); -- Protection only
    useHolySpender("templars_verdict", templarsVerdict); -- Retribution only
    useHolySpender("inquisition", inquisition);
    useHolySpender("eternal_flame", eternalFlame, SAO.MOP_AND_ONWARD - SAO.RETAIL);

    -- Items
    self:RegisterAuraEyeOfGruul("eye_of_gruul_paladin", 37723); -- 37723 = Paladin buff
    self:RegisterAuraSoulPreserver("soul_preserver_paladin", 60513); -- 60513 = Paladin buff

    -- Holy
    useJudgementsOfThePure();
    useInfusionOfLight();
    useDaybreak();

    -- Protection
    useGrandCrusader();

    -- Retribution
    useCrusade();
    useArtOfWar();
    useDivinePurpose();
    useDivineCrusader(); -- T16 4pc
    usePrayForLight(); -- Titan Reforged: Wrath
    useUnsealedWrath();
    useRighteousFuryWarning();
    useHolyShieldWarning();

    -- Passive abilities
    useSupplication();

    -- Talents
    useSelflessHealer();

    -- Enchantments
    SAO:CreateRevelationEffect("revelation_paladin", 1323419); -- 1323419 Paladin buff
    SAO:CreateInsightEffect("insight_paladin");
end

local function loadOptions(self)
end

SAO.Class["PALADIN"] = {
    ["Register"] = registerClass,
    ["LoadOptions"] = loadOptions,
}
