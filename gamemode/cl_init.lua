include("shared.lua")

GM = GM or {}

-- Class Selection UI (moved to top to avoid nil value errors)
local ClassSelection = {
    active = false, -- Start inactive, will be activated after title finishes
    startTime = 0,
    animationDuration = 2, -- Time for classes to grow to full size
    hoverAnimations = {}, -- Store hover animation data for each class
    themeChannel = nil, -- Store theme music channel for volume control
    fadeOut = false, -- Whether we're in fade out mode
    fadeOutStartTime = 0, -- When fade out started
    fadeOutDuration = 1, -- How long fade out takes (1 second)
    classes = {
        {
            name = "Crewmen", 
            material = Material("thething/class_crewmen.png"), 
            key = "crewmen",
            pos = {x = 0.5, y = 0.5},
            size = {scale = 0.3},
            angle = 0
        },
        {
            name = "Medic", 
            material = Material("thething/class_medic.png"), 
            key = "medic",
            pos = {x = 0.27, y = 0.5},
            size = {scale = 0.25},
            angle = 5
        },
        {
            name = "Technician", 
            material = Material("thething/faction_tech.png"), 
            key = "tech",
            pos = {x = 0.09, y = 0.5},
            size = {scale = 0.2},
            angle = 10
        },
        {
            name = "Administration", 
            material = Material("thething/class_administration.png"), 
            key = "administration",
            pos = {x = 0.73, y = 0.5},
            size = {scale = 0.25},
            angle = -5
        },
        {
            name = "Marines", 
            material = Material("thething/class_marines.png"), 
            key = "marines",
            pos = {x = 0.91, y = 0.5},
            size = {scale = 0.2},
            angle = -10
        }
    },
    selectedClass = nil,
    -- Configuration for image sizing (relative to 1800x2500 original)
    config = {
        aspectRatio = 1800 / 2500 -- Original aspect ratio
    }
}

-- Title Screen Module
local TitleScreen = {
    material = Material("thething/title.png"),
    startTime = 0,
    show = false,
    duration = 11,
    fadeTime = 2,
    zoomTime = 1.5,
    fullSize = {w = 1200, h = 519},
    delayTime = 4 -- 4 second delay before appearing
}

-- Spawn Text Module
local SpawnText = {
    show = false,
    startTime = 0,
    duration = 8, -- How long the text stays on screen
    fadeTime = 2, -- How long it takes to fade out
    alpha = 0,
    selectedClass = nil
}

-- Speaking Indicator System
local SpeakingIndicator = {
    material = Material("thething/speaking.png"),
    size = {w = 250, h = 210.5}, -- 50% of 500x421
    duration = 3, -- How long the indicator stays visible
    players = {} -- Store speaking state for each player
}

-- Emote Wheel System
local EmoteWheel = {
    isOpen = false,
    material = Material("thething/inventory.png"), -- Use inventory.png for slots
    slots = {},
    radius = 80, -- Distance from center to slots (smaller than inventory)
    centerOffset = {x = 0, y = 0}, -- Center of screen
    alpha = 0, -- Current alpha for fade
    fadeTime = 0.15, -- Time for fade in/out
    fadeStartTime = 0, -- When fade started
    cooldownEndTime = 0, -- When cooldown ends
    cooldownDuration = 5, -- 5 second cooldown
    emoteMaterials = {
        Material("thething/emote1.png"), -- Top slot
        Material("thething/emote2.png"), -- Top right slot
        Material("thething/emote3.png")  -- Bottom slot
    },
    emoteSizes = {
        {w = 50, h = 75},   -- emote1.png: 50% of 512x768 = 256x384, scaled to fit 100x100 slot
        {w = 45, h = 40},   -- emote2.png: 50% of 259x229 = 129.5x114.5, scaled to fit 100x100 slot
        {w = 50, h = 50}    -- emote3.png: 50% of 250x250 = 125x125, scaled to fit 100x100 slot
    }
}

-- Emote Display System
local EmoteDisplay = {
    players = {}, -- Store emote display for each player
    duration = 5, -- How long emotes stay visible (increased from 3 to 5 seconds)
    headOffset = Vector(0, 0, 70) -- Offset above player's head (raised slightly from 65)
}

-- Initialize emote wheel slots
local function InitializeEmoteWheelSlots()
    local scrW, scrH = ScrW(), ScrH()
    local centerX = scrW / 2 + EmoteWheel.centerOffset.x
    local centerY = scrH / 2 + EmoteWheel.centerOffset.y
    
    EmoteWheel.slots = {}
    
    -- 3 slots in a circle (top, bottom-left, bottom-right)
    local angles = {90, 210, 330} -- Degrees from center
    
    for i = 1, 3 do
        local angle = math.rad(angles[i])
        local x = centerX + math.cos(angle) * EmoteWheel.radius
        local y = centerY + math.sin(angle) * EmoteWheel.radius
        
        EmoteWheel.slots[i] = {
            x = x,
            y = y,
            bounds = {w = 100, h = 100} -- Same size as inventory slots
        }
    end
end

-- Function to show emote above player's head
local function ShowEmoteAbovePlayer(ply, emoteIndex)
    if not IsValid(ply) then return end
    
    -- Use larger sizes for display above head (4x larger than wheel sizes for bigger display)
    local displaySizes = {
        {w = 200, h = 300},  -- emote1.png: 4x larger (200x300)
        {w = 180, h = 160},  -- emote2.png: 4x larger (180x160)
        {w = 200, h = 200}   -- emote3.png: 4x larger (200x200)
    }
    
    EmoteDisplay.players[ply:EntIndex()] = {
        startTime = CurTime(),
        ply = ply,
        emoteIndex = emoteIndex,
        material = EmoteWheel.emoteMaterials[emoteIndex],
        size = displaySizes[emoteIndex]
    }
end

-- Class-specific spawn text content and configuration
local classSpawnText = {
    crewmen = {
        title = "CREWMEN",
        instructions = "You are a member of the research station crew. Your role is to maintain the facility and assist in research operations. Work with your team to survive and complete objectives.",
        config = {
            titleColor = Color(255, 0, 0), -- Red
            instructionsColor = Color(255, 255, 255), -- White
            titleFont = "TheThing_SpawnTitle",
            instructionsFont = "TheThing_SpawnInstructions",
            titleOffset = {x = 0, y = 0}, -- Offset from top position
            instructionsOffset = {x = 0, y = 0}, -- Offset from top position
            maxInstructionsWidth = 0.6, -- 60% of screen width
            lineHeight = 25,
            shadowOffset = {x = 2, y = 2},
            shadowColor = Color(0, 0, 0, 100)
        }
    },
    medic = {
        title = "MEDIC",
        instructions = "You are the station's medical officer. Your primary responsibility is to keep your team alive. Monitor health, treat injuries, and provide medical support during emergencies.",
        config = {
            titleColor = Color(255, 0, 0), -- Red
            instructionsColor = Color(255, 255, 255), -- White
            titleFont = "TheThing_SpawnTitle",
            instructionsFont = "TheThing_SpawnInstructions",
            titleOffset = {x = 0, y = 0},
            instructionsOffset = {x = 0, y = 0},
            maxInstructionsWidth = 0.6,
            lineHeight = 25,
            shadowOffset = {x = 2, y = 2},
            shadowColor = Color(0, 0, 0, 100)
        }
    },
    tech = {
        title = "TECHNICIAN",
        instructions = "You are the station's technical specialist. Maintain equipment, repair systems, and ensure the facility's technical infrastructure remains operational. Your expertise is crucial for survival.",
        config = {
            titleColor = Color(255, 0, 0), -- Red
            instructionsColor = Color(255, 255, 255), -- White
            titleFont = "TheThing_SpawnTitle",
            instructionsFont = "TheThing_SpawnInstructions",
            titleOffset = {x = 0, y = 0},
            instructionsOffset = {x = 0, y = 0},
            maxInstructionsWidth = 0.6,
            lineHeight = 25,
            shadowOffset = {x = 2, y = 2},
            shadowColor = Color(0, 0, 0, 100)
        }
    },
    administration = {
        title = "ADMINISTRATION",
        instructions = "You are part of the station's administrative staff. Coordinate operations, manage resources, and maintain order. Your leadership and organizational skills are vital for the team's success.",
        config = {
            titleColor = Color(255, 0, 0), -- Red
            instructionsColor = Color(255, 255, 255), -- White
            titleFont = "TheThing_SpawnTitle",
            instructionsFont = "TheThing_SpawnInstructions",
            titleOffset = {x = 0, y = 0},
            instructionsOffset = {x = 0, y = 0},
            maxInstructionsWidth = 0.6,
            lineHeight = 25,
            shadowOffset = {x = 2, y = 2},
            shadowColor = Color(0, 0, 0, 100)
        }
    },
    marines = {
        title = "MARINES",
        instructions = "You are a military security officer assigned to the station. Protect your team, secure areas, and respond to threats. Your combat training and tactical knowledge are essential for defense.",
        config = {
            titleColor = Color(255, 0, 0), -- Red
            instructionsColor = Color(255, 255, 255), -- White
            titleFont = "TheThing_SpawnTitle",
            instructionsFont = "TheThing_SpawnInstructions",
            titleOffset = {x = 0, y = 0},
            instructionsOffset = {x = 0, y = 0},
            maxInstructionsWidth = 0.6,
            lineHeight = 25,
            shadowOffset = {x = 2, y = 2},
            shadowColor = Color(0, 0, 0, 100)
        }
    }
}

