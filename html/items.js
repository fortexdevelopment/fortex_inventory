'use strict';

/* Item artwork - original Fortex drawings (48x48) */
const G = (id, a, b) => `<linearGradient id="${id}" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="${a}"/><stop offset="1" stop-color="${b}"/></linearGradient>`;
const ART = {
    water: `<defs>${G('gw', '#BFE3FF', '#3E8BFF')}</defs><rect x="18" y="4" width="12" height="6" rx="2" fill="#2F6BFF"/><path d="M17 10h14l2 6v26a3 3 0 0 1-3 3H18a3 3 0 0 1-3-3V16z" fill="url(#gw)"/><rect x="15" y="22" width="18" height="10" fill="#fff" opacity=".85"/><path d="M19 13h3v28h-3z" fill="#fff" opacity=".35"/>`,
    burger: `<defs>${G('gb', '#FFD28A', '#E08A2E')}</defs><path d="M6 22a18 13 0 0 1 36 0z" fill="url(#gb)"/><path d="M5 25h38l-3 4H8z" fill="#5ED17C"/><rect x="6" y="29" width="36" height="6" rx="3" fill="#7A3B1E"/><path d="M7 36h34a4 4 0 0 1-4 5H11a4 4 0 0 1-4-5z" fill="url(#gb)"/><g fill="#fff" opacity=".8"><ellipse cx="17" cy="15" rx="1.3" ry=".8"/><ellipse cx="24" cy="12" rx="1.3" ry=".8"/><ellipse cx="31" cy="15" rx="1.3" ry=".8"/></g>`,
    phone: `<defs>${G('gp', '#3A4766', '#121A30')}</defs><rect x="13" y="3" width="22" height="42" rx="5" fill="url(#gp)" stroke="#8FB4FF" stroke-width="1.5"/><rect x="16" y="8" width="16" height="30" rx="2" fill="#2F6BFF"/><path d="M16 26l16-10v8L16 34z" fill="#8FB4FF" opacity=".6"/><rect x="20" y="40.5" width="8" height="1.6" rx=".8" fill="#8FB4FF"/>`,
    cash: `<defs>${G('gc', '#B8F5D6', '#2FB877')}</defs><rect x="4" y="18" width="40" height="20" rx="3" fill="#1F8F5A"/><rect x="4" y="13" width="40" height="20" rx="3" fill="url(#gc)"/><circle cx="24" cy="23" r="5.5" fill="#1F8F5A"/><text x="24" y="26.5" font-size="9" font-weight="800" text-anchor="middle" fill="#B8F5D6" font-family="Inter">$</text><rect x="8" y="17" width="6" height="2" rx="1" fill="#1F8F5A" opacity=".6"/><rect x="34" y="27" width="6" height="2" rx="1" fill="#1F8F5A" opacity=".6"/>`,
    bandage: `<defs>${G('gd', '#FFFFFF', '#C9D6F2')}</defs><rect x="3" y="17" width="42" height="15" rx="7.5" fill="url(#gd)" transform="rotate(-30 24 24)"/><rect x="17" y="17" width="14" height="15" fill="#FF8FA3" transform="rotate(-30 24 24)"/><g fill="#C2425A" transform="rotate(-30 24 24)"><circle cx="21" cy="22" r="1"/><circle cx="27" cy="22" r="1"/><circle cx="21" cy="27" r="1"/><circle cx="27" cy="27" r="1"/></g>`,
    medkit: `<defs>${G('gm', '#FF8A9B', '#E23A57')}</defs><rect x="16" y="6" width="16" height="8" rx="2" fill="none" stroke="#C9D6F2" stroke-width="3"/><rect x="4" y="12" width="40" height="30" rx="5" fill="url(#gm)"/><path d="M21 19h6v6h6v6h-6v6h-6v-6h-6v-6h6z" fill="#fff"/>`,
    lockpick: `<g fill="none" stroke-linecap="round"><path d="M10 40L34 12" stroke="#C9D6F2" stroke-width="3.5"/><path d="M34 12l5-3 1 4-4 2" stroke="#C9D6F2" stroke-width="2.5"/><path d="M8 34l20-20" stroke="#8FB4FF" stroke-width="3.5"/><path d="M28 14l6 1" stroke="#8FB4FF" stroke-width="2.5"/></g><rect x="5" y="35" width="10" height="8" rx="2" fill="#2F6BFF" transform="rotate(-45 10 39)"/>`,
    radio: `<defs>${G('gr', '#3A4766', '#121A30')}</defs><path d="M30 2v12" stroke="#8FB4FF" stroke-width="3" stroke-linecap="round"/><rect x="12" y="12" width="24" height="34" rx="5" fill="url(#gr)" stroke="#8FB4FF" stroke-width="1.5"/><rect x="16" y="17" width="16" height="8" rx="2" fill="#7FE0FF"/><g fill="#8FB4FF"><circle cx="19" cy="32" r="1.6"/><circle cx="24" cy="32" r="1.6"/><circle cx="29" cy="32" r="1.6"/><circle cx="19" cy="38" r="1.6"/><circle cx="24" cy="38" r="1.6"/><circle cx="29" cy="38" r="1.6"/></g>`,
    pistol: `<defs>${G('gg', '#5A6688', '#1A2238')}</defs><path d="M5 12h34l3 3v6H22l-2 3h-4l-2 18H5l4-18-4-3z" fill="url(#gg)" stroke="#8FB4FF" stroke-width="1.2"/><rect x="9" y="14" width="26" height="2" rx="1" fill="#8FB4FF" opacity=".6"/><path d="M16 24h5l-1 4h-4" fill="none" stroke="#8FB4FF" stroke-width="1.5"/>`,
    ammo: `<defs>${G('ga', '#FFE08A', '#C88A1E')}</defs><rect x="5" y="20" width="38" height="22" rx="3" fill="#25304D" stroke="#8FB4FF" stroke-width="1.2"/>${[11, 19, 27, 35].map((x) => `<rect x="${x - 3}" y="10" width="6" height="14" rx="3" fill="url(#ga)"/>`).join('')}<rect x="10" y="28" width="28" height="6" rx="2" fill="#2F6BFF"/>`,
    coffee: `<defs>${G('gf', '#F4E6D6', '#C7A07A')}</defs><path d="M10 12h26l-3 32H13z" fill="url(#gf)"/><rect x="8" y="8" width="30" height="6" rx="2" fill="#3B2A1E"/><rect x="11" y="22" width="24" height="10" fill="#2F6BFF"/><path d="M18 2c-2 2 2 3 0 5M26 2c-2 2 2 3 0 5" stroke="#C9D6F2" stroke-width="1.5" fill="none" stroke-linecap="round"/>`,
    sandwich: `<defs>${G('gs', '#FFE3A8', '#E2A64A')}</defs><path d="M4 30L24 8l20 22z" fill="url(#gs)"/><path d="M5 30h38v4H5z" fill="#5ED17C"/><path d="M5 34h38v3H5z" fill="#FF7A6A"/><path d="M4 37h40l-2 5H6z" fill="url(#gs)"/>`,
    repair: `<defs>${G('gk', '#FFB86A', '#E0721E')}</defs><rect x="4" y="16" width="40" height="26" rx="4" fill="url(#gk)"/><path d="M17 16v-5a2 2 0 0 1 2-2h10a2 2 0 0 1 2 2v5" fill="none" stroke="#3A4766" stroke-width="3"/><rect x="4" y="24" width="40" height="3" fill="#B85A12"/><rect x="20" y="22" width="8" height="7" rx="1.5" fill="#3A4766"/>`,
    keys: `<circle cx="16" cy="18" r="10" fill="none" stroke="#C9D6F2" stroke-width="4"/><path d="M23 25l17 17M33 35l4-4M37 39l4-4" stroke="#C9D6F2" stroke-width="4" stroke-linecap="round"/><rect x="8" y="30" width="12" height="14" rx="3" fill="#2F6BFF"/>`,
    idcard: `<rect x="3" y="10" width="42" height="28" rx="4" fill="#E8EEFF"/><rect x="3" y="10" width="42" height="7" rx="3" fill="#2F6BFF"/><circle cx="14" cy="27" r="5" fill="#8D97B5"/><rect x="23" y="23" width="17" height="3" rx="1.5" fill="#8D97B5"/><rect x="23" y="29" width="12" height="3" rx="1.5" fill="#B8C3E0"/>`
};

