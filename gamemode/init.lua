AddCSLuaFile("shared.lua")
AddCSLuaFile("cl_init.lua")
include("shared.lua")

-- Class Selection System
local classSelectionActive = true
local playerClasses = {} -- Store selected classes for each player

-- Round Starting Timer System
local roundStartTimer = 60
local roundStartTime = 0
local roundStarting = false
local allPlayersSelected = false

-- Network class selection
util.AddNetworkString("TheThing_SelectClass")
util.AddNetworkString("TheThing_RoundStartTimer")
util.AddNetworkString("TheThing_StartRound")
util.AddNetworkString("TheThing_SwitchSpectateTarget")

-- Class models mapping
local classModels = {
    crewmen = {
        "models/thething2002/pm_blake.mdl",
        "models/thething2002/pm_burrows.mdl",
        "models/thething2002/pm_cartereng.mdl",
        "models/thething2002/pm_collins.mdl",
        "models/thething2002/pm_larsen.mdl",
        "models/thething2002/pm_macready.mdl",
        "models/thething2002/pm_pace.mdl"
    },
    medic = {
        "models/thething2002/pm_weldon.mdl",
        "models/thething2002/pm_williams.mdl"
    }, 
    tech = {
        "models/thething2002/pm_iversen.mdl",
        "models/thething2002/pm_parnevik.mdl"
    },
    administration = {
        "models/thething2002/pm_faraday.mdl",
        "models/thething2002/pm_whitely.mdl"
    },
    marines = {
        "models/thething2002/pm_git_flamer.mdl",
        "models/thething2002/pm_git_genflamer.mdl",
        "models/thething2002/pm_git_heavy.mdl",
        "models/thething2002/pm_git_reg.mdl",
        "models/thething2002/pm_north.mdl"
    }
}

-- Function to check if all players have selected classes
local function CheckAllPlayersSelected()
    local players = player.GetAll()
    if #players == 0 then return false end
    
    for _, ply in ipairs(players) do
        if not ply.classSelected then
            return false
        end
    end
    return true
end

-- Function to start the actual round
local function StartRound()
    roundStarting = false
    
    -- Spawn all players normally
    for _, ply in ipairs(player.GetAll()) do
        if IsValid(ply) and ply.classSelected then
            ply:Spawn()
        end
    end
    
    -- Send round start signal to clients
    net.Start("TheThing_StartRound")
    net.Broadcast()
end

-- Function to start round timer
local function StartRoundTimer()
    if roundStarting then return end
    
    roundStarting = true
    roundStartTime = CurTime()
    
    -- Put all players in spectator mode
    for _, ply in ipairs(player.GetAll()) do
        if IsValid(ply) then
            ply:SetMoveType(MOVETYPE_NOCLIP)
            ply:SetNoDraw(true)
            ply:SetNotSolid(true)
            ply:Freeze(false)
            ply:StripWeapons()
            -- Teleport to map scene coordinates
            ply:SetPos(Vector(-3888.790283, 2694.226562, 1336.757446))
            ply:SetEyeAngles(Angle(-1.765579, 157.603226, 0.000000))
            ply.isSpectator = true -- Mark as spectator
        end
    end
    
    -- Start countdown timer
    timer.Create("TheThing_RoundStartCountdown", 1, roundStartTimer, function()
        local timeLeft = timer.RepsLeft("TheThing_RoundStartCountdown")
        
        -- Send timer update to all clients
        net.Start("TheThing_RoundStartTimer")
        net.WriteInt(timeLeft, 8)
        net.Broadcast()
        
        -- When timer reaches 0, start the round
        if timeLeft <= 0 then
            StartRound()
        end
    end)
end

