fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'boney_stim'
author 'Boney'
description 'Custom combat stim for Qbox servers'
version '1.0.0'

shared_scripts {
    '@ox_lib/init.lua',
    'config.lua'
}

client_scripts {
    'client.lua'
}

server_scripts {
    'server.lua'
}

dependencies {
    'ox_lib',
    'qbx_core',
    'ox_inventory'
}