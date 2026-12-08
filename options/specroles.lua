local AddonName, SAO = ...
local Module = "specroles"

--[[
    jimmied-sao: spec roles. The player marks which talent groups (primary / secondary spec) are Retribution and which
    are Protection, in /sao. Roles are not exclusive: a talent group may be both, or neither.
    - Aura effects listed in SAO.SpecRoleBySpell only count their talent as taken while the active group has that role
      (see variables/talent.lua).
    - Custom effects call SAO:IsSpecRoleActive(role) in their isActivated function.
    Details: DETAILS.md
]]

SAO.SpecRoleBySpell = {}; -- spellID -> "retribution" or "protection"

local function getActiveTalentGroup()
    if type(GetActiveTalentGroup) == 'function' then
        return GetActiveTalentGroup() or 1;
    elseif C_SpecializationInfo and type(C_SpecializationInfo.GetActiveSpecGroup) == 'function' then
        return C_SpecializationInfo.GetActiveSpecGroup() or 1;
    end
    return 1;
end
SAO.GetActiveTalentGroup = getActiveTalentGroup;

local function getRoles()
    local db = SpellActivationOverlayDB;
    return (type(db) == 'table' and type(db.specRoles) == 'table') and db.specRoles or SAO.defaultSpecRoles;
end

function SAO:IsSpecRoleActive(role)
    local groups = getRoles()[role];
    return type(groups) == 'table' and groups[getActiveTalentGroup()] == true;
end

function SAO:SpecRoleAllowsSpell(spellID)
    local role = self.SpecRoleBySpell[spellID];
    return role == nil or self:IsSpecRoleActive(role);
end

-- Re-evaluate every effect that depends on spec roles (talent-gated auras and custom effects)
function SAO:RefreshSpecRoles()
    if type(self.GetBucketsByTrigger) ~= 'function' then
        return;
    end
    for _, bucket in ipairs(self:GetBucketsByTrigger(SAO.TRIGGER_TALENT) or {}) do
        if self.SpecRoleBySpell[bucket.spellID] and bucket.talentTabIndex then
            bucket.trigger:manualCheck(SAO.TRIGGER_TALENT);
        end
    end
    for _, bucket in ipairs(self:GetBucketsByTrigger(SAO.TRIGGER_CUSTOM) or {}) do
        bucket.trigger:manualCheck(SAO.TRIGGER_CUSTOM);
    end
end

-- Spec switches: ACTIVE_TALENT_GROUP_CHANGED may not exist in every client, so register it defensively
local specFrame = CreateFrame("Frame");
pcall(specFrame.RegisterEvent, specFrame, "ACTIVE_TALENT_GROUP_CHANGED");
specFrame:SetScript("OnEvent", function()
    SAO:RefreshSpecRoles();
end);

-- Options panel: a 2x2 grid of checkboxes to the right of the Sound Effect slider
function SAO:CreateSpecRoleCheckboxes(panel, anchor)
    if panel.specRoleCheckboxes then
        for _, cb in ipairs(panel.specRoleCheckboxes) do
            cb:SetChecked(getRoles()[cb.role][cb.group] == true);
        end
        return;
    end
    panel.specRoleCheckboxes = {};

    local title = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlight");
    title:SetPoint("TOPLEFT", anchor, "TOPRIGHT", 40, 14);
    title:SetText("Paladin specs");

    local rows = {
        { role = "retribution", text = "Retribution" },
        { role = "protection", text = "Protection" },
    };
    local previousRow = title;
    for _, row in ipairs(rows) do
        local label = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall");
        label:SetPoint("TOPLEFT", previousRow, "BOTTOMLEFT", 0, -8);
        label:SetWidth(72);
        label:SetJustifyH("LEFT");
        label:SetText(row.text);
        local previousCb = nil;
        for group, groupText in ipairs({ "Primary", "Secondary" }) do
            local cb = CreateFrame("CheckButton", nil, panel, "InterfaceOptionsCheckButtonTemplate");
            cb.role, cb.group = row.role, group;
            if previousCb then
                cb:SetPoint("LEFT", previousCb.Text, "RIGHT", 8, 0);
            else
                cb:SetPoint("LEFT", label, "RIGHT", 0, 0);
            end
            cb.Text:SetText(groupText);
            cb:SetChecked(getRoles()[row.role][group] == true);
            cb:SetScript("OnClick", function(self)
                local db = SpellActivationOverlayDB;
                db.specRoles = db.specRoles or CopyTable(SAO.defaultSpecRoles);
                db.specRoles[self.role] = db.specRoles[self.role] or {};
                db.specRoles[self.role][self.group] = self:GetChecked() and true or false;
                SAO:RefreshSpecRoles();
            end);
            cb.tooltipText = string.format("Treat your %s spec as %s for jimmysao alerts. A spec can be both.", strlower(groupText), row.text);
            table.insert(panel.specRoleCheckboxes, cb);
            previousCb = cb;
        end
        previousRow = label;
    end
end