-- Handle class selection from client
net.Receive("TheThing_SelectClass", function(len, ply)
    local selectedClass = net.ReadString()
    

    
    -- Store the player's class
    playerClasses[ply] = selectedClass
    
    -- Set networked variable for client to access
    ply:SetNWString("SelectedClass", selectedClass)
    
    -- Set player model based on class
    local modelData = classModels[selectedClass] or "models/thething2002/pm_blake.mdl"
    local model
    
    if type(modelData) == "table" then
        -- For classes with multiple models (like Crewmen), pick one randomly
        model = modelData[math.random(1, #modelData)]
    else
        -- For classes with single models
        model = modelData
    end
    
    ply:SetModel(model)
    
    -- Set bodygroups for specific classes immediately after model is set
    if selectedClass == "tech" then

        ply:SetBodygroup(1, 1) -- Set 2nd bodygroup (index 1) to value 1
        if string.find(model, "pm_parnevik") then

            ply:SetBodygroup(3, 3) -- Set 4th bodygroup "arml" (index 3) to value 3 for Parnevik
        elseif string.find(model, "pm_iversen") then

            ply:SetBodygroup(3, 0) -- Set 4th bodygroup "arml" (index 3) to value 0 for Iversen
        end
    end
    
    -- Enable normal spawning for this player
    ply.classSelected = true
    
    -- Check if all players have selected classes
    if CheckAllPlayersSelected() and not roundStarting then
        StartRoundTimer()
    end
end)

-- Prevent spawning during class selection
function GM:PlayerSpawn(ply)
    if not ply.classSelected then
        -- Freeze player completely instead of spectator mode
        ply:SetMoveType(MOVETYPE_NONE)
        ply:SetNoDraw(true)
        ply:SetNotSolid(true)
        ply:Freeze(true)
        ply:StripWeapons()
        ply:SetPos(Vector(0, 0, -1000)) -- Move them out of the way
        return
    end
    
    -- If round is starting, put player in spectator mode
    if roundStarting then
        ply:SetMoveType(MOVETYPE_NOCLIP)
        ply:SetNoDraw(true)
        ply:SetNotSolid(true)
        ply:Freeze(false)
        ply:StripWeapons()
        -- Teleport to map scene coordinates
        ply:SetPos(Vector(-3888.790283, 2694.226562, 1336.757446))
        ply:SetEyeAngles(Angle(-1.765579, 157.603226, 0.000000))
        ply.isSpectator = true -- Mark as spectator
        return
    end
    
    -- If player is dead, keep them in spectator mode
    if ply.isDead then
        ply:SetMoveType(MOVETYPE_NOCLIP)
        ply:SetNoDraw(true)
        ply:SetNotSolid(true)
        ply:Freeze(false)
        ply:StripWeapons()
        -- Teleport to map scene coordinates
        ply:SetPos(Vector(-3888.790283, 2694.226562, 1336.757446))
        ply:SetEyeAngles(Angle(-1.765579, 157.603226, 0.000000))
        ply.isSpectator = true -- Mark as spectator
        return
    end
    
    -- Player has selected a class and round has started, spawn normally
    ply.isSpectator = false -- Clear spectator flag
    ply.isDead = false -- Clear dead flag
    
    local selectedClass = playerClasses[ply] or "crewmen"
    local modelData = classModels[selectedClass] or "models/thething2002/pm_blake.mdl"
    local model
    
    if type(modelData) == "table" then
        -- For classes with multiple models, pick one randomly
        model = modelData[math.random(1, #modelData)]
    else
        -- For classes with single models
        model = modelData
    end
    
    ply:SetModel(model)
    
    -- Set bodygroups for specific classes immediately after model is set
    if selectedClass == "tech" then

        ply:SetBodygroup(1, 1) -- Set 2nd bodygroup (index 1) to value 1
        if string.find(model, "pm_parnevik") then

            ply:SetBodygroup(3, 3) -- Set 4th bodygroup "arml" (index 3) to value 3 for Parnevik
        elseif string.find(model, "pm_iversen") then

            ply:SetBodygroup(3, 0) -- Set 4th bodygroup "arml" (index 3) to value 0 for Iversen
        end
    end
    ply:SetWalkSpeed(100)
    ply:SetRunSpeed(200)
    ply:Give("things_hands")
    
    -- Reset movement and visibility
    ply:SetMoveType(MOVETYPE_WALK)
    ply:SetNoDraw(false)
    ply:SetNotSolid(false)
    ply:Freeze(false)
    
    -- Spawn at proper spawn points
    local spawnPoint = self:PlayerSelectSpawn(ply)
    if IsValid(spawnPoint) then
        ply:SetPos(spawnPoint:GetPos())
        ply:SetEyeAngles(spawnPoint:GetAngles())
    end
    
    -- Enable third person view for this player
    ply:SetNWBool("ThirdPersonEnabled", true)
end

-- Prevent respawning during class selection
function GM:PlayerCanSpawn(ply)
    -- Don't allow spawning if dead (they stay spectator)
    if ply.isDead then
        return false
    end
    return ply.classSelected or false
end

-- Override PlayerDeathThink to prevent automatic respawning and handle spectator mode
function GM:PlayerDeathThink(ply)
    -- If player is not alive and not yet marked as dead, set up spectator mode
    if not ply:Alive() and not ply.isDead then
        print("PlayerDeathThink: Setting up spectator for dead player: " .. ply:Nick())
        
        -- Mark as dead immediately
        ply.isDead = true
        ply.isSpectator = true
        
        -- Set up player following spectator mode
        ply:SetMoveType(MOVETYPE_NONE)
        ply:SetNoDraw(true)
        ply:SetNotSolid(true)
        ply:Freeze(true)
        ply:StripWeapons()
        -- Move them out of the way
        ply:SetPos(Vector(0, 0, -1000))
        
        -- Find a random alive player to spectate
        local alivePlayers = {}
        for _, p in ipairs(player.GetAll()) do
            if IsValid(p) and p:Alive() and p ~= ply then
                table.insert(alivePlayers, p)
            end
        end
        
        if #alivePlayers > 0 then
            local targetPlayer = alivePlayers[math.random(1, #alivePlayers)]
            ply:SetNWEntity("SpectateTarget", targetPlayer)
            print("PlayerDeathThink: " .. ply:Nick() .. " now spectating " .. targetPlayer:Nick())
        else
            -- No alive players to spectate, clear target
            ply:SetNWEntity("SpectateTarget", NULL)
            print("PlayerDeathThink: No alive players for " .. ply:Nick() .. " to spectate")
        end
        
        print("PlayerDeathThink: Player spectator mode set for: " .. ply:Nick())
    end
    
    -- If player is marked as dead, keep them dead
    if ply.isDead then
        return false
    end
    
    -- Default behavior for other cases
    return true
end

-- Give weapons to all players on map load (but only after class selection)
hook.Add("InitPostEntity", "TheThing_GiveWeaponsOnMapLoad", function()
    -- Don't give weapons immediately, wait for class selection to complete
end)

function GM:PlayerNoClip(ply)
    return false
end

function GM:PlayerSwitchFlashlight(ply, enabled)
    return false
end

function GM:PlayerUse(ply, ent)
    -- Block all interactions for spectators
    if ply.isSpectator then
        return false
    end
    
    if ent:GetClass() == "prop_door_rotating" then
        ply:AnimRestartGesture(GESTURE_SLOT_GRENADE, ACT_GMOD_GESTURE_ITEM_GIVE, true)
        timer.Simple(0.1, function()
            if IsValid(ply) then
                ply:AnimRestartGesture(GESTURE_SLOT_JUMP, ACT_GMOD_GESTURE_ITEM_GIVE, true)
            end
        end)
        return true
    end
    return true
end

-- Stamina/Sprint/Jump System
hook.Add("PlayerTick", "TheThing_SprintStamina", function(ply, mv)
    -- Skip stamina system for spectators
    if ply.isSpectator then
        ply:SetNWFloat("Stamina", 5) -- Set stamina to max for spectators
        return
    end
    
    if not ply.sprintTime then ply.sprintTime = 0 end
    if not ply.sprintLocked then ply.sprintLocked = false end
    if not ply.sprintUnlockTime then ply.sprintUnlockTime = 0 end
    if not ply.staminaDeficit then ply.staminaDeficit = 0 end
    if not ply.lastSprintState then ply.lastSprintState = false end
    if not ply.lastJumpState then ply.lastJumpState = false end
    if not ply.jumpLocked then ply.jumpLocked = false end
    if not ply.jumpUnlockTime then ply.jumpUnlockTime = 0 end

    local isSprinting = mv:KeyDown(IN_SPEED) and ply:KeyDown(IN_FORWARD)
    local isJumping = mv:KeyDown(IN_JUMP)
    local onGround = ply:OnGround()
    local curTime = CurTime()

    -- Handle stamina deficit when stopping sprint
    if ply.lastSprintState and not isSprinting and not ply.sprintLocked then
        -- Just stopped sprinting (and not due to sprint lock), calculate deficit
        ply.staminaDeficit = math.max(ply.staminaDeficit, ply.sprintTime)
        ply.sprintTime = 0
    end

    -- Calculate current stamina
    local currentStamina = math.max(0, 5 - ply.sprintTime - ply.staminaDeficit)
    
    -- Handle jumping stamina cost
    if isJumping and onGround and not ply.lastJumpState then
        -- Player just started jumping
        if currentStamina > 0.5 and not ply.jumpLocked then -- Need at least 0.5 stamina to jump and not locked
            -- Decrease stamina by 2.0 for jumping
            ply.staminaDeficit = ply.staminaDeficit + 2.0
        else
            -- Not enough stamina or locked, prevent jump and lock for 3 seconds
            if not ply.jumpLocked then
                ply.jumpLocked = true
                ply.jumpUnlockTime = curTime + 3
            end
        end
    end

    -- Prevent sprinting when stamina is empty (block when stamina bar shows empty)
    if currentStamina < 0.5 and isSprinting then
        -- Remove sprint button when stamina is very low
        local buttons = mv:GetButtons()
        mv:SetButtons(buttons - IN_SPEED)
    end

    -- Regenerate stamina deficit when not sprinting
    if not isSprinting and ply.staminaDeficit > 0 then
        ply.staminaDeficit = math.max(0, ply.staminaDeficit - FrameTime() * (5 / 3)) -- Regenerate over 3 seconds
    end

    -- Set stamina NWFloat for HUD
    if ply.sprintLocked then
        -- During sprint lock, show regeneration from 0 to max stamina
        local regenTime = math.Clamp((ply.sprintUnlockTime - curTime) / 3, 0, 1)
        ply:SetNWFloat("Stamina", 5 * (1 - regenTime))
    else
        -- Normal stamina calculation
        ply:SetNWFloat("Stamina", currentStamina)
    end

    -- Block jumping when stamina is too low or player is locked
    if (currentStamina < 0.5 or ply.jumpLocked) and isJumping then
        local buttons = mv:GetButtons()
        mv:SetButtons(buttons - IN_JUMP)
    end

    -- Handle jump lock
    if ply.jumpLocked then
        if curTime >= ply.jumpUnlockTime then
            ply.jumpLocked = false
        end
    end

    if ply.sprintLocked then
        if curTime >= ply.sprintUnlockTime then
            ply.sprintLocked = false
            ply:SetRunSpeed(200)
            ply.sprintTime = 0
            -- Don't reset staminaDeficit here, let it continue regenerating naturally
        else
            -- Still locked, keep run speed at walk speed
            ply:SetRunSpeed(ply:GetWalkSpeed())
        end
        return
    end

    if isSprinting and onGround then
        ply.sprintTime = ply.sprintTime + FrameTime()
        if ply.sprintTime >= 5 then
            ply.sprintLocked = true
            ply.sprintUnlockTime = curTime + 3
            ply:SetRunSpeed(ply:GetWalkSpeed())
        end
    else
        if not isSprinting then
            -- Don't reset sprintTime here, let it accumulate for deficit calculation
        end
    end

    ply.lastSprintState = isSprinting
    ply.lastJumpState = isJumping
end)

function GM:PlayerCanSuicide(ply)
    return false
end

-- Block 'kill' and 'suicide' chat commands
hook.Add("PlayerSay", "BlockKillCommand", function(ply, text)
    -- Block all chat for spectators
    if ply.isSpectator then
        return ""
    end
    
    local lower = string.Trim(string.lower(text))
    if lower == "kill" or lower == "/kill" or lower == "suicide" or lower == "/suicide" then
        ply:ChatPrint("You are not allowed to use this command.")
        return ""
    end
end)

-- Block suicides from all sources
hook.Add("CanPlayerSuicide", "BlockSuicide", function(ply)
    return false
end)

-- Handle player death - put them in spectator mode (same as round starting)
hook.Add("PlayerDeath", "TheThing_DeathSpectator", function(victim, inflictor, attacker)
    if IsValid(victim) then
        print("PlayerDeath hook triggered for: " .. victim:Nick())
        -- Mark as dead immediately
        victim.isDead = true
        victim.isSpectator = true
        
        -- Use the exact same spectator setup as round starting
        victim:SetMoveType(MOVETYPE_NOCLIP)
        victim:SetNoDraw(true)
        victim:SetNotSolid(true)
        victim:Freeze(false)
        victim:StripWeapons()
        -- Teleport to map scene coordinates
        victim:SetPos(Vector(-3888.790283, 2694.226562, 1336.757446))
        victim:SetEyeAngles(Angle(-1.765579, 157.603226, 0.000000))
        print("Set spectator mode for: " .. victim:Nick())
    end
end)

-- Alternative - check every player in Think to see if they died
hook.Add("Think", "TheThing_CheckPlayerDeath", function()
    for _, ply in ipairs(player.GetAll()) do
        if IsValid(ply) and not ply:Alive() and not ply.isDead then
            print("Found dead player in Think: " .. ply:Nick())
            -- Mark as dead immediately
            ply.isDead = true
            ply.isSpectator = true
            
            -- Use the exact same spectator setup as round starting
            ply:SetMoveType(MOVETYPE_NOCLIP)
            ply:SetNoDraw(true)
            ply:SetNotSolid(true)
            ply:Freeze(false)
            ply:StripWeapons()
            -- Teleport to map scene coordinates
            ply:SetPos(Vector(-3888.790283, 2694.226562, 1336.757446))
            ply:SetEyeAngles(Angle(-1.765579, 157.603226, 0.000000))
            print("Set spectator mode via Think for: " .. ply:Nick())
        end
    end
end)

-- Handle players joining during round start
hook.Add("PlayerInitialSpawn", "TheThing_HandleLateJoin", function(ply)
    if roundStarting then
        -- If round is starting, put new player in spectator mode
        timer.Simple(0.1, function()
            if IsValid(ply) then
                ply:SetMoveType(MOVETYPE_NOCLIP)
                ply:SetNoDraw(true)
                ply:SetNotSolid(true)
                ply:Freeze(false)
                ply:StripWeapons()
                -- Teleport to map scene coordinates
                ply:SetPos(Vector(-3888.790283, 2694.226562, 1336.757446))
                ply:SetEyeAngles(Angle(-1.765579, 157.603226, 0.000000))
                ply.isSpectator = true
            end
        end)
    end
end)

-- Block spectators from picking up props
hook.Add("GravGunOnPickedUp", "TheThing_BlockSpectatorPickup", function(ply, ent)
    if ply.isSpectator then
        return false
    end
end)

-- Block spectators from punting props
hook.Add("GravGunPunt", "TheThing_BlockSpectatorPunt", function(ply, ent)
    if ply.isSpectator then
        return false
    end
end)

-- Block spectators from all weapon interactions
hook.Add("PlayerCanPickupWeapon", "TheThing_BlockSpectatorWeapons", function(ply, wep)
    if ply.isSpectator then
        return false
    end
end)

-- Handle spectate target switching
net.Receive("TheThing_SwitchSpectateTarget", function(len, ply)
    if not IsValid(ply) or not ply.isDead then return end
    
    -- Get list of alive players
    local alivePlayers = {}
    for _, p in ipairs(player.GetAll()) do
        if IsValid(p) and p:Alive() and p ~= ply then
            table.insert(alivePlayers, p)
        end
    end
    
    if #alivePlayers == 0 then
        ply:SetNWEntity("SpectateTarget", NULL)
        return
    end
    
    -- Find current target index
    local currentTarget = ply:GetNWEntity("SpectateTarget")
    local currentIndex = 0
    
    for i, p in ipairs(alivePlayers) do
        if p == currentTarget then
            currentIndex = i
            break
        end
    end
    
    -- Switch to next player (or first if no current target)
    local nextIndex = (currentIndex % #alivePlayers) + 1
    local newTarget = alivePlayers[nextIndex]
    
    ply:SetNWEntity("SpectateTarget", newTarget)
    print("Switched " .. ply:Nick() .. " spectate target to " .. newTarget:Nick())
end)

-- Handle spawn point selection
function GM:PlayerSelectSpawn(ply)
    local spawns = {}
    
    -- Get all spawn points
    for _, v in ipairs(ents.FindByClass("info_player_start")) do
        if IsValid(v) then
            table.insert(spawns, v)
        end
    end
    
    for _, v in ipairs(ents.FindByClass("info_player_deathmatch")) do
        if IsValid(v) then
            table.insert(spawns, v)
        end
    end
    
    for _, v in ipairs(ents.FindByClass("info_player_combine")) do
        if IsValid(v) then
            table.insert(spawns, v)
        end
    end
    
    for _, v in ipairs(ents.FindByClass("info_player_rebel")) do
        if IsValid(v) then
            table.insert(spawns, v)
        end
    end
    
    for _, v in ipairs(ents.FindByClass("info_player_counterterrorist")) do
        if IsValid(v) then
            table.insert(spawns, v)
        end
    end
    
    for _, v in ipairs(ents.FindByClass("info_player_terrorist")) do
        if IsValid(v) then
            table.insert(spawns, v)
        end
    end
    
    -- Return random spawn if any found
    if #spawns > 0 then
        return spawns[math.random(1, #spawns)]
    end
    
    -- Fallback: return nil (will use default spawn behavior)
    return nil
end