-- Camera Module (now handled in CalcView hook below)

-- Interaction Module
local interactFade = {ent = nil, alpha = 0, pos = Vector(), dist = 0}
local prevInteractFade = {ent = nil, alpha = 0, pos = Vector(), dist = 0}
local fadeDuration = 0.4

-- Door icon position configs (relative to door origin and angles)
local DOOR_ICON_CONFIG = {
    front = {pos = Vector(0, 43, -10), ang = Angle(0, -90, 90)},
    back  = {pos = Vector(0, 43, -10), ang = Angle(0, 90, 90)}
}

local interactMat = Material("thething/door.png")

local function GetInteractablePosition(ent)
        local class = ent:GetClass()
        if class == "func_button" then
        return (ent.WorldSpaceCenter and ent:WorldSpaceCenter() or ent:GetPos()) + ent:GetForward() * 8 + Vector(0, 0, 8)
        elseif class == "prop_door_rotating" then
        return ent:LocalToWorld(DOOR_ICON_CONFIG.front.pos)
    else
        return ent:GetPos()
        end
    end

local function UpdateInteractFade(closest, fadeData, prevFadeData)
    if closest and closest.ent ~= fadeData.ent then
        prevFadeData.ent = fadeData.ent
        prevFadeData.alpha = fadeData.alpha
        prevFadeData.pos = fadeData.pos
        prevFadeData.dist = fadeData.dist
        fadeData.ent = closest.ent
        fadeData.alpha = 0
        fadeData.pos = closest.pos
        fadeData.dist = closest.dist
    elseif closest then
        fadeData.pos = closest.pos
        fadeData.dist = closest.dist
    end
    
    if closest then
        fadeData.alpha = math.min(255, fadeData.alpha + FrameTime() / fadeDuration * 255)
    else
        fadeData.alpha = math.max(0, fadeData.alpha - FrameTime() / fadeDuration * 255)
    end
    
    if prevFadeData.ent and prevFadeData.ent ~= fadeData.ent then
        prevFadeData.alpha = math.max(0, prevFadeData.alpha - FrameTime() / fadeDuration * 255)
        if prevFadeData.alpha == 0 then prevFadeData.ent = nil end
    end
    end

local function DrawInteractIcon(data, alphaOverride)
        if not data or (alphaOverride and alphaOverride <= 0) then return end
        local alpha = 255
    if data.dist and data.dist > 64 then
        alpha = 255 * (1 - (data.dist - 64) / (128 - 64))
        end
        alpha = math.min(alpha, alphaOverride or 255)
        if alpha <= 0 then return end
    
        local ang = data.ent.iconAng or Angle(0, LocalPlayer():EyeAngles().y - 90, 90)
        cam.Start3D2D(data.pos, ang, 0.1)
            cam.IgnoreZ(true)
            surface.SetMaterial(interactMat)
            surface.SetDrawColor(255, 255, 255, alpha)
            surface.DrawTexturedRect(-32, -32, 64, 64)
            cam.IgnoreZ(false)
        cam.End3D2D()
    
        -- Draw on the opposite side if available
        if data.ent.iconAng2 and data.ent.iconAng2 ~= ang and data.ent.iconAng2 ~= nil and data.ent.iconAng2 ~= false then
            cam.Start3D2D(data.ent.pos2, data.ent.iconAng2, 0.1)
                cam.IgnoreZ(true)
                surface.SetMaterial(interactMat)
                surface.SetDrawColor(255, 255, 255, alpha)
                surface.DrawTexturedRect(-32, -32, 64, 64)
                cam.IgnoreZ(false)
            cam.End3D2D()
        end
    end

hook.Add("PostDrawTranslucentRenderables", "TheThing_DrawInteractIcon", function()
    local ply = LocalPlayer()
    if not IsValid(ply) then return end
    
    -- Don't show interaction icons during title, class selection, round starting, or when dead
    if TitleScreen.show or ClassSelection.active or roundStarting or isDeadSpectator then return end
    
    -- Also check if player is actually in spectator mode (via server state)
    if ply:GetMoveType() == MOVETYPE_NOCLIP and ply:GetNoDraw() then return end

    local eyePos = ply:EyePos()
    local entities = ents.FindByClass("prop_door_rotating")
    table.Add(entities, ents.FindByClass("func_button"))

    local closest = nil
    local closestDist = math.huge

    for _, ent in ipairs(entities) do
        if not IsValid(ent) then continue end

        local entPos = GetInteractablePosition(ent)
        local dist = eyePos:Distance(entPos)
        
        if dist <= 128 and dist < closestDist then
            closest = {ent = ent, pos = entPos, dist = dist}
            closestDist = dist
            
            -- Set door angles if it's a door
            if ent:GetClass() == "prop_door_rotating" then
                ent.iconAng = ent:LocalToWorldAngles(DOOR_ICON_CONFIG.front.ang)
                ent.pos2 = ent:LocalToWorld(DOOR_ICON_CONFIG.back.pos)
                ent.iconAng2 = ent:LocalToWorldAngles(DOOR_ICON_CONFIG.back.ang)
            end
        end
    end

    UpdateInteractFade(closest, interactFade, prevInteractFade)
    
    DrawInteractIcon(interactFade, interactFade.alpha)
    DrawInteractIcon(prevInteractFade, prevInteractFade.alpha)
end)

-- Music Module
local MusicSystem = {
    channel = nil,
    mode = "passive",
    introComplete = false,
    passiveTrackCount = 5,
    tenseTrackCount = 5,
    classSelectionComplete = false
}

-- Third Person View System
local ThirdPersonView = {
    enabled = false
}

local function StopMusic()
    if IsValid(MusicSystem.channel) then
        MusicSystem.channel:Stop()
        MusicSystem.channel = nil
    end
end

