local stimCooldowns = {}
local returnProtection = {}

local function GetCitizenId(source)
    local player = exports.qbx_core:GetPlayer(source)
    if not player then return nil end
    return player.PlayerData.citizenid
end

local function OnCooldown(source)
    local citizenId = GetCitizenId(source)
    if not citizenId then return true end

    local expires = stimCooldowns[citizenId]
    if not expires then return false end

    return os.time() < expires
end

local function CooldownRemaining(source)
    local citizenId = GetCitizenId(source)
    if not citizenId then return 0 end

    local expires = stimCooldowns[citizenId]
    if not expires then return 0 end

    local left = expires - os.time()
    return left > 0 and left or 0
end

local function SetCooldown(source)
    local citizenId = GetCitizenId(source)
    if not citizenId then return end
    stimCooldowns[citizenId] = os.time() + Boney.Cooldown
end

local function Notify(source, msg, nType)
    TriggerClientEvent('ox_lib:notify', source, {
        title = Boney.Text.title,
        description = msg,
        type = nType or 'inform'
    })
end

exports.qbx_core:CreateUseableItem(Boney.Item, function(source, item)
    if OnCooldown(source) then
        Notify(source, Boney.Text.cooldown .. ' (' .. CooldownRemaining(source) .. 's)', 'error')
        return
    end

    local removed = exports.ox_inventory:RemoveItem(source, Boney.Item, 1)
    if not removed then
        return
    end

    SetCooldown(source)
    TriggerClientEvent('boney_stim:client:use', source)
end)

RegisterNetEvent('boney_stim:server:returnItem', function()
    local src = source
    local citizenId = GetCitizenId(src)
    if not citizenId then return end

    local now = os.time()
    if returnProtection[citizenId] and (now - returnProtection[citizenId]) < 3 then
        return
    end

    returnProtection[citizenId] = now
    stimCooldowns[citizenId] = nil

    exports.ox_inventory:AddItem(src, Boney.Item, 1)
end)

AddEventHandler('playerDropped', function()
    local src = source
    local citizenId = GetCitizenId(src)
    if not citizenId then return end

    returnProtection[citizenId] = nil
    stimCooldowns[citizenId] = nil
end)