ART.dirty = ART.cash.replace(/#B8F5D6/g, '#C9CED8').replace(/#2FB877/g, '#6B7385').replace(/#1F8F5A/g, '#454C5C').replace(/id="gc"/, 'id="gcd"').replace(/url\(#gc\)/g, 'url(#gcd)');
ART.shirt = `<defs>${G('gt', '#8FB4FF', '#2F6BFF')}</defs><path d="M16 6l-11 6 4 9 4-2v22h22V19l4 2 4-9-11-6q-4 5-8 5t-8-5z" fill="url(#gt)" stroke="#C9D6F2" stroke-width="1.2"/>`;
ART.rifle = `<defs>${G('gri', '#5A6688', '#1A2238')}</defs><path d="M2 18h30l4-3h10v5h-6l-2 2v4H24l-3 3-3 10h-6l2-10-3-2H2z" fill="url(#gri)" stroke="#8FB4FF" stroke-width="1.2"/><rect x="20" y="13" width="9" height="3" rx="1" fill="#8FB4FF"/>`;
ART.shotgun = `<defs>${G('gsh', '#7A5A3A', '#3A2818')}</defs><rect x="4" y="17" width="40" height="4" rx="1" fill="#3A4766" stroke="#8FB4FF" stroke-width="1"/><path d="M4 22h22v4H14l-4 14H4l4-14H4z" fill="url(#gsh)"/><rect x="26" y="22" width="12" height="3" rx="1" fill="url(#gsh)"/>`;
ART.taser = `<path d="M6 14h26l6 4v6H22l-3 4-2 12H9l3-12-6-4z" fill="#FFD23F" stroke="#3A4766" stroke-width="1.5"/><rect x="10" y="17" width="16" height="3" rx="1" fill="#3A4766"/>`;
ART.baton = `<rect x="22" y="4" width="5" height="40" rx="2.5" fill="#25304D" stroke="#8FB4FF" stroke-width="1.2" transform="rotate(35 24 24)"/><rect x="12" y="14" width="9" height="3" rx="1" fill="#8FB4FF" transform="rotate(35 24 24)"/>`;
ART.flashlight = `<path d="M8 30l18-18 8 8-18 18z" fill="#25304D" stroke="#8FB4FF" stroke-width="1.2"/><path d="M26 12l6-6 10 10-6 6z" fill="#3A4766"/><path d="M33 6l9 9" stroke="#FFE38A" stroke-width="3"/>`;
ART.knife = `<path d="M8 40l8-8 4 4-8 8z" fill="#25304D" stroke="#8FB4FF" stroke-width="1.2"/><path d="M18 30L40 6q2 10-16 30z" fill="#DCE6FF"/>`;
ART.bat = `<path d="M8 42l2 2 28-30q4-6-2-8-4 0-6 4z" fill="#C7924F" stroke="#7A5226" stroke-width="1.2"/>`;
ART.box = `<defs>${G('gbx', '#8FB4FF', '#2F6BFF')}</defs><path d="M24 4l18 9v22L24 44 6 35V13z" fill="url(#gbx)" opacity=".9"/><path d="M6 13l18 9 18-9M24 22v22" fill="none" stroke="#DCE6FF" stroke-width="1.5"/>`;

/* item name -> artwork (images/<name>.png in html/images overrides this) */
const ART_OF = {
    money: 'cash', black_money: 'dirty', water: 'water', coffee: 'coffee', burger: 'burger', sandwich: 'sandwich',
    bandage: 'bandage', medikit: 'medkit', phone: 'phone', radio: 'radio', lockpick: 'lockpick', repairkit: 'repair',
    id_card: 'idcard', carkeys: 'keys', clothing: 'shirt',
    'ammo-9': 'ammo', 'ammo-rifle': 'ammo', 'ammo-shotgun': 'ammo',
    WEAPON_PISTOL: 'pistol', WEAPON_COMBATPISTOL: 'pistol', WEAPON_SMG: 'rifle', WEAPON_CARBINERIFLE: 'rifle',
    WEAPON_PUMPSHOTGUN: 'shotgun', WEAPON_STUNGUN: 'taser', WEAPON_NIGHTSTICK: 'baton', WEAPON_FLASHLIGHT: 'flashlight',
    WEAPON_KNIFE: 'knife', WEAPON_BAT: 'bat'
};
