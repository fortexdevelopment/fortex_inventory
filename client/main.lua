--[[
    Fortex Inventory - client.
    Only shows things and asks the server. It never decides what a player owns.
]]

local state = {
    ready = false,
    open = false,
    secondaryType = nil,
    trunkVeh = nil,
    weapon = nil,       -- { name, hash, ammo }
    drops = {},         -- [id] = { coords, obj }
    stashes = {}
}

local function nui(kind, data)
    data = data or {}
    data.type = kind
    SendNUIMessage(data)
end

local function notify(msg, kind)
    if not msg or msg == '' then return end
    nui('notify', { text = msg, kind = kind or 'error' })
end

--------------------------------------------------------------------------------
-- INIT
--------------------------------------------------------------------------------

local function init()
    local data = lib.callback.await('fortex_inventory:init', false)
    if not data then return end
    state.stashes = data.stashes or {}
    for _, d in ipairs(data.drops or {}) do state.drops[d.id] = { coords = vec3(d.coords.x, d.coords.y, d.coords.z) } end
    nui('init', { items = data.items, player = data.player, locale = data.locale, accent = data.accent, name = data.name })
    state.ready = data.player ~= nil
end

RegisterNetEvent('fortex_inventory:client:loaded', function() init() end)

RegisterNUICallback('ready', function(_, cb)
    cb({})
    init()
end)

--------------------------------------------------------------------------------
-- OPEN / CLOSE
--------------------------------------------------------------------------------

local function closeTrunk()
    if state.trunkVeh and DoesEntityExist(state.trunkVeh) then SetVehicleDoorShut(state.trunkVeh, 5, false) end
    state.trunkVeh = nil
end

local function close()
    if not state.open then return end
    state.open = false
    SetNuiFocus(false, false)
    nui('close')
    closeTrunk()
    TriggerServerEvent('fortex_inventory:server:close')
    if state.nearShop then
        local shop = Config.Shops[state.nearShop.id]
        lib.showTextUI(('[%s] %s'):format(Config.ShopKey, shop.label))
    end
end
exports('close', close)

local function canOpen()
    local ped = PlayerPedId()
    if not state.ready or (not state.open and IsPauseMenuActive()) then return false end
    if IsPedDeadOrDying(ped, true) or IsPedRagdoll(ped) or IsPedCuffed(ped) or LocalPlayer.state.cuffed then return false end
    if LocalPlayer.state.invBusy then return false end
    return true
end

--- Rear of a vehicle (boot bone or the back of its model)
local function trunkPosition(veh)
    local bone = GetEntityBoneIndexByName(veh, 'boot')
    if bone ~= -1 then return GetWorldPositionOfEntityBone(veh, bone) end
    local min = GetModelDimensions(GetEntityModel(veh))
    return GetOffsetFromEntityInWorldCoords(veh, 0.0, min.y, 0.0)
end

--- Decides what the right side shows: glovebox, trunk, stash or the ground
local function context()
    local ped = PlayerPedId()
    local pos = GetEntityCoords(ped)
    if IsPedInAnyVehicle(ped, false) then return { type = 'glovebox' } end

    local veh = lib.getClosestVehicle(pos, 6.0, false)
    if veh and #(pos - trunkPosition(veh)) <= Config.Vehicles.TrunkDistance and GetVehicleDoorLockStatus(veh) < 2 then
        return { type = 'trunk', netId = NetworkGetNetworkIdFromEntity(veh) }, veh
    end

    if Config.ShopsEnabled then
        for id, shop in pairs(Config.Shops) do
            if shop.enabled ~= false then
                for i, loc in ipairs(shop.locations) do
                    if #(pos - loc) <= Config.ShopDistance then return { type = 'shop', id = id, index = i } end
                end
            end
        end
    end

    for _, s in ipairs(state.stashes) do
        if #(pos - vec3(s.coords.x, s.coords.y, s.coords.z)) <= s.radius then return { type = 'stash', id = s.id } end
    end
    return { type = 'ground' }
end

