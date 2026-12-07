--[[
    Fortex Inventory - server.
    The client only ever asks ("move slot 2 of my pockets to slot 4 of the trunk"); every request is
    checked here: who is asking, is that inventory really open for him, is he still close enough,
    does the item exist, does it fit. Nothing the client sends is trusted.
]]

Players = {}            -- [src] = { inv, identifier, secondary, weapon, pending, window = { t, n }, last, busy }
local playerByInv = {}  -- [inventory id] = src (player inventories)
local drops = {}        -- [id] = { coords }
local dropSeq = 0
local stashes = {}      -- [id] = { label, slots, weight, coords, radius, jobs, personal }
local ownedPlates = {}  -- [plate] = true / false (cache)

local function trim(s) return (tostring(s or ''):gsub('^%s+', ''):gsub('%s+$', '')) end

--- Player table holds only players (it is looped over), so the helper lives outside it
function InventoryOf(src)
    local p = Players[src]
    return p and p.inv or nil
end

--------------------------------------------------------------------------------
-- SECURITY
--------------------------------------------------------------------------------

local function flag(src, reason, detail)
    local msg = ('[fortex_inventory] exploit attempt by %s (%s): %s %s'):format(GetPlayerName(src) or '?', src, reason, detail or '')
    print('^1' .. msg .. '^7')
    if Config.Security.Webhook ~= '' then
        PerformHttpRequest(Config.Security.Webhook, function() end, 'POST',
            json.encode({ username = 'Fortex Inventory', content = msg }), { ['Content-Type'] = 'application/json' })
    end
    if Config.Security.KickOnExploit then DropPlayer(src, 'Inventory: invalid request') end
end

local function ped(src) return GetPlayerPed(src) end
local function coordsOf(src) return GetEntityCoords(ped(src)) end

--- Wraps a lib.callback handler: loaded check, rate limit, one action at a time per player.
--- opts.noCooldown: follow-up of an action that was already checked (e.g. "wear" right after "use")
local function action(name, handler, opts)
    local noCooldown = opts and opts.noCooldown
    lib.callback.register('fortex_inventory:' .. name, function(src, ...)
        local p = Players[src]
        if not p then return { ok = false, error = _L('not_loaded') } end

        local now = GetGameTimer()
        if now - p.window.t > 1000 then p.window.t, p.window.n = now, 0 end
        p.window.n = p.window.n + 1
        if p.window.n > Config.Security.MaxPerSecond then
            if p.window.n == Config.Security.MaxPerSecond + 1 then flag(src, 'spam', name) end
            return { ok = false }
        end
        if p.busy or (not noCooldown and now - p.last < Config.Security.ActionCooldown) then return { ok = false, error = _L('slow_down') } end

        p.busy, p.last = true, now
        local ok, res = pcall(handler, src, p, ...)
        p.busy = false
        if not ok then
            print(('^1[fortex_inventory] %s failed: %s^7'):format(name, res))
            return { ok = false, error = _L('error') }
        end
        return res or { ok = true }
    end)
end

--------------------------------------------------------------------------------
-- DROPS
--------------------------------------------------------------------------------

local function emptyGround()
    return { id = 'newdrop', type = 'newdrop', label = _L('ground'), slots = Config.Drops.Slots, maxWeight = Config.Drops.MaxWeight, items = {}, weight = 0 }
end

--- Removes a drop (bag disappears for everyone). Players looking at it see an empty ground again,
--- so dropping something new creates a new bag.
local function removeDrop(id)
    if not drops[id] then return end
    drops[id] = nil
    for viewer in pairs(Inventory.viewers(id)) do Inventory.removeViewer(id, viewer) end
    for src, p in pairs(Players) do
        if p.secondary and p.secondary.id == id then
            p.secondary = { id = 'newdrop', check = function() return true end, type = 'ground' }
            TriggerClientEvent('fortex_inventory:client:secondary', src, emptyGround())
        end
    end
    Inventory.list[id] = nil
    TriggerClientEvent('fortex_inventory:client:dropRemoved', -1, id)
end