local function PlayTrack(trackPath, onComplete)
    if not MusicSystem.classSelectionComplete then return end
    StopMusic()
    sound.PlayFile(trackPath, "noplay", function(chan, err, errcode)
        if IsValid(chan) then
            MusicSystem.channel = chan
            chan:SetVolume(0.5)
            chan:Play()
            timer.Simple(chan:GetLength(), function()
                if IsValid(chan) then chan:Stop() end
                if onComplete then onComplete() end
            end)
        else
            if onComplete then onComplete() end
        end
    end)
end

local function PlayRandomPassiveTrack()
    if MusicSystem.introComplete and MusicSystem.classSelectionComplete then
        local n = math.random(1, MusicSystem.passiveTrackCount)
        local track = string.format("sound/thething/music/passive/music_passive%d.mp3", n)
        PlayTrack(track, function()
            if MusicSystem.mode == "passive" then
                PlayRandomPassiveTrack()
        end
    end)
    end
end

local function PlayRandomTenseTrack()
    if MusicSystem.introComplete and MusicSystem.classSelectionComplete then
        local n = math.random(1, MusicSystem.tenseTrackCount)
    local track = string.format("sound/thething/music/tense/music_tense%d.mp3", n)
        PlayTrack(track, function()
            if MusicSystem.mode == "tense" then
                    PlayRandomTenseTrack()
                end
            end)
            end
end

local function SwitchMusicMode(mode)
    if MusicSystem.mode == mode then return end
    MusicSystem.mode = mode
    if mode == "tense" then
        PlayRandomTenseTrack()
    else
        PlayRandomPassiveTrack()
    end
end

local function IsRagdollVisible()
    local ply = LocalPlayer()
    if not IsValid(ply) then return false end
    local eyePos = ply:EyePos()
    for _, ragdoll in ipairs(ents.FindByClass("prop_ragdoll")) do
        if not IsValid(ragdoll) then continue end
        if eyePos:DistToSqr(ragdoll:GetPos()) > 2000*2000 then continue end
        local tr = util.TraceLine({
            start = eyePos,
            endpos = ragdoll:GetPos(),
            filter = ply
        })
        if tr.Entity == ragdoll then
            return true
        end
    end
    return false
end

local function StartRagdollCheck()
    timer.Create("TheThing_MusicRagdollCheck", 0.5, 0, function()
        local ragdollVisible = IsRagdollVisible()
        if ragdollVisible and MusicSystem.mode ~= "tense" then
            SwitchMusicMode("tense")
        elseif not ragdollVisible and MusicSystem.mode ~= "passive" then
            SwitchMusicMode("passive")
        end
    end)
end

local function PlayIntroMusic()
    if not MusicSystem.classSelectionComplete then return end
    local track = "sound/thething/music/intro.mp3"
    PlayTrack(track, function()
        MusicSystem.introComplete = true
        PlayRandomPassiveTrack()
        StartRagdollCheck()
    end)
end

hook.Add("InitPostEntity", "TheThing_PlayIntroMusic", function()
    -- Don't start music until class selection is complete
end)

-- HUD Module
local hiddenHUD = {
    ["CHudHealth"] = true,
    ["CHudBattery"] = true,
    ["CHudAmmo"] = true,
    ["CHudSecondaryAmmo"] = true,
    ["CHudCrosshair"] = true,
    ["CHudSuitPower"] = true,
    ["CHudWeaponSelection"] = false,
    ["CHudDamageIndicator"] = true,
    ["CHudZoom"] = true,
    ["CHudChat"] = false,
}

hook.Add("HUDShouldDraw", "TheThing_HideDefaultHUD", function(name)
    if hiddenHUD[name] then return false end
end)

-- Disable default scoreboard
hook.Add("HUDShouldDraw", "TheThing_DisableScoreboard", function(name)
    if name == "CHudScoreBoard" then return false end
end)

-- Disable scoreboard
hook.Add("ScoreboardShow", "TheThing_DisableScoreboard", function()
    return false
end)

-- Round Starting Timer System
local roundStartTimeLeft = 0
local roundStarting = false
local roundStarted = false
local isDeadSpectator = false

-- Function to show spawn text for a specific class (moved here before network receivers)
local function ShowSpawnText(classKey)
    if not classSpawnText[classKey] then return end
    
    SpawnText.show = true
    SpawnText.startTime = CurTime()
    SpawnText.selectedClass = classKey
    SpawnText.alpha = 0 -- Start transparent
end

-- Network receivers for round timer
net.Receive("TheThing_RoundStartTimer", function()
    roundStartTimeLeft = net.ReadInt(8)
    roundStarting = true
end)

net.Receive("TheThing_StartRound", function()
    roundStarting = false
    roundStarted = true
    
    -- Show spawn text when round starts
    if _G.selectedClassForSpawnText then
        ShowSpawnText(_G.selectedClassForSpawnText)
        _G.selectedClassForSpawnText = nil -- Clear it after use
    end
    
    -- Enable third person view for all players immediately when round starts
    ThirdPersonView.enabled = true
end)



-- Unified Progress Bar System
local function DrawProgressBar(config)
    local ply = LocalPlayer()
    if not IsValid(ply) then return end
    
    local value = config.getValue(ply)
    local maxValue = config.maxValue
    local fraction = math.Clamp(value / maxValue, 0, 1)
    
    -- Fade logic
    if fraction < 1 then
        config.alpha = math.min(255, config.alpha + FrameTime() / config.fadeDuration * 255)
    else
        config.alpha = math.max(0, config.alpha - FrameTime() / config.fadeDuration * 255)
    end
    if config.alpha <= 0 then return end
    
    -- Smooth fill animation
    config.lerp = Lerp(FrameTime() * 8, config.lerp, fraction)
    
    -- Calculate position and size
    local barW, barH = config.barSize.w, config.barSize.h
    local fillW, fillH = config.fillSize.w, config.fillSize.h
    local x = config.position.x
    local y = config.position.y
    local fillY = y + (barH - fillH) / 2
    
    -- Draw background fill (always full, 30% transparent)
    surface.SetMaterial(config.fillMaterial)
    surface.SetDrawColor(255, 255, 255, math.floor(config.alpha * 0.3))
    surface.DrawTexturedRect(x, fillY, fillW, fillH)
    
    -- Draw main fill (variable width, full opacity)
    surface.SetMaterial(config.fillMaterial)
    surface.SetDrawColor(255, 255, 255, config.alpha)
    local fillActualW = math.floor(fillW * config.lerp)
    if fillActualW > 0 then
        surface.DrawTexturedRect(x, fillY, fillActualW, fillH)
    end
    
    -- Draw bar (frame) on top
    surface.SetMaterial(config.barMaterial)
    surface.SetDrawColor(255, 255, 255, config.alpha)
    surface.DrawTexturedRect(x, y, barW, barH)
end

-- Health Bar Configuration
local healthBarConfig = {
    getValue = function(ply) return math.Clamp(ply:Health(), 0, 100) end,
    maxValue = 100,
    alpha = 0,
    lerp = 1,
    fadeDuration = 0.4,
    barMaterial = Material("thething/bar.png"),
    fillMaterial = Material("thething/health.png"),
    barSize = {w = 250, h = 22},
    fillSize = {w = 250, h = 18},
    position = {x = 0, y = 0} -- Will be calculated in hook
}

-- Stamina Bar Configuration
local staminaBarConfig = {
    getValue = function(ply) return ply:GetNWFloat("Stamina", 5) end,
    maxValue = 5,
    alpha = 0,
    lerp = 1,
    fadeDuration = 0.4,
    barMaterial = Material("thething/bar.png"),
    fillMaterial = Material("thething/stamina.png"),
    barSize = {w = 250, h = 22},
    fillSize = {w = 250, h = 18},
    position = {x = 0, y = 0}, -- Will be calculated in hook
    barColor = {r = 173, g = 216, b = 230}, -- Light blue
    fillColor = {r = 173, g = 216, b = 230} -- Light blue
}

