local AddonName, SAO = ...
local Module = "db"

local applyDefaultClassData = function(classData, defaultClassData)
    for optionType, optionData in pairs(defaultClassData) do
        if (not classData[optionType]) then
            classData[optionType] = CopyTable(optionData);
        else
            for auraID, auraData in pairs(optionData) do
                if (not classData[optionType][auraID]) then
                    classData[optionType][auraID] = CopyTable(auraData);
                else
                    for hashID, hashData in pairs(auraData) do
                        if (type(classData[optionType][auraID][hashID]) == 'nil') then
                            if (type(hashData) == 'table') then
                                classData[optionType][auraID][hashID] = CopyTable(hashData);
                            else
                                classData[optionType][auraID][hashID] = hashData;
                            end
                        elseif (type(classData[optionType][auraID][hashID]) == "table" and type(hashData) == 'table') then
                            for id, value in pairs(hashData) do
                                if (type(classData[optionType][auraID][hashID][id]) == 'nil') then
                                    classData[optionType][auraID][hashID][id] = value;
                                end
                            end
                        end
                    end
                end
            end
        end
    end
end

--[[
    Utility functions to change a database option
]]

-- Transfer option between two different aura IDs and/or node IDs
local function transferOption(db, classFile, optionType, oldAuraID, oldNodeID, newAuraID, newNodeID)
    if type(db.classes[classFile][optionType][oldAuraID][oldNodeID]) ~= 'nil' and type(db.classes[classFile][optionType][newAuraID][newNodeID]) == 'nil' then
        db.classes[classFile][optionType][newAuraID][newNodeID] = db.classes[classFile][optionType][oldAuraID][oldNodeID];
    end
end

-- Forcefully overwrite an option from the database, even if the player had defined it
local function overwriteOption(db, classFile, optionType, auraID, nodeID, value)
    db.classes[classFile][optionType][auraID][nodeID] = value;
end

-- Promote an option from bool to string
local function promoteOptionFromBoolToString(db, classFile, optionType, auraID, nodeID)
    if db.classes[classFile][optionType][auraID][nodeID] == true and SAO.defaults.classes[classFile][optionType][auraID][nodeID] then
        db.classes[classFile][optionType][auraID][nodeID] = SAO.defaults.classes[classFile][optionType][auraID][nodeID];
    end
end

--[[
    Migration functions
]]

local migrations = {
    -- jimmied-sao keeps only the Paladin module: the upstream migrations for other classes were removed with them.

    {"3.0.0", function(db)
        -- Initialize new alert's countdown options from former alert's timer option
        if type(db.alert.timer) ~= "nil" then
            db.alert.countdown = { visual = db.alert.timer, text = 0 };
            db.alert.timer = nil;
        end
    end},

    {"3.1.5", function(db)
        -- jimmied-sao: the Echo of Command [3] option (3 echoes) now picks "sound" or "silent" instead of true.
        local paladin = db.classes and db.classes["PALADIN"];
        local echoOfCommand = paladin and paladin.alert and paladin.alert[1311703];
        if type(echoOfCommand) == "table" and echoOfCommand[3] == true then
            echoOfCommand[3] = "sound";
        end
    end},
}

-- jimmied-sao: HUD ring settings. distance = inner ring offset from the default frame size (pixels, can be negative);
-- gap = pixels between the inner ring's outer edge and the outer ring. See DETAILS.md.
SAO.HUD = {
    distance = { default = -60, min = -140, max = 600, step = 10 },
    gap = { default = 48, min = 8, max = 320, step = 8 },
};

-- jimmied-sao: which talent groups (1 = primary, 2 = secondary) count as Retribution / Protection. Not exclusive.
SAO.defaultSpecRoles = {
    retribution = { [1] = true, [2] = false },
    protection = { [1] = false, [2] = true },
};