local function createDrop(coords)
    dropSeq = dropSeq + 1
    local id = ('drop:%d'):format(dropSeq)
    local inv = Inventory.create(id, {
        type = 'drop', label = _L('ground'), slots = Config.Drops.Slots, maxWeight = Config.Drops.MaxWeight, persist = false,
        coords = coords
    })
    drops[id] = { coords = coords }
    TriggerClientEvent('fortex_inventory:client:dropAdded', -1, id, coords)
    return inv
end

local function nearestDrop(src)
    local pos, best, bestDist = coordsOf(src), nil, Config.Drops.PickupDistance
    for id, d in pairs(drops) do
        local dist = #(pos - d.coords)
        if dist <= bestDist then best, bestDist = id, dist end
    end
    return best
end

--------------------------------------------------------------------------------
-- SECONDARY INVENTORIES: who may open what (checked on open AND on every action)
--------------------------------------------------------------------------------

local function jobAllowed(src, jobs)
    if not jobs then return true end
    local name, grade = Bridge.job(src)
    return name ~= nil and jobs[name] ~= nil and grade >= jobs[name]
end

local function vehicleCapacity(veh)
    local model = GetEntityModel(veh)
    for name, cap in pairs(Config.Vehicles.Models) do
        if joaat(name) == model then return cap.slots, cap.weight end
    end
    local vtype = GetVehicleType(veh)
    local cap = Config.Vehicles.Trunk[vtype or 'automobile'] or Config.Vehicles.Trunk.automobile
    return cap.slots, cap.weight
end

local noTrunk = {}
for _, m in ipairs(Config.Vehicles.NoTrunk) do noTrunk[joaat(m)] = true end

local function isOwnedPlate(plate)
    -- only "owned" is cached: a car bought later in the session is found on its next open
    if not ownedPlates[plate] then
        local ok, found = pcall(MySQL.scalar.await, 'SELECT 1 FROM owned_vehicles WHERE plate = ? LIMIT 1', { plate })
        if ok and found ~= nil then ownedPlates[plate] = true end
    end
    return ownedPlates[plate] == true
end

local function targetAllowed(src, target)
    local tped = ped(target)
    if tped == 0 then return false end
    if #(coordsOf(src) - GetEntityCoords(tped)) > Config.Search.Distance then return false end
    local state = Player(target).state
    local dead = GetEntityHealth(tped) <= 0 or state.isDead == true or state.dead == true
    if Config.Search.Dead and dead then return true end
    local hands, cuffed = state.handsup == true, state.cuffed == true or state.handcuffed == true
    if Config.Search.HandsUp and hands then return true end
    if Config.Search.Cuffed and cuffed then return true end
    if (hands or cuffed) and Config.Search.Jobs and jobAllowed(src, Config.Search.Jobs) then return true end
    return false
end

--- Returns inventory + access check, or nil + error. Runs in a thread (database).
local openers = {}

openers.ground = function(src)
    local id = nearestDrop(src)
    if id then
        return Inventory.list[id], function() return drops[id] and #(coordsOf(src) - drops[id].coords) <= Config.Drops.PickupDistance + 1.0 end
    end
    -- nothing on the ground: an empty "new drop", created when the first item is put in
    return emptyGround(), function() return true end
end

openers.trunk = function(src, req)
    local veh = NetworkGetEntityFromNetworkId(tonumber(req.netId) or 0)
    if not veh or veh == 0 or not DoesEntityExist(veh) or GetEntityType(veh) ~= 2 then return nil, _L('no_vehicle') end
    if noTrunk[GetEntityModel(veh)] then return nil, _L('no_trunk') end
    local function near() return DoesEntityExist(veh) and #(coordsOf(src) - GetEntityCoords(veh)) <= Config.Vehicles.TrunkDistance + 3.0 end
    if not near() then return nil, _L('too_far') end
    if GetVehicleDoorLockStatus(veh) >= 2 then return nil, _L('locked') end
    local plate = trim(GetVehicleNumberPlateText(veh))
    if plate == '' then return nil, _L('no_vehicle') end
    local slots, weight = vehicleCapacity(veh)
    if slots < 1 then return nil, _L('no_trunk') end
    local inv = Inventory.load('trunk:' .. plate, { type = 'trunk', label = _L('trunk') .. ' · ' .. plate, slots = slots, maxWeight = weight, persist = isOwnedPlate(plate) })
    return inv, near
end