hook.Add("HUDPaint", "TheThing_DrawHealthBar", function()
    -- Calculate position for health bar
    healthBarConfig.position.x = ScrW() / 2 - healthBarConfig.barSize.w / 2
    healthBarConfig.position.y = ScrH() / 2 - healthBarConfig.barSize.h / 2 + 400
    DrawProgressBar(healthBarConfig)
end)

hook.Add("HUDPaint", "TheThing_DrawStaminaBar", function()
    -- Calculate position for stamina bar
    staminaBarConfig.position.x = 96
    staminaBarConfig.position.y = ScrH() / 2 - staminaBarConfig.barSize.h / 2 + 400 + staminaBarConfig.barSize.h + 10
    DrawProgressBar(staminaBarConfig)
end)

-- Title Screen Module
local TitleScreen = {
    material = Material("thething/title.png"),
    startTime = 0,
    show = false,
    duration = 11,
    fadeTime = 2,
    zoomTime = 1.5,
    fullSize = {w = 1200, h = 519},
    delayTime = 4 -- 4 second delay before appearing
}

local function UpdateTitleScreen()
    if not TitleScreen.show then return end
    
    local t = CurTime() - TitleScreen.startTime
    
    -- Handle delay
    if t < TitleScreen.delayTime then return end
    
    local animTime = t - TitleScreen.delayTime
    local scale = math.min(1, animTime / TitleScreen.zoomTime)
    
    -- Handle fade out
    local alpha = 255
    if animTime > TitleScreen.duration then
        local fadeT = animTime - TitleScreen.duration
        alpha = math.Clamp(255 * (1 - fadeT / TitleScreen.fadeTime), 0, 255)
        if alpha <= 0 then
            TitleScreen.show = false
            -- Start class selection immediately without delay
            ClassSelection.active = true
            ClassSelection.startTime = CurTime()
            
            -- Enable mouse cursor for class selection
            gui.EnableScreenClicker(true)
            RestoreCursorPosition()
            
            -- Play theme music when class selection starts
            ClassSelection.themeChannel = nil
            sound.PlayFile("sound/thething/music/theme.mp3", "noplay", function(channel, errorID, errorName)
                if IsValid(channel) then
                    ClassSelection.themeChannel = channel
                    channel:SetVolume(1)
                    channel:Play()
                    
                    -- Set up looping
                    timer.Create("TheThing_ClassSelectionTheme", 267, 0, function() -- 4:27 = 267 seconds
                        if ClassSelection.active and IsValid(ClassSelection.themeChannel) then
                            ClassSelection.themeChannel:SetPos(0) -- Restart from beginning
                        else
                            timer.Remove("TheThing_ClassSelectionTheme")
                        end
                    end)
                else
            
                end
            end)
            return
        end
    end
    
    -- Calculate position and size
    local w, h = TitleScreen.fullSize.w * scale, TitleScreen.fullSize.h * scale
    local x = ScrW() / 2 - w / 2
    local y = ScrH() / 2 - h / 2
    
    -- Draw title
    surface.SetMaterial(TitleScreen.material)
    surface.SetDrawColor(255, 255, 255, alpha)
    surface.DrawTexturedRect(x, y, w, h)
end

hook.Add("InitPostEntity", "TheThing_ShowTitleScreen", function()
    -- Start title screen sequence immediately
    TitleScreen.show = true
    TitleScreen.startTime = CurTime()
    
    -- Start intro music during title screen
    MusicSystem.classSelectionComplete = true -- Allow intro music to play
    PlayIntroMusic()
end)

hook.Add("HUDPaint", "TheThing_DrawTitleScreen", UpdateTitleScreen)

-- Allow mouse cursor movement but don't apply to view angles
local frozenViewAngles = nil

-- Disable movement and freeze view angles during title and class selection
hook.Add("CreateMove", "TheThing_DisableMovementDuringClassSelection", function(cmd)
    if TitleScreen.show or ClassSelection.active then
        local ply = LocalPlayer()
        if IsValid(ply) then
            -- Store initial view angles if not set
            if not frozenViewAngles then
                frozenViewAngles = ply:EyeAngles()
            end
            
            -- Freeze view angles but allow mouse cursor to move
            cmd:SetViewAngles(frozenViewAngles)
            
            -- Block movement
            cmd:SetForwardMove(0)
            cmd:SetSideMove(0)
            cmd:SetUpMove(0)
            cmd:SetButtons(0) -- Disable all button inputs except mouse clicks
        end
    end
end)

-- Force camera to stay still during title and class selection with map scene
hook.Add("CalcView", "TheThing_ForceStillCamera", function(ply, pos, angles, fov)
    if TitleScreen.show or ClassSelection.active then
        -- Map scene coordinates for title and class selection background
            local mapScenePos = Vector(-3888.790283, 2694.226562, 1336.757446)
    local mapSceneAngles = Angle(-1.765579, 157.603226, 0.000000)
        
        return {
            origin = mapScenePos,
            angles = mapSceneAngles,
            fov = 90,
            drawviewer = false
        }
    end
    
    -- During round starting (spectator mode), keep in first person
    if roundStarting then
        return {
            origin = pos,
            angles = angles,
            fov = fov,
            drawviewer = false
        }
    end
    
    -- Dead player spectating - follow another player
    if isDeadSpectator then
        local spectateTarget = ply:GetNWEntity("SpectateTarget")
        if IsValid(spectateTarget) then
            -- Follow the target player in third person
            local targetPos = spectateTarget:EyePos()
            local targetAngles = spectateTarget:EyeAngles()
            
            -- Position camera behind and above the target
            local offset = -targetAngles:Forward() * 80 + targetAngles:Right() * 30 + targetAngles:Up() * 20
            local tr = util.TraceHull({
                start = targetPos,
                endpos = targetPos + offset,
                mins = Vector(-4, -4, -4),
                maxs = Vector(4, 4, 4),
                filter = function(ent) return ent ~= spectateTarget and not ent:IsWeapon() end
            })
            
            return {
                origin = tr.Hit and tr.HitPos or (targetPos + offset),
                angles = targetAngles,
                fov = fov,
                drawviewer = false
            }
        else
            -- No valid target, use scenic view
            return {
                origin = Vector(-3888.790283, 2694.226562, 1336.757446),
                angles = Angle(-1.765579, 157.603226, 0.000000),
                fov = 90,
                drawviewer = false
            }
        end
    end
    
    -- Third person camera code only when third person is enabled 
    local thirdPersonEnabled = ThirdPersonView.enabled or ply:GetNWBool("ThirdPersonEnabled", false)
    if ply ~= LocalPlayer() or not thirdPersonEnabled then return end

    local offset = -angles:Forward() * 50 + angles:Right() * 20 - angles:Up() * 5
    local tr = util.TraceHull({
        start = pos,
        endpos = pos + offset,
        mins = Vector(-4, -4, -4),
        maxs = Vector(4, 4, 4),
        filter = function(ent) return ent ~= ply and not ent:IsWeapon() end
    })

    return {
        origin = tr.Hit and tr.HitPos or (pos + offset),
        angles = angles,
        fov = fov,
        drawviewer = true
    }
end)

-- Class Selection UI (already defined at top of file)

-- Create custom font for class selection title
surface.CreateFont("TheThing_ClassTitle", {
    font = "Impact",
    size = 48,
    weight = 800,
    antialias = true,
    outline = false
})

-- Create fonts for spawn text
surface.CreateFont("TheThing_SpawnTitle", {
    font = "Impact",
    size = 36,
    weight = 800,
    antialias = true,
    outline = false
})

surface.CreateFont("TheThing_SpawnInstructions", {
    font = "Albertus Medium",
    size = 18,
    weight = 400,
    antialias = true,
    outline = false
})