local function clothingState()
    local ped = PlayerPedId()
    local female = GetEntityModel(ped) == `mp_f_freemode_01`
    local defaults = female and Config.Clothing.Female or Config.Clothing.Male
    local out = {}
    for key, d in pairs(defaults) do
        if d.prop then
            out[key] = GetPedPropIndex(ped, d.prop) ~= -1
        else
            local on = false
            for _, c in ipairs(d.comps) do
                if GetPedDrawableVariation(ped, c[1]) ~= c[2] then on = true end
            end
            out[key] = on
        end
    end
    return out
end

--- Short animation when the inventory opens (bends down for the ground, checks pockets otherwise)
local function openAnim(kind)
    if not Config.OpenAnim then return end
    local ped = PlayerPedId()
    if IsPedInAnyVehicle(ped, false) or IsPedSwimming(ped) or IsPedFalling(ped) then return end
    local a = kind == 'ground' and Config.OpenAnim.ground or Config.OpenAnim.default
    if not a then return end
    CreateThread(function()
        if not pcall(lib.requestAnimDict, a.dict, 1500) then return end
        TaskPlayAnim(ped, a.dict, a.clip, 6.0, -6.0, a.duration, 48, 0, false, false, false)
        RemoveAnimDict(a.dict)
    end)
end

local function open(req, veh)
    if state.open or not canOpen() then return end
    local res = lib.callback.await('fortex_inventory:open', false, req)
    if not res or not res.ok then return notify(res and res.error) end

    state.open = true
    state.secondaryType = req.type
    openAnim(req.type)
    if req.type == 'trunk' and veh then
        state.trunkVeh = veh
        SetVehicleDoorOpen(veh, 5, false, false)
    end

    SetNuiFocus(true, true)
    nui('open', {
        player = res.player,
        secondary = res.secondary,
        secondaryType = req.type,
        clothing = Config.Clothing.Enabled and clothingState() or nil
    })

    -- closes by itself when the player walks away / dies
    CreateThread(function()
        local start = GetEntityCoords(PlayerPedId())
        while state.open do
            Wait(500)
            local ped = PlayerPedId()
            if IsPedDeadOrDying(ped, true) then close() break end
            if req.type ~= 'glovebox' and #(GetEntityCoords(ped) - start) > 3.0 then close() break end
            if req.type == 'glovebox' and not IsPedInAnyVehicle(ped, false) then close() break end
        end
    end)
end

RegisterCommand('fortex_inventory', function()
    if state.open then return close() end
    local req, veh = context()
    open(req, veh)
end, false)
RegisterKeyMapping('fortex_inventory', _L('key_open'), 'keyboard', Config.OpenKey)

RegisterNetEvent('fortex_inventory:client:open', function(req)
    if type(req) == 'table' then open(req) end
end)

--- Search the closest player (dead, hands up or cuffed - the server decides)
local function searchClosest()
    local player = lib.getClosestPlayer(GetEntityCoords(PlayerPedId()), Config.Search.Distance, false)
    if not player then return notify(_L('nobody_near')) end
    open({ type = 'player', target = GetPlayerServerId(player) })
end
RegisterCommand('search', searchClosest, false)
exports('searchPlayer', searchClosest)
exports('openStash', function(id) open({ type = 'stash', id = tostring(id) }) end)
exports('isOpen', function() return state.open end)

RegisterNUICallback('close', function(_, cb) cb({}); close() end)

--------------------------------------------------------------------------------
-- SHOPS
--------------------------------------------------------------------------------

RegisterNUICallback('buy', function(data, cb)
    local res = lib.callback.await('fortex_inventory:buy', false, { slot = data.slot, count = data.count, pay = data.pay, toSlot = data.toSlot })
    cb(res or { ok = false })
    if res and res.ok then nui('notify', { text = res.text, kind = 'info' })
    elseif res then notify(res.error) end
end)