-- Load database and use default values if needed
function SAO.LoadDB(self)
    local db = SpellActivationOverlayDB or {};

    if not db.alert then
        db.alert = {};
    end
    if (type(db.alert.enabled) == "nil" and type(db.alert.opacity) == "nil") then
        db.alert.enabled = true;
        db.alert.opacity = 1;
    elseif (type(db.alert.opacity) == "nil") then
        db.alert.opacity = db.alert.enabled and 1 or 0;
    elseif (type(db.alert.enabled) == "nil") then
        db.alert.enabled = db.alert.opacity > 0;
    end
    if (type(db.alert.offset) == "nil") then
        db.alert.offset = SAO.HUD.distance.default;
    end
    if (type(db.alert.ringGap) == "nil") then
        db.alert.ringGap = SAO.HUD.gap.default;
    end
    if type(db.specRoles) ~= 'table' then
        db.specRoles = CopyTable(SAO.defaultSpecRoles);
    end
    if (type(db.alert.scale) == "nil") then
        db.alert.scale = 1;
    end
    if (type(db.alert.timer) == "nil" and type(db.alert.countdown) == "nil") then
        db.alert.countdown = { visual = 1, text = 0 };
    end
    if (type(db.alert.sound) == "nil") then
        -- Enable sound by default in Cataclysm, where the "PowerAura" sound effect was added
        db.alert.sound = self.IsProject(SAO.FOREVER + SAO.CATA_AND_ONWARD) and 1 or 0;
    end

    if not db.glow then
        db.glow = {};
    end
    if (type(db.glow.enabled) == "nil") then
        db.glow.enabled = true;
    end

    if not db.classes then
        -- The first time, deep copy classes from defaults
        db.classes = CopyTable(SAO.defaults.classes);
    else
        -- Subsequent initializations will deep-merge from defaults
        for classFile, classData in pairs(SAO.defaults.classes) do
            if (not db.classes[classFile]) then
                db.classes[classFile] = CopyTable(classData);
            else
                applyDefaultClassData(db.classes[classFile], classData);
            end
        end
    end

    -- Apply shared class data to each known class so far
    for classFile, classData in pairs(db.classes) do
        applyDefaultClassData(classData, SAO.defaults.shared);
    end

    if not db.questions then
        db.questions = {};
    end

    -- Migration from older versions
    -- Each version string has 2 dots (e.g. 1.2.3) -> compute a number as if taling about gold/silver/copper coins, capped at 99 each
    -- For example: 1.2.3 -> 1g 2s 3c -> 1*100*100 + 2*100 + 3 -> 10203
    if db.version and db.version < 1000 then
        -- Versions before 2.7.5 used a different versioning system, so we need to convert it to the new system
        -- For example, version 1.2.3 was 123 in the old system, and should be converted to 10203
        db.version = math.floor(db.version / 100) * 10000 + math.floor((db.version % 100) / 10) * 100 + (db.version % 10);
    end
    local highestAppliedVersion = db.version or 0;
    for _, migration in ipairs(migrations) do
        local version, func = migration[1], migration[2];

        -- Convert version string to its coin value, as total copper coins
        local coins = { strsplit(".", version) };
        local copper = 0;
        for i = 1, 3 do
            local coin = tonumber(coins[i]);
            if (coin > 99) then --[[BEGIN_DEV_ONLY]]
                SAO:Warn(Module, string.format("Coin value %d exceeds maximum of 99", coin));
            end --[[END_DEV_ONLY]]
            copper = copper * 100 + coin;
        end

        -- Apply migration function, if applicable
        if not db.version or db.version < copper then
            func(db);
            SAO:Info(Module, SAO:migratedOptions(version));
        end

        -- Update highest known version
        if copper > highestAppliedVersion then
            highestAppliedVersion = copper;
        end
    end

    db.version = highestAppliedVersion;
    SpellActivationOverlayDB = db;

    -- At the very end, register the class
    -- This must be done after db init because registering may need options from db
    for _, classDef in ipairs({ SAO.CurrentClass, SAO.SharedClass }) do -- Iteration may fail if CurrentClass is nil and SharedClass is not, but this shouldn't happen
        if classDef then
            classDef.Register(SAO);
        end
    end
end

-- Utility frame dedicated to react to variable loading
local loader = CreateFrame("Frame", "SpellActivationOverlayDBLoader");
local loadingState = {
    loaded = false,
    questionsAsked = false,
    variablesApplied = false,
    optionsPanelInitialized = false,
};
SAO:RegisterEventHandler(loader, "VARIABLES_LOADED", "Static initializer: "..Module);
loader:SetScript("OnEvent", function (self, event)
    SAO:LoadDB();
    loadingState.loaded = true;

    SAO:AskQuestionsAtStart();
    loadingState.questionsAsked = true;

    SAO:ApplyAllVariables();
    loadingState.variablesApplied = true;

    SAO.OptionsPanel:Init();
    loadingState.optionsPanelInitialized = true;

    loader:UnregisterEvent("VARIABLES_LOADED");
end);

function SAO:GetDatabaseLoadingState()
    return loadingState;
end