-- Create font for round timer
surface.CreateFont("TheThing_RoundTimer", {
    font = "Albertus Medium",
    size = 48,
    weight = 800,
    antialias = true,
    outline = false
})

-- Class selection will be initialized by the title screen when it finishes

local function DrawClassSelection()
    if not ClassSelection.active and not ClassSelection.fadeOut then return end
    
    local scrW, scrH = ScrW(), ScrH()
    local config = ClassSelection.config
    
    -- Calculate animation scale
    local animTime = CurTime() - ClassSelection.startTime
    local animScale = math.min(1, animTime / ClassSelection.animationDuration)
    animScale = math.ease.OutBack(animScale) -- Use easing for smooth animation
    
    -- Calculate fade out scale
    local fadeOutAlpha = 1
    if ClassSelection.fadeOut then
        local fadeTime = CurTime() - ClassSelection.fadeOutStartTime
        local fadeProgress = math.min(1, fadeTime / ClassSelection.fadeOutDuration)
        fadeOutAlpha = 1 - fadeProgress -- Fade from 1 to 0
        
        -- Check if fade out is complete
        if fadeProgress >= 1 then
            ClassSelection.active = false
            ClassSelection.fadeOut = false
            return -- Stop drawing completely
        end
    end
    
    -- Draw "SELECT YOUR CLASS" title
    surface.SetFont("TheThing_ClassTitle")
    local titleText = "SELECT YOUR CLASS"
    local titleW, titleH = surface.GetTextSize(titleText)
    
    -- Position at top center of screen
    local titleX = scrW / 2 - titleW / 2
    local titleY = scrH * 0.1 -- 10% from top
    
    -- Draw title with shadow and fade out
    surface.SetTextColor(0, 0, 0, 200 * animScale * fadeOutAlpha) -- Black shadow
    surface.SetTextPos(titleX + 2, titleY + 2)
    surface.DrawText(titleText)
    
    surface.SetTextColor(255, 255, 255, 255 * animScale * fadeOutAlpha) -- White text
    surface.SetTextPos(titleX, titleY)
    surface.DrawText(titleText)
    
    -- Get mouse position for hover detection
    local mx, my = gui.MousePos()
    
    -- Draw class images using configurable positions and individual sizes
    for i, class in ipairs(ClassSelection.classes) do
        -- Calculate responsive image dimensions for this specific class with animation
        local baseHeight = math.min(scrW * 0.3, scrH * 0.25) -- Responsive base height
        local classH = baseHeight * class.size.scale * 8 * animScale -- Use individual scale with animation
        local classW = classH * config.aspectRatio
        
        -- Skip drawing if too small
        if classW < 1 or classH < 1 then continue end
        
        -- Calculate base position
        local baseX = (scrW * class.pos.x) - (classW / 2) -- Center image on position
        local baseY = (scrH * class.pos.y) - (classH / 2) -- Center image on position
        
        -- Initialize hover animation data if not exists
        if not ClassSelection.hoverAnimations[i] then
            ClassSelection.hoverAnimations[i] = {
                hoverAmount = 0, -- 0 = not hovered, 1 = fully hovered
                targetHover = 0,
                lastUpdate = CurTime()
            }
        end
        
        local hoverData = ClassSelection.hoverAnimations[i]
        
        -- Check if mouse is hovering over this image
        local isHovering = mx and my and 
                          mx >= baseX and mx <= baseX + classW and
                          my >= baseY and my <= baseY + classH
        
        -- Update hover target
        hoverData.targetHover = isHovering and 1 or 0
        
        -- Smooth hover animation
        local deltaTime = CurTime() - hoverData.lastUpdate
        hoverData.lastUpdate = CurTime()
        local animSpeed = 8 -- Animation speed
        
        if hoverData.hoverAmount < hoverData.targetHover then
            hoverData.hoverAmount = math.min(hoverData.targetHover, hoverData.hoverAmount + deltaTime * animSpeed)
        elseif hoverData.hoverAmount > hoverData.targetHover then
            hoverData.hoverAmount = math.max(hoverData.targetHover, hoverData.hoverAmount - deltaTime * animSpeed)
        end
        
        -- Calculate hover effects
        local hoverOffset = hoverData.hoverAmount * 10 -- Move up by 10 pixels when hovered
        local hoverAlpha = math.Clamp(76 + (179 * hoverData.hoverAmount), 76, 255) -- 30% (76) to 100% (255) alpha
        
        -- Apply fade out effect to alpha
        hoverAlpha = hoverAlpha * fadeOutAlpha
        
        -- Apply hover offset to position
        local x = baseX
        local y = baseY - hoverOffset
        
        -- Draw class image with rotation and hover effects
        surface.SetMaterial(class.material)
        surface.SetDrawColor(255, 255, 255, hoverAlpha)
        
        if class.angle and class.angle ~= 0 then
            -- Draw with rotation
            local centerX = x + classW / 2
            local centerY = y + classH / 2
            surface.DrawTexturedRectRotated(centerX, centerY, classW, classH, class.angle)
        else
            -- Draw normally
            surface.DrawTexturedRect(x, y, classW, classH)
        end
        
        -- Store bounds for click detection
        class.bounds = {x = x, y = y, w = classW, h = classH}
    end
    

end

-- Function to end class selection
local function EndClassSelection()
    -- Start fade out instead of immediately hiding
    ClassSelection.fadeOut = true
    ClassSelection.fadeOutStartTime = CurTime()
    
    -- These will be set when fade completes
    timer.Simple(ClassSelection.fadeOutDuration, function()
        ClassSelection.active = false
        frozenViewAngles = nil
        -- Disable mouse cursor
        gui.EnableScreenClicker(false)
    end)
    
    -- Fade out theme music
    timer.Remove("TheThing_ClassSelectionTheme")
    
    -- Create smooth fade out effect using sound channel volume control
    if IsValid(ClassSelection.themeChannel) then
        local fadeOutTime = 2 -- 2 seconds fade out
        local startTime = CurTime()
        local startVolume = ClassSelection.themeChannel:GetVolume()
        
        timer.Create("TheThing_ThemeFadeOut", 0.05, 0, function()
            local elapsed = CurTime() - startTime
            local progress = elapsed / fadeOutTime
            
            if progress >= 1 or not IsValid(ClassSelection.themeChannel) then
                -- Fade complete, stop music and timer
                timer.Remove("TheThing_ThemeFadeOut")
                if IsValid(ClassSelection.themeChannel) then
                    ClassSelection.themeChannel:Stop()
                    ClassSelection.themeChannel = nil
                end
            else
                -- Calculate fade volume (startVolume to 0)
                local volume = startVolume * (1 - progress)
                ClassSelection.themeChannel:SetVolume(volume)
            end
        end)
    end
end



-- Function to select a class and start the game
local function SelectClass(classKey)

    
    -- End class selection immediately
    EndClassSelection()
    
    -- Set the player model based on class
    local ply = LocalPlayer()
    if IsValid(ply) then
        -- Send class selection to server
        net.Start("TheThing_SelectClass")
        net.WriteString(classKey)
        net.SendToServer()
    end
    
    -- Mark class selection as complete for other systems
    MusicSystem.classSelectionComplete = true
    
    -- Store selected class for later spawn text display
    local selectedClassForSpawnText = classKey
    
    -- Enable third person view when round starts
    timer.Simple(ClassSelection.fadeOutDuration, function()
        -- Store the selected class globally for when round starts
        _G.selectedClassForSpawnText = selectedClassForSpawnText
    end)
end

hook.Add("HUDPaint", "TheThing_DrawClassSelection", DrawClassSelection)

