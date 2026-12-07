--[[
    ESX Legacy bridge.
    - replaces the inventory / money / weapon functions of xPlayer (ESX player function overrides),
      so every ESX script that calls xPlayer.addInventoryItem, xPlayer.getMoney, xPlayer.addWeapon, ...
      works with this inventory
    - keeps the ESX accounts `money` / `black_money` in sync with the cash items
    - imports items that only exist in the ESX `items` table
]]

local ESX = exports.es_extended:getSharedObject()
Bridge = { ESX = ESX }

local origSetAccount = {}   -- [src] = original xPlayer.setAccountMoney
local mirrored = {}         -- [src] = { account = amount }
local accountOf = {}        -- item name -> account name
for account, item in pairs(Config.Accounts) do accountOf[item] = account end

function Bridge.player(src) return ESX.GetPlayerFromId(src) end

function Bridge.identifier(src)
    local x = ESX.GetPlayerFromId(src)
    return x and x.identifier or nil
end

function Bridge.name(src)
    local x = ESX.GetPlayerFromId(src)
    if not x then return GetPlayerName(src) end
    local ok, name = pcall(function() return x.getName() end)
    return ok and name or GetPlayerName(src)
end

function Bridge.job(src)
    local x = ESX.GetPlayerFromId(src)
    local job = x and x.job
    if not job then return nil, 0 end
    return job.name, tonumber(job.grade) or 0
end

--- Card payments use the ESX bank account
function Bridge.payBank(src, amount, reason)
    local x = ESX.GetPlayerFromId(src)
    local acc = x and x.getAccount('bank')
    if not acc or acc.money < amount then return false end
    x.removeAccountMoney('bank', amount, reason)
    return true
end

function Bridge.refundBank(src, amount, reason)
    local x = ESX.GetPlayerFromId(src)
    if x then x.addAccountMoney('bank', amount, reason) end
end

function Bridge.hasLicense(identifier, license)
    local ok, found = pcall(MySQL.scalar.await, 'SELECT 1 FROM user_licenses WHERE type = ? AND owner = ? LIMIT 1', { license, identifier })
    return ok and found ~= nil
end

function Bridge.usableList()
    local ok, usable = pcall(ESX.GetUsableItems)
    return ok and type(usable) == 'table' and usable or {}
end

function Bridge.isUsable(name)
    return Bridge.usableList()[name] == true
end

function Bridge.useItem(src, name, item)
    ESX.UseItem(src, name, item)
end

--- ESX format of the inventory for ESX.PlayerData.inventory and getInventory()
local function esxList(inv, minimal)
    local totals = {}
    for _, it in pairs(inv.items) do totals[it.name] = (totals[it.name] or 0) + it.count end
    if minimal then return totals end
    local list, usable = {}, Bridge.usableList()
    for name, count in pairs(totals) do
        local def = Items[name]
        list[#list + 1] = {
            name = name, count = count, label = def.label, weight = def.weight / 1000,
            usable = def.use ~= nil or usable[name] == true, rare = false, canRemove = true
        }
    end
    return list
end

--- Called (debounced) after the inventory of a player changed
function Bridge.afterChange(src, inv)
    local orig = origSetAccount[src]
    mirrored[src] = mirrored[src] or {}
    if orig then
        for account, item in pairs(Config.Accounts) do
            local amount = Inventory.count(inv, item)
            if mirrored[src][account] ~= amount then
                mirrored[src][account] = amount
                pcall(orig, account, amount, 'fortex_inventory')
            end
        end
    end
    TriggerClientEvent('esx:setPlayerData', src, 'inventory', esxList(inv))
end

function Bridge.forget(src)
    origSetAccount[src] = nil
    mirrored[src] = nil
end

