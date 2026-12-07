--[[
    Item list. Weight in grams.

    name = {
        label       = 'Shown name',
        weight      = 500,
        stack       = true,        -- false = every item has its own slot (weapons, ids, ...)
        close       = true,        -- close the inventory when used
        description = 'Text in the item card',
        consume     = 1,           -- how many are removed when used (0 = not removed)
        use = {                    -- optional: progress bar + effect when used
            label = 'Drinking water', icon = 'drink', duration = 2500,
            anim  = { dict = 'mp_player_intdrink', clip = 'loop_bottle' },
            prop  = { model = 'prop_ld_flow_bottle', bone = 18905, pos = vec3(0.12, 0.008, 0.03), rot = vec3(240.0, -60.0, 0.0) },
            status = { thirst = 350000 }  -- esx_status values added
        },
        weapon = true, ammo = 'ammo-9', clip = 12   -- weapons
    }

    Items registered by other scripts with ESX.RegisterUsableItem keep working.
    Items that exist only in your ESX `items` table are imported automatically on start.
]]

Items = {
    -- money (mirrors the ESX accounts, see Config.Accounts)
    money       = { label = 'Cash',        weight = 0, stack = true, close = false, description = 'Clean cash.' },
    black_money = { label = 'Dirty money', weight = 0, stack = true, close = false, description = 'Money of unknown origin.' },

    -- food & drinks
    water = { label = 'Water Bottle', weight = 500, stack = true, close = true, consume = 1, description = 'Fresh bottled water.',
        use = { label = 'Drinking water', icon = 'drink', duration = 2500,
            anim = { dict = 'mp_player_intdrink', clip = 'loop_bottle' },
            prop = { model = 'prop_ld_flow_bottle', bone = 18905, pos = vec3(0.12, 0.008, 0.03), rot = vec3(240.0, -60.0, 0.0) },
            status = { thirst = 350000 } } },
    coffee = { label = 'Coffee', weight = 300, stack = true, close = true, consume = 1, description = 'Hot coffee to go.',
        use = { label = 'Drinking coffee', icon = 'drink', duration = 3000,
            anim = { dict = 'amb@world_human_drinking@coffee@male@idle_a', clip = 'idle_c' },
            prop = { model = 'p_amb_coffeecup_01', bone = 28422, pos = vec3(0.0, 0.0, 0.0), rot = vec3(0.0, 0.0, 0.0) },
            status = { thirst = 200000 } } },
    burger = { label = 'Burger', weight = 350, stack = true, close = true, consume = 1, description = 'A big juicy burger.',
        use = { label = 'Eating burger', icon = 'eat', duration = 4000,
            anim = { dict = 'mp_player_inteat@burger', clip = 'mp_player_int_eat_burger' },
            prop = { model = 'prop_cs_burger_01', bone = 18905, pos = vec3(0.13, 0.05, 0.02), rot = vec3(-50.0, 16.0, 60.0) },
            status = { hunger = 400000 } } },
    sandwich = { label = 'Sandwich', weight = 250, stack = true, close = true, consume = 1, description = 'Ham and cheese.',
        use = { label = 'Eating sandwich', icon = 'eat', duration = 3500,
            anim = { dict = 'mp_player_inteat@burger', clip = 'mp_player_int_eat_burger' },
            prop = { model = 'prop_sandwich_01', bone = 18905, pos = vec3(0.13, 0.05, 0.02), rot = vec3(-50.0, 16.0, 60.0) },
            status = { hunger = 300000 } } },

    -- medical
    bandage = { label = 'Bandage', weight = 100, stack = true, close = true, consume = 1, description = 'Stops light bleeding. Heals 15 HP.',
        use = { label = 'Applying bandage', icon = 'heal', duration = 4000,
            anim = { dict = 'missheistdockssetup1clipboard@idle_a', clip = 'idle_a' },
            heal = 15 } },
    medikit = { label = 'Medkit', weight = 1200, stack = true, close = true, consume = 1, description = 'First aid kit. Heals 50 HP.',
        use = { label = 'Using medkit', icon = 'heal', duration = 6000,
            anim = { dict = 'missheistdockssetup1clipboard@idle_a', clip = 'idle_a' },
            heal = 50 } },

    -- tools (scripts register what they do with ESX.RegisterUsableItem)
    phone     = { label = 'Phone',      weight = 200, stack = false, close = true, description = 'Your smartphone.' },
    radio     = { label = 'Radio',      weight = 400, stack = false, close = true, description = 'Handheld radio.' },
    lockpick  = { label = 'Lockpick',   weight = 80,  stack = true,  close = true, description = 'Opens simple locks.' },
    repairkit = { label = 'Repair kit', weight = 2500, stack = true, close = true, description = 'Fixes the engine of a vehicle.' },
    id_card   = { label = 'ID Card',    weight = 20,  stack = false, close = false, description = 'Identity card.' },
    carkeys   = { label = 'Car keys',   weight = 50,  stack = false, close = false, description = 'Keys of a vehicle.' },

    -- clothing taken off the character (metadata holds the piece)
    clothing  = { label = 'Clothing',   weight = 300, stack = false, close = false, description = 'Use to put it back on.' },

    -- ammo
    ['ammo-9']       = { label = '9mm rounds',      weight = 10, stack = true, close = false, description = 'Pistol and SMG ammunition.' },
    ['ammo-rifle']   = { label = '5.56 rounds',     weight = 15, stack = true, close = false, description = 'Rifle ammunition.' },
    ['ammo-shotgun'] = { label = '12 gauge shells', weight = 40, stack = true, close = false, description = 'Shotgun shells.' },

    -- weapons (unique items, ammo is stored on the weapon)
    WEAPON_PISTOL        = { label = 'Pistol',         weight = 1100, stack = false, close = true, weapon = true, ammo = 'ammo-9', clip = 12 },
    WEAPON_COMBATPISTOL  = { label = 'Combat Pistol',  weight = 1000, stack = false, close = true, weapon = true, ammo = 'ammo-9', clip = 12 },
    WEAPON_SMG           = { label = 'SMG',            weight = 3000, stack = false, close = true, weapon = true, ammo = 'ammo-9', clip = 30 },
    WEAPON_CARBINERIFLE  = { label = 'Carbine Rifle',  weight = 3500, stack = false, close = true, weapon = true, ammo = 'ammo-rifle', clip = 30 },
    WEAPON_PUMPSHOTGUN   = { label = 'Pump Shotgun',   weight = 3200, stack = false, close = true, weapon = true, ammo = 'ammo-shotgun', clip = 8 },
    WEAPON_STUNGUN       = { label = 'Taser',          weight = 600,  stack = false, close = true, weapon = true },
    WEAPON_NIGHTSTICK    = { label = 'Nightstick',     weight = 800,  stack = false, close = true, weapon = true },
    WEAPON_FLASHLIGHT    = { label = 'Flashlight',     weight = 600,  stack = false, close = true, weapon = true },
    WEAPON_KNIFE         = { label = 'Knife',          weight = 300,  stack = false, close = true, weapon = true },
    WEAPON_BAT           = { label = 'Baseball bat',   weight = 1000, stack = false, close = true, weapon = true }
}

for name, item in pairs(Items) do
    item.name = name
    item.weight = item.weight or 0
    if item.stack == nil then item.stack = true end
    if item.close == nil then item.close = true end
    item.consume = item.consume or 0
end
