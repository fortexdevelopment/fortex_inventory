'use strict';

/* =====================================================================
   Fortex Development - Inventory (NUI)
   Shows what the server sends. Every action is a request; the server answers with updates.
   ===================================================================== */

const IN_GAME = typeof GetParentResourceName === 'function';
const RESOURCE = IN_GAME ? GetParentResourceName() : 'fortex_inventory';
const $ = (s) => document.querySelector(s);

const S = {
    items: {},
    locale: {},
    name: '',
    player: null,      // { id, slots, maxWeight, weight, items: { [slot]: item } }
    secondary: null,
    secondaryType: 'ground',
    clothing: {},
    selected: null,    // { key, slot }
    drag: null,
    open: false
};

const t = (key, vars) => {
    let s = S.locale[key] ?? key;
    if (vars) for (const k in vars) s = s.replace(`{${k}}`, vars[k]);
    return s;
};

function post(name, data = {}) {
    if (!IN_GAME) return Promise.resolve(typeof DEV !== 'undefined' ? DEV.answer(name, data) : {});
    return fetch(`https://${RESOURCE}/${name}`, { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(data) })
        .then((r) => r.json()).catch(() => ({}));
}

function h(tag, attrs, ...children) {
    const el = document.createElement(tag);
    for (const k in attrs || {}) {
        const v = attrs[k];
        if (v === null || v === undefined || v === false) continue;
        if (k === 'class') el.className = v;
        else if (k === 'text') el.textContent = v;
        else if (k === 'html') el.innerHTML = v;
        else if (k.startsWith('on')) el.addEventListener(k.slice(2), v);
        else el.setAttribute(k, v);
    }
    children.flat().forEach((c) => { if (c !== null && c !== undefined && c !== false) el.append(c); });
    return el;
}

const kg = (g) => (g / 1000).toFixed(g % 1000 === 0 ? 0 : 1);
const money = (n) => `$${Math.floor(n).toLocaleString('en-US')}`;

/* ---------------------------------------------------------------------
   ITEM VISUALS
   --------------------------------------------------------------------- */

/* gradient ids must be unique per icon: a gradient inside a hidden copy would not render */
let artId = 0;
function artSvg(markup) {
    const n = ++artId;
    const svg = document.createElementNS('http://www.w3.org/2000/svg', 'svg');
    svg.setAttribute('viewBox', '0 0 48 48');
    svg.setAttribute('class', 'it');
    svg.innerHTML = markup.replace(/id="([^"]+)"/g, `id="$1_${n}"`).replace(/url\(#([^)]+)\)/g, `url(#$1_${n})`);
    return svg;
}

function itemIcon(name) {
    const art = ART_OF[name];
    if (art && ART[art]) return artSvg(ART[art]);
    // your own picture in html/images/<name>.png, otherwise a neutral box
    const img = h('img', { class: 'it', src: `images/${name}.png`, alt: '' });
    img.addEventListener('error', () => img.replaceWith(artSvg(ART.box)), { once: true });
    return img;
}

const label = (it) => (it.metadata && it.metadata.label) || (S.items[it.name] && S.items[it.name].label) || it.name;

function countText(it) {
    if (it.name === 'money' || it.name === 'black_money') return it.count >= 10000 ? `${(it.count / 1000).toFixed(1)}k` : `$${it.count}`;
    return it.count > 1 ? `x${it.count}` : '';
}

/* ---------------------------------------------------------------------
   RENDER
   --------------------------------------------------------------------- */

function toMap(inv) {
    if (!inv) return null;
    const items = {};
    // the server may send an empty list as {} or []
    const list = Array.isArray(inv.items) ? inv.items : Object.values(inv.items || {});
    list.forEach((it) => { items[it.slot] = it; });
    return Object.assign({}, inv, { items });
}

