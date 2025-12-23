local QBCore = nil

local function getQBCore()
    if QBCore then return QBCore end

    local ok, core = pcall(function()
        return exports['qb-core']:GetCoreObject()
    end)

    if ok and core then
        QBCore = core
        return QBCore
    end

    return nil
end

local PlayerData = {}
local hasAddedVehicle = false
local hasAddedJob = false
local warnedNoShow = false

local function notify(description, msgType)
    if lib and lib.notify then
        lib.notify({
            description = description,
            type = msgType or 'inform'
        })
    else
        print(('[ox_qb_radialmenu] %s'):format(description))
    end
end

local function normalizeList(t)
    if type(t) ~= 'table' then return {} end
    -- if it's already an array, return as-is
    local isArray = (t[1] ~= nil)
    if isArray then return t end

    -- otherwise sort numeric keys
    local keys = {}
    for k in pairs(t) do
        if type(k) == 'number' then keys[#keys + 1] = k end
    end
    table.sort(keys)

    local out = {}
    for _, k in ipairs(keys) do
        out[#out + 1] = t[k]
    end
    return out
end

local function isWalking()
    local ped = PlayerPedId()
    if not DoesEntityExist(ped) then return false end
    local speed = GetEntitySpeed(ped)
    return speed > 1.2
end

local function triggerConfiguredAction(item)
    if not item then return end

    local args = item.args

    -- Special-case QB radial clothing toggles so we pass the part id (Hair, Top, etc.)
    if (item.event == 'qb-radialmenu:ToggleClothing' or item.event == 'qb-radialmenu:ToggleProps') and not args then
        args = item.id
    end

    -- Special-case QB radial door/extra items: pass the number from the id
    if item.event == 'qb-radialmenu:client:openDoor' and type(item.id) == 'string' then
        local n = item.id:match('door(%d+)')
        if n then args = tonumber(n) end
    elseif item.event == 'qb-radialmenu:client:setExtra' and type(item.id) == 'string' then
        local n = item.id:match('extra(%d+)')
        if n then args = tonumber(n) end
    end

    if item.type == 'client' then
        if args ~= nil then
            TriggerEvent(item.event, args)
        else
            TriggerEvent(item.event)
        end
    elseif item.type == 'server' then
        if args ~= nil then
            TriggerServerEvent(item.event, args)
        else
            TriggerServerEvent(item.event)
        end
    elseif item.type == 'command' then
        ExecuteCommand(item.event)
    else
        -- If type isn't provided, treat as client event for convenience.
        if item.event then
            if args ~= nil then
                TriggerEvent(item.event, args)
            else
                TriggerEvent(item.event)
            end
        end
    end
end

local function submenuId(base, id)
    return ('oxqb:%s:%s'):format(base, id)
end

local function registerRadialFromQbItems(radialId, qbItems)
    local items = {}
    qbItems = normalizeList(qbItems)

    for _, v in ipairs(qbItems) do
        local entry = {
            icon = v.icon,
            label = v.title or v.label or v.id or 'Item'
        }

        if v.items and type(v.items) == 'table' then
            local childId = submenuId(radialId, v.id or entry.label:gsub('%s+', '_'):lower())
            registerRadialFromQbItems(childId, v.items)
            entry.menu = childId
        else
            entry.onSelect = function()
                if not Config.UseWhilstWalking and isWalking() then
                    notify('You cannot use the radial menu while walking.', 'error')
                    return
                end

                triggerConfiguredAction(v)

                -- ox_lib closes after selection; if you want to keep open, you can
                -- re-open by calling lib.showRadial() (if available) in your onSelect.
            end
        end

        items[#items + 1] = entry
    end

    lib.registerRadial({
        id = radialId,
        items = items
    })
end

local function setupStaticMenus()
    for _, cat in ipairs(normalizeList(Config.MenuItems)) do
        if cat and cat.id and cat.items then
            local rootMenuId = ('oxqb:%s'):format(cat.id)
            registerRadialFromQbItems(rootMenuId, cat.items)

            lib.addRadialItem({
                id = ('oxqb_root_%s'):format(cat.id),
                label = cat.title or cat.id,
                icon = cat.icon,
                menu = rootMenuId
            })
        end
    end
end

-- Vehicle menus (dynamic)
local function getCurrentVehicle()
    local ped = PlayerPedId()
    if not DoesEntityExist(ped) then return 0 end
    return GetVehiclePedIsIn(ped, false)
end

local function buildVehicleDoorsMenu()
    registerRadialFromQbItems('oxqb:vehicle:doors', Config.VehicleDoors and Config.VehicleDoors.items or {})
end

local function buildVehicleExtrasMenu(vehicle)
    local items = {}
    for i = 1, 13 do
        if DoesExtraExist(vehicle, i) then
            items[#items + 1] = {
                icon = 'plus',
                label = ('Extra %d'):format(i),
                onSelect = function()
                    TriggerEvent('qb-radialmenu:client:setExtra', i)
                end
            }
        end
    end

    if #items == 0 then
        items[#items + 1] = {
            icon = 'ban',
            label = 'No extras',
            onSelect = function() end
        }
    end

    lib.registerRadial({
        id = 'oxqb:vehicle:extras',
        items = items
    })
end

local seatLabels = {
    [-1] = 'Driver',
    [0]  = 'Passenger',
    [1]  = 'Rear Left',
    [2]  = 'Rear Right',
    [3]  = 'Seat 4',
    [4]  = 'Seat 5',
    [5]  = 'Seat 6',
    [6]  = 'Seat 7',
}

local function buildVehicleSeatsMenu(vehicle)
    local model = GetEntityModel(vehicle)
    local seats = GetVehicleModelNumberOfSeats(model)
    local items = {}

    -- seats includes driver seat; GTA seat indexes run from -1, 0..(seats-2)
    for seat = -1, (seats - 2) do
        items[#items + 1] = {
            icon = 'chair',
            label = seatLabels[seat] or ('Seat %d'):format(seat),
            onSelect = function()
                TriggerEvent('qb-radialmenu:client:ChangeSeat', seat)
            end
        }
    end

    lib.registerRadial({
        id = 'oxqb:vehicle:seats',
        items = items
    })
end

local function buildVehicleKeysItem()
    return {
        icon = Config.VehicleKeys and Config.VehicleKeys.icon or 'key',
        label = Config.VehicleKeys and (Config.VehicleKeys.title or 'Give Keys') or 'Give Keys',
        onSelect = function()
            if Config.VehicleKeys and Config.VehicleKeys.event then
                triggerConfiguredAction(Config.VehicleKeys)
            else
                TriggerEvent('qb-vehiclekeys:client:GiveKeys')
            end
        end
    }
end

local function buildVehicleRootMenu(vehicle)
    buildVehicleDoorsMenu()
    buildVehicleExtrasMenu(vehicle)
    buildVehicleSeatsMenu(vehicle)

    local rootItems = {
        {
            icon = Config.VehicleDoors and Config.VehicleDoors.icon or 'car-side',
            label = Config.VehicleDoors and (Config.VehicleDoors.title or 'Vehicle Doors') or 'Vehicle Doors',
            menu = 'oxqb:vehicle:doors'
        },
        {
            icon = Config.VehicleSeats and Config.VehicleSeats.icon or 'chair',
            label = Config.VehicleSeats and (Config.VehicleSeats.title or 'Vehicle Seats') or 'Vehicle Seats',
            menu = 'oxqb:vehicle:seats'
        },
        buildVehicleKeysItem(),
    }

    if Config.ExtrasEnabled then
        table.insert(rootItems, 2, {
            icon = Config.VehicleExtras and Config.VehicleExtras.icon or 'plus',
            label = Config.VehicleExtras and (Config.VehicleExtras.title or 'Vehicle Extras') or 'Vehicle Extras',
            menu = 'oxqb:vehicle:extras'
        })
    end

    lib.registerRadial({
        id = 'oxqb:vehicle',
        items = rootItems
    })
end

local function addVehicleGlobal()
    if hasAddedVehicle then return end
    hasAddedVehicle = true

    lib.addRadialItem({
        id = 'oxqb_root_vehicle',
        icon = 'car',
        label = 'Vehicle',
        menu = 'oxqb:vehicle'
    })
end

local function removeVehicleGlobal()
    if not hasAddedVehicle then return end
    hasAddedVehicle = false
    lib.removeRadialItem('oxqb_root_vehicle')
end

-- Job menu (dynamic)
local function updateJobMenu()
    local core = getQBCore()
    local jobName = nil
    local jobLabel = nil

    if core and PlayerData and PlayerData.job then
        jobName = PlayerData.job.name
        jobLabel = PlayerData.job.label or jobName
    end

    local jobItems = jobName and Config.JobInteractions and Config.JobInteractions[jobName] or nil

    if jobItems then
        registerRadialFromQbItems('oxqb:job', jobItems)

        if not hasAddedJob then
            hasAddedJob = true
            lib.addRadialItem({
                id = 'oxqb_root_job',
                icon = 'briefcase',
                label = jobLabel or 'Job',
                menu = 'oxqb:job'
            })
        else
            -- remove + add to update label/icon
            lib.removeRadialItem('oxqb_root_job')
            lib.addRadialItem({
                id = 'oxqb_root_job',
                icon = 'briefcase',
                label = jobLabel or 'Job',
                menu = 'oxqb:job'
            })
        end
    else
        if hasAddedJob then
            hasAddedJob = false
            lib.removeRadialItem('oxqb_root_job')
        end
    end
end

-- Optional keybind helper (depends on ox_lib exposing lib.showRadial in your version)
local function setupOptionalKeybind()
    if not Config.Keybind or Config.Keybind == '' then return end

    lib.addKeybind({
        name = 'oxqb_radial_open',
        description = 'Open ox_lib radial menu (ox_qb_radialmenu)',
        defaultKey = Config.Keybind,
        onPressed = function()
            if not Config.UseWhilstWalking and isWalking() then return end

            if Config.Toggle then
                -- toggle mode
                local current = lib.getCurrentRadialId and lib.getCurrentRadialId() or nil
                if current then
                    lib.hideRadial()
                    return
                end
            end

            local ok = false
            if lib.showRadial then
                ok = pcall(function()
                    lib.showRadial()
                end)
            end

            if not ok and not warnedNoShow then
                warnedNoShow = true
                notify('Your ox_lib build does not expose lib.showRadial(). Use FiveM Keybinds to set the ox_lib radial key (default is z).', 'inform')
            end
        end,
        onReleased = function()
            if not Config.Toggle then
                lib.hideRadial()
            end
        end
    })
end

-- QB-style helper events (doors/extras/seats/stretcher + basic clothing toggles)
RegisterNetEvent('qb-radialmenu:client:openDoor', function(door)
    local vehicle = getCurrentVehicle()
    if vehicle == 0 then return end

    door = tonumber(door or 0)

    local isOpen = GetVehicleDoorAngleRatio(vehicle, door) > 0.1
    if isOpen then
        SetVehicleDoorShut(vehicle, door, false)
    else
        SetVehicleDoorOpen(vehicle, door, false, false)
    end
end)

RegisterNetEvent('qb-radialmenu:client:setExtra', function(extra)
    local vehicle = getCurrentVehicle()
    if vehicle == 0 then return end

    extra = tonumber(extra or 0)
    if extra <= 0 then return end

    if not DoesExtraExist(vehicle, extra) then
        notify(('Extra %d does not exist on this vehicle.'):format(extra), 'error')
        return
    end

    local isOn = IsVehicleExtraTurnedOn(vehicle, extra)
    -- SetVehicleExtra: last arg is disable (1 = disable, 0 = enable)
    SetVehicleExtra(vehicle, extra, isOn and 1 or 0)
end)

RegisterNetEvent('qb-radialmenu:client:ChangeSeat', function(seat)
    local vehicle = getCurrentVehicle()
    if vehicle == 0 then return end

    seat = tonumber(seat)
    if seat == nil then return end

    if IsVehicleSeatFree(vehicle, seat) then
        SetPedIntoVehicle(PlayerPedId(), vehicle, seat)
    else
        notify('That seat is occupied.', 'error')
    end
end)

local stretcherEntity = nil
RegisterNetEvent('qb-radialmenu:client:TakeStretcher', function()
    if stretcherEntity and DoesEntityExist(stretcherEntity) then
        notify('You already have a stretcher spawned.', 'error')
        return
    end

    local model = joaat('v_med_bed1')
    RequestModel(model)
    while not HasModelLoaded(model) do Wait(0) end

    local ped = PlayerPedId()
    local coords = GetEntityCoords(ped)
    local forward = GetEntityForwardVector(ped)
    local spawn = coords + forward * 1.5

    stretcherEntity = CreateObject(model, spawn.x, spawn.y, spawn.z - 1.0, true, true, false)
    SetEntityHeading(stretcherEntity, GetEntityHeading(ped))
    SetModelAsNoLongerNeeded(model)
end)

RegisterNetEvent('qb-radialmenu:client:RemoveStretcher', function()
    if stretcherEntity and DoesEntityExist(stretcherEntity) then
        DeleteEntity(stretcherEntity)
    end
    stretcherEntity = nil
end)

-- Basic clothing toggles (very lightweight; expand if you want QB's full behavior)
local lastComponents = {}
local lastProps = {}

local clothingComponents = {
    Top = 11,
    Shirt = 8,
    Pants = 4,
    Shoes = 6,
    Gloves = 3,
    Bag = 5,
    Vest = 9,
    Mask = 1,
    Neck = 7
}

local propSlots = {
    Hat = 0,
    Glasses = 1,
    Ear = 2,
    Watch = 6,
    Bracelet = 7
}

local function toggleComponent(componentId, key)
    local ped = PlayerPedId()
    local drawable = GetPedDrawableVariation(ped, componentId)
    local texture = GetPedTextureVariation(ped, componentId)
    local palette = GetPedPaletteVariation(ped, componentId)

    if drawable ~= 0 then
        lastComponents[key] = { drawable = drawable, texture = texture, palette = palette }
        SetPedComponentVariation(ped, componentId, 0, 0, 0)
    else
        local last = lastComponents[key]
        if last then
            SetPedComponentVariation(ped, componentId, last.drawable, last.texture, last.palette)
        else
            notify(('No saved %s variation to restore.'):format(key), 'error')
        end
    end
end

local function toggleProp(propId, key)
    local ped = PlayerPedId()
    local cur = GetPedPropIndex(ped, propId)
    local tex = GetPedPropTextureIndex(ped, propId)

    if cur ~= -1 then
        lastProps[key] = { index = cur, texture = tex }
        ClearPedProp(ped, propId)
    else
        local last = lastProps[key]
        if last then
            SetPedPropIndex(ped, propId, last.index, last.texture, true)
        else
            notify(('No saved %s prop to restore.'):format(key), 'error')
        end
    end
end

RegisterNetEvent('qb-radialmenu:ToggleClothing', function(part)
    if not part then return end
    local componentId = clothingComponents[part]
    if not componentId then
        notify(('No component mapping for "%s" yet.'):format(tostring(part)), 'error')
        return
    end
    toggleComponent(componentId, part)
end)

RegisterNetEvent('qb-radialmenu:ToggleProps', function(part)
    if not part then return end
    local propId = propSlots[part]
    if not propId then
        notify(('No prop mapping for "%s" yet.'):format(tostring(part)), 'error')
        return
    end
    toggleProp(propId, part)
end)

-- QBCore events
CreateThread(function()
    getQBCore()

    if QBCore then
        PlayerData = QBCore.Functions.GetPlayerData() or {}
        updateJobMenu()

        RegisterNetEvent('QBCore:Client:OnPlayerLoaded', function()
            PlayerData = QBCore.Functions.GetPlayerData() or {}
            updateJobMenu()
        end)

        RegisterNetEvent('QBCore:Client:OnJobUpdate', function(job)
            PlayerData.job = job
            updateJobMenu()
        end)

        RegisterNetEvent('QBCore:Client:OnPlayerUnload', function()
            PlayerData = {}
            updateJobMenu()
        end)
    end

    setupStaticMenus()
    setupOptionalKeybind()

    -- Vehicle watcher
    while true do
        local veh = getCurrentVehicle()
        if veh ~= 0 then
            buildVehicleRootMenu(veh)
            addVehicleGlobal()
        else
            removeVehicleGlobal()
        end
        Wait(750)
    end
end)