CreateThread(function()
    if not Config.ShopsEnabled then return end
    for id, shop in pairs(Config.Shops) do
        if shop.enabled == false then goto continue end
        for i, loc in ipairs(shop.locations) do
            if shop.blip and Config.ShopBlips then
                local b = AddBlipForCoord(loc.x, loc.y, loc.z)
                SetBlipSprite(b, shop.blip.sprite)
                SetBlipColour(b, shop.blip.colour or 0)
                SetBlipScale(b, shop.blip.scale or 0.7)
                SetBlipAsShortRange(b, true)
                BeginTextCommandSetBlipName('STRING')
                AddTextComponentSubstringPlayerName(shop.label)
                EndTextCommandSetBlipName(b)
            end
            lib.points.new({
                coords = loc,
                distance = Config.ShopDistance,
                onEnter = function()
                    state.nearShop = { type = 'shop', id = id, index = i }
                    lib.showTextUI(('[%s] %s'):format(Config.ShopKey, shop.label))
                end,
                onExit = function()
                    state.nearShop = nil
                    lib.hideTextUI()
                end
            })
        end
        ::continue::
    end
end)

RegisterCommand('fortex_shop', function()
    if state.nearShop and not state.open then
        lib.hideTextUI()
        open(state.nearShop)
    end
end, false)
RegisterKeyMapping('fortex_shop', _L('key_shop'), 'keyboard', Config.ShopKey)

--------------------------------------------------------------------------------
-- NUI ACTIONS
--------------------------------------------------------------------------------

RegisterNUICallback('move', function(data, cb)
    local res = lib.callback.await('fortex_inventory:move', false, {
        from = data.from, to = data.to, fromSlot = data.fromSlot, toSlot = data.toSlot, count = data.count
    })
    cb(res or { ok = false })
    if res and not res.ok then notify(res.error) end
end)

local function nearestPlayer(maxDist)
    local p = lib.getClosestPlayer(GetEntityCoords(PlayerPedId()), maxDist, false)
    return p and GetPlayerServerId(p) or nil
end

RegisterNUICallback('give', function(data, cb)
    local target = nearestPlayer(Config.Give.Distance)
    if not target then cb({ ok = false }); return notify(_L('nobody_near')) end
    local res = lib.callback.await('fortex_inventory:give', false, { slot = data.slot, count = data.count, target = target })
    cb(res or { ok = false })
    if res and res.ok then
        lib.requestAnimDict('mp_common')
        TaskPlayAnim(PlayerPedId(), 'mp_common', 'givetake1_a', 8.0, -8.0, 1200, 49, 0, false, false, false)
    elseif res then notify(res.error) end
end)

--------------------------------------------------------------------------------
-- USING ITEMS
--------------------------------------------------------------------------------

local function progress(p)
    if GetResourceState('fortex_progressbar') == 'started' then
        return exports.fortex_progressbar:progress({
            duration = p.duration, label = p.label, icon = p.icon,
            canCancel = true, disable = { move = false, car = true, combat = true },
            anim = p.anim, prop = p.prop
        })
    end
    -- without the progress bar the item is still used after the same time
    Wait(p.duration)
    return true
end

local function holster()
    if not state.weapon then return end
    local ped = PlayerPedId()
    TriggerServerEvent('fortex_inventory:server:ammo', GetAmmoInPedWeapon(ped, state.weapon.hash))
    RemoveWeaponFromPed(ped, state.weapon.hash)
    SetCurrentPedWeapon(ped, `WEAPON_UNARMED`, true)
    state.weapon = nil
    TriggerServerEvent('fortex_inventory:server:holster')
end

