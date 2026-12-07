--[[
    Taking clothes off the character into the inventory and putting them back on.
    The server only stores the numbers; nothing here can create value.
]]

Clothing = {}

local function defaults()
    local female = GetEntityModel(PlayerPedId()) == `mp_f_freemode_01`
    return female and Config.Clothing.Female or Config.Clothing.Male, female
end

--- What the character wears for this slot right now (nil = nothing to take off)
function Clothing.read(key)
    local list, female = defaults()
    local d = list[key]
    if not d then return nil end
    local ped = PlayerPedId()
    if d.prop then
        local idx = GetPedPropIndex(ped, d.prop)
        if idx == -1 then return nil end
        return { key = key, female = female, props = { { d.prop, idx, GetPedPropTextureIndex(ped, d.prop) } }, comps = {} }
    end
    local comps, worn = {}, false
    for _, c in ipairs(d.comps) do
        local draw = GetPedDrawableVariation(ped, c[1])
        if draw ~= c[2] then worn = true end
        comps[#comps + 1] = { c[1], draw, GetPedTextureVariation(ped, c[1]) }
    end
    if not worn then return nil end
    return { key = key, female = female, comps = comps, props = {} }
end

--- Saves the current look to esx_skin (skinchanger) so it survives a relog
local function save(changes)
    if Config.Clothing.Save ~= 'skinchanger' or GetResourceState('skinchanger') ~= 'started' then return end
    for k, v in pairs(changes) do TriggerEvent('skinchanger:change', k, v) end
    TriggerEvent('skinchanger:getSkin', function(skin)
        TriggerServerEvent('esx_skin:save', skin)
    end)
end

local function skinChanges(comps, props)
    local keys, out = Config.Clothing.SkinKeys, {}
    for _, c in ipairs(comps or {}) do
        local k = keys.comps[c[1]]
        if k == 'arms' then out.arms, out.arms_2 = c[2], c[3]
        elseif k then out[k .. '_1'], out[k .. '_2'] = c[2], c[3] end
    end
    for _, p in ipairs(props or {}) do
        local k = keys.props[p[1]]
        if k then out[k .. '_1'], out[k .. '_2'] = p[2], p[3] end
    end
    return out
end

function Clothing.takeOff(key)
    local list = defaults()
    local d = list[key]
    if not d then return end
    local ped = PlayerPedId()
    lib.requestAnimDict('clothingtie')
    TaskPlayAnim(ped, 'clothingtie', 'try_tie_negative_a', 8.0, -8.0, 1200, 49, 0, false, false, false)
    if d.prop then
        ClearPedProp(ped, d.prop)
        save(skinChanges(nil, { { d.prop, -1, 0 } }))
    else
        for _, c in ipairs(d.comps) do SetPedComponentVariation(ped, c[1], c[2], c[3], 0) end
        save(skinChanges(d.comps))
    end
end

function Clothing.putOn(meta)
    local ped = PlayerPedId()
    local female = GetEntityModel(ped) == `mp_f_freemode_01`
    -- made for the other body: it doesn't fit and stays in the inventory
    if (meta.female == true) ~= female then return false end
    lib.requestAnimDict('clothingtie')
    TaskPlayAnim(ped, 'clothingtie', 'try_tie_positive_a', 8.0, -8.0, 1200, 49, 0, false, false, false)
    for _, c in ipairs(meta.comps or {}) do SetPedComponentVariation(ped, c[1], c[2], c[3], 0) end
    for _, p in ipairs(meta.props or {}) do SetPedPropIndex(ped, p[1], p[2], p[3], true) end
    save(skinChanges(meta.comps, meta.props))
    return true
end