-- Handle mouse clicks on class images
hook.Add("GUIMousePressed", "TheThing_ClassSelection", function(mousecode, aimvector)
    if not ClassSelection.active or mousecode ~= MOUSE_LEFT then return end
    
    local mx, my = gui.MousePos()
    if not mx or not my then return end
    
    -- Check each class for clicks
    for i, class in ipairs(ClassSelection.classes) do
        if class.bounds then
            local bounds = class.bounds
            if mx >= bounds.x and mx <= bounds.x + bounds.w and
               my >= bounds.y and my <= bounds.y + bounds.h then
                
                -- Class selected! Start the game sequence
                SelectClass(class.key)
                return true -- Consume the click
            end
        end
    end
end)

-- Function to draw spawn text
local function DrawSpawnText()
    if not SpawnText.show or not SpawnText.selectedClass then return end
    
    local classData = classSpawnText[SpawnText.selectedClass]
    if not classData then return end
    
    local currentTime = CurTime()
    local elapsed = currentTime - SpawnText.startTime
    
    -- Calculate alpha based on time
    if elapsed < 1 then
        -- Fade in over 1 second
        SpawnText.alpha = elapsed

    elseif elapsed < SpawnText.duration - SpawnText.fadeTime then
        -- Stay visible
        SpawnText.alpha = 1

    elseif elapsed < SpawnText.duration then
        -- Fade out over fadeTime
        local fadeProgress = (elapsed - (SpawnText.duration - SpawnText.fadeTime)) / SpawnText.fadeTime
        SpawnText.alpha = 1 - fadeProgress

    else
        -- Hide completely
        SpawnText.show = false

        return
    end
    
    local scrW, scrH = ScrW(), ScrH()
    local centerX = scrW / 2
    local topY = scrH * 0.1 -- 10% from top of screen
    local config = classData.config
    
    -- Draw title using config
    surface.SetFont(config.titleFont)
    local titleW, titleH = surface.GetTextSize(classData.title)
    local titleX = centerX - titleW / 2 + config.titleOffset.x
    local titleY = topY + config.titleOffset.y
    
    -- Draw title shadow
    local shadowColor = config.shadowColor
    surface.SetTextColor(shadowColor.r, shadowColor.g, shadowColor.b, shadowColor.a * SpawnText.alpha)
    surface.SetTextPos(titleX + config.shadowOffset.x, titleY + config.shadowOffset.y)
    surface.DrawText(classData.title)
    
    -- Draw title text using config color
    local titleColor = config.titleColor
    surface.SetTextColor(titleColor.r, titleColor.g, titleColor.b, titleColor.a * SpawnText.alpha)
    surface.SetTextPos(titleX, titleY)
    surface.DrawText(classData.title)
    
    -- Draw instructions using config
    surface.SetFont(config.instructionsFont)
    
    -- Word wrap the instructions text using config
    local maxWidth = scrW * config.maxInstructionsWidth
    local words = string.Explode(" ", classData.instructions)
    local lines = {}
    local currentLine = ""
    
    for _, word in ipairs(words) do
        local testLine = currentLine .. (currentLine ~= "" and " " or "") .. word
        local testW, testH = surface.GetTextSize(testLine)
        
        if testW > maxWidth and currentLine ~= "" then
            table.insert(lines, currentLine)
            currentLine = word
        else
            currentLine = testLine
        end
    end
    
    if currentLine ~= "" then
        table.insert(lines, currentLine)
    end
    
    -- Draw each line of instructions using config
    local lineHeight = config.lineHeight
    local startY = topY + 60 + config.instructionsOffset.y -- Position below title
    
    for i, line in ipairs(lines) do
        local lineW, lineH = surface.GetTextSize(line)
        local lineX = centerX - lineW / 2 + config.instructionsOffset.x
        local lineY = startY + (i - 1) * lineHeight
        
        -- Draw line shadow using config
        surface.SetTextColor(shadowColor.r, shadowColor.g, shadowColor.b, shadowColor.a * SpawnText.alpha)
        surface.SetTextPos(lineX + config.shadowOffset.x, lineY + config.shadowOffset.y)
        surface.DrawText(line)
        
        -- Draw line text using config color
        local instructionsColor = config.instructionsColor
        surface.SetTextColor(instructionsColor.r, instructionsColor.g, instructionsColor.b, instructionsColor.a * SpawnText.alpha)
        surface.SetTextPos(lineX, lineY)
        surface.DrawText(line)
    end
end

-- Hook to draw spawn text
hook.Add("HUDPaint", "TheThing_DrawSpawnText", DrawSpawnText)

-- Function to draw round start timer
local function DrawRoundStartTimer()
    if not roundStarting then return end
    
    local scrW, scrH = ScrW(), ScrH()
    local centerX = scrW / 2
    local centerY = scrH / 2 -- Dead center of screen
    
    -- Format time as MM:SS
    local minutes = math.floor(roundStartTimeLeft / 60)
    local seconds = roundStartTimeLeft % 60
    local timeText = string.format("%02d:%02d", minutes, seconds)
    
    -- Draw timer text
    surface.SetFont("TheThing_RoundTimer")
    local textW, textH = surface.GetTextSize(timeText)
    local textX = centerX - textW / 2
    local textY = centerY - textH / 2 -- Center vertically
    
    -- Draw shadow
    surface.SetTextColor(0, 0, 0, 200)
    surface.SetTextPos(textX + 2, textY + 2)
    surface.DrawText(timeText)
    
    -- Draw main text
    surface.SetTextColor(255, 255, 255, 255)
    surface.SetTextPos(textX, textY)
    surface.DrawText(timeText)
    
    -- Draw "ROUND STARTING" text below timer
    local subtitleText = "ROUND STARTING"
    surface.SetFont("TheThing_SpawnInstructions")
    local subtitleW, subtitleH = surface.GetTextSize(subtitleText)
    local subtitleX = centerX - subtitleW / 2
    local subtitleY = textY + textH + 10
    
    -- Draw subtitle shadow
    surface.SetTextColor(0, 0, 0, 200)
    surface.SetTextPos(subtitleX + 1, subtitleY + 1)
    surface.DrawText(subtitleText)
    
    -- Draw subtitle text
    surface.SetTextColor(255, 255, 255, 200)
    surface.SetTextPos(subtitleX, subtitleY)
    surface.DrawText(subtitleText)
end

-- Hook to draw round start timer
hook.Add("HUDPaint", "TheThing_DrawRoundStartTimer", DrawRoundStartTimer)

-- Inventory System
local Inventory = {
    isOpen = false,
    material = Material("thething/inventory.png"),
    slots = {},
    radius = 120, -- Distance from center to slots
    centerOffset = {x = 0, y = 50}, -- Offset from screen center
    alpha = 0, -- Current alpha for fade
    fadeTime = 0.15, -- Time for fade in/out (faster)
    fadeStartTime = 0 -- When fade started
}

-- Initialize inventory slots in a circle
local function InitializeInventorySlots()
    local centerX = ScrW() / 2 + Inventory.centerOffset.x
    local centerY = ScrH() / 2 + Inventory.centerOffset.y
    
    -- Create 6 slots in a circle
    for i = 1, 6 do
        local angle = (i - 1) * (360 / 6) -- Distribute evenly around circle
        local rad = math.rad(angle)
        
        Inventory.slots[i] = {
            x = centerX + math.cos(rad) * Inventory.radius,
            y = centerY + math.sin(rad) * Inventory.radius,
            angle = angle,
            item = nil,
            bounds = {w = 100, h = 100} -- Slot size
        }
    end
end

