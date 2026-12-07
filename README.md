# Fortex Inventory

![Fortex Inventory](docs/preview.webp)

**Fortex Development** · ESX Legacy · server authoritative

An inventory for ESX Legacy. Your pockets are on the left, the ground / trunk / glovebox / stash / searched player is on the right, and your outfit is in the middle. Click a clothing slot to take that piece off into the inventory.

## Features

| | |
|---|---|
| **Pockets** | 30 slots and a weight limit. Slots 1-5 are the hotbar (keys 1-5). Cash and dirty money are items that stay in sync with the ESX accounts. |
| **Ground** | Drag an item to the right to drop it: a bag appears on the ground and anyone nearby can open it. Empty drops disappear. Untouched drops are removed after `Config.Drops.Lifetime`. |
| **Trunk** | Stand behind a vehicle and press TAB. The trunk opens with an animation. Locked vehicles stay closed. Capacity depends on the vehicle type / model (decided by the server). Trunks of owned vehicles are saved by plate. |
| **Glovebox** | TAB while sitting in a vehicle. |
| **Stashes** | Set them up in `Config.Stashes`: job / grade restriction, personal stashes (each character has its own), or create them from other scripts with `RegisterStash`. |
| **Search** | `/search` on the closest player who is dead, cuffed or has their hands up (X). Police (configurable) may search cuffed players. |
| **Shops** | 24/7, LTD, Rob's Liquor, Ammu-Nation and You Tool at the standard GTA locations, with blips. Press E at the counter (or TAB) and the shop opens on the right side of the inventory. Drag an item to your pockets or press Pay cash / Pay card. Weapons and ammo need a weapon license. |
| **Give** | Gives the selected item (with amount) to the closest player. |
| **Clothing** | Take off hat, mask, glasses, chain, watch, top, vest, bag, gloves, earrings, pants and shoes. The piece becomes an item. Use the item to put it back on. Changes are saved to esx_skin. |
| **Weapons** | Weapons are items with a serial number and their own ammo. Use the weapon (or its hotbar key) to equip / holster it. R reloads from ammo items. |
| **Items** | Food, drinks and medical items with animation, prop and the Fortex progress bar. Status goes to esx_status. Items registered with `ESX.RegisterUsableItem` keep working. |

## Security

The client never decides anything. It only asks, and the server checks every request.

- **Server-owned state.** All items live on the server. A request says only "move slot 2 of my pockets to slot 4 of the trunk". Then the server checks:
  - that the item really is in that slot,
  - that the amount is a whole number and not more than the player has,
  - that the target slot is valid,
  - the weight limits of both inventories.
- **No duplication.**
  - Every change is checked fully before anything is written, and it runs without pauses. Two requests can never interleave, even when two players pull the same item from the same trunk at the same moment.
  - Each player can only run one action at a time.
- **Access is checked on every action, not only on open.** For trunk, glovebox, stash, drop and searched player, the server re-checks distance, vehicle lock, sitting in the vehicle, job / grade and the search conditions every time. If a check fails, the inventory closes.
- **Rate limit.** There is a cooldown per action and a maximum number of requests per second. Exploit attempts are logged to the console and to an optional Discord webhook, with an optional kick.
- **Item use cannot be skipped.** The server measures how long the progress bar took. A finished use that arrives too fast is rejected and logged.
- **Ammo only goes down.** The client may report ammo used, never ammo gained. Reloading takes ammo items on the server.
- **Shops.** The client only says which item and how many. Price, license and job come from the server config, and the server checks the distance to the counter on every purchase. The server takes the money first and then gives the item. If the item can't be given, the money is refunded.
- **Exports are server-only.** A cheater cannot call them from his client.
- **Money.**
  - Cash is an item: robbing, dropping and giving cash go through the same checks.
  - `xPlayer.getMoney()`, `addMoney()`, `addAccountMoney('money')` and similar keep working for other scripts.

## Requirements

- ESX Legacy **1.9 or newer** (player function overrides)
- oxmysql
- ox_lib
- `fortex_progressbar` (recommended; without it items are used after the same time without a bar)

QBCore and Qbox are not supported: Qbox is built around ox_inventory, and QBCore needs its own inventory API. ESX Legacy is fully supported.

## Installation