function renderGrid(key) {
    const inv = S[key];
    const grid = $(`#grid-${key}`);
    grid.textContent = '';
    if (!inv) return;
    for (let slot = 1; slot <= inv.slots; slot++) {
        const it = inv.items[slot];
        const el = h('div', { class: 'slot', 'data-key': key === 'player' && slot <= 5 ? slot : null });
        el.dataset.inv = key;
        el.dataset.slot = slot;
        if (key === 'player' && slot <= 5) el.classList.add('hot');
        if (it) {
            el.classList.add('has');
            el.append(itemIcon(it.name));
            if (it.price !== undefined) {
                el.append(h('span', { class: 'price', text: money(it.price) }));
                if (it.license) el.append(h('span', { class: 'lic', html: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.4"><rect x="5" y="11" width="14" height="9" rx="2"/><path d="M8 11V8a4 4 0 0 1 8 0v3"/></svg>' }));
            }
            const n = it.price === undefined ? countText(it) : '';
            if (n) el.append(h('span', { class: 'n', text: n }));
            if (it.metadata && typeof it.metadata.durability === 'number') {
                el.append(h('span', { class: 'dur' }, h('i', { style: `width:${Math.max(0, Math.min(100, it.metadata.durability))}%` })));
            }
            if (it.name === 'clothing') el.append(h('span', { class: 'lbl', text: label(it) }));
        }
        if (S.selected && S.selected.key === key && S.selected.slot === slot) el.classList.add('sel');
        grid.append(el);
        if (key === 'player' && slot === 5) grid.append(h('div', { class: 'hotline' }));
    }
    renderWeight(key);
}

function renderWeight(key) {
    const inv = S[key];
    if (!inv) return;
    const p = key === 'player' ? 'pl' : 'sc';
    const pct = inv.maxWeight > 0 ? Math.min(100, (inv.weight / inv.maxWeight) * 100) : 0;
    $(`#${p}-wbar`).style.width = `${pct}%`;
    $(`#${p}-wbar`).classList.toggle('is-full', pct >= 95);
    $(`#${p}-w`).textContent = kg(inv.weight);
    $(`#${p}-wmax`).textContent = kg(inv.maxWeight);
    if (key === 'player') {
        let cash = 0;
        Object.values(inv.items).forEach((it) => { if (it.name === 'money') cash += it.count; });
        $('#pl-cash').hidden = false;
        $('#pl-cash').innerHTML = '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2"><rect x="2.5" y="6" width="19" height="12" rx="2"/><circle cx="12" cy="12" r="2.6"/></svg>';
        $('#pl-cash').append(money(cash));
    }
}

const SECONDARY_TITLES = {
    ground: ['nearby', 'ground'], newdrop: ['nearby', 'ground'], drop: ['nearby', 'ground'],
    trunk: ['vehicle', 'trunk'], glovebox: ['vehicle', 'glovebox'], stash: ['storage', 'stash'], player: ['search', 'player'], shop: ['shop', 'shop']
};

function renderHeads() {
    $('#pl-sub').textContent = t('inventory');
    $('#pl-title').textContent = t('pockets');
    $('#pl-wlabel').textContent = t('weight');
    $('#sc-wlabel').textContent = t('weight');
    $('#amount-label').textContent = t('amount');

    const sec = S.secondary;
    const [sub, title] = SECONDARY_TITLES[S.secondaryType] || SECONDARY_TITLES.ground;
    $('#sc-sub').textContent = t(sub);
    let name = t(title);
    if (sec && ['stash', 'player', 'trunk', 'glovebox', 'shop'].includes(S.secondaryType)) name = sec.label || name;
    $('#sc-title').textContent = name;
    const shop = isShop();
    $('#panel-secondary').classList.toggle('is-shop', shop);
    $('#sc-chip').textContent = shop ? t('items_n', { n: Object.keys(sec.items).length }) : sec ? `${Object.keys(sec.items).length} / ${sec.slots}` : '';

    $('#hints').textContent = '';
    [['LMB', 'hint_move'], ['SHIFT', 'hint_quick'], ['CTRL', 'hint_split'], ['RMB', 'hint_use'], ['TAB', 'hint_close']].forEach(([k, l]) => {
        $('#hints').append(h('span', {}, h('kbd', { text: k }), t(l)));
    });
}

/* clothing slots around the character */
const EQ_ICONS = {
    hat: '<path d="M4 16a8 8 0 0 1 16 0z" fill="#2F6BFF" stroke="#9FBBFF"/><path d="M3 16h18"/>',
    mask: '<path d="M4 8q8-4 16 0v4q0 6-8 8-8-2-8-8z"/><path d="M8 11h3M13 11h3"/>',
    glasses: '<circle cx="7" cy="13" r="3.5"/><circle cx="17" cy="13" r="3.5"/><path d="M10.5 13h3M3.5 12L2 9M20.5 12L22 9"/>',
    chain: '<path d="M5 4q7 14 14 0"/><circle cx="12" cy="13" r="2.4" fill="#2F6BFF" stroke="#9FBBFF"/>',
    watch: '<rect x="7" y="7" width="10" height="10" rx="3"/><path d="M9 7l1-4h4l1 4M9 17l1 4h4l1-4M12 10v2l1.5 1"/>',
    torso: '<path d="M8 3L3 6l2 5 2-1v11h10V10l2 1 2-5-5-3q-2 3-4 3t-4-3z" fill="#2F6BFF" stroke="#9FBBFF"/>',
    vest: '<path d="M7 3h3q2 2 4 0h3l2 5v12H5V8z"/><path d="M9 11h6M9 15h6"/>',
    bag: '<rect x="5" y="7" width="14" height="14" rx="3" fill="#2F6BFF" stroke="#9FBBFF"/><path d="M9 7V5a3 3 0 0 1 6 0v2"/>',
    gloves: '<path d="M7 21v-6L5 9a1.3 1.3 0 0 1 2.5-.7L9 12V5a1.3 1.3 0 0 1 2.6 0v6-7a1.3 1.3 0 0 1 2.6 0v7-5a1.3 1.3 0 0 1 2.6 0v9q0 3-2 6z"/>',
    ears: '<path d="M9 5a5 5 0 0 1 8 4q0 3-3 5-2 1-2 4a2 2 0 0 1-4 0"/><circle cx="16" cy="20" r="1.8" fill="#2F6BFF" stroke="#9FBBFF"/>',
    pants: '<path d="M6 3h12l1 18h-5l-2-11-2 11H5z" fill="#2F6BFF" stroke="#9FBBFF"/>',
    shoes: '<path d="M3 17v-5l5-1 3 3 6 1q4 1 4 4v1H3z" fill="#2F6BFF" stroke="#9FBBFF"/>'
};
const EQ_ORDER = ['hat', 'mask', 'glasses', 'ears', 'chain', 'watch', 'torso', 'vest', 'bag', 'gloves', 'pants', 'shoes'];

function renderClothing() {
    const box = $('#eqs');
    box.textContent = '';
    $('#of-sub').textContent = t('outfit');
    $('#of-name').textContent = S.name;
    EQ_ORDER.forEach((key) => {
        const on = !!(S.clothing && S.clothing[key]);
        const el = h('div', {
            class: `eq ${on ? 'on' : 'off'}`,
            html: `<svg viewBox="0 0 24 24" fill="none" stroke="#DCE6FF" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round">${EQ_ICONS[key]}</svg>`
        }, h('label', { text: t(`cloth_${key}`) }));
        if (on) {
            el.addEventListener('mouseenter', () => {
                const tip = h('div', { class: 'eq-tip', id: 'eq-tip' }, h('kbd', { text: 'LMB' }), t('take_off'));
                document.body.append(tip);
                const r = el.getBoundingClientRect();
                tip.style.left = `${r.left + r.width / 2 - tip.offsetWidth / 2}px`;
                tip.style.top = `${r.top - tip.offsetHeight - 8}px`;
            });
            el.addEventListener('mouseleave', () => { const tip = $('#eq-tip'); if (tip) tip.remove(); });
            el.addEventListener('click', async () => {
                const tip = $('#eq-tip'); if (tip) tip.remove();
                await post('takeOff', { key });
            });
        }
        box.append(el);
    });
}

/* item card of the selected item */
function renderCard() {
    const card = $('#card');
    const sel = S.selected;
    const inv = sel && S[sel.key];
    const it = inv && inv.items[sel.slot];
    if (!it) { card.hidden = true; return; }
    const def = S.items[it.name] || {};
    card.hidden = false;
    if (sel.key === 'secondary' && isShop()) return renderShopCard(it, def);
    $('#card-title').textContent = label(it);
    $('#card-tag').textContent = def.weapon ? t('tag_weapon') : (it.name === 'money' || it.name === 'black_money') ? t('tag_money') : def.usable ? t('tag_usable') : t('tag_item');
    $('#card-desc').textContent = def.description || '';

    const meta = $('#card-meta');
    meta.textContent = '';
    const row = (k, v) => meta.append(h('span', {}, `${k} `, h('b', { text: v })));
    row(t('weight'), `${kg((def.weight || 0) * it.count)} kg`);
    row(t('amount'), String(it.count));
    if (it.metadata && it.metadata.serial) row(t('serial'), it.metadata.serial);
    if (def.weapon && def.ammo) row(t('ammo'), String((it.metadata && it.metadata.ammo) || 0));

    const actions = $('#card-actions');
    actions.textContent = '';
    const btn = (text, key, fn, pri) => actions.append(h('button', { class: pri ? 'pri' : '', type: 'button', onclick: fn }, text, h('kbd', { text: key })));
    if (sel.key === 'player') {
        if (def.usable) btn(t('use'), 'RMB', () => use(sel.slot), true);
        btn(t('give'), 'G', () => give(sel.slot));
        if (it.count > 1) btn(t('split'), 'CTRL', () => split('player', sel.slot));
        if (S.secondary && isGround()) btn(t('drop'), 'DEL', () => quickMove('player', sel.slot));
    } else {
        btn(t('take'), 'SHIFT', () => quickMove(sel.key, sel.slot), true);
        if (it.count > 1) btn(t('split'), 'CTRL', () => split(sel.key, sel.slot));
    }
}

const isShop = () => S.secondaryType === 'shop';

function shopAmount() {
    const a = Math.floor(Number($('#amount').value));
    return a > 0 ? Math.min(a, 1000) : 1;
}

function renderShopCard(it, def) {
    const count = shopAmount();
    $('#card-title').textContent = label(it);
    $('#card-tag').textContent = it.license ? t('needs_license') : (def.weapon ? t('tag_weapon') : t('tag_item'));
    $('#card-desc').textContent = def.description || '';
    const meta = $('#card-meta');
    meta.textContent = '';
    meta.append(h('span', {}, `${t('price')} `, h('b', { text: money(it.price) })));
    meta.append(h('span', {}, `${t('amount')} `, h('b', { text: String(count) })));
    meta.append(h('span', { class: 'total' }, `${t('total')} `, h('b', { text: money(it.price * count) })));
    const actions = $('#card-actions');
    actions.textContent = '';
    actions.append(
        h('button', { class: 'pri', type: 'button', onclick: () => buy(S.selected.slot, 'cash') }, t('pay_cash'), h('kbd', { text: 'SHIFT' })),
        h('button', { type: 'button', onclick: () => buy(S.selected.slot, 'bank') }, t('pay_card')));
}

function buy(slot, pay, toSlot) {
    post('buy', { slot, count: shopAmount(), pay, toSlot });
}

const isGround = () => ['ground', 'newdrop', 'drop'].includes(S.secondaryType) || (S.secondary && S.secondary.type === 'drop');

function renderAll() {
    renderHeads();
    renderGrid('player');
    renderGrid('secondary');
    renderClothing();
    renderCard();
}

/* ---------------------------------------------------------------------
   ACTIONS
   --------------------------------------------------------------------- */

function amountFor(it, half) {
    if (half) return Math.max(1, Math.floor(it.count / 2));
    const a = Math.floor(Number($('#amount').value));
    return a > 0 ? Math.min(a, it.count) : it.count;
}

async function move(fromKey, fromSlot, toKey, toSlot, count) {
    const res = await post('move', { from: fromKey, fromSlot, to: toKey, toSlot, count });
    return res && res.ok;
}

function quickMove(key, slot) {
    const it = S[key] && S[key].items[slot];
    if (!it || !S.secondary) return;
    if (isShop()) { if (key === 'secondary') buy(slot, 'cash'); return; }
    const to = key === 'player' ? 'secondary' : 'player';
    post('move', { from: key, fromSlot: slot, to, count: amountFor(it) });
}

function split(key, slot) {
    const inv = S[key];
    const it = inv && inv.items[slot];
    if (!it || it.count < 2) return;
    for (let s = 1; s <= inv.slots; s++) {
        if (!inv.items[s]) { move(key, slot, key, s, Math.floor(it.count / 2)); return; }
    }
}

function use(slot) { post('use', { slot }); }

function give(slot) {
    const it = S.player.items[slot];
    if (it) post('give', { slot, count: amountFor(it) });
}

function select(key, slot) {
    S.selected = key && slot ? { key, slot } : null;
    document.querySelectorAll('.slot.sel').forEach((e) => e.classList.remove('sel'));
    const el = document.querySelector(`.slot[data-inv="${key}"][data-slot="${slot}"]`);
    if (el) el.classList.add('sel');
    renderCard();
}

/* ---------------------------------------------------------------------
   DRAG & DROP
   --------------------------------------------------------------------- */

const ghost = $('#ghost');

function startDrag(e, key, slot, it) {
    const count = key === 'secondary' && isShop() ? shopAmount() : amountFor(it, e.ctrlKey);
    S.drag = { key, slot, count, startX: e.clientX, startY: e.clientY, moved: false };
    ghost.textContent = '';
    ghost.append(itemIcon(it.name));
    const n = S.drag.count > 1 ? `x${S.drag.count}` : '';
    if (n) ghost.append(h('span', { class: 'n', text: n }));
}

document.addEventListener('mousedown', (e) => {
    if (!S.open) return;
    const el = e.target.closest('.slot');
    if (!el || !el.dataset.inv) return;
    const key = el.dataset.inv, slot = Number(el.dataset.slot);
    const it = S[key] && S[key].items[slot];

    if (e.button === 2) {
        if (it && key === 'player') use(slot);
        return;
    }
    if (e.button !== 0 || !it) return;
    if (e.shiftKey) { quickMove(key, slot); return; }
    select(key, slot);
    startDrag(e, key, slot, it);
});

document.addEventListener('mousemove', (e) => {
    const d = S.drag;
    if (!d) return;
    if (!d.moved && Math.hypot(e.clientX - d.startX, e.clientY - d.startY) < 4) return;
    if (!d.moved) {
        d.moved = true;
        ghost.hidden = false;
        const src = document.querySelector(`.slot[data-inv="${d.key}"][data-slot="${d.slot}"]`);
        if (src) src.classList.add('drag');
    }
    ghost.style.transform = `translate(${e.clientX - ghost.offsetWidth / 2}px, ${e.clientY - ghost.offsetHeight / 2}px) rotate(-5deg)`;
    document.querySelectorAll('.slot.over').forEach((x) => x.classList.remove('over'));
    const over = document.elementFromPoint(e.clientX, e.clientY);
    const target = over && over.closest('.slot');
    if (target && target.dataset.inv) target.classList.add('over');
});

document.addEventListener('mouseup', (e) => {
    const d = S.drag;
    if (!d) return;
    S.drag = null;
    ghost.hidden = true;
    document.querySelectorAll('.slot.over, .slot.drag').forEach((x) => x.classList.remove('over', 'drag'));
    if (!d.moved) return;
    const over = document.elementFromPoint(e.clientX, e.clientY);
    const target = over && over.closest('.slot');
    if (!target || !target.dataset.inv) return;
    const toKey = target.dataset.inv, toSlot = Number(target.dataset.slot);
    if (toKey === d.key && toSlot === d.slot) return;
    if (toKey === 'secondary' && !S.secondary) return;
    if (isShop()) {
        if (d.key === 'secondary' && toKey === 'player') buy(d.slot, 'cash', toSlot);
        return;
    }
    move(d.key, d.slot, toKey, toSlot, d.count);
    if (S.selected && S.selected.key === d.key && S.selected.slot === d.slot) select(toKey, toSlot);
});

document.addEventListener('contextmenu', (e) => e.preventDefault());
$('#amount').addEventListener('input', () => { if (S.open) renderCard(); });

document.addEventListener('keydown', (e) => {
    if (!S.open) return;
    if (e.key === 'Escape' || e.key === 'Tab') { e.preventDefault(); close(); return; }
    if (document.activeElement === $('#amount')) return;
    const sel = S.selected;
    if (!sel) return;
    if (e.key === 'Delete' && sel.key === 'player' && isGround()) quickMove('player', sel.slot);
    if ((e.key === 'g' || e.key === 'G') && sel.key === 'player') give(sel.slot);
});

/* ---------------------------------------------------------------------
   HOTBAR + TOAST
   --------------------------------------------------------------------- */

let hotTimer = null;
function showHotbar(active) {
    const bar = $('#hotbar');
    bar.textContent = '';
    if (!S.player) return;
    for (let slot = 1; slot <= 5; slot++) {
        const it = S.player.items[slot];
        const el = h('div', { class: `slot hot ${it ? 'has' : ''} ${slot === active ? 'sel' : ''}`, 'data-key': slot });
        if (it) {
            el.append(itemIcon(it.name));
            const n = countText(it);
            if (n) el.append(h('span', { class: 'n', text: n }));
        }
        bar.append(el);
    }
    bar.classList.add('is-shown');
    clearTimeout(hotTimer);
    hotTimer = setTimeout(() => bar.classList.remove('is-shown'), 2200);
}

let toastTimer = null;
function toast(text, kind) {
    const el = $('#toast');
    el.textContent = text;
    el.className = `toast ${kind || 'error'} is-shown`;
    clearTimeout(toastTimer);
    toastTimer = setTimeout(() => el.classList.remove('is-shown'), 2600);
}

/* ---------------------------------------------------------------------
   OPEN / CLOSE / MESSAGES
   --------------------------------------------------------------------- */

function close() {
    if (!S.open) return;
    S.open = false;
    S.drag = null;
    ghost.hidden = true;
    const tip = $('#eq-tip'); if (tip) tip.remove();
    const inv = $('#inv');
    inv.classList.add('is-closing');
    setTimeout(() => { if (!S.open) { inv.hidden = true; inv.classList.remove('is-closing'); } }, 180);
    post('close');
}

function applyUpdate(data) {
    ['player', 'secondary'].forEach((key) => {
        const inv = S[key];
        if (!inv || inv.id !== data.id) return;
        (Array.isArray(data.changes) ? data.changes : Object.values(data.changes || {})).forEach((c) => {
            if (c.name) inv.items[c.slot] = c; else delete inv.items[c.slot];
        });
        inv.weight = data.weight;
        inv.maxWeight = data.maxWeight;
        if (S.open) renderGrid(key);
    });
    if (S.open) { renderHeads(); renderCard(); }
}

const handlers = {
    init(m) {
        S.items = m.items || {};
        S.locale = m.locale || {};
        S.name = m.name || '';
        if (m.player) S.player = toMap(m.player);
        if (m.accent) {
            document.documentElement.style.setProperty('--accent', m.accent);
            const n = parseInt(m.accent.slice(1), 16);
            document.documentElement.style.setProperty('--accent-rgb', `${(n >> 16) & 255}, ${(n >> 8) & 255}, ${n & 255}`);
        }
    },
    open(m) {
        S.player = toMap(m.player);
        S.secondary = toMap(m.secondary);
        S.secondaryType = m.secondaryType || 'ground';
        S.clothing = m.clothing || null;
        S.selected = null;
        S.open = true;
        $('#amount').value = '';
        $('#inv').hidden = false;
        renderAll();
    },
    close() {
        if (!S.open) return;
        S.open = false;
        $('#inv').hidden = true;
        const tip = $('#eq-tip'); if (tip) tip.remove();
    },
    update(m) { applyUpdate(m.data); },
    secondary(m) {
        S.secondary = toMap(m.inventory);
        S.secondaryType = 'drop';
        if (S.open) renderAll();
    },
    clothing(m) {
        S.clothing = m.clothing;
        if (S.open) renderClothing();
    },
    hotbar(m) { showHotbar(m.slot); },
    notify(m) { toast(m.text, m.kind); }
};

window.addEventListener('message', (e) => {
    const m = e.data;
    if (m && handlers[m.type]) handlers[m.type](m);
});

if (IN_GAME) post('ready');
