fx_version 'cerulean'
game 'gta5'

name 'ox_radialmenu'
author 'Rynfreshly'
description 'OX radial menu for QBCore'
version '1.0.0'

lua54 'yes'

shared_scripts {
    '@ox_lib/init.lua',
    'config.lua',
}

client_scripts {
    'client/main.lua',
}

server_scripts {
    'server/main.lua',
}

dependency 'ox_lib'
