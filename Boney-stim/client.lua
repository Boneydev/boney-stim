local combatExpire = 0
local usingStim = false

local function Notify(msg, nType)
    lib.notify({
        title = Boney.Text.title,
        description = msg,
        type = nType or 'inform'
    })
end

local function IsDead()
    local ped = PlayerPedId()
    return IsEntityDead(ped) or LocalPlayer.state.isDead or LocalPlayer.state.dead
end

local function RefreshCombat(reason)
    combatExpire = GetGameTimer() + (Boney.CombatTimeout * 1000)

    if Boney.Debug then
        print(('[boney_stim] combat refreshed: %s | expires in %ss'):format(reason or 'unknown', Boney.CombatTimeout))
    end
end

local function InCombatWindow()
    return GetGameTimer() < combatExpire
end

local function IsPlayerVictim(victim)
    return victim == PlayerPedId()
end

local function TryImmediateCombatCheck()
    local ped = PlayerPedId()

    if IsPedShooting(ped) then
        RefreshCombat('shooting')
        return true
    end

    if IsPedInMeleeCombat(ped) then
        RefreshCombat('melee')
        return true
    end

    if IsPedBeingStunned(ped, 0) then
        RefreshCombat('stunned')
        return true
    end

    if HasEntityBeenDamagedByAnyPed(ped) then
        RefreshCombat('damaged_by_ped')
        ClearEntityLastDamageEntity(ped)
        return true
    end

    if HasEntityBeenDamagedByAnyVehicle(ped) then
        RefreshCombat('damaged_by_vehicle')
        ClearEntityLastDamageEntity(ped)
        return true
    end

    return false
end

local function ClearPedDamageEffects()
    local ped = PlayerPedId()

    ClearPedBloodDamage(ped)
    ClearPedWetness(ped)
    ClearPedEnvDirt(ped)
    ResetPedVisibleDamage(ped)
    ClearPedLastWeaponDamage(ped)

    ResetPedMovementClipset(ped, 0.0)
    ResetPedWeaponMovementClipset(ped)
    ResetPedStrafeClipset(ped)

    RestorePlayerStamina(PlayerId(), 1.0)
end

local function ClearInjuryState()
    local ped = PlayerPedId()

    ClearPedDamageEffects()

    -- Generic state flags some servers use
    if LocalPlayer and LocalPlayer.state then
        if LocalPlayer.state.injured ~= nil then
            LocalPlayer.state:set('injured', false, true)
        end

        if LocalPlayer.state.isInjured ~= nil then
            LocalPlayer.state:set('isInjured', false, true)
        end

        if LocalPlayer.state.bleeding ~= nil then
            LocalPlayer.state:set('bleeding', 0, true)
        end
    end

    -- Compatibility hooks:
    -- Keep the ones your server uses, remove the rest if they do nothing.

    -- qb/qbox style hospital resources
    TriggerEvent('hospital:client:ResetLimbs')
    TriggerEvent('hospital:client:ResetAll')
    TriggerEvent('hospital:client:RemoveBleed')
    TriggerEvent('hospital:client:ResetBleed')
    TriggerServerEvent('hospital:server:ResetLimbs')
    TriggerServerEvent('hospital:server:ResetInjuries')
    TriggerServerEvent('hospital:server:ResetBleed')

    -- extra fallback: force clipsets back to normal again shortly after
    SetTimeout(500, function()
        ResetPedMovementClipset(ped, 0.0)
        ResetPedWeaponMovementClipset(ped)
        ResetPedStrafeClipset(ped)
    end)

    if Boney.Debug then
        print('[boney_stim] attempted injury clear')
    end
end

AddEventHandler('entityDamaged', function(victim, culprit, weapon, baseDamage)
    if not DoesEntityExist(victim) then return end
    if not IsPlayerVictim(victim) then return end

    RefreshCombat('entityDamaged')
end)

AddEventHandler('gameEventTriggered', function(eventName, args)
    if eventName ~= 'CEventNetworkEntityDamage' then return end
    if not args or not args[1] then return end

    local victim = args[1]
    if IsPlayerVictim(victim) then
        RefreshCombat('CEventNetworkEntityDamage')
    end
end)

CreateThread(function()
    while true do
        TryImmediateCombatCheck()
        Wait(100)
    end
end)

RegisterNetEvent('boney_stim:client:use', function()
    if usingStim then
        Notify('You are already using a stim.', 'error')
        TriggerServerEvent('boney_stim:server:returnItem')
        return
    end

    local ped = PlayerPedId()

    if Boney.BlockDead and IsDead() then
        Notify(Boney.Text.dead, 'error')
        TriggerServerEvent('boney_stim:server:returnItem')
        return
    end

    if Boney.BlockVehicle and IsPedInAnyVehicle(ped, false) then
        Notify(Boney.Text.vehicle, 'error')
        TriggerServerEvent('boney_stim:server:returnItem')
        return
    end

    if not InCombatWindow() then
        TryImmediateCombatCheck()
    end

    if not InCombatWindow() then
        Notify(Boney.Text.noCombat, 'error')
        TriggerServerEvent('boney_stim:server:returnItem')
        return
    end

    usingStim = true

    local completed = lib.progressBar({
        duration = Boney.UseTime,
        label = Boney.Text.using,
        useWhileDead = false,
        canCancel = true,
        disable = {
            move = true,
            car = true,
            combat = true,
            sprint = true
        },
        anim = {
            dict = 'mp_suicide',
            clip = 'pill'
        }
    })

    if not completed then
        usingStim = false
        Notify(Boney.Text.cancelled, 'error')
        TriggerServerEvent('boney_stim:server:returnItem')
        return
    end

    local armor = GetPedArmour(ped)
    SetPedArmour(ped, math.min(Boney.MaxArmor, armor + Boney.ArmorBoost))

    for i = 1, Boney.HealTicks do
        Wait(Boney.HealDelay)

        if IsDead() then
            break
        end

        local hp = GetEntityHealth(ped)
        if hp < Boney.MaxHealth then
            SetEntityHealth(ped, math.min(Boney.MaxHealth, hp + Boney.HealAmount))
        end
    end

    ClearInjuryState()

    usingStim = false
    Notify(Boney.Text.success, 'success')
end)