-- Function to draw inventory
local function DrawInventory()
    -- Only draw if open or if we're in the middle of a fade
    if not Inventory.isOpen and Inventory.alpha <= 0 then
        return
    end
    
    local currentTime = CurTime()
    local elapsed = currentTime - Inventory.fadeStartTime
    
    -- Calculate alpha based on fade state
    if Inventory.isOpen then
        -- Fade in
        if elapsed < Inventory.fadeTime then
            Inventory.alpha = elapsed / Inventory.fadeTime
        else
            Inventory.alpha = 1
        end
    else
        -- Fade out
        if elapsed < Inventory.fadeTime then
            Inventory.alpha = 1 - (elapsed / Inventory.fadeTime)
        else
            Inventory.alpha = 0
        end
    end
    
    -- Don't draw if alpha is 0
    if Inventory.alpha <= 0 then
        return
    end
    
    -- Draw each slot
    for i, slot in ipairs(Inventory.slots) do
        -- Draw slot background
        surface.SetMaterial(Inventory.material)
        surface.SetDrawColor(255, 255, 255, 255 * Inventory.alpha)
        surface.DrawTexturedRect(slot.x - slot.bounds.w/2, slot.y - slot.bounds.h/2, slot.bounds.w, slot.bounds.h)
    end
end

-- Hook to draw inventory
hook.Add("HUDPaint", "TheThing_DrawInventory", DrawInventory)

-- Hook to handle TAB key press
hook.Add("PlayerButtonDown", "TheThing_InventoryToggle", function(ply, button)
    if ply == LocalPlayer() and button == KEY_TAB then
        -- Only allow inventory if player is alive and spawned, not in spectator mode
        if ply:Alive() and not ClassSelection.active and not TitleScreen.show and not roundStarting and not isDeadSpectator then
            Inventory.isOpen = not Inventory.isOpen
            
            -- Start fade animation
            Inventory.fadeStartTime = CurTime()
            
            -- Initialize slots when opening
            if Inventory.isOpen then
                InitializeInventorySlots()
                gui.EnableScreenClicker(true) -- Enable mouse cursor
            else
                gui.EnableScreenClicker(false) -- Disable mouse cursor
            end
        else
            -- If not allowed to open inventory, just block the scoreboard
            Inventory.isOpen = false
            Inventory.fadeStartTime = CurTime()
            gui.EnableScreenClicker(false) -- Ensure mouse cursor is disabled
        end
        
        -- Always block default TAB behavior (scoreboard)
        return true
    end
end)

-- Function to draw emote wheel
local function DrawEmoteWheel()
    -- Only draw if open or if we're in the middle of a fade
    if not EmoteWheel.isOpen and EmoteWheel.alpha <= 0 then
        return
    end
    
    local currentTime = CurTime()
    local elapsed = currentTime - EmoteWheel.fadeStartTime
    
    -- Calculate alpha based on fade state
    if EmoteWheel.isOpen then
        -- Fade in
        if elapsed < EmoteWheel.fadeTime then
            EmoteWheel.alpha = elapsed / EmoteWheel.fadeTime
        else
            EmoteWheel.alpha = 1
        end
    else
        -- Fade out
        if elapsed < EmoteWheel.fadeTime then
            EmoteWheel.alpha = 1 - (elapsed / EmoteWheel.fadeTime)
        else
            EmoteWheel.alpha = 0
        end
    end
    
    -- Don't draw if alpha is 0
    if EmoteWheel.alpha <= 0 then
        return
    end
    
    -- Draw each slot
    for i, slot in ipairs(EmoteWheel.slots) do
        -- Draw slot background
        surface.SetMaterial(EmoteWheel.material)
        surface.SetDrawColor(255, 255, 255, 255 * EmoteWheel.alpha)
        surface.DrawTexturedRect(slot.x - slot.bounds.w/2, slot.y - slot.bounds.h/2, slot.bounds.w, slot.bounds.h)
        
        -- Draw emote image inside slot
        local emoteSize = EmoteWheel.emoteSizes[i]
        local emoteMaterial = EmoteWheel.emoteMaterials[i]
        if emoteMaterial and emoteSize then
            surface.SetMaterial(emoteMaterial)
            surface.SetDrawColor(255, 255, 255, 255 * EmoteWheel.alpha)
            surface.DrawTexturedRect(
                slot.x - emoteSize.w/2,
                slot.y - emoteSize.h/2,
                emoteSize.w,
                emoteSize.h
            )
        end
    end
end

-- Hook to draw emote wheel
hook.Add("HUDPaint", "TheThing_DrawEmoteWheel", DrawEmoteWheel)

-- Hook to handle Q key press for emote wheel
hook.Add("PlayerButtonDown", "TheThing_EmoteWheelToggle", function(ply, button)
    if ply == LocalPlayer() and button == KEY_Q then
        -- Check cooldown
        if CurTime() < EmoteWheel.cooldownEndTime then
            return true -- Block Q key during cooldown
        end
        
        -- Only allow emote wheel if player is alive and spawned, not in spectator mode
        if ply:Alive() and not ClassSelection.active and not TitleScreen.show and not roundStarting and not isDeadSpectator then
            EmoteWheel.isOpen = not EmoteWheel.isOpen
            
            -- Start fade animation
            EmoteWheel.fadeStartTime = CurTime()
            
            -- Initialize slots when opening
            if EmoteWheel.isOpen then
                InitializeEmoteWheelSlots()
                gui.EnableScreenClicker(true) -- Enable mouse cursor
            else
                gui.EnableScreenClicker(false) -- Disable mouse cursor
            end
        else
            -- If not allowed to open emote wheel, just close it
            EmoteWheel.isOpen = false
            EmoteWheel.fadeStartTime = CurTime()
            gui.EnableScreenClicker(false) -- Ensure mouse cursor is disabled
        end
        
        -- Always block default Q behavior
        return true
    end
end)

-- Hook to handle mouse clicks on emote wheel slots
hook.Add("GUIMousePressed", "TheThing_EmoteWheelClick", function(mousecode, aimvector)
    if not EmoteWheel.isOpen or mousecode ~= MOUSE_LEFT then return end
    
    local mx, my = gui.MousePos()
    if not mx or not my then return end
    
    -- Check each slot for clicks
    for i, slot in ipairs(EmoteWheel.slots) do
        local bounds = slot.bounds
        local slotX = slot.x - bounds.w/2
        local slotY = slot.y - bounds.h/2
        
        if mx >= slotX and mx <= slotX + bounds.w and
           my >= slotY and my <= slotY + bounds.h then

            -- Show emote above player's head
            local ply = LocalPlayer()
            if IsValid(ply) then
                ShowEmoteAbovePlayer(ply, i)
                
                -- Set cooldown
                EmoteWheel.cooldownEndTime = CurTime() + EmoteWheel.cooldownDuration
                
                -- Close emote wheel
                EmoteWheel.isOpen = false
                EmoteWheel.fadeStartTime = CurTime()
                gui.EnableScreenClicker(false)
            end
            
            return true -- Consume the click
        end
    end
end)

-- Hook to handle mouse clicks on inventory slots
hook.Add("GUIMousePressed", "TheThing_InventoryClick", function(mousecode, aimvector)
    if not Inventory.isOpen or mousecode ~= MOUSE_LEFT then return end
    
    local mx, my = gui.MousePos()
    if not mx or not my then return end
    
    -- Check each slot for clicks
    for i, slot in ipairs(Inventory.slots) do
        local bounds = slot.bounds
        local slotX = slot.x - bounds.w/2
        local slotY = slot.y - bounds.h/2
        
        if mx >= slotX and mx <= slotX + bounds.w and
           my >= slotY and my <= slotY + bounds.h then

            -- TODO: Handle slot interaction
            return true -- Consume the click
        end
    end
end)

-- Speaking Indicator Functions
local function ShowSpeakingIndicator(ply, isVoiceChat)
    if not IsValid(ply) then return end
    
    SpeakingIndicator.players[ply:EntIndex()] = {
        startTime = CurTime(),
        ply = ply,
        isVoiceChat = isVoiceChat or false
    }