--- Reads what the player had before this inventory (ESX inventory / ox_inventory / loadout / accounts)
function Bridge.legacyData(identifier)
    local row = MySQL.single.await('SELECT * FROM users WHERE identifier = ?', { identifier })
    if not row then return {} end
    local out = {}

    local ok, accounts = pcall(json.decode, row.accounts or '{}')
    if ok and type(accounts) == 'table' then
        for account, item in pairs(Config.Accounts) do
            local amount = tonumber(accounts[account])
            if amount and amount > 0 then out[#out + 1] = { name = item, count = math.floor(amount) } end
        end
    end

    local ok2, inv = pcall(json.decode, row.inventory or '[]')
    if ok2 and type(inv) == 'table' then
        if inv[1] ~= nil then
            -- ox_inventory: { { slot, name, count, metadata }, ... }
            for _, it in ipairs(inv) do
                if type(it) == 'table' and it.name and not accountOf[it.name] then
                    out[#out + 1] = { name = it.name, count = tonumber(it.count) or 1, metadata = it.metadata }
                end
            end
        else
            -- ESX: { name = count }
            for name, count in pairs(inv) do
                if not accountOf[name] then out[#out + 1] = { name = name, count = tonumber(count) or 0 } end
            end
        end
    end

    if row.loadout then
        local ok3, loadout = pcall(json.decode, row.loadout)
        if ok3 and type(loadout) == 'table' then
            for _, w in pairs(loadout) do
                local wname = type(w) == 'table' and (w.name or w[1]) or nil
                if type(w) == 'table' and wname then
                    out[#out + 1] = { name = wname:upper(), count = 1, metadata = { ammo = tonumber(w.ammo) or 0 } }
                end
            end
        end
    end
    return out
end

--------------------------------------------------------------------------------
-- ITEMS FROM THE ESX DATABASE
--------------------------------------------------------------------------------

function Bridge.importItems()
    local ok, rows = pcall(MySQL.query.await, 'SELECT name, label, weight FROM items')
    if not ok or not rows then return 0 end
    local added = 0
    for _, r in ipairs(rows) do
        if r.name and not Items[r.name] then
            local w = tonumber(r.weight) or 0
            Items[r.name] = {
                name = r.name, label = r.label or r.name,
                weight = math.floor((w <= 100 and w * 1000 or w) + 0.5),
                stack = true, close = true, consume = 0
            }
            added = added + 1
        end
    end
    return added
end

--------------------------------------------------------------------------------
-- xPlayer OVERRIDES
-- Each entry gets the player and returns the replacement function.
--------------------------------------------------------------------------------

local function inv(self) return InventoryOf(self.source) end

local function itemInfo(name, count)
    local def = Items[name]
    if not def then return nil end
    return { name = name, count = count, label = def.label, weight = def.weight / 1000,
        usable = def.use ~= nil or Bridge.isUsable(name), rare = false, canRemove = true }
end

local overrides = {
    getInventory = function(self)
        return function(minimal)
            local i = inv(self)
            return i and esxList(i, minimal) or {}
        end
    end,
    getInventoryItem = function(self)
        return function(name, metadata)
            local i = inv(self)
            return itemInfo(name, i and Inventory.count(i, name, metadata) or 0)
        end
    end,
    addInventoryItem = function(self)
        return function(name, count, metadata, slot)
            local i = inv(self)
            if not i then return false end
            return Inventory.addItem(i, name, count or 1, Inventory.newMeta(name, metadata), slot)
        end
    end,
    removeInventoryItem = function(self)
        return function(name, count, metadata, slot)
            local i = inv(self)
            if not i then return false end
            return Inventory.removeItem(i, name, count or 1, metadata, slot)
        end
    end,
    setInventoryItem = function(self)
        return function(name, count)
            local i = inv(self)
            return i and Inventory.setCount(i, name, count) or false
        end
    end,
    hasItem = function(self)
        return function(name, metadata)
            local i = inv(self)
            local count = i and Inventory.count(i, name, metadata) or 0
            return count > 0 and itemInfo(name, count) or false, count
        end
    end,
    getWeight = function(self) return function() local i = inv(self); return i and i.weight / 1000 or 0 end end,
    getMaxWeight = function(self) return function() local i = inv(self); return i and i.maxWeight / 1000 or 0 end end,
    setMaxWeight = function(self)
        return function(kg)
            local i = inv(self)
            if i then i.maxWeight = math.floor((tonumber(kg) or 0) * 1000); Inventory.touch(i, {}) end
        end
    end,
    canCarryItem = function(self)
        return function(name, count, metadata)
            local i = inv(self)
            return i ~= nil and Inventory.canCarry(i, name, count or 1, metadata)
        end
    end,
    canSwapItem = function(self)
        return function(first, firstCount, test, testCount)
            local i = inv(self)
            if not i or Inventory.count(i, first) < firstCount then return false end
            return i.weight - Inventory.itemWeight(first, firstCount) + Inventory.itemWeight(test, testCount) <= i.maxWeight
        end
    end,

    -- money ------------------------------------------------------------------
    setAccountMoney = function(self)
        origSetAccount[self.source] = self.setAccountMoney
        return function(account, money, reason)
            local item = Config.Accounts[account]
            if item then
                local i = inv(self)
                if i then return Inventory.setCount(i, item, money) end
                return false
            end
            return origSetAccount[self.source](account, money, reason)
        end
    end,
    addAccountMoney = function(self)
        local orig = self.addAccountMoney
        return function(account, money, reason)
            local item = Config.Accounts[account]
            if item then
                local i = inv(self)
                money = math.floor(tonumber(money) or 0)
                if not i or money <= 0 then return false end
                return Inventory.addItem(i, item, money)
            end
            return orig(account, money, reason)
        end
    end,
    removeAccountMoney = function(self)
        local orig = self.removeAccountMoney
        return function(account, money, reason)
            local item = Config.Accounts[account]
            if item then
                local i = inv(self)
                money = math.floor(tonumber(money) or 0)
                if not i or money <= 0 then return false end
                return Inventory.removeItem(i, item, money)
            end
            return orig(account, money, reason)
        end
    end,
    getAccount = function(self)
        local orig = self.getAccount
        return function(account)
            local item = Config.Accounts[account]
            local acc = orig(account)
            if item and acc then
                local i = inv(self)
                acc.money = i and Inventory.count(i, item) or acc.money
            end
            return acc
        end
    end,
    getMoney = function(self)
        return function()
            local i = inv(self)
            return i and Inventory.count(i, Config.Accounts.money or 'money') or 0
        end
    end,
    addMoney = function(self)
        return function(money)
            local i = inv(self)
            money = math.floor(tonumber(money) or 0)
            if not i or money <= 0 then return false end
            return Inventory.addItem(i, Config.Accounts.money or 'money', money)
        end
    end,
    removeMoney = function(self)
        return function(money)
            local i = inv(self)
            money = math.floor(tonumber(money) or 0)
            if not i or money <= 0 then return false end
            return Inventory.removeItem(i, Config.Accounts.money or 'money', money)
        end
    end,
    setMoney = function(self)
        return function(money)
            local i = inv(self)
            return i and Inventory.setCount(i, Config.Accounts.money or 'money', money) or false
        end
    end,

    -- weapons are items ------------------------------------------------------
    addWeapon = function(self)
        return function(name, ammo)
            local i = inv(self)
            name = tostring(name):upper()
            if not i or not Items[name] then return false end
            return Inventory.addItem(i, name, 1, Inventory.newMeta(name, { ammo = tonumber(ammo) or 0 }))
        end
    end,
    removeWeapon = function(self)
        return function(name)
            local i = inv(self)
            name = tostring(name):upper()
            if not i then return false end
            local slot = Inventory.firstSlot(i, name)
            return slot and Inventory.removeItem(i, name, 1, nil, slot) or false
        end
    end,
    hasWeapon = function(self)
        return function(name)
            local i = inv(self)
            return i ~= nil and Inventory.count(i, tostring(name):upper()) > 0
        end
    end,
    getWeapon = function(self)
        return function(name)
            local i = inv(self)
            name = tostring(name):upper()
            local slot, it = i and Inventory.firstSlot(i, name)
            if not slot then return nil end
            return slot, { name = name, ammo = it.metadata and it.metadata.ammo or 0, label = Items[name].label, components = {}, tintIndex = 0 }
        end
    end,
    -- weapons live in the inventory, ESX must not give a loadout
    getLoadout = function() return function() return {} end end,
    addWeaponAmmo = function(self)
        return function(name, amount)
            local i = inv(self)
            name = tostring(name):upper()
            local slot, it = i and Inventory.firstSlot(i, name)
            if not slot then return false end
            local meta = Inventory.copy(it.metadata or {})
            meta.ammo = (meta.ammo or 0) + math.max(0, math.floor(tonumber(amount) or 0))
            return Inventory.setMetadata(i, slot, meta)
        end
    end,
    removeWeaponAmmo = function(self)
        return function(name, amount)
            local i = inv(self)
            name = tostring(name):upper()
            local slot, it = i and Inventory.firstSlot(i, name)
            if not slot then return false end
            local meta = Inventory.copy(it.metadata or {})
            meta.ammo = math.max(0, (meta.ammo or 0) - math.max(0, math.floor(tonumber(amount) or 0)))
            return Inventory.setMetadata(i, slot, meta)
        end
    end,
    updateWeaponAmmo = function(self)
        return function(name, ammo)
            local i = inv(self)
            name = tostring(name):upper()
            local slot, it = i and Inventory.firstSlot(i, name)
            if not slot then return false end
            local meta = Inventory.copy(it.metadata or {})
            meta.ammo = math.max(0, math.min(meta.ammo or 0, math.floor(tonumber(ammo) or 0)))
            return Inventory.setMetadata(i, slot, meta)
        end
    end,
    addWeaponComponent = function() return function() return false end end,
    removeWeaponComponent = function() return function() return false end end,
    hasWeaponComponent = function() return function() return false end end,
    setWeaponTint = function() return function() return false end end,
    getWeaponTint = function() return function() return 0 end end
}

function Bridge.setup()
    if not ESX.RegisterPlayerFunctionOverrides or not ESX.SetPlayerFunctionOverride then
        print('^1[fortex_inventory] Your ESX version has no player function overrides. Update es_extended to ESX Legacy 1.9 or newer.^7')
        return false
    end
    ESX.RegisterPlayerFunctionOverrides('FortexInventory', overrides)
    ESX.SetPlayerFunctionOverride('FortexInventory')
    return true
end