local function equip(w)
    local ped = PlayerPedId()
    if state.weapon then holster() end
    local hash = joaat(w.name)
    GiveWeaponToPed(ped, hash, 0, false, true)
    SetPedAmmo(ped, hash, w.ammo or 0)
    SetCurrentPedWeapon(ped, hash, true)
    state.weapon = { name = w.name, hash = hash, ammo = w.ammo or 0 }

    -- watches the gun: reports used ammo, notices when it was put away
    CreateThread(function()
        while state.weapon and state.weapon.hash == hash do
            Wait(1000)
            local p = PlayerPedId()
            if not state.weapon or state.weapon.hash ~= hash then break end
            if GetSelectedPedWeapon(p) ~= hash or not HasPedGotWeapon(p, hash, false) then
                holster()
                break
            end
            local ammo = GetAmmoInPedWeapon(p, hash)
            if ammo < state.weapon.ammo then
                state.weapon.ammo = ammo
                TriggerServerEvent('fortex_inventory:server:ammo', ammo)
            elseif ammo > state.weapon.ammo then
                -- ammo from nowhere: back to what the server knows
                SetPedAmmo(p, hash, state.weapon.ammo)
            end
        end
    end)
end

RegisterNetEvent('fortex_inventory:client:disarm', function()
    if not state.weapon then return end
    RemoveWeaponFromPed(PlayerPedId(), state.weapon.hash)
    state.weapon = nil
end)

RegisterCommand('fortex_reload', function()
    if not state.weapon or state.open then return end
    local res = lib.callback.await('fortex_inventory:reload', false)
    if res and res.ok and state.weapon then
        state.weapon.ammo = res.ammo
        SetPedAmmo(PlayerPedId(), state.weapon.hash, res.ammo)
        MakePedReload(PlayerPedId())
    elseif res and res.error then
        notify(res.error)
    end
end, false)
RegisterKeyMapping('fortex_reload', _L('key_reload'), 'keyboard', 'R')

local function useSlot(slot)
    if not canOpen() then return end
    local res = lib.callback.await('fortex_inventory:use', false, slot)
    if not res or not res.ok then return notify(res and res.error) end

    if res.weapon then
        if state.open then close() end
        equip(res.weapon)
    elseif res.holster then
        holster()
    elseif res.clothing then
        if not Clothing.putOn(res.clothing) then return notify(_L('wrong_body')) end
        lib.callback.await('fortex_inventory:wear', false, res.slot)
        if state.open then nui('clothing', { clothing = clothingState() }) end
    elseif res.progress then
        if res.close and state.open then close() end
        LocalPlayer.state:set('invBusy', true, false)
        local done = progress(res.progress)
        LocalPlayer.state:set('invBusy', false, false)
        local fin = lib.callback.await('fortex_inventory:useDone', false, done == true)
        if fin and fin.ok and fin.heal then
            local ped = PlayerPedId()
            SetEntityHealth(ped, math.min(GetEntityMaxHealth(ped), GetEntityHealth(ped) + fin.heal))
        end
    elseif res.close and state.open then
        close()
    end
end

RegisterNUICallback('use', function(data, cb)
    cb({})
    useSlot(tonumber(data.slot))
end)

if Config.Hotbar then
    for i = 1, 5 do
        RegisterCommand('fortex_slot' .. i, function()
            if state.open then return end
            nui('hotbar', { slot = i })
            useSlot(i)
        end, false)
        RegisterKeyMapping('fortex_slot' .. i, _L('key_slot', i), 'keyboard', tostring(i))
    end
end

--------------------------------------------------------------------------------
-- CLOTHING
--------------------------------------------------------------------------------

RegisterNUICallback('takeOff', function(data, cb)
    local payload = Clothing.read(data.key)
    if not payload then cb({ ok = false }); return end
    local res = lib.callback.await('fortex_inventory:takeOff', false, payload)
    if res and res.ok then
        Clothing.takeOff(data.key)
        nui('clothing', { clothing = clothingState() })
    elseif res then notify(res.error) end
    cb(res or { ok = false })
end)

--------------------------------------------------------------------------------
-- SERVER PUSHES
--------------------------------------------------------------------------------

RegisterNetEvent('fortex_inventory:client:update', function(data) nui('update', { data = data }) end)
RegisterNetEvent('fortex_inventory:client:secondary', function(inv) nui('secondary', { inventory = inv }) end)
RegisterNetEvent('fortex_inventory:client:closeSecondary', function()
    if state.open then close() end
end)
RegisterNetEvent('fortex_inventory:client:notify', function(text) nui('notify', { text = text, kind = 'info' }) end)