end

local function HideSpeakingIndicator(ply)
    if not IsValid(ply) then return end
    
    SpeakingIndicator.players[ply:EntIndex()] = nil
end

local function DrawSpeakingIndicators()
    local currentTime = CurTime()
    local toRemove = {}
    
    for entIndex, data in pairs(SpeakingIndicator.players) do
        local ply = data.ply
        if not IsValid(ply) then
            table.insert(toRemove, entIndex)
        else
            local elapsed = currentTime - data.startTime
            -- For voice chat, don't use duration - it will be hidden immediately when voice stops
            -- For chat messages, use the duration
            if not data.isVoiceChat and elapsed >= SpeakingIndicator.duration then
                table.insert(toRemove, entIndex)
            else
                -- Get player position and draw indicator above their head
                local pos = ply:GetPos() + Vector(0, 0, 70) -- 73 units above player (moved down extremely slightly from 75)
                local screenPos = pos:ToScreen()
                
                if screenPos.visible then
                    -- Calculate alpha (fade out in last 0.5 seconds for chat messages only)
                    local alpha = 255
                    if not data.isVoiceChat and elapsed > SpeakingIndicator.duration - 0.5 then
                        local fadeProgress = (elapsed - (SpeakingIndicator.duration - 0.5)) / 0.5
                        alpha = 255 * (1 - fadeProgress)
                    end
                    
                    -- Draw the speaking indicator
                    surface.SetMaterial(SpeakingIndicator.material)
                    surface.SetDrawColor(255, 255, 255, alpha)
                    surface.DrawTexturedRect(
                        screenPos.x - SpeakingIndicator.size.w/2,
                        screenPos.y - SpeakingIndicator.size.h,
                        SpeakingIndicator.size.w,
                        SpeakingIndicator.size.h
                    )
                end
            end
        end
    end
    
    -- Remove expired or invalid entries
    for _, entIndex in ipairs(toRemove) do
        SpeakingIndicator.players[entIndex] = nil
    end
end

-- Function to draw emotes above players' heads
local function DrawEmoteDisplays()
    local currentTime = CurTime()
    local toRemove = {}
    
    for entIndex, data in pairs(EmoteDisplay.players) do
        local ply = data.ply
        if not IsValid(ply) then
            table.insert(toRemove, entIndex)
        else
            local elapsed = currentTime - data.startTime
            if elapsed >= EmoteDisplay.duration then
                table.insert(toRemove, entIndex)
            else
                -- Check if speaking indicator is also visible for this player
                local speakingData = SpeakingIndicator.players[ply:EntIndex()]
                local isSpeaking = speakingData and (currentTime - speakingData.startTime) < SpeakingIndicator.duration
                
                -- Initialize animation data if not exists
                if not data.animationData then
                    data.animationData = {
                        targetOffset = Vector(0, 0, 70),
                        currentOffset = Vector(0, 0, 70),
                        animationSpeed = 5 -- Units per second
                    }
                end
                
                -- Update target offset based on speaking state
                if isSpeaking then
                    -- Move emote above speaking indicator (speaking indicator is at +70, so move emote to +110)
                    data.animationData.targetOffset = Vector(0, 0, 85)
                else
                    -- Normal position
                    data.animationData.targetOffset = Vector(0, 0, 70)
                end
                
                -- Smoothly animate current offset towards target
                local deltaTime = FrameTime()
                local current = data.animationData.currentOffset
                local target = data.animationData.targetOffset
                local speed = data.animationData.animationSpeed
                
                -- Lerp the Z component (height)
                local newZ = Lerp(deltaTime * speed, current.z, target.z)
                data.animationData.currentOffset = Vector(0, 0, newZ)
                
                local adjustedOffset = data.animationData.currentOffset
                
                -- Get player position and draw emote above their head
                local pos = ply:GetPos() + adjustedOffset
                local screenPos = pos:ToScreen()
                
                if screenPos.visible then
                    -- Draw the emote
                    surface.SetMaterial(data.material)
                    surface.SetDrawColor(255, 255, 255, 255)
                    surface.DrawTexturedRect(
                        screenPos.x - data.size.w/2,
                        screenPos.y - data.size.h,
                        data.size.w,
                        data.size.h
                    )
                end
            end
        end
    end
    
    -- Remove expired entries
    for _, entIndex in ipairs(toRemove) do
        EmoteDisplay.players[entIndex] = nil
    end
end

-- Hook to draw speaking indicators
hook.Add("HUDPaint", "TheThing_DrawSpeakingIndicators", DrawSpeakingIndicators)

-- Hook to draw emote displays
hook.Add("HUDPaint", "TheThing_DrawEmoteDisplays", DrawEmoteDisplays)

-- Block chat for spectators
hook.Add("StartChat", "TheThing_BlockSpectatorChat", function()
    if roundStarting or isDeadSpectator then
        return true -- Block chat from opening
    end
end)

-- Block chat input keys for spectators
hook.Add("PlayerBindPress", "TheThing_BlockSpectatorChatKeys", function(ply, bind, pressed)
    if (roundStarting or isDeadSpectator) and (bind == "messagemode" or bind == "messagemode2" or bind == "say" or bind == "say_team") then
        return true -- Block chat keys
    end
end)

-- Handle local player death
hook.Add("PlayerDeath", "TheThing_LocalPlayerDeath", function(victim, inflictor, attacker)
    if victim == LocalPlayer() then
        isDeadSpectator = true
    end
end)

-- Handle local player spawn (clear dead state)
hook.Add("PlayerSpawn", "TheThing_LocalPlayerSpawn", function(ply)
    if ply == LocalPlayer() then
        isDeadSpectator = false
    end
end)

-- Handle spectate target switching for dead players
hook.Add("PlayerButtonDown", "TheThing_SpectateTargetSwitch", function(ply, button)
    if ply == LocalPlayer() and isDeadSpectator then
        if button == KEY_SPACE or button == MOUSE_LEFT then
            -- Request next spectate target from server
            net.Start("TheThing_SwitchSpectateTarget")
            net.SendToServer()
            return true -- Block the key
        end
    end
end)

-- Hook to detect when players start speaking (voice chat)
hook.Add("PlayerStartVoice", "TheThing_ShowSpeakingIndicator", function(ply)
    ShowSpeakingIndicator(ply, true) -- true = voice chat
end)

-- Hook to detect when players stop speaking (voice chat)
hook.Add("PlayerEndVoice", "TheThing_HideSpeakingIndicator", function(ply)
    HideSpeakingIndicator(ply) -- Immediately hide voice chat indicator
end)

-- Hook to detect chat messages
hook.Add("OnPlayerChat", "TheThing_ChatSpeakingIndicator", function(ply, text, team, isDead)
    if ply ~= LocalPlayer() then -- Only show for other players
        ShowSpeakingIndicator(ply, false) -- false = chat message
    end
end)

-- Hook to detect when chat box is opened
hook.Add("StartChat", "TheThing_ChatBoxSpeakingIndicator", function()
    local ply = LocalPlayer()
    if IsValid(ply) then
        ShowSpeakingIndicator(ply, false) -- false = chat message
    end
end)

-- Hook to detect when chat box is closed
hook.Add("FinishChat", "TheThing_ChatBoxHideSpeakingIndicator", function()
    local ply = LocalPlayer()
    if IsValid(ply) then
        HideSpeakingIndicator(ply)
    end
end)

-- Disable the default voice chat box
hook.Add("PlayerStartVoice", "TheThing_RemoveVoiceBox", function(ply)
    if IsValid(g_VoicePanelList) then
        g_VoicePanelList:Remove()
    end
end)

