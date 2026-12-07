'use strict';
/* Browser preview only (not used in game): fake server answers so the UI can be opened in Chrome. */
const DEV = { answer: () => ({ ok: true }) };

if (!IN_GAME) {
    const loc = {
        inventory: 'Inventory', pockets: 'Pockets', weight: 'Weight', amount: 'Amount', nearby: 'Nearby', ground: 'Ground', vehicle: 'Vehicle',
        trunk: 'Trunk', glovebox: 'Glovebox', storage: 'Storage', stash: 'Stash', search: 'Search', player: 'Player',
        hint_move: 'Move', hint_quick: 'Quick move', hint_split: 'Half', hint_use: 'Use', hint_close: 'Close', take_off: 'Take off',
        tag_weapon: 'Weapon', tag_money: 'Money', tag_usable: 'Usable', tag_item: 'Item', serial: 'Serial', ammo: 'Ammo',
        use: 'Use', give: 'Give', split: 'Split', drop: 'Drop', take: 'Take',
        cloth_hat: 'Hat', cloth_mask: 'Mask', cloth_glasses: 'Glasses', cloth_chain: 'Chain', cloth_watch: 'Watch', cloth_torso: 'Top',
        cloth_vest: 'Vest', cloth_bag: 'Bag', cloth_gloves: 'Gloves', cloth_ears: 'Ears', cloth_pants: 'Pants', cloth_shoes: 'Shoes', outfit: 'Outfit', shop: 'Shop', items_n: '{n} items', needs_license: 'License needed', price: 'Price', total: 'Total', pay_cash: 'Pay cash', pay_card: 'Pay card'
    };
    const items = {};
    [['money', 'Cash', 0], ['water', 'Water Bottle', 500, 'Fresh bottled water.', true], ['burger', 'Burger', 350, 'A big juicy burger.', true],
        ['phone', 'Phone', 200, 'Your smartphone.', true], ['bandage', 'Bandage', 100, 'Heals 15 HP.', true], ['radio', 'Radio', 400],
        ['id_card', 'ID Card', 20], ['carkeys', 'Car keys', 50], ['ammo-9', '9mm rounds', 10], ['lockpick', 'Lockpick', 80, 'Opens simple locks.', true],
        ['coffee', 'Coffee', 300, '', true], ['medikit', 'Medkit', 1200, '', true], ['repairkit', 'Repair kit', 2500, '', true], ['sandwich', 'Sandwich', 250, '', true],
        ['WEAPON_PISTOL', 'Pistol', 1100, '', true]]
        .forEach(([n, l, w, d, u]) => { items[n] = { label: l, weight: w, description: d || '', usable: !!u, stack: !n.startsWith('WEAPON'), weapon: n.startsWith('WEAPON') || undefined, ammo: n === 'WEAPON_PISTOL' ? 'ammo-9' : undefined }; });

    const player = { id: 'player:dev', label: 'John Nelson', slots: 30, maxWeight: 40000, weight: 24600, items: [
        { slot: 1, name: 'phone', count: 1 }, { slot: 2, name: 'water', count: 3 }, { slot: 3, name: 'burger', count: 2 },
        { slot: 4, name: 'WEAPON_PISTOL', count: 1, metadata: { serial: 'FX204518', ammo: 12, durability: 82 } }, { slot: 5, name: 'bandage', count: 5 },
        { slot: 6, name: 'money', count: 2450 }, { slot: 7, name: 'radio', count: 1 }, { slot: 8, name: 'id_card', count: 1 }, { slot: 9, name: 'carkeys', count: 2 },
        { slot: 11, name: 'ammo-9', count: 48 }, { slot: 12, name: 'lockpick', count: 4 }, { slot: 13, name: 'coffee', count: 1 }] };
    const trunk = { id: 'trunk:FX 204', label: 'Trunk · FX 204', type: 'trunk', slots: 30, maxWeight: 120000, weight: 21900, items: [
        { slot: 1, name: 'medikit', count: 2 }, { slot: 2, name: 'repairkit', count: 1 }, { slot: 3, name: 'sandwich', count: 4 }, { slot: 4, name: 'water', count: 6 }] };

    document.body.style.background = 'radial-gradient(ellipse at 50% 55%, #2a3555, #0a0e1c 70%)';
    window.postMessage({ type: 'init', items, locale: loc, name: 'John Nelson', accent: '#2F6BFF' }, '*');
    setTimeout(() => {
        const shop = { id: 'shop:general', type: 'shop', label: '24/7 Supermarket', slots: 7, maxWeight: 0, weight: 0, items: [
            { slot: 1, name: 'water', count: 1, price: 5 }, { slot: 2, name: 'coffee', count: 1, price: 4 }, { slot: 3, name: 'sandwich', count: 1, price: 6 },
            { slot: 4, name: 'burger', count: 1, price: 9 }, { slot: 5, name: 'bandage', count: 1, price: 60 }, { slot: 6, name: 'phone', count: 1, price: 350 },
            { slot: 7, name: 'WEAPON_PISTOL', count: 1, price: 2500, license: 'weapon' }] };
        const useShop = location.hash === '#shop';
        window.postMessage({ type: 'open', player, secondary: useShop ? shop : trunk, secondaryType: useShop ? 'shop' : 'trunk',
            clothing: { hat: true, mask: false, glasses: false, chain: true, watch: false, torso: true, vest: false, bag: true, gloves: false, ears: false, pants: true, shoes: true } }, '*');
    }, 50);
}