openers.glovebox = function(src)
    local veh = GetVehiclePedIsIn(ped(src), false)
    if not veh or veh == 0 then return nil, _L('no_vehicle') end
    local plate = trim(GetVehicleNumberPlateText(veh))
    local function inside() return GetVehiclePedIsIn(ped(src), false) == veh end
    local inv = Inventory.load('glovebox:' .. plate, { type = 'glovebox', label = _L('glovebox') .. ' · ' .. plate,
        slots = Config.Vehicles.Glovebox.slots, maxWeight = Config.Vehicles.Glovebox.weight, persist = isOwnedPlate(plate) })
    return inv, inside
end

openers.stash = function(src, req, p)
    local s = stashes[tostring(req.id)]
    if not s then return nil, _L('error') end
    if s.coords then
        local function near() return #(coordsOf(src) - s.coords) <= (s.radius or 2.0) + 1.5 end
        if not near() then return nil, _L('too_far') end
    end
    if not jobAllowed(src, s.jobs) then return nil, _L('no_access') end
    if s.owner and s.owner ~= p.identifier then return nil, _L('no_access') end
    local id = 'stash:' .. s.id .. ((s.personal and (':' .. p.identifier)) or '')
    local inv = Inventory.load(id, { type = 'stash', label = s.label, slots = s.slots, maxWeight = s.weight })
    return inv, function()
        return (not s.coords or #(coordsOf(src) - s.coords) <= (s.radius or 2.0) + 1.5) and jobAllowed(src, s.jobs)
    end
end

openers.shop = function(src, req)
    local shop = Config.ShopsEnabled and Config.Shops[tostring(req.id)]
    if shop and shop.enabled == false then shop = nil end
    local loc = shop and shop.locations[math.tointeger(tonumber(req.index)) or 0]
    if not loc then return nil, _L('error') end
    local function near() return #(coordsOf(src) - loc) <= Config.ShopDistance + 1.5 end
    if not near() then return nil, _L('too_far') end
    local items = {}
    for i, it in ipairs(shop.items) do
        if Items[it.name] and jobAllowed(src, it.jobs) then
            items[#items + 1] = { slot = i, name = it.name, count = 1, price = it.price, license = it.license, metadata = it.metadata }
        end
    end
    return { id = 'shop:' .. req.id, type = 'shop', label = shop.label, slots = #shop.items, maxWeight = 0, weight = 0, items = items, shop = shop }, near
end

openers.player = function(src, req)
    local target = tonumber(req.target)
    if not target or target == src or not Players[target] then return nil, _L('nobody_near') end
    if not targetAllowed(src, target) then return nil, _L('cant_search') end
    return Players[target].inv, function() return Players[target] ~= nil and targetAllowed(src, target) end
end

--- Resolves "player" / "secondary" from a request into an inventory, re-checking access.
local function resolve(src, p, which)
    if which == 'player' then return p.inv end
    if which ~= 'secondary' or not p.secondary then return nil end
    if not p.secondary.check() then
        p.secondary = nil
        TriggerClientEvent('fortex_inventory:client:closeSecondary', src)
        return nil
    end
    if p.secondary.id == 'newdrop' then return 'newdrop' end
    if p.secondary.type == 'shop' then return 'shop' end
    return Inventory.list[p.secondary.id]
end

local function closeSecondary(src, p)
    if not p.secondary then return end
    local id = p.secondary.id
    Inventory.removeViewer(id, src)
    p.secondary = nil
    if drops[id] and Inventory.list[id] and next(Inventory.list[id].items) == nil then removeDrop(id) end
end

--------------------------------------------------------------------------------
-- PLAYERS
--------------------------------------------------------------------------------

local syncQueued = {}
Inventory.onChange = function(inv, slots)
    local src = playerByInv[inv.id]
    if src and Players[src] then
        -- equipped weapon moved or gone: take it out of the hands
        local w = Players[src].weapon
        if w and slots[w.slot] then
            local it = inv.items[w.slot]
            if not it or it.name ~= w.name or not it.metadata or it.metadata.serial ~= w.serial then
                Players[src].weapon = nil
                TriggerClientEvent('fortex_inventory:client:disarm', src)
            end
        end
        if not syncQueued[src] then
            syncQueued[src] = true
            SetTimeout(150, function()
                syncQueued[src] = nil
                if Players[src] then Bridge.afterChange(src, Players[src].inv) end
            end)
        end
    end
    if drops[inv.id] and next(inv.items) == nil then
        -- the last item was taken: the bag disappears right away
        removeDrop(inv.id)
    end
end

local function loadPlayer(src, identifier)
    if Players[src] or not identifier then return end
    local id = 'player:' .. identifier
    local inv = Inventory.load(id, { type = 'player', label = Bridge.name(src), slots = Config.Player.Slots, maxWeight = Config.Player.MaxWeight, owner = identifier })
    inv.label = Bridge.name(src)
    Players[src] = { inv = inv, identifier = identifier, window = { t = 0, n = 0 }, last = 0 }
    playerByInv[id] = src
    Inventory.addViewer(id, src)

    if inv.fresh then
        -- first time with this inventory: take over money, items and weapons from before
        inv.fresh = false
        local moved, maxWeight = 0, inv.maxWeight
        inv.maxWeight = math.huge -- nothing is lost because of weight while moving old items over
        for _, it in ipairs(Bridge.legacyData(identifier)) do
            if Items[it.name] and it.count > 0 then
                local ok = Inventory.addItem(inv, it.name, it.count, Inventory.newMeta(it.name, it.metadata))
                if ok then moved = moved + 1
                else print(('^3[fortex_inventory] %s: no free slot for %dx %s while moving old items^7'):format(identifier, it.count, it.name)) end
            end
        end
        inv.maxWeight = maxWeight
        if moved > 0 then print(('[fortex_inventory] moved %d items of %s into the new inventory'):format(moved, identifier)) end
        inv.changed = true
    end
    Bridge.afterChange(src, inv)
    TriggerClientEvent('fortex_inventory:client:loaded', src)
end

local function unloadPlayer(src)
    local p = Players[src]
    if not p then return end
    closeSecondary(src, p)
    -- close the inventory for anyone who was searching this player
    for viewer in pairs(Inventory.viewers(p.inv.id)) do
        if viewer ~= src and Players[viewer] then
            Players[viewer].secondary = nil
            TriggerClientEvent('fortex_inventory:client:closeSecondary', viewer)
        end
    end
    playerByInv[p.inv.id] = nil
    Inventory.unload(p.inv.id)
    Players[src] = nil
    Bridge.forget(src)
end

AddEventHandler('esx:playerLoaded', function(src, xPlayer)
    CreateThread(function() loadPlayer(src, xPlayer and xPlayer.identifier or Bridge.identifier(src)) end)
end)
AddEventHandler('esx:playerDropped', function(src) unloadPlayer(src) end)
AddEventHandler('esx:playerLogout', function(src) unloadPlayer(src) end)
AddEventHandler('playerDropped', function() unloadPlayer(source) end)

--------------------------------------------------------------------------------
-- CALLBACKS
--------------------------------------------------------------------------------

local function clientItems()
    local out, usable = {}, Bridge.usableList()
    for name, d in pairs(Items) do
        out[name] = {
            label = d.label, weight = d.weight, stack = d.stack, close = d.close, description = d.description,
            weapon = d.weapon or nil, ammo = d.ammo, usable = d.use ~= nil or d.weapon == true or name == 'clothing' or usable[name] == true
        }
    end
    return out
end

lib.callback.register('fortex_inventory:init', function(src)
    local p = Players[src]
    local list = {}
    for id, d in pairs(drops) do list[#list + 1] = { id = id, coords = d.coords } end
    local stashList = {}
    for id, s in pairs(stashes) do
        if s.coords then stashList[#stashList + 1] = { id = id, label = s.label, coords = s.coords, radius = s.radius or 2.0 } end
    end
    return {
        items = clientItems(),
        player = p and Inventory.payload(p.inv) or nil,
        drops = list,
        stashes = stashList,
        locale = LocaleUI(),
        accent = Config.Accent,
        name = Bridge.name(src)
    }
end)

action('open', function(src, p, req)
    req = type(req) == 'table' and req or {}
    local kind = tostring(req.type or 'ground')
    local opener = openers[kind]
    if not opener then flag(src, 'open', kind) return { ok = false } end

    closeSecondary(src, p)
    local inv, check = opener(src, req, p)
    if not inv then return { ok = false, error = check } end

    p.secondary = { id = inv.id, check = check, type = kind, shop = inv.shop }
    local plain = inv.id == 'newdrop' or kind == 'shop'
    if not plain then Inventory.addViewer(inv.id, src) end
    if inv.shop then inv.shop = nil end
    return { ok = true, player = Inventory.payload(p.inv), secondary = plain and inv or Inventory.payload(inv) }
end)

RegisterNetEvent('fortex_inventory:server:close', function()
    local src = source
    local p = Players[src]
    if p then closeSecondary(src, p) end
end)

action('move', function(src, p, data)
    if type(data) ~= 'table' then return { ok = false } end
    local fromSlot, toSlot = math.tointeger(tonumber(data.fromSlot)), math.tointeger(tonumber(data.toSlot))
    local count = math.tointeger(tonumber(data.count))
    if not fromSlot or (data.toSlot ~= nil and not toSlot) or (data.count ~= nil and not count) then flag(src, 'move', 'bad numbers') return { ok = false } end

    local from = resolve(src, p, data.from)
    local to = resolve(src, p, data.to)
    if not from or not to then return { ok = false, error = _L('too_far') } end
    if from == 'newdrop' then return { ok = false } end
    -- shops only sell through "buy"; nothing can be moved into or out of them
    if from == 'shop' or to == 'shop' then flag(src, 'move', 'shop') return { ok = false } end

    if to == 'newdrop' then
        -- first item on the ground creates the drop where the player stands
        local c = coordsOf(src)
        to = createDrop(vec3(c.x, c.y, c.z - 0.95))
        p.secondary = { id = to.id, check = function() return drops[to.id] and #(coordsOf(src) - drops[to.id].coords) <= Config.Drops.PickupDistance + 1.0 end, type = 'ground' }
        Inventory.addViewer(to.id, src)
        TriggerClientEvent('fortex_inventory:client:secondary', src, Inventory.payload(to))
        toSlot = toSlot or 1
    end

    local ok, err
    if toSlot then
        ok, err = Inventory.move(from, fromSlot, to, toSlot, count)
    else
        ok, err = Inventory.quickMove(from, fromSlot, to, count)
    end
    if not ok then
        if err == 'no_item' or err == 'invalid_slot' or err == 'invalid_amount' then flag(src, 'move', err) end
        return { ok = false, error = _L(err) }
    end
    return { ok = true }
end)

--------------------------------------------------------------------------------
-- SHOPS: price, license and job come from the server config, payment is taken before the item is given
--------------------------------------------------------------------------------

action('buy', function(src, p, data)
    if type(data) ~= 'table' or not p.secondary or p.secondary.type ~= 'shop' then return { ok = false } end
    if not p.secondary.check() then return { ok = false, error = _L('too_far') } end
    local shop = p.secondary.shop
    local index = math.tointeger(tonumber(data.slot))
    local entry = shop and index and shop.items[index]
    local count = math.tointeger(tonumber(data.count)) or 1
    if not entry or not Items[entry.name] or count < 1 or count > 1000 then flag(src, 'buy', 'invalid') return { ok = false } end
    if not jobAllowed(src, entry.jobs) then return { ok = false, error = _L('no_access') } end
    if entry.license and not Bridge.hasLicense(p.identifier, entry.license) then return { ok = false, error = _L('no_license') } end
    if Items[entry.name].weapon and not Items[entry.name].stack and count > 10 then count = 10 end

    local toSlot = math.tointeger(tonumber(data.toSlot))
    if toSlot and (toSlot < 1 or toSlot > p.inv.slots) then toSlot = nil end
    local meta = Inventory.newMeta(entry.name, entry.metadata)
    local fits, why = Inventory.canAdd(p.inv, entry.name, count, meta, toSlot)
    if not fits and toSlot then toSlot = nil; fits, why = Inventory.canAdd(p.inv, entry.name, count, meta) end
    if not fits then return { ok = false, error = _L(why) } end

    local total = entry.price * count
    local cash = Config.Accounts.money or 'money'
    if data.pay == 'bank' then
        if not Bridge.payBank(src, total, ('Shop: %s'):format(shop.label)) then return { ok = false, error = _L('no_money') } end
    else
        if Inventory.count(p.inv, cash) < total then return { ok = false, error = _L('no_money') } end
        Inventory.removeItem(p.inv, cash, total)
        -- paying may have freed the slot or the weight: check the space again
        if not Inventory.canAdd(p.inv, entry.name, count, meta, toSlot) then toSlot = nil end
    end

    local given = 0
    if Items[entry.name].stack then
        if Inventory.addItem(p.inv, entry.name, count, meta, toSlot) then given = count end
    else
        for i = 1, count do
            if not Inventory.addItem(p.inv, entry.name, 1, i == 1 and meta or Inventory.newMeta(entry.name, entry.metadata), i == 1 and toSlot or nil) then break end
            given = i
        end
    end
    if given < count then
        -- should not happen (checked above), but never take money without giving the item
        local back = entry.price * (count - given)
        if data.pay == 'bank' then Bridge.refundBank(src, back, 'Shop refund') else Inventory.addItem(p.inv, cash, back) end
        if given == 0 then return { ok = false, error = _L('no_space') } end
        count, total = given, entry.price * given
    end
    return { ok = true, text = _L('bought', count, Items[entry.name].label, total) }
end)

--------------------------------------------------------------------------------
-- USE
--------------------------------------------------------------------------------

action('use', function(src, p, slot)
    slot = math.tointeger(tonumber(slot))
    local it = slot and p.inv.items[slot]
    if not it then return { ok = false } end
    local def = Items[it.name]

    if def.weapon then
        if p.weapon and p.weapon.slot == slot then
            p.weapon = nil
            return { ok = true, holster = true }
        end
        local meta = it.metadata or {}
        if not meta.serial then
            meta = Inventory.newMeta(it.name, meta)
            Inventory.setMetadata(p.inv, slot, meta)
        end
        p.weapon = { slot = slot, name = it.name, serial = meta.serial }
        return { ok = true, weapon = { name = it.name, ammo = meta.ammo or 0, ammoItem = def.ammo } }
    end

    if it.name == 'clothing' then
        -- removed only after the client put it on (a piece for the other body stays in the inventory)
        local meta = Inventory.copy(it.metadata)
        if not meta or not meta.key then return { ok = false } end
        return { ok = true, clothing = meta, slot = slot, close = false }
    end

    if Bridge.isUsable(it.name) then
        Bridge.useItem(src, it.name, { name = it.name, count = it.count, slot = slot, metadata = it.metadata })
        return { ok = true, close = def.close }
    end

    if def.use then
        p.pending = { slot = slot, name = it.name, started = GetGameTimer(), duration = def.use.duration or 0 }
        return { ok = true, close = def.close, progress = {
            label = def.use.label, icon = def.use.icon, duration = def.use.duration or 0, anim = def.use.anim, prop = def.use.prop
        } }
    end
    return { ok = false, error = _L('not_usable') }
end)

--- The client finished the progress bar of an item use.
action('useDone', function(src, p, completed)
    local pend = p.pending
    p.pending = nil
    if not pend or completed ~= true then return { ok = false } end
    -- the progress bar can't be skipped: the server measured how long it took
    if GetGameTimer() - pend.started < pend.duration * 0.9 then flag(src, 'use', 'too fast') return { ok = false } end
    local it = p.inv.items[pend.slot]
    if not it or it.name ~= pend.name then return { ok = false } end

    local def = Items[pend.name]
    if def.consume > 0 and not Inventory.removeItem(p.inv, pend.name, def.consume, nil, pend.slot) then return { ok = false } end
    for status, value in pairs(def.use.status or {}) do
        TriggerClientEvent('esx_status:add', src, status, value)
    end
    return { ok = true, heal = def.use.heal }
end)

--------------------------------------------------------------------------------
-- GIVE
--------------------------------------------------------------------------------

action('give', function(src, p, data)
    if type(data) ~= 'table' then return { ok = false } end
    local slot, target = math.tointeger(tonumber(data.slot)), tonumber(data.target)
    local it = slot and p.inv.items[slot]
    if not it then return { ok = false } end
    local count = math.tointeger(tonumber(data.count)) or it.count
    if count < 1 or count > it.count then return { ok = false, error = _L('invalid_amount') } end

    local t = target and Players[target]
    if not t or target == src then return { ok = false, error = _L('nobody_near') } end
    if #(coordsOf(src) - coordsOf(target)) > Config.Give.Distance then return { ok = false, error = _L('too_far') } end

    local free = Inventory.quickMove(p.inv, slot, t.inv, count)
    if not free then return { ok = false, error = _L('target_full') } end
    TriggerClientEvent('fortex_inventory:client:notify', target, _L('received', count, Items[it.name].label))
    return { ok = true }
end)

--------------------------------------------------------------------------------
-- CLOTHING
--------------------------------------------------------------------------------

local clothingKeys = { hat = true, glasses = true, ears = true, watch = true, mask = true, chain = true, torso = true, vest = true, bag = true, gloves = true, pants = true, shoes = true }

action('takeOff', function(src, p, data)
    if not Config.Clothing.Enabled or type(data) ~= 'table' or not clothingKeys[data.key] then return { ok = false } end
    -- only plain numbers are kept: the piece is purely visual and can't create value
    local function nums(list, max)
        local out = {}
        if type(list) ~= 'table' then return out end
        for i = 1, math.min(#list, max) do
            local e = list[i]
            if type(e) == 'table' then
                local a, b, c = math.tointeger(tonumber(e[1])), math.tointeger(tonumber(e[2])), math.tointeger(tonumber(e[3]))
                if a and b and c then out[#out + 1] = { a, b, c } end
            end
        end
        return out
    end
    local meta = {
        key = data.key,
        label = _L('cloth_' .. data.key),
        comps = nums(data.comps, 3),
        props = nums(data.props, 1),
        female = data.female == true
    }
    if #meta.comps == 0 and #meta.props == 0 then return { ok = false } end
    local ok, err = Inventory.addItem(p.inv, 'clothing', 1, meta)
    if not ok then return { ok = false, error = _L(err) } end
    return { ok = true }
end)

action('wear', function(src, p, slot)
    slot = math.tointeger(tonumber(slot))
    local it = slot and p.inv.items[slot]
    if not it or it.name ~= 'clothing' then return { ok = false } end
    Inventory.removeItem(p.inv, 'clothing', 1, nil, slot)
    return { ok = true }
end, { noCooldown = true })

--------------------------------------------------------------------------------
-- WEAPONS
--------------------------------------------------------------------------------

-- The client reports the ammo left in the gun. It can only go DOWN, never up.
RegisterNetEvent('fortex_inventory:server:ammo', function(ammo)
    local src = source
    local p = Players[src]
    ammo = math.tointeger(tonumber(ammo))
    if not p or not p.weapon or not ammo then return end
    local it = p.inv.items[p.weapon.slot]
    if not it or it.name ~= p.weapon.name then return end
    local meta = Inventory.copy(it.metadata or {})
    local new = math.max(0, math.min(meta.ammo or 0, ammo))
    if new ~= (meta.ammo or 0) then
        meta.ammo = new
        Inventory.setMetadata(p.inv, p.weapon.slot, meta)
    end
end)

RegisterNetEvent('fortex_inventory:server:holster', function()
    local p = Players[source]
    if p then p.weapon = nil end
end)

action('reload', function(src, p)
    local w = p.weapon
    local it = w and p.inv.items[w.slot]
    if not it or it.name ~= w.name then return { ok = false } end
    local def = Items[it.name]
    if not def.ammo then return { ok = false } end
    local meta = Inventory.copy(it.metadata or {})
    local need = (def.clip or 12) - (meta.ammo or 0)
    local have = Inventory.count(p.inv, def.ammo)
    local take = math.min(need, have)
    if take <= 0 then return { ok = false, error = have == 0 and _L('no_ammo') or nil } end
    Inventory.removeItem(p.inv, def.ammo, take)
    meta.ammo = (meta.ammo or 0) + take
    -- the slot may have moved while removing ammo: find the weapon by serial
    for s, i in pairs(p.inv.items) do
        if i.name == w.name and i.metadata and i.metadata.serial == w.serial then
            Inventory.setMetadata(p.inv, s, meta)
            w.slot = s
            break
        end
    end
    return { ok = true, ammo = meta.ammo }
end)

--------------------------------------------------------------------------------
-- STASHES
--------------------------------------------------------------------------------

local function registerStash(id, label, slots, weight, owner, jobs, coords, radius, personal)
    id = tostring(id)
    stashes[id] = {
        id = id, label = label or id, slots = math.max(1, tonumber(slots) or 30), weight = math.max(0, tonumber(weight) or 100000),
        owner = owner, jobs = jobs, coords = coords and vec3(coords.x, coords.y, coords.z) or nil, radius = radius, personal = personal == true
    }
    return true
end

for _, s in ipairs(Config.Stashes) do
    registerStash(s.id, s.label, s.slots, s.weight, nil, s.jobs, s.coords, s.radius, s.personal)
end

--------------------------------------------------------------------------------
-- EXPORTS (server only - a cheater can't call these from his client)
--------------------------------------------------------------------------------

local function invFrom(target)
    if type(target) == 'number' then return InventoryOf(target) end
    return Inventory.list[tostring(target)]
end

exports('AddItem', function(target, name, count, metadata, slot)
    local inv = invFrom(target)
    if not inv then return false, 'no_inventory' end
    return Inventory.addItem(inv, name, count or 1, Inventory.newMeta(name, metadata), slot)
end)
exports('RemoveItem', function(target, name, count, metadata, slot)
    local inv = invFrom(target)
    if not inv then return false, 'no_inventory' end
    return Inventory.removeItem(inv, name, count or 1, metadata, slot)
end)
exports('GetItemCount', function(target, name, metadata)
    local inv = invFrom(target)
    return inv and Inventory.count(inv, name, metadata) or 0
end)
exports('CanCarryItem', function(target, name, count, metadata)
    local inv = invFrom(target)
    return inv ~= nil and Inventory.canCarry(inv, name, count or 1, metadata)
end)
exports('GetInventory', function(target)
    local inv = invFrom(target)
    return inv and Inventory.payload(inv) or nil
end)
exports('ClearInventory', function(target)
    local inv = invFrom(target)
    if inv then Inventory.clear(inv) return true end
    return false
end)
exports('SetMetadata', function(target, slot, metadata)
    local inv = invFrom(target)
    return inv ~= nil and Inventory.setMetadata(inv, slot, metadata)
end)
exports('GetItems', function() return Items end)
exports('RegisterStash', registerStash)
--- Opens a stash for a player from another script (e.g. a house script after its own checks)
exports('OpenStash', function(src, id)
    TriggerClientEvent('fortex_inventory:client:open', src, { type = 'stash', id = tostring(id) })
end)

--------------------------------------------------------------------------------
-- START / SAVE / STOP
--------------------------------------------------------------------------------

CreateThread(function()
    if not Bridge.setup() then return end
    local added = Bridge.importItems()
    if added > 0 then print(('[fortex_inventory] imported %d items from the ESX items table'):format(added)) end

    -- players already online (resource started late)
    for _, src in ipairs(GetPlayers()) do
        src = tonumber(src)
        local identifier = Bridge.identifier(src)
        if identifier then loadPlayer(src, identifier) end
    end
end)

CreateThread(function()
    while true do
        Wait(Config.SaveInterval * 60000)
        local n = Inventory.saveAll(false)
        if n > 0 then print(('[fortex_inventory] saved %d inventories'):format(n)) end

        -- old drops nobody touched
        if Config.Drops.Lifetime > 0 then
            local limit = os.time() - Config.Drops.Lifetime * 60
            for id in pairs(drops) do
                local inv = Inventory.list[id]
                if inv and inv.touched < limit and next(Inventory.viewers(id)) == nil then removeDrop(id) end
            end
        end
        -- vehicle inventories nobody looks at are freed from memory
        for id, inv in pairs(Inventory.list) do
            if inv.persist and (inv.type == 'trunk' or inv.type == 'glovebox' or inv.type == 'stash') and next(Inventory.viewers(id)) == nil and not inv.changed then
                Inventory.list[id] = nil
            end
        end
    end
end)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    Inventory.saveAll(true)
end)

lib.addCommand('saveinv', { help = 'Save all inventories now', restricted = 'group.admin' }, function(src)
    local n = Inventory.saveAll(false)
    print(('[fortex_inventory] saved %d inventories'):format(n))
end)
