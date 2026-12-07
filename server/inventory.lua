--[[
    Inventory core. Everything that changes items goes through this file and runs on the server only.
    All operations are synchronous (no waits between check and change), so two requests can never
    interleave and duplicate an item.
]]

Inventory = {}
Inventory.list = {}      -- [id] = inventory
local viewers = {}       -- [id] = { [src] = true }

local DB = 'fortex_inventories'

--------------------------------------------------------------------------------
-- HELPERS
--------------------------------------------------------------------------------

local function deepEqual(a, b)
    if a == b then return true end
    if type(a) ~= 'table' or type(b) ~= 'table' then return false end
    for k, v in pairs(a) do if not deepEqual(v, b[k]) then return false end end
    for k in pairs(b) do if a[k] == nil then return false end end
    return true
end
Inventory.deepEqual = deepEqual

local function copy(t)
    if type(t) ~= 'table' then return t end
    local out = {}
    for k, v in pairs(t) do out[k] = copy(v) end
    return out
end
Inventory.copy = copy

--- Empty metadata is stored as nil so plain items always stack.
local function cleanMeta(meta)
    if type(meta) ~= 'table' or next(meta) == nil then return nil end
    return meta
end

--- Metadata every new item of this kind gets (weapons: serial + ammo)
function Inventory.newMeta(name, meta)
    local def = Items[name]
    if def and def.weapon then
        meta = copy(meta) or {}
        meta.ammo = math.max(0, math.floor(tonumber(meta.ammo) or 0))
        if not meta.serial then
            meta.serial = ('%s%06d'):format(string.char(math.random(65, 90), math.random(65, 90)), math.random(0, 999999))
        end
    end
    return meta
end

function Inventory.itemWeight(name, count, meta)
    local def = Items[name]
    if not def then return 0 end
    return def.weight * count + ((meta and tonumber(meta.weight)) or 0)
end

function Inventory.recalc(inv)
    local w = 0
    for _, it in pairs(inv.items) do w = w + Inventory.itemWeight(it.name, it.count, it.metadata) end
    inv.weight = w
    return w
end