1. Import `sql/fortex_inventory.sql`.
2. Stop your current inventory (ox_inventory, qs-inventory, ...).
3. In `es_extended/config.lua`, turn off the default ESX inventory menu:
   ```lua
   Config.EnableDefaultInventory = false
   ```
4. Add this to `server.cfg`, right after es_extended and before any job / shop scripts:
   ```
   ensure oxmysql
   ensure ox_lib
   ensure es_extended
   ensure fortex_progressbar
   ensure fortex_inventory
   ```
5. Restart the **server**. Don't restart only the resource while players are online: ESX applies the inventory functions when a character loads.

### Moving from your old inventory

This is automatic. The first time a character loads, everything he had is moved into the new inventory:

- ESX inventory (`users.inventory`, name = count),
- ox_inventory (`users.inventory`, slots with metadata),
- ESX loadout (weapons + ammo),
- cash and dirty money.

Weight limits are ignored during the move, so nothing is lost.

Items that only exist in your ESX `items` table are imported automatically on start.

## Configuration

| Option | What it does |
|---|---|
| `Config.Locale` | en, de, hr, es |
| `Config.OpenKey` | TAB by default (rebindable in GTA settings) |
| `Config.Player` | Slots and max weight (grams) |
| `Config.Accounts` | Which ESX accounts are items (`money`, `black_money`) |
| `Config.Drops` | Size, prop, pickup distance, lifetime |
| `Config.Vehicles` | Trunk capacity per vehicle type and model, glovebox size, distance |
| `Config.Stashes` | Stash locations, jobs, personal stashes |
| `Config.ShopsEnabled` / `Config.ShopBlips` | Turn all shops / their map blips on or off |
| `Config.Shops` | Shop types, locations, blips, items, prices, licenses, jobs (`enabled = false` turns one type off) |
| `Config.Search` / `Config.Give` | Distances and when searching is allowed |
| `Config.Clothing` | What the character wears without each piece, esx_skin saving |
| `Config.Security` | Cooldown, requests per second, kick, Discord webhook |

### Items

Add items in `shared/items.lua`. Weight is in grams. A food item looks like this:

```lua
donut = { label = 'Donut', weight = 150, stack = true, close = true, consume = 1, description = 'Sweet.',
    use = { label = 'Eating donut', icon = 'eat', duration = 3000,
        anim = { dict = 'mp_player_inteat@burger', clip = 'mp_player_int_eat_burger' },
        prop = { model = 'prop_donut_02', bone = 18905, pos = vec3(0.13, 0.05, 0.02), rot = vec3(-50.0, 16.0, 60.0) },
        status = { hunger = 250000 } } },
```

For a picture, put `html/images/<item name>.png` in the folder. Items without a picture get a neutral box.

## Exports (server)

```lua
exports.fortex_inventory:AddItem(source, 'water', 2)                 -- also an inventory id: 'stash:mrpd_evidence'
exports.fortex_inventory:RemoveItem(source, 'water', 1)
exports.fortex_inventory:GetItemCount(source, 'water')
exports.fortex_inventory:CanCarryItem(source, 'water', 5)
exports.fortex_inventory:GetInventory(source)
exports.fortex_inventory:ClearInventory(source)
exports.fortex_inventory:SetMetadata(source, slot, { durability = 50 })
exports.fortex_inventory:RegisterStash('house_12', 'House storage', 50, 200000, ownerIdentifier, nil, vec3(...), 2.0)
exports.fortex_inventory:OpenStash(source, 'house_12')              -- after your own checks
```

ESX scripts don't need any change: `xPlayer.addInventoryItem`, `removeInventoryItem`, `getInventoryItem`, `canCarryItem`, `addWeapon`, `getMoney`, `addAccountMoney('money')` and similar all go through this inventory.

## Exports (client)

```lua
exports.fortex_inventory:openStash('house_12')
exports.fortex_inventory:searchPlayer()
exports.fortex_inventory:isOpen()
exports.fortex_inventory:close()
```

## Keys

- **TAB**: open / close
- **1-5**: hotbar
- **R**: reload
- **X**: hands up
- In the inventory:
  - drag to move,
  - SHIFT + click to quick move,
  - CTRL + drag to move half,
  - right click to use,
  - G to give,
  - DEL to drop.

All keys are rebindable in GTA settings > Key Bindings > FiveM.
