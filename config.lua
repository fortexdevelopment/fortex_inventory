Config = {}

--------------------------------------------------------------------------------
-- GENERAL
--------------------------------------------------------------------------------

Config.Locale   = 'en'        -- en | de | hr | es
Config.Accent   = '#2F6BFF'   -- accent colour of the UI
Config.OpenKey  = 'TAB'       -- players can rebind it in GTA settings > Key Bindings > FiveM
Config.Hotbar   = true        -- keys 1-5 use the first five slots

-- short animation of the character when the inventory opens (false = none)
Config.OpenAnim = {
    default = { dict = 'clothingtie', clip = 'try_tie_neutral_a', duration = 900 },  -- checks the pockets
    ground  = { dict = 'pickup_object', clip = 'putdown_low', duration = 900 }      -- bends down to the ground
}

-- Weights are in GRAMS (1000 = 1 kg)
Config.Player = {
    Slots     = 30,
    MaxWeight = 40000
}

-- Items that mirror an ESX account. The item is the real money, the account is kept in sync
-- so HUDs and other scripts (xPlayer.getMoney etc.) keep working.
Config.Accounts = {
    money       = 'money',
    black_money = 'black_money'
}

--------------------------------------------------------------------------------
-- GROUND (dropped items)
--------------------------------------------------------------------------------

Config.Drops = {
    Slots      = 30,
    MaxWeight  = 100000,
    Model      = `prop_paper_bag_small`, -- prop shown where items are dropped
    PickupDistance = 2.5,
    Lifetime   = 30,    -- minutes until an untouched drop is removed (0 = never)
    RenderDistance = 40.0
}

--------------------------------------------------------------------------------
-- VEHICLES
--------------------------------------------------------------------------------