--- Serialise for the client (only what the UI needs)
function Inventory.payload(inv)
    local items = {}
    for slot, it in pairs(inv.items) do
        items[#items + 1] = { slot = slot, name = it.name, count = it.count, metadata = it.metadata }
    end
    return {
        id = inv.id, type = inv.type, label = inv.label,
        slots = inv.slots, maxWeight = inv.maxWeight, weight = inv.weight,
        items = items
    }
end

--------------------------------------------------------------------------------
-- CREATE / LOAD / SAVE
--------------------------------------------------------------------------------

--- opts: { type, label, slots, maxWeight, owner, persist, coords }
function Inventory.create(id, opts, items)
    local inv = {
        id = id,
        type = opts.type,
        label = opts.label or id,
        slots = opts.slots,
        maxWeight = opts.maxWeight,
        owner = opts.owner,
        coords = opts.coords,
        persist = opts.persist ~= false,
        items = {},
        weight = 0,
        changed = false,
        touched = os.time()
    }
    for slot, it in pairs(items or {}) do
        slot = tonumber(slot) or tonumber(it.slot)
        if slot and slot >= 1 and slot <= inv.slots and Items[it.name] and tonumber(it.count) and it.count > 0 then
            inv.items[slot] = { name = it.name, count = math.floor(it.count), metadata = cleanMeta(it.metadata) }
        end
    end
    Inventory.recalc(inv)
    Inventory.list[id] = inv
    return inv
end

--- Loads from the database or returns the cached inventory. Must run in a thread.
function Inventory.load(id, opts)
    local inv = Inventory.list[id]
    if inv then
        -- capacity may come from config changes / vehicle type
        if opts.slots then inv.slots = opts.slots end
        if opts.maxWeight then inv.maxWeight = opts.maxWeight end
        return inv
    end
    local items
    if opts.persist ~= false then
        local raw = MySQL.scalar.await(('SELECT data FROM %s WHERE id = ?'):format(DB), { id })
        if raw then
            local ok, decoded = pcall(json.decode, raw)
            if ok and type(decoded) == 'table' then items = decoded end
        end
    end
    -- another request may have loaded it while we waited for the database
    if Inventory.list[id] then return Inventory.list[id] end
    local inv = Inventory.create(id, opts, items)
    inv.fresh = items == nil
    return inv
end

local function serialise(inv)
    local out = {}
    for slot, it in pairs(inv.items) do
        out[#out + 1] = { slot = slot, name = it.name, count = it.count, metadata = it.metadata }
    end
    return json.encode(out)
end

function Inventory.save(inv)
    if not inv.persist or not inv.changed then return end
    inv.changed = false
    MySQL.prepare(('INSERT INTO %s (id, data) VALUES (?, ?) ON DUPLICATE KEY UPDATE data = VALUES(data)'):format(DB),
        { inv.id, serialise(inv) })
end

--- Saves every changed inventory in one transaction (interval + resource stop)
function Inventory.saveAll(sync)
    local queries = {}
    for _, inv in pairs(Inventory.list) do
        if inv.persist and inv.changed then
            inv.changed = false
            queries[#queries + 1] = {
                query = ('INSERT INTO %s (id, data) VALUES (?, ?) ON DUPLICATE KEY UPDATE data = VALUES(data)'):format(DB),
                values = { inv.id, serialise(inv) }
            }
        end
    end
    if #queries == 0 then return 0 end
    if sync then MySQL.transaction.await(queries) else MySQL.transaction(queries) end
    return #queries
end

function Inventory.unload(id)
    local inv = Inventory.list[id]
    if not inv then return end
    Inventory.save(inv)
    Inventory.list[id] = nil
    viewers[id] = nil
end

--------------------------------------------------------------------------------
-- VIEWERS + SYNC
--------------------------------------------------------------------------------

function Inventory.addViewer(id, src) viewers[id] = viewers[id] or {}; viewers[id][src] = true end
function Inventory.removeViewer(id, src) if viewers[id] then viewers[id][src] = nil end end
function Inventory.viewers(id) return viewers[id] or {} end

--- Sends the changed slots to everyone looking at this inventory.
function Inventory.sync(inv, slots)
    local changes = {}
    for slot in pairs(slots) do
        local it = inv.items[slot]
        changes[#changes + 1] = it and { slot = slot, name = it.name, count = it.count, metadata = it.metadata } or { slot = slot }
    end
    local data = { id = inv.id, weight = inv.weight, maxWeight = inv.maxWeight, changes = changes }
    for src in pairs(viewers[inv.id] or {}) do
        TriggerClientEvent('fortex_inventory:client:update', src, data)
    end
    if Inventory.onChange then Inventory.onChange(inv, slots) end
end

local function touch(inv, slots)
    inv.changed = true
    inv.touched = os.time()
    Inventory.recalc(inv)
    Inventory.sync(inv, slots)
end
Inventory.touch = touch

--------------------------------------------------------------------------------
-- QUERIES
--------------------------------------------------------------------------------

function Inventory.count(inv, name, meta)
    local n = 0
    for _, it in pairs(inv.items) do
        if it.name == name and (meta == nil or deepEqual(it.metadata, cleanMeta(meta))) then n = n + it.count end
    end
    return n
end

function Inventory.firstSlot(inv, name, meta)
    for slot = 1, inv.slots do
        local it = inv.items[slot]
        if it and it.name == name and (meta == nil or deepEqual(it.metadata, cleanMeta(meta))) then return slot, it end
    end
end

function Inventory.canCarry(inv, name, count, meta)
    if not Items[name] then return false end
    return inv.weight + Inventory.itemWeight(name, count, meta) <= inv.maxWeight
end

--- Plans where `count` items would go. Returns list of { slot, add } or nil.
local function planAdd(inv, name, count, meta, preferSlot)
    local def = Items[name]
    local plan, left = {}, count
    meta = cleanMeta(meta)

    if preferSlot then
        local it = inv.items[preferSlot]
        if preferSlot < 1 or preferSlot > inv.slots then return nil end
        if not it then
            if def.stack then return { { slot = preferSlot, add = count } } end
            if count == 1 then return { { slot = preferSlot, add = 1 } } end
        elseif def.stack and it.name == name and deepEqual(it.metadata, meta) then
            return { { slot = preferSlot, add = count } }
        end
        return nil
    end

    if def.stack then
        for slot = 1, inv.slots do
            local it = inv.items[slot]
            if it and it.name == name and deepEqual(it.metadata, meta) then
                return { { slot = slot, add = count } }
            end
        end
        for slot = 1, inv.slots do
            if not inv.items[slot] then return { { slot = slot, add = count } } end
        end
        return nil
    end

    for slot = 1, inv.slots do
        if left == 0 then break end
        if not inv.items[slot] then
            plan[#plan + 1] = { slot = slot, add = 1 }
            left = left - 1
        end
    end
    return left == 0 and plan or nil
end

--------------------------------------------------------------------------------
-- CHANGES (all checks first, then apply)
--------------------------------------------------------------------------------

--- Adds items. Returns true or false, reason ('invalid_item' | 'too_heavy' | 'no_space').
function Inventory.addItem(inv, name, count, meta, slot)
    count = math.floor(tonumber(count) or 0)
    if count < 1 or not Items[name] then return false, 'invalid_item' end
    meta = cleanMeta(copy(meta))
    if not Inventory.canCarry(inv, name, count, meta) then return false, 'too_heavy' end
    local plan = planAdd(inv, name, count, meta, slot)
    if not plan then return false, 'no_space' end

    local changed = {}
    for _, p in ipairs(plan) do
        local it = inv.items[p.slot]
        if it then it.count = it.count + p.add
        else inv.items[p.slot] = { name = name, count = p.add, metadata = Items[name].stack and meta or copy(meta) } end
        changed[p.slot] = true
    end
    touch(inv, changed)
    return true, plan[1].slot
end

--- Removes items (from a given slot or anywhere). Returns true or false, reason.
function Inventory.removeItem(inv, name, count, meta, slot)
    count = math.floor(tonumber(count) or 0)
    if count < 1 then return false, 'invalid_amount' end
    meta = meta and cleanMeta(meta)

    if slot then
        local it = inv.items[slot]
        if not it or it.name ~= name or it.count < count then return false, 'not_enough' end
        if meta and not deepEqual(it.metadata, meta) then return false, 'not_enough' end
        it.count = it.count - count
        if it.count == 0 then inv.items[slot] = nil end
        touch(inv, { [slot] = true })
        return true
    end

    if Inventory.count(inv, name, meta) < count then return false, 'not_enough' end
    local left, changed = count, {}
    for s = inv.slots, 1, -1 do
        local it = inv.items[s]
        if left == 0 then break end
        if it and it.name == name and (meta == nil or deepEqual(it.metadata, meta)) then
            local take = math.min(left, it.count)
            it.count = it.count - take
            left = left - take
            if it.count == 0 then inv.items[s] = nil end
            changed[s] = true
        end
    end
    touch(inv, changed)
    return true
end

--- Sets the total amount of an item (used for money accounts).
function Inventory.setCount(inv, name, count)
    count = math.max(0, math.floor(tonumber(count) or 0))
    local have = Inventory.count(inv, name)
    if count > have then return Inventory.addItem(inv, name, count - have) end
    if count < have then return Inventory.removeItem(inv, name, have - count) end
    return true
end

function Inventory.setMetadata(inv, slot, meta)
    local it = inv.items[slot]
    if not it then return false end
    it.metadata = cleanMeta(meta)
    touch(inv, { [slot] = true })
    return true
end

function Inventory.clear(inv)
    local changed = {}
    for slot in pairs(inv.items) do changed[slot] = true end
    inv.items = {}
    touch(inv, changed)
end

--[[
    Moves `count` items from one slot to another, also between two inventories.
    - empty target: moves (part of) the stack
    - same item + same metadata + stackable: merges
    - different item: swaps, only when the whole stack is moved
    Weight limits are checked for both inventories before anything changes.
]]
function Inventory.move(from, fromSlot, to, toSlot, count)
    local item = from.items[fromSlot]
    if not item then return false, 'no_item' end
    if toSlot < 1 or toSlot > to.slots then return false, 'invalid_slot' end
    count = math.floor(tonumber(count) or item.count)
    if count < 1 or count > item.count then return false, 'invalid_amount' end
    if from == to and fromSlot == toSlot then return false, 'same_slot' end

    local def = Items[item.name]
    local target = to.items[toSlot]
    local moveWeight = Inventory.itemWeight(item.name, count, item.metadata)

    if not target then
        if from ~= to and to.weight + moveWeight > to.maxWeight then return false, 'too_heavy' end
        to.items[toSlot] = { name = item.name, count = count, metadata = copy(item.metadata) }
        item.count = item.count - count
        if item.count == 0 then from.items[fromSlot] = nil end

    elseif target.name == item.name and def.stack and deepEqual(target.metadata, item.metadata) then
        if from ~= to and to.weight + moveWeight > to.maxWeight then return false, 'too_heavy' end
        target.count = target.count + count
        item.count = item.count - count
        if item.count == 0 then from.items[fromSlot] = nil end

    else
        if count ~= item.count then return false, 'swap_partial' end
        if from ~= to then
            local targetWeight = Inventory.itemWeight(target.name, target.count, target.metadata)
            if to.weight - targetWeight + moveWeight > to.maxWeight then return false, 'too_heavy' end
            if from.weight - moveWeight + targetWeight > from.maxWeight then return false, 'too_heavy' end
        end
        from.items[fromSlot], to.items[toSlot] = target, item
    end

    if from == to then
        touch(from, { [fromSlot] = true, [toSlot] = true })
    else
        touch(from, { [fromSlot] = true })
        touch(to, { [toSlot] = true })
    end
    return true
end

--- Would `count` items fit (weight + free slots)?
function Inventory.canAdd(inv, name, count, meta, slot)
    if not Inventory.canCarry(inv, name, count, meta) then return false, 'too_heavy' end
    if not planAdd(inv, name, count, cleanMeta(meta), slot) then return false, 'no_space' end
    return true
end

--- Moves into the first slot that fits (shift + click)
function Inventory.quickMove(from, fromSlot, to, count)
    local item = from.items[fromSlot]
    if not item then return false, 'no_item' end
    local plan = planAdd(to, item.name, count or item.count, item.metadata)
    if not plan then return false, 'no_space' end
    return Inventory.move(from, fromSlot, to, plan[1].slot, count)
end
