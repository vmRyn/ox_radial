-- This resource is primarily client-side.
-- Server file is kept for future expansion (job restricted actions, permissions, etc.)

-- Example: forward a server event from the menu
RegisterNetEvent('ox_qb_radialmenu:server:debug', function(msg)
    print(('[ox_qb_radialmenu] %s'):format(tostring(msg)))
end)