Config.Vehicles = {
    TrunkDistance = 3.0, -- max distance between player and the rear of the vehicle
    -- capacity by vehicle type (decided on the server, the client can't fake it)
    Trunk = {
        automobile = { slots = 30, weight = 120000 },
        bike       = { slots = 5,  weight = 15000 },
        boat       = { slots = 20, weight = 80000 },
        heli       = { slots = 15, weight = 50000 },
        plane      = { slots = 20, weight = 80000 },
        trailer    = { slots = 60, weight = 400000 },
        train      = { slots = 0,  weight = 0 },
        submarine  = { slots = 10, weight = 40000 }
    },
    -- per model overrides (model name = capacity)
    Models = {
        burrito  = { slots = 60, weight = 300000 },
        speedo   = { slots = 60, weight = 300000 },
        mule     = { slots = 80, weight = 500000 },
        pounder  = { slots = 100, weight = 800000 },
        panto    = { slots = 10, weight = 30000 }
    },
    Glovebox = { slots = 5, weight = 10000 },
    -- vehicles without a trunk (engine at the back etc. still open from the rear)
    NoTrunk = { 'bmx', 'cruiser', 'fixter', 'scorcher', 'tribike', 'tribike2', 'tribike3' }
}

--------------------------------------------------------------------------------
-- STASHES
-- personal = true  -> every character has its own stash at that place
-- jobs = { police = 0 } -> only these jobs with at least that grade
--------------------------------------------------------------------------------

Config.Stashes = {
    { id = 'mrpd_evidence', label = 'Evidence locker', coords = vec3(474.97, -996.27, 26.27), radius = 2.0, slots = 60, weight = 500000, jobs = { police = 0 } },
    { id = 'mrpd_locker',   label = 'Personal locker', coords = vec3(461.69, -995.91, 30.69), radius = 2.0, slots = 30, weight = 100000, jobs = { police = 0 }, personal = true },
    { id = 'pillbox_storage', label = 'Medical storage', coords = vec3(309.70, -561.60, 43.28), radius = 2.0, slots = 40, weight = 200000, jobs = { ambulance = 0 } }
}

--------------------------------------------------------------------------------
-- SHOPS
-- Prices live on the server only. Pay with cash (item) or card (ESX bank account).
-- item options: price, license = 'weapon' (esx_license / user_licenses), jobs = { police = 0 }, metadata = {}
--------------------------------------------------------------------------------

Config.ShopsEnabled = true  -- false = no shops at all (no blips, no E, nothing can be bought)
Config.ShopBlips    = true  -- show the shops on the map
-- a single shop type can be turned off with enabled = false (e.g. Config.Shops.ammunation.enabled = false)

Config.ShopDistance = 2.0   -- how close the player must be to the counter
Config.ShopKey      = 'E'   -- opens the shop next to the counter (TAB works too)

local food = {
    { name = 'water', price = 5 }, { name = 'coffee', price = 4 }, { name = 'sandwich', price = 6 },
    { name = 'burger', price = 9 }, { name = 'bandage', price = 60 }, { name = 'phone', price = 350 }, { name = 'radio', price = 180 }
}

Config.Shops = {
    general = {
        label = '24/7 Supermarket', blip = { sprite = 52, colour = 2, scale = 0.7 }, items = food,
        locations = {
            vec3(25.7, -1347.3, 29.49), vec3(373.8, 325.8, 103.57), vec3(2557.4, 382.2, 108.62), vec3(-3038.9, 585.9, 7.91),
            vec3(-3241.9, 1001.4, 12.83), vec3(547.4, 2671.7, 42.16), vec3(1961.4, 3740.6, 32.34), vec3(2678.9, 3280.6, 55.24),
            vec3(1729.2, 6414.1, 35.04)
        }
    },
    ltd = {
        label = 'LTD Gasoline', blip = { sprite = 52, colour = 2, scale = 0.7 }, items = food,
        locations = { vec3(-48.5, -1757.5, 29.42), vec3(1163.3, -323.8, 69.21), vec3(-707.5, -914.2, 19.22), vec3(-1820.5, 792.5, 138.12), vec3(1698.3, 4924.4, 42.06) }
    },
    liquor = {
        label = "Rob's Liquor", blip = { sprite = 93, colour = 2, scale = 0.7 },
        items = { { name = 'water', price = 5 }, { name = 'coffee', price = 4 }, { name = 'sandwich', price = 6 } },
        locations = { vec3(1135.8, -982.2, 46.42), vec3(-1222.9, -906.9, 12.33), vec3(-1487.5, -379.1, 40.16), vec3(-2968.2, 390.9, 15.04), vec3(1166.0, 2708.9, 38.16), vec3(1392.5, 3604.6, 34.98) }
    },
    ammunation = {
        label = 'Ammu-Nation', blip = { sprite = 110, colour = 1, scale = 0.7 },
        items = {
            { name = 'WEAPON_PISTOL', price = 2500, license = 'weapon' },
            { name = 'WEAPON_KNIFE', price = 150 }, { name = 'WEAPON_BAT', price = 100 }, { name = 'WEAPON_FLASHLIGHT', price = 60 },
            { name = 'ammo-9', price = 3, license = 'weapon' }
        },
        locations = {
            vec3(-662.1, -935.3, 21.83), vec3(810.2, -2157.3, 29.62), vec3(1693.4, 3759.5, 34.71), vec3(-330.2, 6083.8, 31.45),
            vec3(252.3, -50.0, 69.94), vec3(22.0, -1107.2, 29.8), vec3(2567.6, 294.3, 108.73), vec3(-1117.5, 2698.6, 18.55), vec3(842.4, -1033.4, 28.19)
        }
    },
    youtool = {
        label = 'You Tool', blip = { sprite = 402, colour = 3, scale = 0.7 },
        items = { { name = 'repairkit', price = 250 }, { name = 'lockpick', price = 90 }, { name = 'radio', price = 180 } },
        locations = { vec3(2748.0, 3473.0, 55.67), vec3(342.99, -1298.26, 32.51) }
    }
}

--------------------------------------------------------------------------------
-- PLAYERS
--------------------------------------------------------------------------------

Config.Give = { Distance = 3.0 }

-- Searching another player is allowed when ONE of these is true for the target
Config.Search = {
    Distance = 2.0,
    Dead     = true,        -- target is dead / downed
    HandsUp  = true,        -- target has hands up (set by this resource, /handsup or X key)
    Cuffed   = true,        -- target has Player(id).state.cuffed = true (set by your police script)
    Jobs     = { police = 0 } -- these jobs may also search anyone who is cuffed or has hands up
}

Config.HandsUpKey = 'X'     -- '' to disable the built-in hands up

--------------------------------------------------------------------------------
-- CLOTHING (take clothes off into the inventory)
-- Values are what the ped wears when the piece is taken off.
--------------------------------------------------------------------------------

Config.Clothing = {
    Enabled = true,
    -- 'skinchanger' saves the change to esx_skin so it survives relog, false = only visual until relog
    Save = 'skinchanger',
    Weight = 300,
    Male = {
        hat     = { prop = 0 },
        glasses = { prop = 1 },
        ears    = { prop = 2 },
        watch   = { prop = 6 },
        mask    = { comps = { { 1, 0, 0 } } },
        chain   = { comps = { { 7, 0, 0 } } },
        torso   = { comps = { { 11, 15, 0 }, { 8, 15, 0 }, { 3, 15, 0 } } },
        vest    = { comps = { { 9, 0, 0 } } },
        bag     = { comps = { { 5, 0, 0 } } },
        gloves  = { comps = { { 3, 15, 0 } } },
        pants   = { comps = { { 4, 61, 0 } } },
        shoes   = { comps = { { 6, 34, 0 } } }
    },
    Female = {
        hat     = { prop = 0 },
        glasses = { prop = 1 },
        ears    = { prop = 2 },
        watch   = { prop = 6 },
        mask    = { comps = { { 1, 0, 0 } } },
        chain   = { comps = { { 7, 0, 0 } } },
        torso   = { comps = { { 11, 15, 0 }, { 8, 14, 0 }, { 3, 15, 0 } } },
        vest    = { comps = { { 9, 0, 0 } } },
        bag     = { comps = { { 5, 0, 0 } } },
        gloves  = { comps = { { 3, 15, 0 } } },
        pants   = { comps = { { 4, 17, 0 } } },
        shoes   = { comps = { { 6, 35, 0 } } }
    },
    -- skinchanger keys for each component / prop (used when Save = 'skinchanger')
    SkinKeys = {
        comps = { [1] = 'mask', [3] = 'arms', [4] = 'pants', [5] = 'bags', [6] = 'shoes', [7] = 'chain', [8] = 'tshirt', [9] = 'bproof', [11] = 'torso' },
        props = { [0] = 'helmet', [1] = 'glasses', [2] = 'ears', [6] = 'watches' }
    }
}

--------------------------------------------------------------------------------
-- SECURITY
--------------------------------------------------------------------------------

Config.Security = {
    ActionCooldown = 100,   -- ms between inventory actions of one player
    MaxPerSecond   = 15,    -- more requests than this in 1 s are dropped and logged
    KickOnExploit  = false, -- kick players that send impossible requests (wrong inventory, distance, ...)
    Webhook        = ''     -- Discord webhook for exploit logs ('' = console only)
}

Config.SaveInterval = 5 -- minutes between automatic saves of changed inventories
