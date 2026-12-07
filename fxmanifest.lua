fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'fortex_inventory'
author 'Fortex Development'
description 'Fortex Development - Inventory (ESX Legacy, server authoritative)'
version '1.2.1'

dependencies {
    'es_extended',
    'oxmysql',
    'ox_lib'
}

shared_scripts {
    '@ox_lib/init.lua',
    'config.lua',
    'shared/items.lua',
    'shared/locale.lua',
    'locales/*.lua'
}

server_scripts {
    '@oxmysql/lib/MySQL.lua',
    'server/inventory.lua',
    'server/esx.lua',
    'server/main.lua'
}

client_scripts {
    'client/clothing.lua',
    'client/main.lua'
}

ui_page 'html/index.html'

files {
    'html/index.html',
    'html/style.css',
    'html/items.js',
    'html/script.js',
    'html/dev.js',
    'html/images/*.png'
}