--------------------------------------------------------------------------------
-- DROPS (bags on the ground, only near the player)
--------------------------------------------------------------------------------

RegisterNetEvent('fortex_inventory:client:dropAdded', function(id, coords)
    state.drops[id] = { coords = vec3(coords.x, coords.y, coords.z) }
end)

RegisterNetEvent('fortex_inventory:client:dropRemoved', function(id)
    local d = state.drops[id]
    if d and d.obj and DoesEntityExist(d.obj) then DeleteEntity(d.obj) end
    state.drops[id] = nil
end)

CreateThread(function()
    while true do
        Wait(1000)
        local pos = GetEntityCoords(PlayerPedId())
        for _, d in pairs(state.drops) do
            local near = #(pos - d.coords) <= Config.Drops.RenderDistance
            if near and not d.obj then
                if pcall(lib.requestModel, Config.Drops.Model, 3000) then
                    d.obj = CreateObject(Config.Drops.Model, d.coords.x, d.coords.y, d.coords.z, false, false, false)
                    PlaceObjectOnGroundProperly(d.obj)
                    FreezeEntityPosition(d.obj, true)
                    SetEntityCollision(d.obj, false, false)
                    SetModelAsNoLongerNeeded(Config.Drops.Model)
                end
            elseif not near and d.obj then
                DeleteEntity(d.obj)
                d.obj = nil
            end
        end
    end
end)

--------------------------------------------------------------------------------
-- HANDS UP
--------------------------------------------------------------------------------

if Config.HandsUpKey ~= '' then
    RegisterCommand('handsup', function()
        local ped = PlayerPedId()
        if IsPedInAnyVehicle(ped, false) or IsPedDeadOrDying(ped, true) then return end
        -- X also cancels the progress bar: don't raise the hands at the same time
        if LocalPlayer.state.invBusy or (GetResourceState('fortex_progressbar') == 'started' and exports.fortex_progressbar:isActive()) then return end
        if LocalPlayer.state.handsup then
            ClearPedTasks(ped)
            LocalPlayer.state:set('handsup', false, true)
        else
            if not lib.requestAnimDict('missminuteman_1ig_2', 2000) then return end
            TaskPlayAnim(ped, 'missminuteman_1ig_2', 'handsup_base', 8.0, 8.0, -1, 49, 0, false, false, false)
            LocalPlayer.state:set('handsup', true, true)
            CreateThread(function()
                while LocalPlayer.state.handsup do
                    Wait(300)
                    if not IsEntityPlayingAnim(PlayerPedId(), 'missminuteman_1ig_2', 'handsup_base', 3) then
                        LocalPlayer.state:set('handsup', false, true)
                    end
                end
            end)
        end
    end, false)
    RegisterKeyMapping('handsup', _L('key_handsup'), 'keyboard', Config.HandsUpKey)
end

--------------------------------------------------------------------------------
-- FRAME LOOP: GTA's weapon wheel / weapon keys are replaced by the inventory + hotbar
--------------------------------------------------------------------------------

CreateThread(function()
    while true do
        Wait(0)
        DisableControlAction(0, 37, true)   -- weapon wheel (TAB)
        if Config.Hotbar then
            DisableControlAction(0, 157, true); DisableControlAction(0, 158, true); DisableControlAction(0, 160, true)
            DisableControlAction(0, 164, true); DisableControlAction(0, 165, true)
        end
        if state.open then
            DisableControlAction(0, 24, true); DisableControlAction(0, 25, true)  -- attack / aim
            DisablePlayerFiring(PlayerId(), true)
        end
    end
end)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    if state.open then SetNuiFocus(false, false) end
    closeTrunk()
    for _, d in pairs(state.drops) do if d.obj and DoesEntityExist(d.obj) then DeleteEntity(d.obj) end end
    if state.weapon then RemoveWeaponFromPed(PlayerPedId(), state.weapon.hash) end
end)
