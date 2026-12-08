local AddonName, SAO = ...

SAO.defaults = {
    classes = {
        ["PALADIN"] = {
            alert = {
                [53672] = { -- Infusion of Light (Forever)
                    [0] = true,
                },
                [54149] = { -- Infusion of Light (2/2 in Wrath-Cataclysm, Spec in Mists of Pandaria)
                    [0] = true,
                },
                [59578] = { -- The Art of War (2/2) (Wrath+)
                    [0] = true,
                },
                [37723] = { -- Healing Trance / Eye of Gruul (TBC)
                    [0] = false,
                },
                [60513] = { -- Healing Trance / Soul Preserver (Wrath)
                    [0] = false,
                },
                [85247] = { -- Holy Power (not an actual buff) (Cataclysm+)
                    [1] = false, -- 1 charge of Holy Power
                    [2] = false, -- 2 charges of Holy Power
                    [3] = true,  -- 3 charges of Holy Power
                },
                [85416] = { -- Grand Crusader (Cataclysm+)
                    [0] = true,
                },
                [88819] = { -- Daybreak (Cataclysm+)
                    [0] = true,
                },
                [90174] = { -- Divine Purpose (Cataclysm+)
                    [0] = true,
                },
                [144595] = { -- Divine Crusader (Mists of Pandaria)
                    [0] = true,
                },
                [1299796] = { -- Insight (Forever)
                    [0] = true,
                },
                [1311701] = { -- Unsealed Wrath echoes other than Command (Forever), represented by Echo of Fury (jimmied)
                    [1] = true,    -- 1 echo
                    [2] = true,    -- 2 echoes
                    [3] = "sound", -- 3 echoes ("sound" or "silent")
                },
                [1311703] = { -- Unsealed Wrath: Echo of Command (Forever)
                    [1] = true,
                    [2] = true,
                    [3] = "sound",
                },
                [24275] = { -- Hammer of Wrath usable (Forever, jimmied)
                    [0] = "silent",
                },
                [25780] = { -- Righteous Fury missing while Shieldsworn (jimmied)
                    [0] = "sound", -- "sound" or "silent"
                },
                [20925] = { -- Holy Shield missing in combat while Shieldsworn (jimmied)
                    [0] = "sound",
                },
                [1323419] = { -- Revelation (Forever)
                    [0] = true,
                },
            },
            glow = {
                [879] = { -- Exorcism
                    [879] = false, -- Exorcism
                },
                [20473] = { -- Holy Shock
                    [20473] = false, -- Holy Shock
                },
                [24275] = { -- Hammer of Wrath
                    [24275] = true, -- Hammer of Wrath
                },
                [53385] = { -- Divine Storm (Wrath+)
                    [53385] = true, -- Divine Storm
                },
                [53600] = { -- Shield of the Righteous (Cataclysm+)
                    [53600] = true, -- Shield of the Righteous
                },
                [53671] = { -- Judgements of the Pure (Wrath+)
                    [20271] = true, -- Judgement of Light (Wrath) / Judgement (Cata)
                    [53408] = true, -- Judgement of Wisdom (Wrath only)
                    [53407] = true, -- Judgement of Justice (Wrath only)
                },
                [407778] = { -- Divine Storm (Season of Discovery)
                    [407778]= true, -- Divine Storm (Season of Discovery)
                },
                [54149] = { -- Infusion of Light (2/2 in Wrath-Cataclysm, Spec in Mists of Pandaria)
                    [19750] = true, -- Flash of Light (Wrath, Cataclysm)
                    [635]   = true, -- Holy Light
                    [82326] = true, -- Divine Light (Cataclysm+)
                    [82327] = true, -- Holy Radiance (Cataclysm+)
                },
                [59578] = { -- The Art of War (2/2) (Wrath+)
                    [879]   = true, -- Exorcism
                    [19750] = true, -- Flash of Light (only for Wrath)
                },
                [84963] = { -- Inquisition (Cataclysm+)
                    [84963] = false, -- Inquisition
                },
                [85222] = { -- Light of Dawn (Cataclysm+)
                    [85222] = true, -- Light of Dawn
                },
                [114163] = { -- Eternal Flame (Mists of Pandaria)
                    [114163] = true, -- Eternal Flame
                },
                [85256] = { -- Templar's Verdict (Cataclysm+)
                    [85256] = true, -- Templar's Verdict
                },
                [85416] = { -- Grand Crusader (Cataclysm+)
                    [31935] = true, -- Avenger's Shield
                },
                [85673] = { -- Word of Glory (Cataclysm+)
                    [85673] = true, -- Word of Glory
                },
                [88819] = { -- Daybreak (Cataclysm+)
                    [20473] = true, -- Holy Shock
                },
                [90174] = { -- Divine Purpose (Cataclysm+)
                    [85673]  = true, -- Word of Glory
                    [85256]  = true, -- Templar's Verdict
                    [84963]  = true, -- Inquisition
                    [85696]  = true, -- Zealotry (Cataclysm)
                    [85222]  = true, -- Light of Dawn (Mists of Pandaria+)
                    [53600]  = true, -- Shield of the Righteous (Mists of Pandaria+)
                    [53385]  = true, -- Divine Storm (Mists of Pandaria+)
                    [114163] = true, -- Eternal Flame (Mists of Pandaria+)
                },
                [94686] = { -- Crusade (Cataclysm) / Supplication (Mists of Pandaria)
                    [635]   = true, -- Holy Light (Cataclysm)
                    [19750] = true, -- Flash of Light (Mists of Pandaria)
                },
                [144595] = { -- Divine Crusader (Mists of Pandaria)
                    [53385]  = true, -- Divine Storm
                },
                [1299090] = { -- Righteousness (Titan Reforged: Wrath)
                    [1298728]= true, -- Pray for Light
                },
            },
        },
    },
    shared = {
        alert = {
            [92572] = { -- Leap of Faith (Priest) (Cataclysm+)
                [0] = true,
            },
            [110724] = { -- Leap of Faith (Druid) (Mists of Pandaria)
                [0] = true,
            },
        },
        glow = {
        },
    },
}
