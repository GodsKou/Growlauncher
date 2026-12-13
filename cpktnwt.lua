-- KOU Proxy
-- Growlauncher Lua
-- Main script

-- [01] PREFERENCES & CONFIG
pref = require("preferences")
pref:new("KouProjectConfig")
pref:load()

local function prefGetSafe(key, default)
    local ok, value = pcall(function() return pref:get(key, default) end)
    if ok and value ~= nil then return value end
    return default
end

local function prefBool(key, default)
    local value = prefGetSafe(key, default)
    if value == true or value == 1 then return true end
    if value == false or value == 0 or value == nil then return false end
    if type(value) == "string" then
        local v = value:lower():match("^%s*(.-)%s*$")
        if v == "1" or v == "true" or v == "yes" or v == "on" then return true end
        if v == "0" or v == "false" or v == "no" or v == "off" or v == "" then return false end
    end
    return default == true
end

local function prefSetSafe(key, value)
    local ok, err = pcall(function()
        pref:set(key, value)
        pref:save()
    end)
    if not ok then
        if type(log) == "function" then
            log("`4[Preferences] Gagal menyimpan " .. tostring(key) .. ": " .. tostring(err))
        end
        return false
    end
    return true
end

local savedWorld2 = tostring(prefGetSafe("saved_world_2", "") or "")

local function parseWarpDestination(destination)
    local raw = tostring(destination or ""):gsub("^%s*(.-)%s*$", "%1")
    if raw == "" or raw:find("[%c]") then return nil, nil end
    local worldName, doorID = raw:match("^([^|]+)|([^|]+)$")
    if not worldName then
        worldName = raw
    else
        worldName = worldName:gsub("^%s*(.-)%s*$", "%1")
        doorID = doorID:gsub("^%s*(.-)%s*$", "%1")
        if doorID == "" then return nil, nil end
    end
    if worldName == "" then return nil, nil end
    return worldName, doorID
end

local function warpDestination(destination, label)
    local worldName, doorID = parseWarpDestination(destination)
    if not worldName then
        ontext("`4" .. tostring(label or "World") .. " is not configured correctly.")
        return false
    end
    local target = worldName .. (doorID and ("|" .. doorID) or "")
    if type(growtopia) == "table" and type(growtopia.warpTo) == "function" then
        local ok, err = pcall(function() growtopia.warpTo(target) end)
        if ok then
            ontext("`2Teleporting to `w" .. target)
            return true
        end
        log("`4[Warp] warpTo gagal: " .. tostring(err))
    end
    if type(SendPacket) == "function" then
        SendPacket(3, "action|join_request\nname|" .. target .. "\ninvitedWorld|0")
        ontext("`2Teleport request: `w" .. target)
        return true
    end
    ontext("`4Teleport API is unavailable.")
    return false
end

local chatPrefixEnabled = prefBool("chat_prefix_enabled", true)
local chatPrefixLeft = prefBool("chat_prefix_left", true)
local chatPrefixRight = prefBool("chat_prefix_right", false)
local chatPrefixRandomColor = prefBool("chat_prefix_random_color", false)
local chatPrefixText = tostring(prefGetSafe("chat_prefix_text", "`b[KOU]") or "`b[KOU]")
local chatAutoMeEnabled = prefBool("chat_auto_me_enabled", false)
local chatPrefixSending = false

local function saveChatPrefixConfig()
    local ok, err = pcall(function()
        prefSetSafe("chat_prefix_enabled", chatPrefixEnabled)
        prefSetSafe("chat_prefix_left", chatPrefixLeft)
        prefSetSafe("chat_prefix_right", chatPrefixRight)
        prefSetSafe("chat_prefix_random_color", chatPrefixRandomColor)
        prefSetSafe("chat_prefix_text", chatPrefixText)
        prefSetSafe("chat_auto_me_enabled", chatAutoMeEnabled)
        pref:save()
    end)
    if not ok then
        log("`4[Chat Prefix] Save config error: " .. tostring(err))
        return false
    end
    return true
end

local function openChatPrefixMenu()
    local d = [[
set_default_color|`o
add_label_with_icon|big|`bChat Prefix Menu|left|1250|
add_spacer|small|
add_textbox|`wPrefix Text:|
add_text_input|chat_prefix_text|Prefix:|]] .. chatPrefixText .. [[|50|
add_spacer|small|
add_textbox|`wPrefix Position:|
add_checkbox|chat_prefix_left|Left|]] .. (chatPrefixLeft and "1" or "0") .. [[|
add_checkbox|chat_prefix_right|Right|]] .. (chatPrefixRight and "1" or "0") .. [[|
add_spacer|small|
add_checkbox|chat_prefix_enabled|Enable Prefix|]] .. (chatPrefixEnabled and "1" or "0") .. [[|
add_checkbox|chat_prefix_random_color|Random Color Mode|]] .. (chatPrefixRandomColor and "1" or "0") .. [[|
add_checkbox|chat_auto_me_enabled|Auto /me Mode|]] .. (chatAutoMeEnabled and "1" or "0") .. [[|
add_spacer|small|
add_smalltext|`7Settings are saved automatically when you press Save.|
end_dialog|chat_prefix_menu|Cancel|Save|
]]
    dialog(d)
end

local chatPrefixColorCodes = {
    "`0", "`1", "`2", "`3", "`4", "`5", "`6", "`7", "`8", "`9",
    "`a", "`b", "`c", "`d", "`e", "`f", "`g", "`h", "`i", "`j",
    "`k", "`l", "`m", "`n", "`o", "`p", "`q", "`r", "`s", "`t",
    "`u", "`v", "`w", "`x", "`y", "`z", "#"
}

local function getRandomChatPrefix()
    local code = chatPrefixColorCodes[math.random(1, #chatPrefixColorCodes)]
    return code .. chatPrefixText
end

local function parseChecklistFields(packet)
    local fields = {}
    for line in packet:gmatch("[^\r\n]+") do
        local key, value = line:match("^([^|]+)|([^|]*)$")
        if key then
            fields[key] = value
        end
    end
    return fields
end

local function processChatPrefixReturn(packet)
    local fields = parseChecklistFields(packet)
    if fields.buttonClicked == "Cancel" then
        return true
    end

    if fields.chat_prefix_text ~= nil then
        chatPrefixText = fields.chat_prefix_text
    end
    chatPrefixEnabled = fields.chat_prefix_enabled == "1"
    chatPrefixLeft = fields.chat_prefix_left == "1"
    chatPrefixRight = fields.chat_prefix_right == "1"
    chatPrefixRandomColor = fields.chat_prefix_random_color == "1"
    chatAutoMeEnabled = fields.chat_auto_me_enabled == "1"
    auto_me_mode = chatAutoMeEnabled

    saveChatPrefixConfig()
    ontext("`9Chat Prefix Config: `2Saved")
    return true
end

-- [02] WORLD & PLAYER STATE
local function checkworld()
    local worldName = nil

    local worldGetter = getWorld or getworld
    if type(worldGetter) == "function" then
        local ok, world = pcall(worldGetter)
        if ok and type(world) == "table" then
            worldName = world.name or world.worldName
        end
    end

    if type(worldName) ~= "string" and type(GetWorldName) == "function" then
        local ok, name = pcall(GetWorldName)
        if ok and type(name) == "string" then worldName = name end
    end

    if type(worldName) ~= "string" then return false end
    worldName = worldName:match("^%s*(.-)%s*$") or ""
    local upperName = worldName:upper()
    if worldName == "" or upperName == "EXIT" or upperName == "LOADING"
        or upperName == "CONNECTING" then
        return false
    end

    local localGetter = GetLocal or getLocal
    if type(localGetter) ~= "function" then return false end
    local okPlayer, player = pcall(localGetter)
    if not okPlayer or type(player) ~= "table" then return false end

    local netid = tonumber(player.netid or player.netID)
    if not netid or netid <= 0 then return false end
    return true
end

local function GetObjectListSafe()
    if not checkworld() then return nil end
    local getter = getObjectList or GetObjectList
    if type(getter) ~= "function" then return nil end
    local ok, objects = pcall(getter)
    if not ok or type(objects) ~= "table" or next(objects) == nil then
        return nil
    end
    return objects
end
local function GetPlayerListSafe()
    if not checkworld() then return nil end
    local getter = getPlayerList or GetPlayerList
    if type(getter) ~= "function" then return nil end
    local ok, players = pcall(getter)
    if not ok or type(players) ~= "table" or next(players) == nil then
        return nil
    end
    return players
end
growz_enabled = prefBool("growz_enabled", false)
saveworldsaved = tostring(prefGetSafe("save_world", "") or "")
speed_growz = tonumber(prefGetSafe("speed_growz", 3)) or 3
speed_growz = math.max(0, math.min(8, speed_growz))
local function normalizePrefBool(value, default)
    if value == true or value == 1 then return true end
    if value == false or value == 0 then return false end
    if type(value) == "string" then
        local v = value:lower():match("^%s*(.-)%s*$")
        if v == "true" or v == "1" or v == "yes" or v == "on" then return true end
        if v == "false" or v == "0" or v == "no" or v == "off" or v == "" then return false end
    end
    return default == true
end

local function readPrefBool(key, default)
    local ok, value = pcall(function() return prefGetSafe(key, default) end)
    if not ok then
        return default == true
    end
    return normalizePrefBool(value, default)
end

local function saveAntiLagPref(value)
    local enabled = normalizePrefBool(value, false)
    local ok, err = pcall(function()
        prefSetSafe("antilag", enabled)
        prefSetSafe("cheat_antilag", enabled)
        pref:save()
    end)
    if not ok then
        return false
    end
    return true
end

antilag = readPrefBool("antilag", readPrefBool("cheat_antilag", false))

fastdrop = prefBool("fastdrop", false)
fasttake = prefBool("fasttake", false)
punch_collect_enabled = false
NoCollect = false
noparticle = prefBool("noparticle", false)
blink_color = prefBool("blink_color", false)
world_collect_drop_logs_enabled = prefBool("world_collect_drop_logs_enabled", true)
local relogWorld = nil
local relogPending = false
local checklist = {
    blinkMode = prefBool("checklist_blinkMode", false)
}
local blinkThreadRunning = false

-- [03] CHECKLIST
local function applyChecklistBlink()
    blinking = (checklist.blinkMode == true) or (blink_color == true)
    if blinking and not blinkThreadRunning then
        blinkThreadRunning = true
        runThread(function()
            local ok, err = pcall(setblink)
            if not ok then
                log("`4[Blink] Thread error: " .. tostring(err))
            end
            blinkThreadRunning = false
        end)
    end
end
local function saveChecklist()
    local ok, err = pcall(function()
        prefSetSafe("checklist_blinkMode", checklist.blinkMode)
        pref:save()
    end)
    if not ok then
        log("`4[Checklist] Gagal menyimpan: " .. tostring(err))
        return false
    end
    log("`2[Checklist] Konfigurasi berhasil disimpan.")
    return true
end
local function openChecklist()
    local dialog = [[
set_default_color|`o
add_label_with_icon|big|`wChecklist Settings|left|32|
add_spacer|small|
]]
    dialog = dialog
        .. "add_checkbox|blink_mode|`wBlink Mode|"
        .. (checklist.blinkMode and "1" or "0") .. "|\n"
    dialog = dialog .. [[
add_spacer|small|
end_dialog|checklist_dialog|Cancel|Save|
]]
    SendVariant({v1 = "OnDialogRequest", v2 = dialog})
end
local function processChecklistReturn(packet)
    local fields = parseChecklistFields(packet)
    if fields.buttonClicked == "Cancel" then
        return true
    end
    if fields.blink_mode == nil then
        log("`4[Checklist] Data checkbox Blink Mode tidak ditemukan.")
        return true
    end
    checklist.blinkMode = fields.blink_mode == "1"
    if not saveChecklist() then
        return true
    end
    applyChecklistBlink()
    log("`2[Checklist] Blink Mode: " .. (checklist.blinkMode and "ON" or "OFF"))
    return true
end

-- [04] MAIN MENU & UI
modmeno = [[
{
    "sub_name": "MOD TOOLS",
    "icon": "Wrench",
    "description": "MODIFICATION CENTER",
    "menu": [
        {
            "type": "labelapp",
            "icon": "Search",
            "text": "SCANNER TOOLS",
            "description": "Scan floating items and blocks"
        },
        {
            "type": "button",
            "text": "Scan Floating Items",
            "description": "Open GrowScan Floating Items dialog",
            "alias": "scan_floating"
        },
        {
            "type": "button",
            "text": "Scan World Blocks",
            "description": "Open GrowScan World Blocks dialog",
            "alias": "scan_block"
        },
        {
            "type": "labelapp",
            "icon": "Build",
            "text": "PLAYER MODIFICATIONS",
            "description": "Movement and player options"
        },
        {
            "text": "FindPath",
            "description": "Teleport to a target tile using FindPath",
            "type": "toggle",
            "default": false
        },
        {
            "text": "ModFly",
            "description": "Fly like creative mode",
            "type": "toggle",
            "default": false
        },
        {
            "text": "Pos Pull",
            "description": "Enable position-based pull detector",
            "type": "toggle",
            "default": false,
            "alias": "pos_pull",
            "autosave": false
        },
        {
            "text": "Set Pull",
            "description": "Punch tiles to save or remove position detector points",
            "type": "toggle",
            "default": false,
            "alias": "set_pull_mode",
            "autosave": false
        },
        {
            "text": "Growz V2",
            "description": "Adjust player movement speed",
            "type": "toggle",
            "default": ]] .. tostring(growz_enabled) .. [[,
            "expandable": true,
            "list_child": [
                {
                    "text": "GROWZ SPEED",
                    "type": "slider",
                    "min": 0,
                    "max": 8,
                    "use_dot": true,
                    "step": 7,
                    "default": ]] .. tostring(speed_growz) .. [[,
                    "alias": "speed_growz"
                }
            ]
        },
        {
            "type": "labelapp",
            "icon": "Speed",
            "text": "PERFORMANCE",
            "description": "Rendering and item collection"
        },
        {
            "type": "toggle",
            "text": "Antilag",
            "description": "Skip render background",
            "default": ]] .. tostring(antilag) .. [[,
            "alias": "cheat_antilag",
            "autosave": true
        },
        {
            "type": "toggle",
            "text": "No Particle",
            "description": "Skip all render particles",
            "default": ]] .. tostring(noparticle) .. [[,
            "alias": "config_cheat_noparticle",
            "autosave": true
        },
        {
            "type": "toggle",
            "text": "Fast Drop",
            "description": "Enable fast drop mode",
            "default": ]] .. tostring(fastdrop) .. [[,
            "alias": "cheat_config_fastdrop_active",
            "autosave": true
        },
        {
            "type": "toggle",
            "text": "Punch Collect",
            "description": "Collect nearby floating items when punching",
            "default": ]] .. tostring(punch_collect_enabled) .. [[,
            "alias": "punch_collect_toggle",
            "autosave": false
        },
        {
            "type": "toggle",
            "text": "No Collect",
            "description": "Block item pickup packets (type 11)",
            "default": ]] .. tostring(NoCollect) .. [[,
            "alias": "no_collect_toggle",
            "autosave": false
        },
        {
            "type": "toggle",
            "text": "Fast Take",
            "description": "Instantly picks up items without delay",
            "default": ]] .. tostring(fasttake) .. [[
        }
    ]
}
]]
csnmeno = [[
{
    "sub_name": "CSN CENTER",
    "icon": "RemoveRedEye",
    "description": "GAME MODE CENTER",
    "menu": [
        {
            "type": "labelapp",
            "icon": "Tune",
            "text": "GAME CONFIGURATION",
            "description": "Select your preferred game mode"
        },
        {
            "type": "dropdown",
            "value": "[\"NUMBER ONLY\",\"FAST WHEEL\",\"REME\",\"LEME\",\"LEWA\"]",
            "default": ]] .. tostring(math.max(0, math.min(4, tonumber(prefGetSafe("game_mode", 0)) or 0))) .. [[,
            "alias": "game_mode",
            "text": "CSN MODE",
            "description": "Select game mode"
        },
        {
            "type": "input_string",
            "alias": "save_world",
            "text": "SAVE WORLD",
            "default": "]] .. saveworldsaved .. [[",
            "icon": "LocationOn",
            "label": "World Name",
            "placeholder": "EXIT"
        },
        {
            "type": "button",
            "text": "Warp To Save",
            "icon": "Bolt",
            "alias": "wptosave"
        },
        {
            "type": "input_string",
            "alias": "save_world_2",
            "text": "SAVE WORLD 2",
            "default": "]] .. savedWorld2 .. [[",
            "icon": "LocationOn",
            "label": "World 2 Name",
            "placeholder": "WORLDNAME"
        },
        {
            "type": "button",
            "text": "Teleport World 2",
            "icon": "Bolt",
            "alias": "warp_world_2"
        },
        {
            "type": "labelapp",
            "icon": "Search",
            "text": "ITEM IDENTIFICATION",
            "description": "Find and select item IDs"
        },
        {
            "type": "item_picker",
            "text": "ID Finder",
            "item": "Blank",
            "default": "Blank",
            "alias": "selected_item"
        }
    ]
}
]]
bjmeno = [[
{
    "sub_name": "BJ CENTER",
    "icon": "RemoveRedEye",
    "description": "BJ ACTION CENTER",
    "menu": [
    {
            "type": "labelapp",
            "icon": "RemoveRedEye",
            "text": "BJ ACTION MENU",
            "description": "Quick access to item actions"
        },
                {
            "text": "Show Collected Gems",
            "type": "toggle",
            "icon": "Bolt",
            "alias": "show_collected_gems_toggle"
        },
        {
            "text": "Scan Gems Mode",
            "description": "Scan Gems",
            "type": "toggle",
            "default": false,
            "alias": "scan_gems"
        },
        {
            "text": "Scan Gems Repeat",
            "description": "Repeat Scan Gems",
            "type": "toggle",
            "default": false,
            "alias": "scan_gems_repeat"
        },
        {
            "text": "Take Block",
            "type": "button",
            "icon": "Bolt",
            "alias": "takingblock"
        },
        {
            "text": "Check Gems",
            "type": "button",
            "icon": "Bolt",
            "alias": "checkgemss"
        },
        {
            "text": "Show Collected Gems",
            "type": "button",
            "icon": "Bolt",
            "alias": "checkcollectedgems"
        },
        {
            "text": "Scan Gems",
            "type": "button",
            "icon": "Bolt",
            "alias": "scan_gems1x"
        },
        {
            "type": "labelapp",
            "icon": "Bolt",
            "text": "BET MANAGEMENT",
            "description": "Bet and payout actions"
        },
        {
            "text": "BTK",
            "type": "button",
            "icon": "Bolt",
            "alias": "btkbutton"
        },
        {
            "text": "Take Bet",
            "type": "button",
            "icon": "Bolt",
            "alias": "takebet"
        },
        {
            "text": "Drop Tax",
            "type": "button",
            "icon": "Bolt",
            "alias": "droptax"
        },
        {
            "text": "Drop Payout",
            "type": "button",
            "icon": "Bolt",
            "alias": "droppayout"
        },
        {
            "type": "labelapp",
            "icon": "RemoveRedEye",
            "text": "PLAYER PAYOUTS",
            "description": "Select the target player"
       drop = prefBool("fastdrop", false)
fasttake = prefBool("fasttake", false)
punch_collect_enabled = false
abcdNoCollect = false
noparticle = prefBool("noparticle", false)
blink_color = prefBool("blink_color", false)
world_collect_drop_logs_enabled = prefBool("world_collect_drop_logs_enabled", true)
local relogWorld = nil
local relogPending = false
local checklist = {
    blinkMode = prefBool("checklist_blinkMode", false)
}
local blinkThreadRunning = false
local function applyChecklistBlink()
    blinking = (checklist.blinkMode == true) or (blink_color == true)
    if blinking and not blinkThreadRunning then
        blinkThreadRunning = true
        runThread(function()
            local ok, err = pcall(setblink)
            if not ok then
                log("`4[Blink] Thread error: " .. tostring(err))
            end
            blinkThreadRunning = false
        end)
    end
end
local function saveChecklist()
    local ok, err = pcall(function()
        prefSetSafe("checklist_blinkMode", checklist.blinkMode)
        pref:save()
    end)
    if not ok then
        log("`4[Checklist] Gagal menyimpan: " .. tostring(err))
        return false
    end
    log("`2[Checklist] Konfigurasi berhasil disimpan.")
    return true
end
local function openChecklist()
    local dialog = [[
set_default_color|`o
add_label_with_icon|big|`wChecklist Settings|left|32|
add_spacer|small|
]]
    dialog = dialog
        .. "add_checkbox|blink_mode|`wBlink Mode|"
        .. (checklist.blinkMode and "1" or "0") .. "|\n"
    dialog = dialog .. [[
add_spacer|small|
end_dialog|checklist_dialog|Cancel|Save|
]]
    SendVariant({v1 = "OnDialogRequest", v2 = dialog})
end
local function processChecklistReturn(packet)
    local fields = parseChecklistFields(packet)
    if fields.buttonClicked == "Cancel" then
        return true
    end
    if fields.blink_mode == nil then
        log("`4[Checklist] Data checkbox Blink Mode tidak ditemukan.")
        return true
    end
    checklist.blinkMode = fields.blink_mode == "1"
    if not saveChecklist() then
        return true
    end
    applyChecklistBlink()
    log("`2[Checklist] Blink Mode: " .. (checklist.blinkMode and "ON" or "OFF"))
    return true
end
modmeno = [[
{
    "sub_name": "MOD TOOLS",
    "icon": "Wrench",
    "description": "MODIFICATION CENTER",
    "menu": [
        {
            "type": "labelapp",
            "icon": "Search",
            "text": "SCANNER TOOLS",
            "description": "Scan floating items and blocks"
        },
        {
            "type": "button",
            "text": "Scan Floating Items",
            "description": "Open GrowScan Floating Items dialog",
            "alias": "scan_floating"
        },
        {
            "type": "button",
            "text": "Scan World Blocks",
            "description": "Open GrowScan World Blocks dialog",
            "alias": "scan_block"
        },
        {
            "type": "labelapp",
            "icon": "Build",
            "text": "PLAYER MODIFICATIONS",
            "description": "Movement and player options"
        },
        {
            "text": "FindPath",
            "description": "Teleport to a target tile using FindPath",
            "type": "toggle",
            "default": false
        },
        {
            "text": "ModFly",
            "description": "Fly like creative mode",
            "type": "toggle",
            "default": false
        },
        {
            "text": "Growz V2",
            "description": "Adjust player movement speed",
            "type": "toggle",
            "default": ]] .. tostring(growz_enabled) .. [[,
            "expandable": true,
            "list_child": [
                {
                    "text": "GROWZ SPEED",
                    "type": "slider",
                    "min": 0,
                    "max": 8,
                    "use_dot": true,
                    "step": 7,
                    "default": ]] .. tostring(speed_growz) .. [[,
                    "alias": "speed_growz"
                }
            ]
        },
        {
            "type": "labelapp",
            "icon": "Speed",
            "text": "PERFORMANCE",
            "description": "Rendering and item collection"
        },
        {
            "type": "toggle",
            "text": "Antilag",
            "description": "Skip render background",
            "default": ]] .. tostring(antilag) .. [[,
            "alias": "cheat_antilag",
            "autosave": true
        },
        {
            "type": "toggle",
            "text": "No Particle",
            "description": "Skip all render particles",
            "default": ]] .. tostring(noparticle) .. [[,
            "alias": "config_cheat_noparticle",
            "autosave": true
        },
        {
            "type": "toggle",
            "text": "Fast Drop",
            "description": "Enable fast drop mode",
            "default": ]] .. tostring(fastdrop) .. [[,
            "alias": "cheat_config_fastdrop_active",
            "autosave": true
        },
        {
            "type": "toggle",
            "text": "Punch Collect",
            "description": "Collect nearby floating items when punching",
            "default": ]] .. tostring(punch_collect_enabled) .. [[,
            "alias": "punch_collect_toggle",
            "autosave": false
        },
        {
            "type": "toggle",
            "text": "No Collect",
            "description": "Block item pickup packets (type 11)",
            "default": ]] .. tostring(abcdNoCollect) .. [[,
            "alias": "no_collect_toggle",
            "autosave": false
        },
        {
            "type": "toggle",
            "text": "Fast Take",
            "description": "Instantly picks up items without delay",
            "default": ]] .. tostring(fasttake) .. [[
        }
    ]
}
]]
csnmeno = [[
{
    "sub_name": "CSN CENTER",
    "icon": "RemoveRedEye",
    "description": "GAME MODE CENTER",
    "menu": [
        {
            "type": "labelapp",
            "icon": "Tune",
            "text": "GAME CONFIGURATION",
            "description": "Select your preferred game mode"
        },
        {
            "type": "dropdown",
            "value": "[\"NUMBER ONLY\",\"FAST WHEEL\",\"REME\",\"LEME\",\"LEWA\"]",
            "default": ]] .. tostring(math.max(0, math.min(4, tonumber(prefGetSafe("game_mode", 0)) or 0))) .. [[,
            "alias": "game_mode",
            "text": "CSN MODE",
            "description": "Select game mode"
        },
        {
            "type": "input_string",
            "alias": "save_world",
            "text": "SAVE WORLD",
            "default": "]] .. saveworldsaved .. [[",
            "icon": "LocationOn",
            "label": "World Name",
            "placeholder": "EXIT"
        },
        {
            "type": "button",
            "text": "Warp To Save",
            "icon": "Bolt",
            "alias": "wptosave"
        },
        {
            "type": "input_string",
            "alias": "save_world_2",
            "text": "SAVE WORLD 2",
            "default": "]] .. savedWorld2 .. [[",
            "icon": "LocationOn",
            "label": "World 2 Name",
            "placeholder": "WORLDNAME"
        },
        {
            "type": "button",
            "text": "Teleport World 2",
            "icon": "Bolt",
            "alias": "warp_world_2"
        },
        {
            "type": "labelapp",
            "icon": "Search",
            "text": "ITEM IDENTIFICATION",
            "description": "Find and select item IDs"
        },
        {
            "type": "item_picker",
            "text": "ID Finder",
            "item": "Blank",
            "default": "Blank",
            "alias": "selected_item"
        }
    ]
}
]]
bjmeno = [[
{
    "sub_name": "BJ CENTER",
    "icon": "RemoveRedEye",
    "description": "BJ ACTION CENTER",
    "menu": [
    {
            "type": "labelapp",
            "icon": "RemoveRedEye",
            "text": "BJ ACTION MENU",
            "description": "Quick access to item actions"
        },
                {
            "text": "Show Collected Gems",
            "type": "toggle",
            "icon": "Bolt",
            "alias": "show_collected_gems_toggle"
        },
        {
            "text": "Scan Gems Mode",
            "description": "Scan Gems",
            "type": "toggle",
            "default": false,
            "alias": "scan_gems"
        },
        {
            "text": "Scan Gems Repeat",
            "description": "Repeat Scan Gems",
            "type": "toggle",
            "default": false,
            "alias": "scan_gems_repeat"
        },
        {
            "text": "Take Block",
            "type": "button",
            "icon": "Bolt",
            "alias": "takingblock"
        },
        {
            "text": "Check Gems",
            "type": "button",
            "icon": "Bolt",
            "alias": "checkgemss"
        },
        {
            "text": "Show Collected Gems",
            "type": "button",
            "icon": "Bolt",
            "alias": "checkcollectedgems"
        },
        {
            "text": "Scan Gems",
            "type": "button",
            "icon": "Bolt",
            "alias": "scan_gems1x"
        },
        {
            "type": "labelapp",
            "icon": "Bolt",
            "text": "BET MANAGEMENT",
            "description": "Bet and payout actions"
        },
        {
            "text": "BTK",
            "type": "button",
            "icon": "Bolt",
            "alias": "btkbutton"
        },
        {
            "text": "Take Bet",
            "type": "button",
            "icon": "Bolt",
            "alias": "takebet"
        },
        {
            "text": "Drop Tax",
            "type": "button",
            "icon": "Bolt",
            "alias": "droptax"
        },
        {
            "text": "Drop Payout",
            "type": "button",
            "icon": "Bolt",
            "alias": "droppayout"
        },
        {
            "type": "labelapp",
            "icon": "RemoveRedEye",
            "text": "PLAYER PAYOUTS",
            "description": "Select the target player"
        },
        {
            "text": "Drop To Player 1",
            "type": "button",
            "icon": "Bolt",
            "alias": "win1"
        },
        {
            "text": "Drop To Player 2",
            "type": "button",
            "icon": "Bolt",
            "alias": "win2"
        },
        {
            "text": "Drop To Player 3",
            "type": "button",
            "icon": "Bolt",
            "alias": "win3"
        },
        {
            "text": "Drop To Player 4",
            "type": "button",
            "icon": "Bolt",
            "alias": "win4"
        }
    ]
}
]]
logsmeno = [[
{
    "sub_name": "LOG CENTER",
    "icon": "RemoveRedEye",
    "description": "LOG WORLD CENTER",
    "menu": [
        {
            "type": "labelapp",
            "icon": "Tune",
            "text": "Log World",
            "description": "Configure world log recording"
        },
        {
            "text": "Enable Collect/Drop Logs",
            "description": "Turn world lock logging on or off",
            "type": "toggle",
            "default": ]] .. tostring(world_collect_drop_logs_enabled) .. [[,
            "alias": "world_collect_drop_logs_toggle",
            "autosave": true
        },
        {
            "text": "Open Collect/Drop Logs",
            "type": "button",
            "icon": "Bolt",
            "alias": "collect/droppedlock"
        },
        {
            "text": "Spin Logs",
            "type": "button",
            "icon": "Bolt",
            "alias": "spinlogss"
        }
    ]
}
]]
-- Restore saved toggle states BEFORE registering the JSON module.
-- addIntoModule() reads the JSON immediately, so changing defaults later has no UI effect.
local initialVisualGemsMode = prefBool("visual_gems_mode_enabled", false)
local initialGemsRepeat = prefBool("gems_repeat_enabled", false)
bjmeno = bjmeno:gsub('"default": false,%s*"alias": "scan_gems"',
    '"default": ' .. tostring(initialVisualGemsMode) .. ',\n            "alias": "scan_gems"')
bjmeno = bjmeno:gsub('"default": false,%s*"alias": "scan_gems_repeat"',
    '"default": ' .. tostring(initialGemsRepeat) .. ',\n            "alias": "scan_gems_repeat"')

require("IniEy")
addCategory("KOU PROJECT", "settings")
addIntoModule(modmeno, "KOU PROJECT")
addIntoModule(csnmeno, "KOU PROJECT")
addIntoModule(bjmeno, "KOU PROJECT")
addIntoModule(logsmeno, "KOU PROJECT")
sendNotification("KOU PROXY")
world_logs = {}
spin_logs = {}
max_logs_limit = 50
function add_log(table_ref, msg)
    local clean_msg = tostring(msg or ""):gsub("\n", " ")
    table.insert(table_ref, 1, clean_msg)
    if #table_ref > max_logs_limit then
        table.remove(table_ref)
    end
end
function show_logs_menu()
    local logs_menu = [[
set_bg_color|10, 10, 10, 180|
set_border_color|180, 180, 180, 180|
add_label_with_icon|big|`wCCTV `9Logs `bSystem|left|32|
add_smalltext|`7DATABASE MONITORING SYSTEM|
add_spacer|small|
add_textbox|`oSelect a database module to inspect.|left|
add_spacer|small|
add_label|small|`9━━━ `wLOG MODULES `9━━━|left|
add_button|btn_world_logs|`wWorld `2Collect/`4Drop `wLogs|
add_button|btn_spin_logs|`wRoulette `9Spin `wLogs|
add_spacer|small|
add_textbox|`7System Status: `2ONLINE|left|
add_quick_exit||
end_dialog|logs_menu_main|||
]]
    dialog(logs_menu)
end
local wcd_snapshot, wcd_world, wcd_inventory_snapshot = nil, nil, nil
local world_logs_search = ""
local lock_ids = {242, 1796, 7188}
local function wcd_world_name()
    local world
    if type(getWorld) == "function" then
        local ok, value = pcall(getWorld)
        if ok then world = value end
    elseif type(getworld) == "function" then
        local ok, value = pcall(getworld)
        if ok then world = value end
    end
    local name = (type(world) == "table" and world.name) or nil
    if (not name or name == "") and type(GetWorldName) == "function" then
        local ok, value = pcall(GetWorldName)
        if ok then name = value end
    end
    if type(name) ~= "string" or name == "" or name:upper() == "EXIT" then return nil end
    return name
end
local function wcd_get_inventory()
    local result = {}
    for _, id in ipairs(lock_ids) do result[id] = type(inv) == "function" and (tonumber(inv(id)) or 0) or 0 end
    return result
end
local function wcd_item_name(id)
    return id == 242 and "WL" or id == 1796 and "DL" or id == 7188 and "BGL" or "LOCK"
end
local function wcd_player_name(player)
    return tostring(player and (player.name or player.name4 or player.displayName or player.name3) or "Unknown")
        :gsub("|", "/"):gsub("\n", " "):match("^%s*(.-)%s*$") or "Unknown"
end
local function wcd_my_name()
    local player
    if type(GetLocal) == "function" then
        local ok, value = pcall(GetLocal)
        if ok then player = value end
    end
    return wcd_player_name(player or {name = nick})
end
local function wcd_nearest_player(x, y, max_distance)
    local best, best_distance = "Unknown", (max_distance or 160)
    local players = {}
    if type(GetLocal) == "function" then
        local ok, p = pcall(GetLocal)
        if ok and p then players[#players + 1] = p end
    end
    local getter = GetPlayerList or GetPlayers or getPlayerList
    if type(getter) == "function" then
        local ok, list = pcall(getter)
        if ok and type(list) == "table" then
            for _, p in pairs(list) do players[#players + 1] = p end
        end
    end
    for _, p in ipairs(players) do
        if type(p) == "table" then
            local pos = type(p.pos) == "table" and p.pos or {}
            local px = tonumber(p.posX or p.pos_x or pos.x or p.x) or 0
            local py = tonumber(p.posY or p.pos_y or pos.y or p.y) or 0
            if math.abs(x) > 1000 and math.abs(px) < 1000 then px = px * 32 end
            if math.abs(y) > 1000 and math.abs(py) < 1000 then py = py * 32 end
            local distance = math.sqrt((px - x)^2 + (py - y)^2)
            if distance < best_distance then best, best_distance = wcd_player_name(p), distance end
        end
    end
    return best
end
local function wcd_add_log(action, player, amount, id, world)
    local color = id == 242 and "`9" or id == 1796 and "`1" or id == 7188 and "`e" or "`w"
    local arrow = action == "COLLECT" and "`w<<" or "`w>>"
    local action_color = action == "COLLECT" and "`2" or "`4"
    local msg = "`w[ `4" .. os.date("%H:%M:%S") .. " `w] `w[ " .. action_color .. action .. " `w] " ..
        tostring(player or "Unknown") .. " in `2" .. tostring(world) .. " `b" .. arrow .. " " ..
        color .. tostring(amount) .. " `w" .. wcd_item_name(id)
    add_log(world_logs, msg)
end
local function wcd_scan_world()
    if world_collect_drop_logs_enabled ~= true then
        wcd_snapshot, wcd_world, wcd_inventory_snapshot = nil, nil, nil
        return
    end
    if type(checkworld) ~= "function" or not checkworld() then
        wcd_snapshot, wcd_world, wcd_inventory_snapshot = nil, nil, nil
        return
    end
    local world = wcd_world_name()
    if not world then wcd_snapshot, wcd_world, wcd_inventory_snapshot = nil, nil, nil; return end
    if world ~= wcd_world then
        wcd_world, wcd_snapshot, wcd_inventory_snapshot = world, nil, nil
    end
    local inv_now = wcd_get_inventory()
    local delta = {}
    for _, id in ipairs(lock_ids) do delta[id] = inv_now[id] - ((wcd_inventory_snapshot and wcd_inventory_snapshot[id]) or inv_now[id]) end
    local getter = getObjectList or GetObjectList
    if type(getter) ~= "function" then return end
    local ok, objects = pcall(getter)
    if not ok or type(objects) ~= "table" or next(objects) == nil then return end
    local current = {}
    for _, obj in pairs(objects) do
        if type(obj) == "table" then
            local id = tonumber(obj.itemid or obj.itemID or obj.id_item) or -1
            if id == 242 or id == 1796 or id == 7188 then
                local pos = type(obj.pos) == "table" and obj.pos or {}
                local x = tonumber(obj.posX or obj.pos_x or pos.x or obj.x) or 0
                local y = tonumber(obj.posY or obj.pos_y or pos.y or obj.y) or 0
                local amount = math.max(1, tonumber(obj.amount or obj.count) or 1)
                local object_id = obj.id or obj.uid or obj.object_id
                local key = object_id ~= nil and ("id:" .. tostring(object_id)) or (id .. ":" .. x .. ":" .. y)
                current[key] = {id = id, amount = amount, x = x, y = y}
            end
        end
    end
    if wcd_snapshot then
        for key, obj in pairs(current) do
            local old = wcd_snapshot[key]
            local change = old and obj.id == old.id and obj.amount > old.amount and (obj.amount - old.amount) or (not old and obj.amount or 0)
            if change > 0 then
                local who = delta[obj.id] < 0 and wcd_my_name() or wcd_nearest_player(obj.x, obj.y, 160)
                wcd_add_log("DROPPED", who, change, obj.id, world)
            end
        end
        for key, old in pairs(wcd_snapshot) do
            local obj = current[key]
            local change = not obj and old.amount or (obj and obj.id == old.id and obj.amount < old.amount and (old.amount - obj.amount) or 0)
            if change > 0 then
                local who = delta[old.id] > 0 and wcd_my_name() or wcd_nearest_player(old.x, old.y, 96)
                wcd_add_log("COLLECT", who, change, old.id, world)
            end
        end
    end
    wcd_snapshot, wcd_inventory_snapshot = current, inv_now
end
local function show_world_logs(query)
    if query ~= nil then world_logs_search = tostring(query) end
    local search = world_logs_search:lower()
    local d = "set_default_color|`o\nset_bg_color|10, 10, 10, 180\nset_border_color|180, 180, 180, 180\nadd_label_with_icon|big|`bWorld Collect/Drop Logs|left|3826|\n"
    d = d .. "add_text_input|world_player_search|Search player name:|" .. world_logs_search .. "|30|\n"
    d = d .. "add_button|btn_search_world_player|`2Search Player|\nadd_spacer|small|\n"
    local found = false
    for _, entry in ipairs(world_logs) do
        local plain = tostring(entry):gsub("`.", "")
        local player = plain:match("%[DROPPED%]%s*(.-)%s+in%s+") or plain:match("%[COLLECT%]%s*(.-)%s+in%s+") or ""
        if search == "" or player:lower():find(search, 1, true) then
            d = d .. "add_textbox|" .. entry .. "|left|\n"
            found = true
        end
    end
    if not found then d = d .. "add_textbox|`7No matching world logs.|left|\n" end
    d = d .. "add_spacer|small|\nadd_button|btn_clear_world_logs|`4Clear Logs|\n"
    d = d .. "add_button|btn_world_logs_back|`wBack to Menu|\nend_dialog|logs_view|Close||\n"
    dialog(d)
end
local initialGameMode = tonumber(prefGetSafe("game_mode", 0)) or 0
if initialGameMode < 0 or initialGameMode > 4 then initialGameMode = 0 end
local savedSpinModes = {"NUMBERONLY", "FAST WHEEL", "REME", "LEME", "LEWA"}
spin_mode = savedSpinModes[initialGameMode + 1]
spintext = nil
uidplayer = nil
GTPS = true
systemlog = "`7[ `4KILLYOURIDOL `7]`o "
date = os.date("%d, %b, %Y")
tanggal = os.date("%d")
bulan = os.date("%B")
tahun = os.date("%Y")
hari = os.date("%A")
modfly = 0
tele = 0
checktile = false
conte = 0
count = 0
checkwl = growtopia.checkInventory(242)
checkdl = growtopia.checkInventory(1796)
checkbgl = growtopia.checkInventory(7188)
auto_bgl_mode = false
collectedgems = false
local localPlayerAtStart = nil
if type(GetLocal) == "function" then
    local ok, result = pcall(GetLocal)
    if ok then localPlayerAtStart = result end
end
nick = (type(localPlayerAtStart) == "table" and localPlayerAtStart.name) or "Player"
cg = 0
auto_drop_count = 0
local player1x
local player1y
local player2x
local player2y
local player3x
local player3y
local player4x
local player4y
local takeleftx
local takelefty
local takerightx
local takerighty
local gemsleftx1
local gemslefty1
local gemsleftx2
local gemslefty2
local gemsleftx3
local gemslefty3
local gemsleftx4
local gemslefty4
local gemsleftx5
local gemslefty5
local gemsleftx6
local gemslefty6
local gemsleftx7
local gemslefty7
local gemsleftx8
local gemslefty8
local backposx
local backposy
local gemsrightx1
local gemsrighty1
local gemsrightx2
local gemsrighty2
local gemsrightx3
local gemsrighty3
local gemsrightx4
local gemsrighty4
local gemsrightx5
local gemsrighty5
local gemsrightx6
local gemsrighty6
local gemsrightx7
local gemsrighty7
local gemsrightx8
local gemsrighty8

local function saveGemToggleConfig()
    local ok, err = pcall(function()
        prefSetSafe("visual_gems_mode_enabled", visual_gems_mode == true)
        prefSetSafe("gems_repeat_enabled", gemsrepeat == true)
        pref:save()
    end)
    if not ok then log("`4[Gems] AutoSave error: " .. tostring(err)) end
    return ok
end

Aount = betwl
data ={}
taxset = "5"
saved_tax = 0
local savedWeather = tonumber(prefGetSafe("saved_weather", nil))
if savedWeather == 0 then savedWeather = nil end -- ID 0 disimpan sebagai status default/non-override.
local pull = false
local kick = false
local ban = false
local function applySavedVisualWeather()
    if not savedWeather or not growtopia or type(growtopia.setWeather) ~= "function" then
        return false
    end
    local ok = pcall(function()
        growtopia.setWeather(savedWeather)
    end)
    return ok
end
local function removeVisualWeather()
    savedWeather = nil
    pcall(function()
        prefSetSafe("saved_weather", 0)
        pref:save()
    end)
    if growtopia and type(growtopia.setWeather) == "function" then
        local ok = pcall(function() growtopia.setWeather(0) end)
        if not ok then
            pcall(function() growtopia.setWeather(nil) end)
        end
    end
    return true
end
auto_accept_mode = false
auto_accept_hide_ticks = 0
punchgems = false
blinking = (checklist.blinkMode == true) or (blink_color == true)
kouproject = true
auto_me_mode = chatAutoMeEnabled
gemsrepeat = prefBool("gems_repeat_enabled", false)
spam_tick = 0
visual_gems_mode = prefBool("visual_gems_mode_enabled", false)

autocrime = false
previousCounterGems = getGems() or 0
collectedCounterGems = 0
lastGemGainTime = 0
show_gems_collected = false
local savedGameMode = initialGameMode
local gameModeNames = {"number_only", "number", "reme", "leme", "lewa"}
Config = {
	gameMode = gameModeNames[savedGameMode + 1],
	autoConvert = prefBool("auto_convert_enabled", true),
    autoConvertStep = 1,
    autoConvertX = 57,
    autoConvertY = 41,
    blink = false
	}
function notify(msg)
    if growtopia and growtopia.notify then
        growtopia.notify(msg)
    end
    log(msg)
end
function message(hax)
if not checkworld() then return false end
local ok = pcall(function()
    SendPacket(2, "action|input\n|text|(troll) " .. tostring(hax or ""))
end)
return ok
end
function kou(var)
var = {}
var.v1 = "OnAddNotification"
var.v3 = "`4KOU PROJECT"
var.v4 = "audio/gauntlet_spawn.wav"
SendVariant(var)
return true
end
function wear(id)
    id = tonumber(id)
    if not id or id <= 0 or not checkworld() then return false end
    -- Never send an equip packet for an item that is not in the backpack.
    if type(inv) == "function" and (tonumber(inv(id)) or 0) <= 0 then return false end
    local pkt = {type = 10, value = id}
    local ok = pcall(SendPacketRaw, false, pkt)
    return ok
end
 
-- Independent auto-wear logic. This is separate from the Auto Convert toggle.
-- Wear World Lock while the backpack holds 100 or more WL.
-- Uses the requested one-second os.time() gate to avoid repeated wear packets.
local last_compress = 0
if type(runThread) == "function" and type(Sleep) == "function" then
    runThread(function()
        while true do
            if checkworld() then
                local now = os.time()
                if (tonumber(inv(242)) or 0) >= 100
                    and (now - last_compress >= 1) then
                    wear(242)
                    last_compress = now
                end
            end
            Sleep(100)
        end
    end)
end
function dialog(tkss)
va = {}
va.v1 = "OnDialogRequest"
va.v2 = tkss
SendVariant(va)
end
function log(str)
LogToConsole(systemlog .. str)
end

-- Balance output: one-line system log with total value converted to WL.
function showBalanceSystemLog()
    local wl = tonumber(inv(242)) or 0
    local dl = tonumber(inv(1796)) or 0
    local bgl = tonumber(inv(7188)) or 0
    local totalWL = wl + (dl * 100) + (bgl * 10000)
    LogToConsole("`1Your Balance `w: " .. tostring(totalWL)
        .. ", " .. tostring(bgl) .. " `1BGL `w" .. tostring(dl)
        .. " `1DL `w" .. tostring(wl) .. " `1WL")
end
function ontalk(str)
    local me = (type(GetLocal) == "function" and GetLocal()) or nil
    if type(me) ~= "table" then return end
    local variant = {
        v1 = "OnTalkBubble",
        v2 = me.netID or me.netid,
        v3 = tostring(str or "")
    }
    if variant.v2 then
        SendVariant(variant)
    end
end
local function formatToggleOnText(message)
    message = tostring(message or "")

    -- Match toggle status at the end while preserving optional saved suffix.
    local prefix, state, suffix =
        message:match("^(.-)(ON)(%s*%-%s*saved%s*)$")
    if not prefix then
        prefix, state = message:match("^(.-)(ON)%s*$")
    end
    if not prefix then
        prefix, state = message:match("^(.-)(OFF)%s*$")
    end

    if prefix and state then
        -- Strip existing color tokens from the label and normalize its separator.
        local label = prefix:gsub("`[%w]", "")
        label = label:gsub("%s*:%s*$", ""):gsub("%s+$", "")
        return "`9" .. label .. "`w: "
            .. (state == "ON" and "`2ON" or "`4OFF")
            .. (suffix or "")
    end
    return message
end
function ontext(str)
    local overlay = {
        v1 = "OnTextOverlay",
        v2 = formatToggleOnText(str)
    }
    if type(SendVariant) == "function" then
        pcall(SendVariant, overlay)
    end
end
local function toggleNotice(label, enabled)
    local status = enabled and "ON" or "OFF"
    local message = "`9" .. tostring(label or "Toggle") .. "`w: "
        .. (enabled and "`2ON" or "`4OFF")
    if type(log) == "function" then
        log(message)
    end
    if type(ontext) == "function" then
        ontext(message)
    end
    return status
end

function notify(str)
    if growtopia and type(growtopia.notify) == "function" then
        growtopia.notify(tostring(str or ""))
    else
        log(tostring(str or ""))
    end
end
-- ==========================================
-- KOU PROJECT | PARTICLE TILE
-- ==========================================

function greenbox(x, y)
    if not checkworld() then return false end

    x = tonumber(x)
    y = tonumber(y)

    if not x or not y or x < 0 or y < 0 then
        return false
    end

    local px = (x * 32) + 16
    local py = (y * 32) + 16

    runThread(function()
        for i = 1, 15 do
            if not checkworld() then break end

            SendPacketRaw(true, {
                type = 17,
                x = px,
                y = py,
                xspeed = 0,
                yspeed = 88
            })

            Sleep(200)
        end
    end)

    return true
end
function path(x, y, is_left)
    if not checkworld() then return false end
    x, y = tonumber(x), tonumber(y)
    if not x or not y or x < 0 or y < 0 then return false end
    local f_state, x_off = 32, 8
    if is_left then f_state, x_off = 16, -8 end
    return pcall(SendPacketRaw, false, {type = 0, x = x * 32 + x_off, y = y * 32, state = f_state})
end
function inv(id)
    for _, item in pairs(GetInventory()) do
        local i_id = item.id or item.itemid
        local i_amt = item.amount or item.count or 0
        if (tonumber(i_id) == tonumber(id)) then
            return tonumber(i_amt)
        end
    end
    return 0
end
function checkitm(id)
    local inv = GetInventory()
    if type(inv) ~= "table" then return 0 end
    for _, v in pairs(inv) do
        if v.id == id then
            return v.amount
        end
    end
    return 0
end
local gemsRepeatThreadRunning = false
function repeatgems()
    if gemsRepeatThreadRunning then return end
    gemsRepeatThreadRunning = true
    local ok, err = pcall(function()
        while gemsrepeat do
            local worldOk, inWorld = pcall(checkworld)
            if worldOk and inWorld then
                local scanOk, scanErr = pcall(ScanGemsParticle)
                if not scanOk then
                    log("`4[Gems Repeat] Scan error: " .. tostring(scanErr))
                end
                Sleep(2000)
            else
                Sleep(500)
            end
        end
    end)
    gemsRepeatThreadRunning = false
    if not ok then
        log("`4[Gems Repeat] Worker error: " .. tostring(err))
    end
end

-- Resume Repeat Gems automatically when the script starts with the saved toggle ON.
-- Keep this after repeatgems() is defined so the worker can call it safely.
if gemsrepeat == true then
    runThread(function()
        repeatgems()
    end)
end
function setblink()
    local colors = {
        3370516479,
        3033464831,
        2864971775,
        2527912447,
        2190853119,
        2022356223,
        1685231359,
        1348237567,
        1348237567,
        1685231359,
        2022356223,
        2190853119,
        2527912447,
        2864971775,
        3033464831,
        3370516479
    }
    while blinking do
        if not checkworld() then
            Sleep(1000)
        else
            for _, color in ipairs(colors) do
                if not blinking then
                    break
                end
                if not checkworld() then
                    break
                end
                SendPacket(2, "action|setSkin\ncolor|" .. tostring(color))
                Sleep(500)
            end
        end
    end
end
if checklist.blinkMode or blink_color then
    applyChecklistBlink()
end
function toggleAutoConvert()
    Config.autoConvert = not (Config.autoConvert == true)
    Config.autoConvertStep = 1
    prefSetSafe("auto_convert_enabled", Config.autoConvert)
    local status = Config.autoConvert and "`2ON" or "`4OFF"
    log("`9AUTO CONVERT: " .. status)
    ontext("`9AUTO CONVERT: " .. status)
end
-- Drop packets are sent immediately. Confirmation then waits briefly for the
-- server's inventory update; this is not a pre-drop delay.
local function waitInventoryDecrease(itemID, beforeAmount, expectedAmount)
    -- No delay before drop packets. Wait only AFTER sending so the server has
    -- time to publish the inventory update before deciding whether it worked.
    local bestDecrease = 0
    for attempt = 1, 100 do
        if not checkworld() then return false, bestDecrease end
        local current = tonumber(inv(itemID)) or 0
        local decreased = math.max(0, beforeAmount - current)
        if decreased > bestDecrease then bestDecrease = decreased end
        if bestDecrease >= expectedAmount then
            return true, bestDecrease
        end
        if type(Sleep) == "function" then
            Sleep(50)
        else
            break
        end
    end
    return false, bestDecrease
end

local function notifyDropSummary(parts)
    if type(parts) ~= "table" or #parts == 0 then return end

    local lockInfo = {
        BGL = {name = "Blue Gem Locks", color = "`e"},
        DL  = {name = "Diamond Locks", color = "`1"},
        WL  = {name = "World Locks", color = "`9"}
    }
    local formatted = {}
    for _, part in ipairs(parts) do
        local amountText, codeName = tostring(part):match("^(%d+)%s+(%u+)$")
        local info = codeName and lockInfo[codeName]
        local amount = tonumber(amountText)
        if info and amount and amount > 0 then
            table.insert(formatted, info.color .. tostring(amount) .. " " .. info.name)
        end
    end
    if #formatted == 0 then return end

    local message = "`2Dropped -" .. table.concat(formatted, "  ")
    ontext(message)
    ontalk(message)
    log(message)
end

-- Send every denomination's drop request immediately, without waiting between
-- BGL/DL/WL. Inventory confirmation is checked only after all packets are sent.
local function dropMultipleImmediate(entries)
    if type(entries) ~= "table" or not checkworld() then return false, {} end

    local before, expected = {}, {}
    for _, entry in ipairs(entries) do
        local id = tonumber(entry.id)
        local amount = math.floor(tonumber(entry.amount) or 0)
        if id and amount > 0 then
            local current = tonumber(inv(id)) or 0
            if current < amount then
                ontext("`4CD aborted: insufficient inventory for item " .. tostring(id))
                return false, {}
            end
            before[id] = current
            expected[id] = amount
        end
    end

    -- Match rdrop() packet format exactly. Send all denomination packet pairs
    -- immediately, with no Sleep or inventory wait between denominations.
    for _, entry in ipairs(entries) do
        local id = tonumber(entry.id)
        local amount = math.floor(tonumber(entry.amount) or 0)
        if id and amount > 0 then
            local left = amount
            while left > 0 do
                if not checkworld() then return false, {} end
                local batch = math.min(left, 200)
                local ok, err = pcall(function()
                    SendPacket(2, "action|drop\n|itemID|" .. tostring(id))
                    SendPacket(2, "action|dialog_return\ndialog_name|drop_item\nitemID|" ..
                        tostring(id) .. "|\ncount|" .. tostring(batch))
                end)
                if not ok then
                    log("`4[CD] Packet error for item " .. tostring(id) .. ": " .. tostring(err))
                    ontext("`4CD packet error. Check system log.")
                    return false, {}
                end
                left = left - batch
            end
        end
    end

    -- Check all inventory deltas after the complete packet burst.
    local confirmed = {}
    for id in pairs(expected) do confirmed[id] = 0 end

    for attempt = 1, 100 do
        if not checkworld() then return false, confirmed end
        local allConfirmed = true
        for id, amount in pairs(expected) do
            local current = tonumber(inv(id)) or 0
            confirmed[id] = math.max(confirmed[id], math.max(0, before[id] - current))
            if confirmed[id] < amount then allConfirmed = false end
        end
        if allConfirmed then return true, confirmed end
        if type(Sleep) == "function" then Sleep(50) else break end
    end

    local allConfirmed = true
    for id, amount in pairs(expected) do
        if (confirmed[id] or 0) < amount then allConfirmed = false end
    end
    return allConfirmed, confirmed
end

function rdrop(id, amount, hideDialog, suppressDropNotification, requireConfirmation, packetDelay)
    id = tonumber(id)
    amount = math.floor(tonumber(amount) or 0)
    if not id or id <= 0 or amount <= 0 or not checkworld() then return false, 0 end

    local beforeAmount = tonumber(inv(id)) or 0
    -- Atomic preflight: never send a partial drop when the requested amount
    -- is greater than the current inventory.
    if beforeAmount < amount then return false, 0 end

    local ok = pcall(function()
        SendPacket(2, "action|drop\n|itemID|" .. tostring(id))
        local gap = math.max(0, tonumber(packetDelay) or 0)
        if gap > 0 then
            if type(Sleep) ~= "function" then error("Sleep unavailable for packet spacing") end
            Sleep(gap)
        end
        if not checkworld() then error("world changed during drop") end
        SendPacket(2, "action|dialog_return\ndialog_name|drop_item\nitemID|" .. tostring(id) .. "|\ncount|" .. tostring(amount))
    end)
    if not ok then return false, 0 end

    -- Drop packets are already sent. Start a background inventory watcher:
    -- it does not delay packet sending or the command, and only announces a
    -- DL drop after Backpack inventory actually decreases.
    if id == 1796 and not suppressDropNotification then
        local expectedBefore = beforeAmount
        local expectedDrop = amount
        runThread(function()
            local confirmedDecrease = 0
            for attempt = 1, 80 do
                if not checkworld() then break end
                local currentAmount = tonumber(inv(1796)) or 0
                confirmedDecrease = math.max(confirmedDecrease, expectedBefore - currentAmount)
                if confirmedDecrease >= expectedDrop then break end
                if type(Sleep) == "function" then Sleep(50) else break end
            end
            if confirmedDecrease > 0 then
                local message = "`2Dropped `1-" .. tostring(confirmedDecrease) .. " Diamond Locks"
                ontext(message)
                ontalk(message)
                log(message)
            else
                log("`4[ DL DROP UNCONFIRMED ] Backpack count did not decrease.")
            end
        end)
    end

    -- /cd can request synchronous confirmation so it will not continue to
    -- the next denomination until Backpack inventory actually decreases.
    if requireConfirmation then
        local confirmed, decreased = waitInventoryDecrease(id, beforeAmount, amount)
        return confirmed, decreased
    end

    -- Other commands retain the immediate packet-send behavior.
    return true, amount
end

function autodrop(id, amount, hideDialog, suppressDropNotification, requireConfirmation, packetDelay)
    id = tonumber(id)
    local left = math.floor(tonumber(amount) or 0)
    if not id or id <= 0 or left <= 0 or not checkworld() then return false, 0 end

    -- Validate the full request before sending the first packet. This avoids
    -- dropping a partial amount (e.g. /dd 20 with only 10 DL).
    local initialAvailable = tonumber(inv(id)) or 0
    if initialAvailable < left then return false, 0 end

    local totalDropped = 0
    while left > 0 do
        if not checkworld() then return false, totalDropped end
        local available = tonumber(inv(id)) or 0
        if available < left then return false, totalDropped end
        local batch = math.min(left, available, 200)
        auto_drop_count = (tonumber(auto_drop_count) or 0) + 1
        local ok, dropped = rdrop(id, batch, hideDialog, suppressDropNotification, requireConfirmation, packetDelay)
        if not ok or dropped < batch then
            return false, totalDropped + (tonumber(dropped) or 0)
        end
        totalDropped = totalDropped + batch
        left = left - batch
    end
    return true, totalDropped
end

-- Generic drop helper. Never display success unless inventory confirms it.
function safeDropItem(id, amount, hideDialog)
    id = tonumber(id)
    amount = math.floor(tonumber(amount) or 0)
    if not id or id <= 0 or amount <= 0 then
        ontext("`4[ DROP ERROR ] Invalid amount specified.")
        return false, 0
    end
    if not checkworld() then
        ontext("`4[ DROP ERROR ] You must be inside a world.")
        return false, 0
    end

    local available = tonumber(inv(id)) or 0
    if available < amount then
        ontext("`4[ DROP ABORTED ] Insufficient inventory: " .. tostring(available) .. " / " .. tostring(amount) .. " item.")
        log("`4[ DROP ABORTED ] Pre-check stopped the packet: item " .. tostring(id) .. ", available " .. tostring(available) .. ", requested " .. tostring(amount))
        return false, 0
    end
    local ok, dropped = autodrop(id, amount, hideDialog)
    if ok and dropped == amount then return true, dropped end
    log("`4[ DROP ] Confirmation pending: item " .. tostring(id) .. ", requested " .. tostring(amount) .. ", inventory decrease detected " .. tostring(dropped or 0))
    ontext("`4[ DROP PENDING ] Server confirmation: " .. tostring(dropped or 0) .. "/" .. tostring(amount) .. ").")
    return false, tonumber(dropped) or 0
end

function pos(px,py)
local hasil
if not px and not py then
hasil = "`bTap Me``"
else
hasil = "`b[`2X: `5"..px.."`w,`2Y: `5"..py.."`b]"
end
return hasil
end
tile = {
pos1 = {
{x = gemsrightx1, y = gemsrighty1}, {x = gemsrightx2, y = gemsrighty2}, {x = gemsrightx3, y = gemsrighty3}, {x = gemsrightx4, y = gemsrighty4}, {x = gemsrightx5, y = gemsrighty5}, {x = gemsrightx6, y = gemsrighty6}, {x = gemsrightx7, y = gemsrighty7}, {x = gemsrightx8, y = gemsrighty8}
},
pos2 = {
{x = gemsleftx1, y = gemslefty1}, {x = gemsleftx2, y = gemslefty2}, {x = gemsleftx3, y = gemslefty3}, {x = gemsleftx4, y = gemslefty4}, {x = gemsleftx5, y = gemslefty5}, {x = gemsleftx6, y = gemslefty6}, {x = gemsleftx7, y = gemslefty7}, {x = gemsleftx8, y = gemslefty8}
}
}
function takeblock()
    if not checkworld() then return end
    tile = tile
    local TAKE_TOLERANCE = 10
    local function isObjectInTile(obj, tiles)
        if not obj or not tiles then
            return false
        end
        local objX = tonumber(obj.posX)
        local objY = tonumber(obj.posY)
        if (not objX or not objY) and obj.pos then
            objX = tonumber(obj.pos.x)
            objY = tonumber(obj.pos.y)
        end
        if not objX or not objY then
            return false
        end
        local tileX = tonumber(tiles.x)
        local tileY = tonumber(tiles.y)
        if not tileX or not tileY then
            return false
        end
        local minX = (tileX * 32) - TAKE_TOLERANCE
        local maxX = ((tileX + 1) * 32) + TAKE_TOLERANCE
        local minY = (tileY * 32) - TAKE_TOLERANCE
        local maxY = ((tileY + 1) * 32) + TAKE_TOLERANCE
        return objX >= minX
           and objX <= maxX
           and objY >= minY
           and objY <= maxY
    end
    local objectGetter = GetObjectList or getObjectList
    local objects = {}
    if type(objectGetter) == "function" then
        local ok, result = pcall(objectGetter)
        if ok and type(result) == "table" then objects = result end
    end
    for _, obj in pairs(objects) do
        for _, tiles in pairs(tile.pos1 or {}) do
            if isObjectInTile(obj, tiles) then
                local objX = tonumber(obj.posX)
                local objY = tonumber(obj.posY)
                if (not objX or not objY) and obj.pos then
                    objX = tonumber(obj.pos.x)
                    objY = tonumber(obj.pos.y)
                end
                if objX and objY and obj.id then
                    local pkt = {}
                    pkt.type = 11
                    pkt.value = obj.id
                    pkt.x = objX
                    pkt.y = objY
                    SendPacketRaw(false, pkt)
                end
                break
            end
        end
    end
    for _, obj in pairs(objects) do
        for _, tiles in pairs(tile.pos2 or {}) do
            if isObjectInTile(obj, tiles) then
                local objX = tonumber(obj.posX)
                local objY = tonumber(obj.posY)
                if (not objX or not objY) and obj.pos then
                    objX = tonumber(obj.pos.x)
                    objY = tonumber(obj.pos.y)
                end
                if objX and objY and obj.id then
                    local pkt = {}
                    pkt.type = 11
                    pkt.value = obj.id
                    pkt.x = objX
                    pkt.y = objY
                    SendPacketRaw(false, pkt)
                end
                break
            end
        end
    end
    return false
end
function checkgems()
    if not checkworld() then return end
    tile = tile
    local data = {0, 0}
    local objectGetter = GetObjectList or getObjectList
    local objects = {}
    if type(objectGetter) == "function" then
        local ok, result = pcall(objectGetter)
        if ok and type(result) == "table" then objects = result end
    end
    local GEM_TOLERANCE = 10
    local function isGemInTile(obj, tiles)
        if not obj or obj.itemid ~= 112 then
            return false
        end
        local x = tonumber(obj.posX) or 0
        local y = tonumber(obj.posY) or 0
        local tx = tonumber(tiles.x)
        local ty = tonumber(tiles.y)
        if not tx or not ty then
            return false
        end
        local left   = tx * 32 - GEM_TOLERANCE
        local right  = (tx + 1) * 32 + GEM_TOLERANCE
        local top    = ty * 32 - GEM_TOLERANCE
        local bottom = (ty + 1) * 32 + GEM_TOLERANCE
        return x >= left and x <= right and
               y >= top and y <= bottom
    end
    local counted1 = {}
    local counted2 = {}
    for _, obj in pairs(objects) do
        if obj.itemid == 112 then
            local amount = tonumber(obj.amount) or 0
            local id = obj.id
            if amount > 0 then
                for _, tiles in pairs(tile.pos1 or {}) do
                    if isGemInTile(obj, tiles) then
                        if id == nil or not counted1[id] then
                            data[1] = data[1] + amount
                            if id ~= nil then
                                counted1[id] = true
                            end
                        end
                        break
                    end
                end
                for _, tiles in pairs(tile.pos2 or {}) do
                    if isGemInTile(obj, tiles) then
                        if id == nil or not counted2[id] then
                            data[2] = data[2] + amount
                            if id ~= nil then
                                counted2[id] = true
                            end
                        end
                        break
                    end
                end
            end
        end
    end
    local p1 = data[2]
    local p2 = data[1]
    local function gemScoreLine(color1, color2)
        return color1 .. tostring(p1) .. " `w: [ Player1 ] `bVs `w[ Player2 ] `w: " ..
            color2 .. tostring(p2)
    end
    if p1 > 21 and p2 > 21 then
        if p1 < p2 then
      SendPacket(2,
                "action|input\n|text|" ..
                gemScoreLine("`2", "`4")
            )
            ontalk("`9Player1 `2WIN! `9Lowest > `221")
            log("`9Player1 `2WIN! `9Lowest > `221")
            cg1 = p1
        elseif p2 < p1 then
            SendPacket(2,
                "action|input\n|text|" ..
                gemScoreLine("`4", "`2")
            )
            ontalk("`9Player2 `2WIN! `9Lowest > `221")
            log("`9Player2 `2WIN! `9Lowest > `221")
            cg2 = p2
        else
            SendPacket(2,
                "action|input\n|text|" ..
                gemScoreLine("`w", "`w")
            )
            ontalk("`9Nothing Winner `wTIE!")
            log("`9Nothing Winner `wTIE!")
        end
    elseif p1 > 21 then
        SendPacket(2,
            "action|input\n|text|" ..
            gemScoreLine("`4", "`2")
        )
        ontalk("`9Player2 `2WIN! `9Player1 > `421")
        log("`9Player2 `2WIN! `9Player1 > `421")
        cg2 = p2
    elseif p2 > 21 then
        SendPacket(2,
            "action|input\n|text|" ..
            gemScoreLine("`2", "`4")
        )
        ontalk("`9Player1 `2WIN! `9Player2 > `421")
        log("`9Player1 `2WIN! `9Player2 > `421")
        cg1 = p1
    elseif p1 > p2 then
        SendPacket(2,
            "action|input\n|text|" ..
            gemScoreLine("`2", "`4")
        )
        ontalk("`9Player1 `2WIN! `9P1 > P2")
        log("`9Player1 `2WIN! `9P1 > P2")
        cg1 = p1
    elseif p2 > p1 then
        SendPacket(2,
            "action|input\n|text|" ..
            gemScoreLine("`4", "`2")
        )
        ontalk("`9Player2 `2WIN! `9P2 > P1")
        log("`9Player2 `2WIN! `9P2 > P1")
        cg2 = p2
    else
        SendPacket(2,
            "action|input\n|text|" ..
            gemScoreLine("`w", "`w")
        )
        ontalk("`9Nothing Winner `wTIE!")
        log("`9Nothing Winner `wTIE!")
    end
    -- Match the same winner/loser colors used by the packet chat above.
    local p1Color, p2Color = "`w", "`w"
    if p1 > 21 and p2 > 21 then
        if p1 < p2 then
            p1Color, p2Color = "`2", "`4"
        elseif p2 < p1 then
            p1Color, p2Color = "`4", "`2"
        end
    elseif p1 > 21 then
        p1Color, p2Color = "`4", "`2"
    elseif p2 > 21 then
        p1Color, p2Color = "`2", "`4"
    elseif p1 > p2 then
        p1Color, p2Color = "`2", "`4"
    elseif p2 > p1 then
        p1Color, p2Color = "`4", "`2"
    end

    ontext(gemScoreLine(p1Color, p2Color))
    return false
end
local function waitInventoryValue(itemID, minimum, attempts, interval)
    attempts = tonumber(attempts) or 20
    interval = tonumber(interval) or 50
    for _ = 1, attempts do
        if not checkworld() then return false end
        if (tonumber(inv(itemID)) or 0) >= minimum then return true end
    end
    return (tonumber(inv(itemID)) or 0) >= minimum
end

local function waitInventoryDecreaseForPayout(itemID, beforeAmount, expected)
    if expected <= 0 then return true, 0 end
    for _ = 1, 60 do
        if not checkworld() then return false, 0 end
        local decreased = math.max(0, beforeAmount - (tonumber(inv(itemID)) or 0))
        if decreased >= expected then return true, decreased end
    end
    local decreased = math.max(0, beforeAmount - (tonumber(inv(itemID)) or 0))
    return decreased >= expected, decreased
end

function greenbox(x, y)
    SendPacketRaw(true, {
        type = 38,
        netid = tonumber(string.format("%02d%02d", y, x))
    })
end

function execute_payout(mode)
    if not checkworld() then
        ontext("`4[ PAYOUT ABORTED ] You are not inside a world.")
        return false
    end

    local bet = tonumber(Aount) or 0
    if bet <= 0 then
        ontext("`4[ PAYOUT ABORTED ] Bet value is zero.")
        return false
    end

    local targetX, targetY, compareX
    if mode == 1 then
        targetX, targetY, compareX = player1x, player1y, player2x
    elseif mode == 2 then
        targetX, targetY, compareX = player2x, player2y, player1x
    elseif mode == 3 then
        targetX, targetY, compareX = player3x, player3y, player4x
    elseif mode == 4 then
        targetX, targetY, compareX = player4x, player4y, player3x
    elseif mode == 5 then
        local me = type(GetLocal) == "function" and GetLocal() or nil
        if me then
            targetX = math.floor((tonumber(me.posX) or 0) / 32)
            targetY = math.floor((tonumber(me.posY) or 0) / 32)
        end
    else
        ontext("`4[ PAYOUT ABORTED ] Invalid payout target.")
        return false
    end

    if mode ~= 5 then
        targetX, targetY = tonumber(targetX), tonumber(targetY)
        if not targetX or not targetY then
            ontext("`4[ PAYOUT ABORTED ] Target position is not configured.")
            return false
        end
    end

    local taxPercent = math.max(0, math.min(100, tonumber(taxset) or 0))
    local totalValue = math.floor(bet * 2)
    local taxValue = math.floor((taxPercent / 100) * totalValue)
    local payoutValue = totalValue - taxValue

    -- Move first, then allow the position update to settle before any currency
    -- packets are sent. The drop packets themselves are not delayed individually.
    if targetX and targetY then
        local faceLeft = compareX ~= nil and targetX < tonumber(compareX)
        greenbox(targetX, targetY)
        if not path(targetX, targetY, faceLeft) then
            ontext("`4[ PAYOUT ABORTED ] Could not set the payout position.")
            return false
        end
        if not checkworld() then return false end
    end

    local needBGL = math.floor(payoutValue / 10000)
    local remainder = payoutValue % 10000
    local needDL = math.floor(remainder / 100)
    local needWL = remainder % 100

    -- Convert denominations only when required, then wait for the inventory
    -- update before proceeding. This prevents stale counts and packet bursts.
    local haveBGL = tonumber(inv(7188)) or 0
    local haveDL = tonumber(inv(1796)) or 0
    local haveWL = tonumber(inv(242)) or 0

    if haveBGL < needBGL then
        ontext("`4[ PAYOUT ABORTED ] Not enough BGL in inventory.")
        return false
    end

    if haveDL < needDL then
        local convertCount = needDL - haveDL
        if haveBGL <= needBGL or not wear(7188) then
            ontext("`4[ PAYOUT ABORTED ] Unable to convert BGL into DL.")
            return false
        end
        if not waitInventoryValue(1796, needDL, 30, 50) then
            ontext("`4[ PAYOUT ABORTED ] DL conversion was not confirmed.")
            return false
        end
    end

    haveDL = tonumber(inv(1796)) or 0
    if haveDL < needDL then
        ontext("`4[ PAYOUT ABORTED ] Not enough DL after conversion.")
        return false
    end

    if haveWL < needWL then
        local convertCount = needWL - haveWL
        if (tonumber(inv(1796)) or 0) <= needDL or not wear(1796) then
            ontext("`4[ PAYOUT ABORTED ] Unable to convert DL into WL.")
            return false
        end
        if not waitInventoryValue(242, needWL, 30, 50) then
            ontext("`4[ PAYOUT ABORTED ] WL conversion was not confirmed.")
            return false
        end
    end

    -- Final all-denomination preflight: never start a partial payout.
    haveBGL = tonumber(inv(7188)) or 0
    haveDL = tonumber(inv(1796)) or 0
    haveWL = tonumber(inv(242)) or 0
    if haveBGL < needBGL or haveDL < needDL or haveWL < needWL then
        ontext("`4[ PAYOUT ABORTED ] Inventory changed before payout. Nothing dropped.")
        return false
    end

    local okB, okD, okW = true, true, true
    local gotB, gotD, gotW = 0, 0, 0

    if needBGL > 0 then
        local before = tonumber(inv(7188)) or 0
        local sent = pcall(SendPacket, 2, "action|drop\n|itemID|7188")
        if sent then
            sent = pcall(SendPacket, 2, "action|dialog_return\ndialog_name|drop_item\nitemID|7188|\ncount|" .. tostring(needBGL))
        end
        if sent then okB, gotB = waitInventoryDecreaseForPayout(7188, before, needBGL)
        else okB = false end
    end

    if okB and needDL > 0 then
        local before = tonumber(inv(1796)) or 0
        local sent = pcall(SendPacket, 2, "action|drop\n|itemID|1796")
        if sent then
            sent = pcall(SendPacket, 2, "action|dialog_return\ndialog_name|drop_item\nitemID|1796|\ncount|" .. tostring(needDL))
        end
        if sent then okD, gotD = waitInventoryDecreaseForPayout(1796, before, needDL)
        else okD = false end
    end

    if okB and okD and needWL > 0 then
        local before = tonumber(inv(242)) or 0
        local sent = pcall(SendPacket, 2, "action|drop\n|itemID|242")
        if sent then
            sent = pcall(SendPacket, 2, "action|dialog_return\ndialog_name|drop_item\nitemID|242|\ncount|" .. tostring(needWL))
        end
        if sent then okW, gotW = waitInventoryDecreaseForPayout(242, before, needWL)
        else okW = false end
    end

    local success = okB and okD and okW
        and gotB == needBGL and gotD == needDL and gotW == needWL

    if success then
        local result = "`2[ PAYOUT COMPLETE ] `9" .. needBGL .. " BGL  `9" .. needDL .. " DL  `9" .. needWL .. " WL"
        ontext(result)
        ontalk(result)
        log(result)
        Aount = 0
        return true
    end

    ontext("`4[ PAYOUT FAILED ] Inventory confirmation incomplete. Check your balance.")
    log("`4[ PAYOUT FAILED ] BGL " .. tostring(gotB) .. "/" .. tostring(needBGL)
        .. ", DL " .. tostring(gotD) .. "/" .. tostring(needDL)
        .. ", WL " .. tostring(gotW) .. "/" .. tostring(needWL))
    return false
end

function execute_arroz(mode, count)
    count = math.floor(tonumber(count) or 0)
    if count <= 0 then
        ontext("`4Warning: Count is 0.")
        return false
    end
    if not checkworld() then
        ontext("`4[ ARROZ DROP ABORTED ] You are not inside a world.")
        return false
    end

    local targetX, targetY, compareX
    if mode == 1 then
        targetX, targetY, compareX = player1x, player1y, player2x
    elseif mode == 2 then
        targetX, targetY, compareX = player2x, player2y, player1x
    elseif mode == 3 then
        targetX, targetY, compareX = player3x, player3y, player4x
    elseif mode == 4 then
        targetX, targetY, compareX = player4x, player4y, player3x
    else
        ontext("`4Warning: Invalid mode.")
        return false
    end

    targetX, targetY = tonumber(targetX), tonumber(targetY)
    compareX = tonumber(compareX)
    if not targetX or not targetY then
        ontext("`4Warning: Player position is not set.")
        return false
    end

    -- Compare hanya jika posisi pembanding tersedia; hindari compare nil.
    local face_left = (compareX ~= nil and targetX < compareX) or false
    local available = tonumber(inv(4604)) or 0
    if available <= 0 then
        ontext("`4[ ARROZ DROP FAILED ] Arroz is not in your inventory.")
        return false
    end
    count = math.min(count, available)

    greenbox(targetX, targetY)
    path(targetX, targetY, face_left)
    if not checkworld() then return false end

    local ok = autodrop(4604, count, true)
    if ok then
        ontext("`2[ DROP COMPLETE ] `9" .. count .. " `0Arroz")
        log("`2[ DROP COMPLETE ] `9" .. count .. " `0Arroz")
    else
        ontext("`4Drop [ ARROZ DROP FAILED ] Operation failed or was interrupted.")
    end
    return ok
end
function btk()
setupbtk =  [[
set_bg_color|2, 0, 1, 100|
add_label_with_icon|big|`2Configuration BTK|left|11550|
add_spacer|small|
add_text_input|taxkuy|`wInput Tax Amount|]] ..taxset.. [[|12|
add_textbox|`0Current Tax: `b[`2]]..taxset..[[%`b]|
add_spacer|small|
add_label_with_icon|small|`bPosition Gems Left:|left|340|
add_button|gemsleft1|`0Player1 1: ]]..pos(gemsleftx1,gemslefty1)..[[|noflags|0|
add_button|gemsleft2|`0Player1 2: ]]..pos(gemsleftx2,gemslefty2)..[[|noflags|0|
add_button|gemsleft3|`0Player1 3: ]]..pos(gemsleftx3,gemslefty3)..[[|noflags|0|
add_button|gemsleft4|`0Player1 4: ]]..pos(gemsleftx4,gemslefty4)..[[|noflags|0|
add_button|gemsleft5|`0Player1 5: ]]..pos(gemsleftx5,gemslefty5)..[[|noflags|0|
add_spacer|small|
add_label_with_icon|small|`5Position Gems Right:|left|340|
add_button|gemsright1|`0Player2 1: ]]..pos(gemsrightx1,gemsrighty1)..[[|noflags|0|
add_button|gemsright2|`0Player2 2: ]]..pos(gemsrightx2,gemsrighty2)..[[|noflags|0|
add_button|gemsright3|`0Player2 3: ]]..pos(gemsrightx3,gemsrighty3)..[[|noflags|0|
add_button|gemsright4|`0Player2 4: ]]..pos(gemsrightx4,gemsrighty4)..[[|noflags|0|
add_button|gemsright5|`0Player2 5: ]]..pos(gemsrightx5,gemsrighty5)..[[|noflags|0|
add_spacer|small|
add_label_with_icon|small|`bPosition Display:|left|12854|
add_button|posplayer1|`0Pos Display Player 1: ]]..pos(player1x,player1y)..[[|noflags|0|
add_button|posplayer2|`0Pos Display Player 2 : ]]..pos(player2x,player2y)..[[|noflags|0|
add_button|posplayer3|`0Pos Display Player 3: ]]..pos(player3x,player3y)..[[|noflags|0|
add_button|posplayer4|`0Pos Display Player 4 : ]]..pos(player4x,player4y)..[[|noflags|0|
add_spacer|small|
add_smalltext|`bSupport Transmatter Field``|
add_spacer|small|
add_quick_exit||
end_dialog|setupcoy|Cancel|Apply|
]]
dialog(setupbtk)
return true
end
function take()
    if not checkworld() then return false end
    local total_pos1, total_pos2, total_pos3, total_pos4 = 0, 0, 0, 0
    local player_positions = {
        {x = player1x, y = player1y},
        {x = player2x, y = player2y},
        {x = player3x, y = player3y},
        {x = player4x, y = player4y}
    }
    local active_players = {}
    for i, pos in ipairs(player_positions) do
        if type(pos.x) == "number" and type(pos.y) == "number" then
            active_players[#active_players + 1] = i
        end
    end
    if #active_players < 2 then
        ontext("`4[ SETUP REQUIRED ] Configure at least two player positions first.")
        return true
    end

    local objects = GetObjectListSafe()
    if type(objects) ~= "table" or next(objects) == nil then
        ontext("`4[ SCAN COMPLETE ] No collectible objects found.")
        return true
    end

    local totals = {[1] = 0, [2] = 0, [3] = 0, [4] = 0}
    local validTargets = {}
    for _, obj in pairs(objects) do
        if type(obj) == "table" then
            local ox = tonumber(obj.posX or (obj.pos and obj.pos.x))
            local oy = tonumber(obj.posY or (obj.pos and obj.pos.y))
            local objectId = tonumber(obj.id)
            local itemId = tonumber(obj.itemid or obj.itemID)
            local amount = tonumber(obj.amount or obj.count) or 1
            if ox and oy and objectId and itemId then
                local lockValue = 0
                if itemId == 242 then lockValue = amount
                elseif itemId == 1796 then lockValue = amount * 100
                elseif itemId == 7188 then lockValue = amount * 10000 end
                if lockValue > 0 then
                    local bx, by = math.floor(ox / 32), math.floor(oy / 32)
                    validTargets[#validTargets + 1] = {
                        id = objectId, x = ox, y = oy, bx = bx, by = by,
                        amount = amount, lockValue = lockValue
                    }
                    for _, playerIndex in ipairs(active_players) do
                        local pos = player_positions[playerIndex]
                        local distance = math.max(math.abs(bx - pos.x), math.abs(by - pos.y))
                        if distance <= 1 then
                            totals[playerIndex] = totals[playerIndex] + lockValue
                            break
                        end
                    end
                end
            end
        end
    end

    total_pos1, total_pos2 = totals[1], totals[2]
    total_pos3, total_pos4 = totals[3], totals[4]
    local anyLocks = false
    for _, playerIndex in ipairs(active_players) do
        if totals[playerIndex] > 0 then anyLocks = true; break end
    end
    if not anyLocks then
        ontext("`4[ SCAN COMPLETE ] No locks found at the configured positions.")
        return true
    end

    local referenceTotal = totals[active_players[1]]
    for _, playerIndex in ipairs(active_players) do
        if totals[playerIndex] ~= referenceTotal then
            ontext("`4[ BET MISMATCH ] Bet values do not match.\n" ..
                "`w[ Player1 ] : `9" .. total_pos1 ..
                "\n`w[ Player2 ] : `9" .. total_pos2 ..
                "\n`w[ Player3 ] : `9" .. total_pos3 ..
                "\n`w[ Player4 ] : `9" .. total_pos4)
            return true
        end
    end

    -- Re-read the live object list immediately before sending collect packets.
    if not checkworld() then return false end
    local liveObjects = GetObjectListSafe()
    if type(liveObjects) ~= "table" or next(liveObjects) == nil then return true end
    local liveIds = {}
    for _, obj in pairs(liveObjects) do
        if type(obj) == "table" and tonumber(obj.id) then
            liveIds[tonumber(obj.id)] = true
        end
    end

    local total_picked = 0
    for _, target in ipairs(validTargets) do
        if liveIds[target.id] and checkworld() then
            for _, playerIndex in ipairs(active_players) do
                local pos = player_positions[playerIndex]
                local distance = math.max(math.abs(target.bx - pos.x), math.abs(target.by - pos.y))
                if distance <= 1 then
                    local ok = pcall(SendPacketRaw, false, {
                        px = target.bx, py = target.by, type = 11,
                        value = target.id, x = target.x, y = target.y
                    })
                    if ok then total_picked = total_picked + target.lockValue end
                    break
                end
            end
        end
    end

    if total_picked > 0 then
        Aount = math.floor(total_picked / 2)
        local tax_deduction = math.floor(taxset / 100 * total_picked)
        saved_tax = tax_deduction
        local payout_after_tax = total_picked - tax_deduction
        local result =
            "[ Player1 ] : `9" .. total_pos1 .. " WL\n" ..
            "[ Player2 ] : `9" .. total_pos2 .. " WL\n" ..
            "[ Player3 ] : `9" .. total_pos3 .. " WL\n" ..
            "[ Player4 ] : `9" .. total_pos4 .. " WL\n" ..
            "[ TAX ] : `9" .. taxset .. " WL\n" ..
            "[ Total ] : `9" .. total_picked .. " WL\n" ..
            "[ PAYOUT ] : `9" .. payout_after_tax .. " WL\n" ..
            "[ `4TAXED`0 ] : `9" .. tax_deduction .. " WL"
        ontext(result)
        log(result)
    end
    return true
end
    function droptax()
            if saved_tax <= 0 then ontext("`4[ TAX ERROR ] No saved tax amount was found."); return true end
        local target = saved_tax
        local totalWLValue = (inv(7188) * 10000) + (inv(1796) * 100) + inv(242)
        if totalWLValue < target then
            ontext("`4[ CD ABORTED ] Insufficient balance. Required " .. tostring(target) .. " WL, available " .. tostring(totalWLValue) .. " WL.")
            log("`4[CD] Dibatalkan sebelum drop: requested " .. tostring(target) .. " WL, available " .. tostring(totalWLValue) .. " WL.")
            return
        end
        local b_drop = math.floor(target / 10000)
        local rem = target % 10000
        if inv(7188) < b_drop then rem = rem + ((b_drop - inv(7188)) * 10000); b_drop = inv(7188) end
        local d_drop = math.floor(rem / 100)
        local w_drop = rem % 100
        if inv(242) < w_drop then if inv(1796) > d_drop then wear(1796) elseif inv(7188) > b_drop then wear(7188); wear(1796) end end
        if inv(1796) < d_drop and inv(7188) > b_drop then wear(7188) end
        local okB, gotB = true, 0
        local okD, gotD = true, 0
        local okW, gotW = true, 0
        if b_drop > 0 then okB, gotB = autodrop(7188, b_drop, true, true) end
        if okB and d_drop > 0 then okD, gotD = autodrop(1796, d_drop, true, true) end
        if okB and okD and w_drop > 0 then okW, gotW = autodrop(242, w_drop, true) end
        if okB and okD and okW and gotB == b_drop and gotD == d_drop and gotW == w_drop then
            local result = "`0[ [ DROP COMPLETE ] Tax ] : " .. b_drop .. " `eBGL  `0" .. d_drop .. " `1DL  `0" .. w_drop .. " `9WL"
            ontext(result); log(result); ontalk(result)
            saved_tax = 0
            return true
        end
        ontext("`4[ TAX DROP FAILED ] Server confirmation missing. Success log suppressed.")
        log("`4[Tax] Drop tidak lengkap/terkonfirmasi.")
        return false
    end
kou_floating_objects = {}
kou_floating_search = ""
function kouFloatingScan()
    kou_floating_objects = {}
    if not checkworld() then return false end
    local objects = GetObjectListSafe()
    if type(objects) ~= "table" or next(objects) == nil then return false end
    for _, obj in pairs(objects) do
        if obj then
            local itemid = tonumber(obj.itemid) or 0
            local amount = tonumber(obj.amount) or 1
            local object_id = tonumber(obj.id) or 0
            if itemid > 0 then
                local px = 0
                local py = 0
                if obj.pos then
                    px = tonumber(obj.pos.x) or 0
                    py = tonumber(obj.pos.y) or 0
                end
                local tile_x = math.floor(px / 32)
                local tile_y = math.floor(py / 32)
                local item_info = getItemInfoByID(itemid)
                local item_name = "Unknown Item"
                if item_info and item_info.name then
                    item_name = tostring(item_info.name)
                end
                table.insert(kou_floating_objects, {
                    id = object_id,
                    itemid = itemid,
                    amount = amount,
                    x = tile_x,
                    y = tile_y,
                    name = item_name
                })
            end
        end
    end
    table.sort(kou_floating_objects, function(a, b)
        if a.y == b.y then
            if a.x == b.x then
                return a.id < b.id
            end
            return a.x < b.x
        end
        return a.y < b.y
    end)
end
function kouFloatingMatch(obj)
    if kou_floating_search == "" then
        return true
    end
    local item_name = tostring(obj.name or ""):lower()
    local keyword = tostring(kou_floating_search or ""):lower()
    return item_name:find(keyword, 1, true) ~= nil
end
function kouFloatingDialog()
    kouFloatingScan()
    local lines = {}
    local shown = 0
    table.insert(lines, "set_default_color|`o")
    table.insert(lines, "add_label_with_icon|big|`9Floating Items|left|32|")
    table.insert(lines, "add_smalltext|`7Total Floating Items: `2" .. tostring(#kou_floating_objects) .. "|left|")
    table.insert(lines, "add_spacer|small|")
    table.insert(lines, "add_text_input|kou_float_search|`wSearch Item Name|" .. kou_floating_search .. "|30|")
    table.insert(lines, "add_button|kou_float_search_btn|`2Search|noflags|")
    table.insert(lines, "add_button|kou_float_clear_btn|`4Clear Search|noflags|")
    table.insert(lines, "add_spacer|small|")
    for i, obj in ipairs(kou_floating_objects) do
        if kouFloatingMatch(obj) then
            shown = shown + 1
            local text = "`2" .. obj.name .. " `7x" .. tostring(obj.amount) .. " `o[" .. tostring(obj.x) .. "," .. tostring(obj.y) .. "]"
            table.insert(lines, "add_button_with_icon|kou_float_" .. tostring(i) .. "|" .. text .. "|static|" .. tostring(obj.itemid) .. "|")
        end
    end
    if shown == 0 then
        table.insert(lines, "add_smalltext|`4No floating item found.|left|")
    end
    table.insert(lines, "add_spacer|small|")
    table.insert(lines, "add_smalltext|`7Showing: `2" .. tostring(shown) .. " `7items|left|")
    table.insert(lines, "add_button_with_icon||END_LIST|noflags|0||")
    table.insert(lines, "text_scaling_string|SubsToIptxtxD|")
    table.insert(lines, "add_button|kou_float_refresh|`9Refresh Scan|noflags|")
    table.insert(lines, "end_dialog|kou_floating_dialog|Close||")
    dialog(table.concat(lines, "\n"))
end
function kouFloatingTeleport(index)
    if not checkworld() then return false end
    index = tonumber(index)
    if not index then return false end
    local cached = kou_floating_objects[index]
    if type(cached) ~= "table" then return false end
    local targetId = tonumber(cached.id)
    local targetX, targetY = tonumber(cached.x), tonumber(cached.y)
    if not targetId or not targetX or not targetY then return false end
    -- Re-check that the cached object still exists; stale targets after relog
    -- must never trigger a movement/action packet.
    local objects = GetObjectListSafe()
    if type(objects) ~= "table" then return false end
    local found = false
    for _, obj in pairs(objects) do
        if type(obj) == "table" and tonumber(obj.id) == targetId then
            found = true
            break
        end
    end
    if not found then return false end
    local finder = FindPath or findPath
    if type(finder) ~= "function" then return false end
    return pcall(finder, targetX, targetY)
end
local function getTotalGemsAtTile(x_tile, y_tile)
    local total_amount = 0
    if not checkworld() then return 0 end
    local objects = GetObjectListSafe()
    if type(objects) ~= "table" then return 0 end
    for _, obj in pairs(objects) do
        if type(obj) == "table" and tonumber(obj.itemid) == 112 then
            local pos = obj.pos
            local px = tonumber(obj.posX) or (type(pos) == "table" and tonumber(pos.x))
            local py = tonumber(obj.posY) or (type(pos) == "table" and tonumber(pos.y))
            if px and py then
                local tx = math.floor((px + 8) / 32)
                local ty = math.floor((py + 8) / 32)
                if tx == tonumber(x_tile) and ty == tonumber(y_tile) then
                    total_amount = total_amount + (tonumber(obj.amount) or 1)
                end
            end
        end
    end
    return total_amount
end
local function spawnGemsParticle(x_tile, y_tile, amount)
    if not checkworld() then return end
    if type(x_tile) ~= "number" or type(y_tile) ~= "number" then return end
    local px = (x_tile * 32) + 16
    local py = (y_tile * 32) + 16
    if amount and amount > 0 then
        if type(sendPacketRaw) == "function" then
            sendPacketRaw(true, {
                type = 17,
                x = px,
                y = py,
                xspeed = 0,
                yspeed = 181,
                padding5 = math.floor(amount)
            })
        end
    end
end
local pendingParticleTiles = {}
local function triggerParticleAt(tx, ty, delay)
    if not checkworld() then return end
    tx, ty = tonumber(tx), tonumber(ty)
    if not tx or not ty then return end
    local key = tostring(tx) .. ":" .. tostring(ty)
    if pendingParticleTiles[key] then return end
    pendingParticleTiles[key] = true
    runThread(function()
        local ok, err = pcall(function()
            -- Packet 14 can arrive before the floating-gem object is added to
            -- GetObjectList. Retry briefly instead of dropping the visual event.
            local total = 0
            for attempt = 1, 15 do
                Sleep(attempt == 1 and (delay or 100) or 100)
                if not checkworld() then return end
                total = getTotalGemsAtTile(tx, ty)
                if total > 0 then break end
            end

            if total > 0 and checkworld() then
                -- Preserve the original three-particle display sequence.
                for particleIndex = 1, 3 do
                    if not checkworld() then return end
                    spawnGemsParticle(tx, ty, total)
                    if particleIndex < 3 then Sleep(800) end
                end
            end
        end)
        pendingParticleTiles[key] = nil
        if not ok then
            log("`4[Visual Gems] Particle error: " .. tostring(err))
        end
    end)
end
function showchatgems()
    if not checkworld() then return false end
    runThread(function()
        Sleep(1000)
        if not checkworld() then return end
        local amount = tonumber(cg) or 0
        if amount <= 0 then return end
        SendPacket(2, "action|input\n|text|Collected `#+" .. amount .. " `7Gems")
        log("`9Gems `7Lu `#" .. amount .. "`7 y")
        cg = 0
    end)
    return true
end
local function triggerParticleAt1(tx, ty, delay)
    if not checkworld() then return end
    tx, ty = tonumber(tx), tonumber(ty)
    if not tx or not ty then return end
    local key = tostring(tx) .. ":" .. tostring(ty)
    if pendingParticleTiles[key] then return end
    pendingParticleTiles[key] = true
    runThread(function()
        local ok, err = pcall(function()
            Sleep(delay or 100)
            if not checkworld() then return end
            local total = getTotalGemsAtTile(tx, ty)
            if total > 0 and checkworld() then spawnGemsParticle(tx, ty, total) end
        end)
        pendingParticleTiles[key] = nil
        if not ok then
            log("`4[Visual Gems] Particle error: " .. tostring(err))
        end
    end)
end
function ScanGemsParticle()
    if not checkworld() then return end
    local objects = GetObjectListSafe()
    if type(objects) ~= "table" then return end
    for _, obj in pairs(objects) do
        if type(obj) == "table" and tonumber(obj.itemid) == 112 then
            local pos = obj.pos
            local px = tonumber(obj.posX) or (type(pos) == "table" and tonumber(pos.x))
            local py = tonumber(obj.posY) or (type(pos) == "table" and tonumber(pos.y))
            if px and py then
                local x = math.floor((px + 8) / 32)
                local y = math.floor((py + 8) / 32)
                triggerParticleAt(x, y, 100)
            end
        end
    end
end
    local function formatGemNumber(number)
        local formatted = tostring(math.floor(number))
        local result
        repeat
            formatted, result = formatted:gsub(
                "^(-?%d+)(%d%d%d)", "%1,%2"
            )
        until result == 0
        return formatted
    end
    local function sendGemCounterChat(message)
        if not checkworld() or type(SendPacket) ~= "function" then
            return false
        end
        local ok = pcall(SendPacket, 2,
            "action|input\n|text|" .. tostring(message or ""))
        return ok
    end
runThread(function()
    local idleMilliseconds = 0
    local pollMilliseconds = 100
    local lastObservedAmount = 0
    while true do
        if show_gems_collected and checkworld() then
            local currentAmount = tonumber(collectedCounterGems) or 0
            if currentAmount > 0 then
                if currentAmount ~= lastObservedAmount then
                    idleMilliseconds = 0
                    lastObservedAmount = currentAmount
                else
                    idleMilliseconds = idleMilliseconds + pollMilliseconds
                end
                if idleMilliseconds >= 700 then
                    local sent = sendGemCounterChat(
                        "`wCollected `#+" ..
                        formatGemNumber(currentAmount) ..
                        " `wGems."
                    )
                    if sent then
                        collectedCounterGems = math.max(
                            0, (tonumber(collectedCounterGems) or 0) - currentAmount
                        )
                        lastObservedAmount = 0
                        idleMilliseconds = 0
                    else
                        idleMilliseconds = 600
                    end
                end
            else
                idleMilliseconds = 0
                lastObservedAmount = 0
            end
        else
            -- Preserve pending count during disconnect/loading; it can be sent
            -- once the player is back in a valid world.
            idleMilliseconds = 0
            lastObservedAmount = tonumber(collectedCounterGems) or 0
        end
        Sleep(pollMilliseconds)
    end
end)
local function stripOwnPingPrefix(rawName)
    local name = tostring(rawName or "")
    for _ = 1, 20 do
        local before = name
        name = name:gsub("^%s*`w%[%s*`[%w]%s*%d+`w%]%s*", "")
        name = name:gsub("^%s*`w%[%s*%d+`w%]%s*", "")
        name = name:gsub("^%s*`[%w]%[%s*`[%w]%s*%d+`w%]%s*", "")
        name = name:gsub("^%s*`[%w]%[%s*%d+`w%]%s*", "")
        name = name:gsub("^%s*`#%[%s*`[%w]%s*%d+`#%]%s*", "")
        name = name:gsub("^%s*`#%[%s*%d+`#%]%s*", "")
        name = name:gsub("^%s*`[%w]%s*%[%s*%d+%s*ms%s*%]%s*", "")
        name = name:gsub("^%s*%[%s*%d+%s*ms%s*%]%s*", "")
        name = name:gsub("^%s*`[%w]%s*%[%s*%d+`[%w]%s*%]%s*", "")
        name = name:gsub("^%s*`[%w]%s*%[%s*%d+%s*%]%s*", "")
        name = name:gsub("^%s*%[%s*%d+`[%w]%s*%]%s*", "")
        name = name:gsub("^%s*%[%s*%d+%s*%]%s*", "")
        if name == before then break end
    end
    return name
end
local function getCleanName(rawName)
    if rawName == nil then return "Player" end
    local clean = stripOwnPingPrefix(tostring(rawName))
    clean = clean:gsub("%s*`#%[%s*`?.?%d+`#%s*%]$", "")
    clean = clean:gsub("%s*`7%[%s*`?.?%d+`?%s*%]$", "")
    clean = clean:gsub("%s*%[%s*`?.?%d+`?%s*%]$", "")
    clean = clean:gsub("%s*%[%d+%]%s*$", "")
    return clean:match("^%s*(.-)%s*$") or tostring(rawName)
end
local function getLocalNetIdSafe()
    local getter = GetLocal or getLocal
    if type(getter) ~= "function" then return nil end
    local ok, me = pcall(getter)
    if not ok or type(me) ~= "table" then return nil end
    return tonumber(me.netid or me.netID or me.netId)
end
local function getLocalPingSafe()
    local pingGetter = getPing or GetPing
    if type(pingGetter) == "function" then
        local ok, value = pcall(pingGetter)
        value = ok and tonumber(value) or nil
        if value and value >= 0 then return math.floor(value) end
    end
    local getter = GetLocal or getLocal
    if type(getter) == "function" then
        local ok, me = pcall(getter)
        if ok and type(me) == "table" then
            local value = tonumber(me.ping or me.Ping or me.latency)
            if value and value >= 0 then return math.floor(value) end
        end
    end
    return nil
end
-- Hidden names are persisted in Growlauncher preferences so they survive
-- leaving/re-entering worlds and restarting the script.
local abcdHiddenNames = {}
local abcdHideAllNames = false
-- abcdNoCollect is initialized from preferences before the JSON UI is built.
punchCollectBusy = false
punchCollectArmed = false
punchCollectArmPackets = 0
punchCollectArmedX = nil
punchCollectArmedY = nil
do
    local okAll, savedAll = pcall(function() return prefGetSafe("abcd_hide_all_names", false) end)
    if okAll then abcdHideAllNames = savedAll == true or savedAll == "1" end
    local ok, saved = pcall(function() return prefGetSafe("abcd_hidden_names", "") end)
    if ok and type(saved) == "string" and saved ~= "" then
        for line in saved:gmatch("[^\r\n]+") do
            local clean = tostring(line):gsub("`.", ""):lower():match("^%s*(.-)%s*$")
            if clean and clean ~= "" then abcdHiddenNames[clean] = line end
        end
    end
end
local function saveAbcdHiddenNames()
    local names = {}
    for _, originalName in pairs(abcdHiddenNames) do
        if type(originalName) == "string" and originalName ~= "" then
            names[#names + 1] = originalName:gsub("[\r\n]", " ")
        end
    end
    table.sort(names, function(a, b) return a:lower() < b:lower() end)
    local ok, err = pcall(function()
        prefSetSafe("abcd_hidden_names", table.concat(names, "\n"))
        prefSetSafe("abcd_hide_all_names", abcdHideAllNames)
        pref:save()
    end)
    if not ok then
        if type(log) == "function" then log("`4[Hide Name] Save error: " .. tostring(err)) end
        return false
    end
    return true
end
local refreshHiddenNameTags
local function buildPlayerDisplayName(baseName, number, color, netid)
    local name = getCleanName(baseName)
    local hiddenKey = name:gsub("`.", ""):lower():match("^%s*(.-)%s*$") or name:lower()
    if abcdHideAllNames or abcdHiddenNames[hiddenKey] then
        name = "[`#HIDDEN`w]"
    end
    name = name:match("^%s*(.-)%s*$") or name
    if number ~= nil then
        name = name .. " `#[ " .. tostring(color or "`b") .. tostring(number) .. "`# ]"
    end
    return name
end
local function normalizeSpinName(rawName)
    local name = getCleanName(rawName)
    name = name:gsub("`.", "")
    return name:lower():match("^%s*(.-)%s*$") or name:lower()
end
local spinNameOriginals = {}
-- Keep authoritative names by netID; player-list names may already contain [HIDDEN].
local abcdOriginalNamesByNetId = {}
local spinNumbersByName = {}
local lastSpinDisplayByNetId = {}
local function invalidateNameDisplayCache()
    for netid in pairs(lastSpinDisplayByNetId or {}) do
        lastSpinDisplayByNetId[netid] = nil
    end
end
local spinRestoreThreadRunning = false
local function sendSpinNameOnce(displayName, netid)
    netid = tonumber(netid)
    if not checkworld() or not netid or type(displayName) ~= "string" then
        return false
    end
    if lastSpinDisplayByNetId[netid] == displayName then
        return false
    end
    local ok = pcall(function()
        SendVariant({
            v1 = "OnNameChanged",
            v2 = displayName,
            netID = netid
        }, netid)
    end)
    if ok then
        lastSpinDisplayByNetId[netid] = displayName
        return true
    end
    return false
end
local function getPlayerName(netid)
    if not checkworld() then return nil end
    local list = GetPlayerListSafe()
    if type(list) == "table" then
        for _, player in pairs(list) do
            if type(player) == "table"
                and tonumber(player.netid or player.netID) == tonumber(netid) then
                return getCleanName(player.name)
            end
        end
    end
    local localGetter = GetLocal or getLocal
    if type(localGetter) == "function" then
        local ok, me = pcall(localGetter)
        if ok and type(me) == "table"
            and tonumber(me.netid or me.netID) == tonumber(netid) then
            return getCleanName(me.name)
        end
    end
    return nil
end
local function cacheOriginalPlayerNames()
    if not checkworld() then return end
    local players = GetPlayerListSafe()
    if type(players) == "table" then
        for _, player in pairs(players) do
            if type(player) == "table" then
                local netid = tonumber(player.netid or player.netID)
                local rawName = player.name
                if netid and type(rawName) == "string" and rawName ~= "" then
                    local clean = getCleanName(rawName)
                    if clean ~= "[ HIDDEN ]" and clean ~= "[#HIDDENw]" and clean ~= "[`#HIDDEN`w]" then
                        abcdOriginalNamesByNetId[netid] = clean
                    end
                end
            end
        end
    end
    -- The local player may not be included in GetPlayerList on some builds.
    local getter = GetLocal or getLocal
    if type(getter) == "function" then
        local ok, me = pcall(getter)
        if ok and type(me) == "table" then
            local netid = tonumber(me.netid or me.netID or me.netId)
            local rawName = me.name
            if netid and type(rawName) == "string" and rawName ~= "" then
                local clean = getCleanName(rawName)
                if clean ~= "[ HIDDEN ]" and clean ~= "[#HIDDENw]" and clean ~= "[`#HIDDEN`w]" then
                    abcdOriginalNamesByNetId[netid] = clean
                end
            end
        end
    end
end
refreshHiddenNameTags = function()
    if not checkworld() then return end
    cacheOriginalPlayerNames()
    local function restoreOne(netid, rawName)
        netid = tonumber(netid)
        if not netid then return end
        local baseName = abcdOriginalNamesByNetId[netid]
        if (not baseName or baseName == "") and type(rawName) == "string" then
            local clean = getCleanName(rawName)
            if clean ~= "[ HIDDEN ]" and clean ~= "[#HIDDENw]" and clean ~= "[`#HIDDEN`w]" then
                baseName = clean
                abcdOriginalNamesByNetId[netid] = clean
            end
        end
        if not baseName or baseName == "" then return end
        local key = normalizeSpinName(baseName)
        local cached = spinNumbersByName[key]
        local number = cached and cached.number or nil
        local color = cached and cached.color or "`b"
        sendSpinNameOnce(buildPlayerDisplayName(baseName, number, color, netid), netid)
    end
    local players = GetPlayerListSafe()
    if type(players) == "table" then
        for _, player in pairs(players) do
            if type(player) == "table" then
                restoreOne(player.netid or player.netID, player.name)
            end
        end
    end
    -- Explicitly restore our own nametag too, even when local player is absent from player list.
    local getter = GetLocal or getLocal
    if type(getter) == "function" then
        local ok, me = pcall(getter)
        if ok and type(me) == "table" then
            restoreOne(me.netid or me.netID or me.netId, me.name)
        end
    end
end
local function isOnValidWorldForNameChange()
    return checkworld()
end
local function applyCachedSpinNames()
    if not isOnValidWorldForNameChange() then
        return
    end
    local players = GetPlayerListSafe()
    if type(players) ~= "table" or next(players) == nil then return end
    for _, player in pairs(players) do
        if type(player) == "table" then
            local netid = tonumber(player.netid or player.netID)
            local rawName = player.name
            if netid and type(rawName) == "string" and rawName ~= "" then
                local baseName = abcdOriginalNamesByNetId[netid] or getCleanName(rawName)
                local cached = spinNumbersByName[normalizeSpinName(baseName)]
                if cached and cached.number and isOnValidWorldForNameChange() then
                    local color = tostring(cached.color or "`b")
                    local displayName = buildPlayerDisplayName(
                        baseName, cached.number, color, netid
                    )
                    local currentClean = tostring(rawName):gsub("`.", "")
                    local targetClean = tostring(displayName):gsub("`.", "")
                    currentClean = currentClean:gsub("%s+", " "):match("^%s*(.-)%s*$") or currentClean
                    targetClean = targetClean:gsub("%s+", " "):match("^%s*(.-)%s*$") or targetClean
                    if currentClean ~= targetClean then
                        sendSpinNameOnce(displayName, netid)
                    end
                end
            end
        end
    end
end
local function startSpinRestore()
    if spinRestoreThreadRunning then return end
    for netid in pairs(lastSpinDisplayByNetId) do
        lastSpinDisplayByNetId[netid] = nil
    end
    spinRestoreThreadRunning = true
    runThread(function()
        for attempt = 1, 12 do
            Sleep(500)
            if not checkworld() then
            else
                local players = GetPlayerListSafe()
                if type(players) == "table" and next(players) ~= nil then
                    pcall(applyCachedSpinNames)
                    if refreshHiddenNameTags then pcall(refreshHiddenNameTags) end
                end
            end
        end
        spinRestoreThreadRunning = false
    end)
end
local function calculate(expression)
    if type(expression) ~= "string" or expression == "" then
        return nil
    end
    expression = expression:gsub("%s+", "")
    if expression:find("[^%d%.%+%-%*/%(%)%%%^]") then
        return nil
    end
    for number in expression:gmatch("[%d%.]+") do
        local _, count = number:gsub("%.", "")
        if count > 1 then
            return nil
        end
    end
    if expression == "" then
        return nil
    end
    if #expression > 200 then
        return nil
    end
    local fn = load("return " .. expression)
    if not fn then
        return nil
    end
    local success, result = pcall(fn)
    if success
        and type(result) == "number"
        and result == result
        and result ~= math.huge
        and result ~= -math.huge then
        return result
    end
    return nil
end
local startupPlayer = (type(GetLocal) == "function" and GetLocal()) or nil
local startupName = (type(startupPlayer) == "table" and startupPlayer.name) or "Player"
log("`9Hello, " .. tostring(startupName) .. " Welcome Back")
Sleep(500)
log("`#Ketik /proxy untuk melihat command.")
function openGazette()
    local currentPlayer = (type(GetLocal) == "function" and GetLocal()) or nil
    local currentName = (type(currentPlayer) == "table" and currentPlayer.name) or "Player"
    gazette = [[
set_default_color|`o
set_bg_color|10, 10, 10, 180|
set_border_color|180, 180, 180, 180|
add_quick_exit|
add_label_with_icon|big|`wKOU PROXY COMMAND CENTER|left|32|
add_spacer|small|
add_image_button|btn_kou|/storage/emulated/0/Android/media/launcher.powerkuy.growlauncher/ScriptLua/kougazzete.rttex|0|0||
add_textbox|`wWelcome back, ]] .. tostring(currentName) .. [[!|left|
add_smalltext|`7Command reference grouped by function. Type commands in chat.|
add_spacer|small|

add_label_with_icon|small|`wGENERAL & MENUS|left|3524|
add_textbox|`2/proxy `w- Open this command center|left|
add_textbox|`2/modmenu `w- Open proxy feature menu|left|
add_textbox|`2/option `w- Open checklist options|left|
add_textbox|`2/setup `w- Open BTK / BJ setup|left|
add_textbox|`2/chat `w- Open chat prefix settings|left|
add_textbox|`2/spam `w- Open spam text settings|left|
add_textbox|`2/logs `w- Open world logs|left|
add_spacer|small|

add_label_with_icon|small|`wLOCKS & CURRENCY|left|242|
add_textbox|`9/daw `w- Drop all WL, DL and BGL|left|
add_textbox|`9/cd [AMOUNT] `w- Drop custom amount in WL value|left|
add_textbox|`9/dd [AMOUNT] `w- Drop DL value|left|
add_textbox|`9/db [AMOUNT] `w- Drop BGL amount|left|
add_textbox|`9/bal `w- Show WL balance|left|
add_textbox|`9/cv `w- Toggle fast BGL conversion|left|
add_textbox|`9/split [PERCENT] `w- Split/drop a percentage of locks|left|
add_textbox|`9/drop [ITEM_ID] [AMOUNT] `w- Drop item by ID and amount|left|
add_textbox|`9/arroz [AMOUNT] `w- Drop Arroz|left|
add_textbox|`9/arroz1-4 [AMOUNT] `w- Drop Arroz to saved position|left|
add_spacer|small|

add_label_with_icon|small|`wWORLD & MOVEMENT|left|3524|
add_textbox|`2/warp [WORLD] [DOOR] `w- Join world / door|left|
add_textbox|`2/rejoin `w- Rejoin current/saved world|left|
add_textbox|`2/relog `w- Exit and rejoin current world|left|
add_textbox|`2/res `w- Respawn character|left|
add_textbox|`2/tp [X] [Y] `w- Teleport to tile coordinates|left|
add_textbox|`2/tp `w- Run take/teleport helper|left|
add_textbox|`2/checktile `w- Toggle tile checking|left|
add_textbox|`2/tb `w- Take block at tile|left|
add_textbox|`2/scan `w- Scan floating items|left|
add_textbox|`2/scanblock `w- Scan world blocks|left|
add_textbox|`2/growscan `w- Open GrowScan menu|left|
add_textbox|`2/nocollect `w- Toggle packet-11 collect blocking|left|
add_textbox|`2/hideall `w- Hide all player names|left|
add_textbox|`2/unhideall `w- Restore hidden player names|left|
add_textbox|`2/hide [PLAYER] `w- Hide selected player name|left|
add_textbox|`2/unhide [PLAYER] `w- Restore selected player name|left|
add_spacer|small|

add_label_with_icon|small|`wCSN / BETTING TOOLS|left|758|
add_textbox|`e/bet [AMOUNT] `w- Calculate bet and payout|left|
add_textbox|`e/settax [PERCENT] `w- Set tax percentage|left|
add_textbox|`e/dt `w- Drop tax|left|
add_textbox|`e/w1 [AMOUNT] `w- Drop payout for position 1|left|
add_textbox|`e/w2 [AMOUNT] `w- Drop payout for position 2|left|
add_textbox|`e/w3 [AMOUNT] `w- Drop payout for position 3|left|
add_textbox|`e/w4 [AMOUNT] `w- Drop payout for position 4|left|
add_textbox|`e/gd `w- Drop payout using configured mode|left|
add_textbox|`e/pos1 - /pos4 `w- Save player positions 1-4|left|
add_textbox|`e/remove1 - /remove4 `w- Clear saved positions 1-4|left|
add_textbox|`e/reme `w- Set REME game mode|left|
add_textbox|`e/leme `w- Set LEME game mode|left|
add_textbox|`e/lewa `w- Set LEWA game mode|left|
add_spacer|small|

add_label_with_icon|small|`wVISUAL & PLAYER TOOLS|left|934|
add_textbox|`b/weather [ID] `w- Set visual weather (ID 1-40)|left|
add_textbox|`b/weather remove `w- Reset visual weather|left|
add_textbox|`b/weatherid `w- Open weather selector|left|
add_textbox|`b/blink `w- Toggle blinking skin|left|
add_textbox|`b/ame `w- Toggle Auto /me|left|
add_textbox|`b/acc `w- Toggle auto-accept access|left|
add_textbox|`b/crime `w- Toggle auto crime|left|
add_textbox|`b/gems `w- Toggle punch gems|left|
add_textbox|`b/gemsrepeat `w- Toggle gems repeat|left|
add_textbox|`b/zzz `w- Show collected gems|left|
add_spacer|small|

add_label_with_icon|small|`wUTILITY & CALCULATOR|left|7188|
add_textbox|`5/calc [EXPRESSION] `w- Calculate expression (example: /calc 10+20)|left|
add_textbox|`5/acc `w- Toggle fast access acceptance|left|
add_textbox|`5/warp [WORLD] [DOOR] `w- Warp to destination|left|
add_textbox|`5/removeweather `w- Reset visual weather|left|
add_textbox|`5/weather reset `w- Reset visual weather|left|
add_spacer|small|
add_smalltext|`7Commands with [AMOUNT], [ID], [X/Y] or [PLAYER] require arguments.|
add_smalltext|`7Only commands supported by this script are listed here.|
add_spacer|small|
add_button|proxy_close|`4Close|
end_dialog|gazz|||
]]
    dialog(gazette)
end
openGazette()
local savedRandomColor = prefGetSafe("spam_text_random_color", false)
local spamText = {
    message = tostring(prefGetSafe("spam_text_message", "Hello World!")),
    interval = math.max(1000, tonumber(prefGetSafe("spam_text_interval", 3000)) or 3000),
    randomColor = savedRandomColor == true or savedRandomColor == "1" or savedRandomColor == "true",
    running = false
}
local function openSpamTextDialog()
    local status = spamText.running and "`2RUNNING" or "`4STOPPED"
    local message = tostring(spamText.message or ""):gsub("[\r\n]", " "):gsub("|", "/")
    local d = [[
set_default_color|`o
add_label_with_icon|big|`bKou Project `w- Auto Spam Text|left|32|
add_spacer|small|
]]
    d = d .. "add_text_input|spam_text_message|Message|" .. message .. "|200|\n"
    d = d .. "add_text_input|spam_text_interval|Interval (ms)|" .. tostring(spamText.interval) .. "|10|\n"
    d = d .. "add_checkbox|spam_text_random_color|`wRandom Color Mode|" .. (spamText.randomColor and "1" or "0") .. "|\n"
    d = d .. "add_checkbox|spam_text_enabled|`wEnable Auto Spam Text|" .. (spamText.running and "1" or "0") .. "|\n"
    d = d .. "add_smalltext|When enabled, each spam message gets a random color code. Example: `2SPAMTEXT|\n"
    d = d .. "add_smalltext|Status: " .. status .. "|\n"
    d = d .. [[
add_spacer|small|
add_button|spam_text_save|`9Apply / Save Settings|
add_quick_exit|
end_dialog|spam_text_dialog|Close|
]]
    SendVariant({v1 = "OnDialogRequest", v2 = d})
end
local function handleSpamTextDialog(packet)
    if not packet:find("action|dialog_return", 1, true)
        or not packet:find("dialog_name|spam_text_dialog", 1, true) then
        return false
    end
    local fields = {}
    for line in packet:gmatch("[^\r\n]+") do
        local key, value = line:match("^([^|]+)|([^|]*)$")
        if key then fields[key] = value end
    end
    local message = fields.spam_text_message
    local interval = tonumber(fields.spam_text_interval)
    local enabled = fields.spam_text_enabled
    local randomColor = fields.spam_text_random_color
    local button = fields.buttonClicked
    if message ~= nil then
        spamText.message = message:gsub("[\r\n]", " ")
    end
    if interval then
        spamText.interval = math.max(1000, math.floor(interval))
    end
    if button == "spam_text_save" or button == "Apply" then
        spamText.randomColor = randomColor == "1" or randomColor == "true"
        local requestedRunning = enabled == "1" or enabled == "true"
        if requestedRunning and not checkworld() then
            spamText.running = false
            log("`4[SpamText] `wMasuk world terlebih dahulu. Checklist dimatikan.")
        else
            local wasRunning = spamText.running
            spamText.running = requestedRunning
            if spamText.running and not wasRunning then
                log("`2[SpamText] `wAuto Spam Text dimulai.")
            elseif not spamText.running and wasRunning then
                log("`4[SpamText] `wAuto Spam Text dihentikan.")
            end
        end
        local ok, err = pcall(function()
            prefSetSafe("spam_text_message", spamText.message)
            prefSetSafe("spam_text_interval", spamText.interval)
            prefSetSafe("spam_text_random_color", spamText.randomColor)
            pref:save()
        end)
        if ok then
            log("`2[SpamText] `wPengaturan disimpan.")
        else
            log("`4[SpamText] Gagal menyimpan pengaturan: " .. tostring(err))
        end
    else
        return true
    end
    openSpamTextDialog()
    return true
end
local ameEnabled = false

-- ============================================================
-- KOU GROWSCAN 9000 - integrated into KOU PROJECT
-- ============================================================
local GS = {
    floatingData = {},
    blockData = {},
    floatingTotal = 0,
    blockTotal = 0,
    floatingSearch = "",
    blockSearch = ""
}

local function gsItemName(id)
    if type(getItemInfoByID) == "function" then
        local ok, info = pcall(getItemInfoByID, id)
        if ok and type(info) == "table" and info.name then
            return tostring(info.name)
        end
    end
    return "Item " .. tostring(id)
end

local function gsContains(value, query)
    return query == "" or tostring(value):lower():find(query:lower(), 1, true) ~= nil
end

local function gsSort(data, query)
    local result = {}
    for id, amount in pairs(data) do
        local name = gsItemName(id)
        if gsContains(name, query) then
            result[#result + 1] = {id = id, amount = amount, name = name}
        end
    end
    table.sort(result, function(a, b)
        if a.amount == b.amount then return a.name:lower() < b.name:lower() end
        return a.amount > b.amount
    end)
    return result
end

local function gsScanFloating()
    GS.floatingData, GS.floatingTotal = {}, 0
    local getter = getObjectList or GetObjectList
    if type(getter) ~= "function" then return end
    local ok, objects = pcall(getter)
    if not ok or type(objects) ~= "table" then return end
    for _, obj in pairs(objects) do
        if type(obj) == "table" then
            local id = tonumber(obj.itemid or obj.itemID) or 0
            local amount = math.max(1, tonumber(obj.amount or obj.count) or 1)
            if id > 0 then
                GS.floatingData[id] = (GS.floatingData[id] or 0) + amount
                GS.floatingTotal = GS.floatingTotal + amount
            end
        end
    end
end

local function gsScanBlocks()
    GS.blockData, GS.blockTotal = {}, 0
    if type(getTiles) ~= "function" then return end
    local ok, tiles = pcall(getTiles)
    if not ok or type(tiles) ~= "table" then return end
    for _, tile in pairs(tiles) do
        if type(tile) == "table" then
            local fg, bg = tonumber(tile.fg) or 0, tonumber(tile.bg) or 0
            if fg > 0 then
                GS.blockData[fg] = (GS.blockData[fg] or 0) + 1
                GS.blockTotal = GS.blockTotal + 1
            end
            if bg > 0 then
                GS.blockData[bg] = (GS.blockData[bg] or 0) + 1
                GS.blockTotal = GS.blockTotal + 1
            end
        end
    end
end

local function gsShowMain()
    dialog([[
set_default_color|`o
set_bg_color|10, 10, 10, 180|
set_border_color|180, 180, 180, 180|
add_label_with_icon|big|`2KOU GrowScan 9000|left|6016|
add_spacer|small|
add_textbox|`7Select a scan category.|left|
add_button|gs_floating|`wFloating Items|
add_button|gs_blocks|`wWorld Blocks|
add_spacer|small|
end_dialog|growscan_main|||
add_quick_exit|
]])
end

local function gsShowList(kind)
    local isFloating = kind == "floating"
    if isFloating then gsScanFloating() else gsScanBlocks() end
    local data = isFloating and GS.floatingData or GS.blockData
    local query = isFloating and GS.floatingSearch or GS.blockSearch
    local total = isFloating and GS.floatingTotal or GS.blockTotal
    local rows = gsSort(data, query)
    local title = isFloating and "Floating Items" or "World Blocks"
    local d = "set_default_color|`o\n"
        .. "set_bg_color|10, 10, 10, 180|\n"
        .. "set_border_color|180, 180, 180, 180|\n"
        .. "add_label_with_icon|big|`2" .. title .. "|left|6016|\n"
        .. "add_smalltext|Total Amount: " .. tostring(total) .. "|\n"
        .. "add_spacer|small|\n"
        .. "add_text_input|gs_search_name|Search item name:|" .. query .. "|30|\n"
        .. "add_button|gs_search|`2Search|\n"
        .. "add_spacer|small|\n"
    if #rows == 0 then
        d = d .. "add_textbox|`4No matching items found.|left|\n"
    else
        for _, row in ipairs(rows) do
            local safeName = row.name:gsub("|", "/"):gsub("[\r\n]", " ")
            d = d .. "add_label_with_icon|small|" .. safeName .. " : `w"
                .. tostring(row.amount) .. "|left|" .. tostring(row.id) .. "|\n"
        end
    end
    d = d .. "add_spacer|small|\n"
        .. "add_button|gs_back|`wBack|\n"
        .. "end_dialog|growscan_" .. kind .. "|||\n"
        .. "add_quick_exit|\n"
    dialog(d)
end

local function gsHandleDialogReturn(str)
    if not str:find("action|dialog_return", 1, true) then return false end
    local dialogName = str:match("dialog_name|([^\r\n]*)") or ""
    local button = str:match("buttonClicked|([^\r\n]*)") or ""
    if button == "gs_floating" and dialogName == "growscan_main" then
        GS.floatingSearch = ""
        gsShowList("floating")
        return true
    elseif button == "gs_blocks" and dialogName == "growscan_main" then
        GS.blockSearch = ""
        gsShowList("blocks")
        return true
    elseif button == "gs_search" and (dialogName == "growscan_floating" or dialogName == "growscan_blocks") then
        local query = str:match("gs_search_name|([^\r\n]*)") or ""
        if dialogName == "growscan_floating" then
            GS.floatingSearch = query
            gsShowList("floating")
        else
            GS.blockSearch = query
            gsShowList("blocks")
        end
        return true
    elseif button == "gs_back" and (dialogName == "growscan_floating" or dialogName == "growscan_blocks") then
        gsShowMain()
        return true
    end
    return false
end

-- Run drop workflows in a worker thread so Sleep/network waits never block
-- the outgoing packet hook and freeze the game UI during multi-batch drops.
local abcdDropTaskBusy = false
local function runAbcdDropTask(label, callback)
    if abcdDropTaskBusy then
        ontext("`4[ DROP BUSY ] Another drop operation is still running.")
        return false
    end
    if type(callback) ~= "function" then return false end

    -- Execute immediately in the current command hook. No runThread scheduling
    -- and no Sleep are inserted before the drop packets.
    abcdDropTaskBusy = true
    local ok, err = pcall(callback)
    abcdDropTaskBusy = false
    if not ok then
        log("`4[Drop] " .. tostring(label) .. " error: " .. tostring(err))
        ontext("`4Drop " .. tostring(label) .. " failed.")
        return false
    end
    return true
end

-- Names hidden from player name tags (case-insensitive).
function hook(packetType, str, packet)
    str = tostring(str or "")
    local chatInput = nil
    if str:find("action|input", 1, true) then
        chatInput = str:match("action|input\n|text|([^\r\n]*)")
            or str:match("action|input\r\n|text|([^\r\n]*)")
            or str:match("action|input\ntext|([^\r\n]*)")
            or str:match("action|input\r\ntext|([^\r\n]*)")
    end
    local input = tostring(chatInput or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
    if packetType == 2 and str:find("buttonClicked|button_kou_project", 1, true) then
dialog(mmenu)
        return true
    end
    local function cmd(command)
        local expected = tostring(command or ""):lower()
        if input == expected then
            return true
        end
        return input:sub(1, #expected + 1) == expected .. " "
    end

    if packetType == 2 and cmd("/warp") then
        local destination = tostring(chatInput or ""):match("^%s*/warp%s+(.+)%s*$")
        if destination then
            warpDestination(destination, "Destination")
        else
            ontext("`4Usage: /warp world|doorID (example: /warp projectkou|23)")
        end
        return true
    end

    -- NO COLLECT COMMAND
    if packetType == 2 and chatInput and input == "/nocollect" then
        abcdNoCollect = not abcdNoCollect
        if abcdNoCollect then
            log("`2[No Collect] `wON - packet 11 diblokir, item tidak akan di-take.")
            if type(ontext) == "function" then ontext("`2[ NO COLLECT ] ENABLED") end
        else
            log("`4[No Collect] `wOFF - packet 11 kembali diizinkan.")
            if type(ontext) == "function" then ontext("`4[ NO COLLECT ] DISABLED") end
        end
        return true
    end

    -- HIDE NAME TAG COMMANDS
    if packetType == 2 and chatInput then
        local hideAllCommand = chatInput:match("^%s*/hideall%s*$")
        local unhideAllCommand = chatInput:match("^%s*/unhideall%s*$")
        local hideTarget = chatInput:match("^%s*/hide%s+(.+)%s*$")
        local unhideTarget = chatInput:match("^%s*/unhide%s+(.+)%s*$")

        if hideAllCommand then
            if not checkworld() then
                log("`4[Hide Name] `wMasuk world terlebih dahulu.")
            else
                cacheOriginalPlayerNames()
                abcdHideAllNames = true
                saveAbcdHiddenNames()
                invalidateNameDisplayCache()
                if refreshHiddenNameTags then pcall(refreshHiddenNameTags) end
                log("`2[Hide Name] `wSemua nametag di world disembunyikan.")
            end
            return true
        end

        if unhideAllCommand then
            -- Restore every player, including the local player's name.
            abcdHideAllNames = false
            for hiddenKey in pairs(abcdHiddenNames) do
                abcdHiddenNames[hiddenKey] = nil
            end
            cacheOriginalPlayerNames()
            saveAbcdHiddenNames()
            invalidateNameDisplayCache()
            if refreshHiddenNameTags then pcall(refreshHiddenNameTags) end
            log("`2[Hide Name] `wSemua nametag, termasuk nama sendiri, dikembalikan.")
            return true
        end

        if hideTarget then
            hideTarget = hideTarget:gsub("^%s*(.-)%s*$", "%1")
            if hideTarget:lower() == "list" then
                log("`9[Hide Name] `wHidden names:")
                local found = false
                for hiddenName in pairs(abcdHiddenNames) do
                    found = true
                    log("`7- `w" .. hiddenName)
                end
                if abcdHideAllNames then log("`7- `wALL PLAYERS (Hide All ON)") end
                if not found and not abcdHideAllNames then log("`7No names are hidden.") end
            elseif hideTarget ~= "" then
                local key = hideTarget:gsub("`.", ""):lower():match("^%s*(.-)%s*$") or hideTarget:lower()
                abcdHiddenNames[key] = hideTarget
                saveAbcdHiddenNames()
                invalidateNameDisplayCache()
                if refreshHiddenNameTags then pcall(refreshHiddenNameTags) end
                log("`2[Hide Name] `w" .. hideTarget .. " `2will appear as [ HIDDEN ].")
            end
            return true
        end

        if unhideTarget then
            unhideTarget = unhideTarget:gsub("^%s*(.-)%s*$", "%1")
            local key = unhideTarget:gsub("`.", ""):lower():match("^%s*(.-)%s*$") or unhideTarget:lower()
            if abcdHiddenNames[key] then
                abcdHiddenNames[key] = nil
                saveAbcdHiddenNames()
                invalidateNameDisplayCache()
                if refreshHiddenNameTags then pcall(refreshHiddenNameTags) end
                log("`2[Hide Name] `w" .. unhideTarget .. " `2is no longer hidden.")
            else
                log("`4[Hide Name] `wName is not in the hidden list.")
            end
            return true
        end
    end
    -- GrowScan button handlers: accept both JSON UI aliases and dialog-return packets.
    -- Do not gate dialog opening on checkworld(); show the dialog first and let the
    -- scan functions return an empty result when the player is outside a world.
    local isFloatingButton = str:find("buttonClicked|scan_floating", 1, true)
        or str:find("|scan_floating|", 1, true)
        or str:find("scan_floating", 1, true)
    local isBlockButton = str:find("buttonClicked|scan_block", 1, true)
        or str:find("|scan_block|", 1, true)
        or str:find("scan_block", 1, true)

    if isFloatingButton or cmd("/scan") then
        GS.floatingSearch = ""
        local ok, err = pcall(function()
            local d = nil
            -- Build and display the GrowScan list through the existing dialog sender.
            gsScanFloating()
            local rows = gsSort(GS.floatingData, GS.floatingSearch)
            d = "set_default_color|`o\n"
                .. "set_bg_color|10, 10, 10, 180|\n"
                .. "set_border_color|180, 180, 180, 180|\n"
                .. "add_label_with_icon|big|`2Floating Items|left|6016|\n"
                .. "add_smalltext|Total Amount: " .. tostring(GS.floatingTotal) .. "|\n"
                .. "add_spacer|small|\n"
                .. "add_text_input|gs_search_name|Search item name:||30|\n"
                .. "add_button|gs_search|`2Search|\n"
            if #rows == 0 then
                d = d .. "add_textbox|`4No floating items found.|left|\n"
            else
                for _, row in ipairs(rows) do
                    d = d .. "add_label_with_icon|small|" .. tostring(row.name):gsub("|", "/")
                        .. " : `w" .. tostring(row.amount) .. "|left|" .. tostring(row.id) .. "|\n"
                end
            end
            d = d .. "add_button|gs_back|`wBack|\nend_dialog|growscan_floating|||\nadd_quick_exit|\n"
            dialog(d)
        end)
        if not ok then log("`4[GrowScan] Floating dialog error: " .. tostring(err)) end
        return true
    end

    if isBlockButton or cmd("/scanblock") then
        GS.blockSearch = ""
        local ok, err = pcall(function()
            local d = nil
            gsScanBlocks()
            local rows = gsSort(GS.blockData, GS.blockSearch)
            d = "set_default_color|`o\n"
                .. "set_bg_color|10, 10, 10, 180|\n"
                .. "set_border_color|180, 180, 180, 180|\n"
                .. "add_label_with_icon|big|`2World Blocks|left|6016|\n"
                .. "add_smalltext|Total Blocks: " .. tostring(GS.blockTotal) .. "|\n"
                .. "add_spacer|small|\n"
                .. "add_text_input|gs_search_name|Search block name:||30|\n"
                .. "add_button|gs_search|`2Search|\n"
            if #rows == 0 then
                d = d .. "add_textbox|`4No blocks found.|left|\n"
            else
                for _, row in ipairs(rows) do
                    d = d .. "add_label_with_icon|small|" .. tostring(row.name):gsub("|", "/")
                        .. " : `w" .. tostring(row.amount) .. "|left|" .. tostring(row.id) .. "|\n"
                end
            end
            d = d .. "add_button|gs_back|`wBack|\nend_dialog|growscan_blocks|||\nadd_quick_exit|\n"
            dialog(d)
        end)
        if not ok then log("`4[GrowScan] Blocks dialog error: " .. tostring(err)) end
        return true
    end

    if packetType == 2 and cmd("/growscan") then
        gsShowMain()
        return true
    end

    if str:find("buttonClicked|growscan_open", 1, true) then
        gsShowMain()
        return true
    end

    if packetType == 2 and gsHandleDialogReturn(str) then
        return true
    end

    if packetType == 2 and cmd("/chat") then
        openChatPrefixMenu()
        return true
    end

    if packetType == 2
        and str:find("action|dialog_return", 1, true)
        and str:find("dialog_name|chat_prefix_menu", 1, true) then
        return processChatPrefixReturn(str)
    end

    -- Do not globally block slash-command parsing outside a world.
    -- Each gameplay action must validate its own world/target before sending packets.

    -- Apply Auto /me and prefix in one rewrite so both features work together.
    -- Example: /me [KOU] message [KOU]
    if checkworld() and packetType == 2 and not chatPrefixSending and chatInput and input ~= ""
        and input:sub(1, 1) ~= "/"
        and (chatAutoMeEnabled or (chatPrefixEnabled and chatPrefixText ~= ""
            and (chatPrefixLeft or chatPrefixRight))) then

        local output = chatInput

        if chatPrefixEnabled and chatPrefixText ~= ""
            and (chatPrefixLeft or chatPrefixRight) then
            -- Random Color is applied before adding /me, so it also works
            -- when Auto /me Mode is enabled. Each visible prefix gets a
            -- fresh random color when both Left and Right are checked.
            if chatPrefixLeft then
                local leftPrefix = chatPrefixText
                if chatPrefixRandomColor then
                    leftPrefix = getRandomChatPrefix()
                end
                output = leftPrefix .. " " .. output
            end

            if chatPrefixRight then
                local rightPrefix = chatPrefixText
                if chatPrefixRandomColor then
                    rightPrefix = getRandomChatPrefix()
                end
                output = output .. " " .. rightPrefix
            end
        end

        -- Add /me last, preserving the colored prefix and message.
        if chatAutoMeEnabled then
            output = "/me " .. output
        end

        chatPrefixSending = true
        local ok, err = pcall(function()
            SendPacket(2, "action|input\n|text|" .. output)
        end)
        chatPrefixSending = false

        if not ok then
            log("`4[Chat Prefix] Send error: " .. tostring(err))
        end
        return true
    end
    if cmd("/ame") then
        chatAutoMeEnabled = not chatAutoMeEnabled
        auto_me_mode = chatAutoMeEnabled
        saveChatPrefixConfig()
        ontext("`9AUTO /ME: " .. (chatAutoMeEnabled and "`2ON" or "`4OFF"))
        log("`9AUTO /ME: " .. (chatAutoMeEnabled and "`2ON" or "`4OFF"))
        return true
    end
if cmd("/spam") then
    openSpamTextDialog()
    return true
end
if handleSpamTextDialog(str) then
    return true
end
if cmd("/option") then
    openChecklist()
    return true
end
if str:find("action|dialog_return", 1, true)
    and str:find("dialog_name|checklist_dialog", 1, true) then
    return processChecklistReturn(str)
end
if cmd("/proxy") or input == "cmd" then
    openGazette()
    return true
end
function weather()
weatherid = [[
set_default_color|`o
add_quick_exit|
add_label_with_icon|big|`b[KillYourIdol] `wWeather Visual|left|934|
add_smalltext|`wSelect weather yang ingin digunakan|
add_spacer|small|
add_button_with_icon|weather_1|`b1 `wBeach Blast|staticBlueFrame|934|
add_button_with_icon|weather_2|`b2 `wNight|staticBlueFrame|934|
add_button_with_icon|weather_3|`b3 `wArid|staticBlueFrame|934|
add_button_with_icon|weather_4|`b4 `wSunny|staticBlueFrame|934|
add_button_with_icon|weather_5|`b5 `wRainy|staticBlueFrame|934|
add_button_with_icon|weather_6|`b6 `wHarvest Moon|staticBlueFrame|934|
add_button_with_icon|weather_7|`b7 `wMars|staticBlueFrame|934|
add_button_with_icon|weather_8|`b8 `wSpooky|staticBlueFrame|934|
add_button_with_icon||END_LIST|noflags|0||
text_scaling_string|SubsToIptxtxD|
add_button_with_icon|weather_9|`b9 `wGrowganoth|staticBlueFrame|934|
add_button_with_icon|weather_10|`b10 `wNothingness|staticBlueFrame|934|
add_button_with_icon|weather_11|`b11 `wSnowy|staticBlueFrame|934|
add_button_with_icon|weather_12|`b12 `wAnggry Growch|staticBlueFrame|934|
add_button_with_icon|weather_13|`b13 `wHappy Growch|staticBlueFrame|934|
add_button_with_icon|weather_14|`b14 `wUndersea|staticBlueFrame|934|
add_button_with_icon|weather_15|`b15 `wWarp Speed|staticBlueFrame|934|
add_button_with_icon|weather_16|`b16 `wNight Of The Comet|staticBlueFrame|934|
add_button_with_icon||END_LIST|noflags|0||
text_scaling_string|SubsToIptxtxD|
add_button_with_icon|weather_17|`b17 `wComet|staticBlueFrame|934|
add_button_with_icon|weather_18|`b18 `wPARTY!|staticBlueFrame|934|
add_button_with_icon|weather_19|`b19 `wPineapple|staticBlueFrame|934|
add_button_with_icon|weather_20|`b20 `wSnowy Night|staticBlueFrame|934|
add_button_with_icon|weather_21|`b21 `wSpring|staticBlueFrame|934|
add_button_with_icon|weather_22|`b22 `wHowl|staticBlueFrame|934|
add_button_with_icon|weather_23|`b23 `wSunny|staticBlueFrame|934|
add_button_with_icon|weather_24|`b24 `wHeatwave [ Purple ]|staticBlueFrame|934|
add_button_with_icon||END_LIST|noflags|0||
text_scaling_string|SubsToIptxtxD|
add_button_with_icon|weather_25|`b25 `wHeatwave [ Red ]|staticBlueFrame|934|
add_button_with_icon|weather_26|`b26 `wHeatwave [ Green ]|staticBlueFrame|934|
add_button_with_icon|weather_27|`b27 `wHeatwave [ Blue ]|staticBlueFrame|934|
add_button_with_icon|weather_28|`b28 `wHeatwave [ Orange ]|staticBlueFrame|934|
add_button_with_icon|weather_29|`b29 `wStuff|staticBlueFrame|934|
add_button_with_icon|weather_30|`b30 `wPagoda|staticBlueFrame|934|
add_button_with_icon|weather_31|`b31 `wApocalypse|staticBlueFrame|934|
add_button_with_icon|weather_32|`b32 `wJungle|staticBlueFrame|934|
add_button_with_icon||END_LIST|noflags|0||
text_scaling_string|SubsToIptxtxD|
add_button_with_icon|weather_33|`b33 `wBaloon|staticBlueFrame|934|
add_button_with_icon|weather_34|`b34 `wBackground|staticBlueFrame|934|
add_button_with_icon|weather_35|`b35 `wAutumn|staticBlueFrame|934|
add_button_with_icon|weather_36|`b36 `wValentine's|staticBlueFrame|934|
add_button_with_icon|weather_37|`b37 `wSt.Paddy's|staticBlueFrame|934|
add_button_with_icon|weather_38|`b38 `wEpoch [ Ice ]|staticBlueFrame|934|
add_button_with_icon|weather_39|`b39 `wEpoch [ Volcano ]|staticBlueFrame|934|
add_button_with_icon|weather_40|`b40 `wEpoch [ Land ]|staticBlueFrame|934|
add_button_with_icon||END_LIST|noflags|0||
text_scaling_string|SubsToIptxtxD|
add_spacer|small|
add_button|weather_close|`4Close|
end_dialog|weather_visual|||
]]
dialog(weatherid)
return true
end
mmenu = [[
set_default_color|`o
set_bg_color|10, 10, 10, 180|
set_border_color|180, 180, 180, 180|
add_quick_exit|
add_label_with_icon|big|`wKillYourIdoll Proxy Menu|left|758|
add_spacer|small|
add_textbox|`wGeneral Tools|left|
text_scaling_string|SubsToIptxtxD|
add_button_with_icon|fcbgl|`wFast Change BGL|staticPurpleFrame|7188|
add_button_with_icon|setupbtkk|`wBTK Setup|staticPurpleFrame|340|
add_button_with_icon|weatherr|`wWeather|staticPurpleFrame|934|
add_button_with_icon|auto_crime|`wAuto Crime|staticPurpleFrame|2380|
add_button_with_icon|friends|`wSocial|staticPurpleFrame|9474|

add_spacer|small|
add_button_with_icon||END_LIST|noflags|0||
add_textbox|`wMore Tools|left|
text_scaling_string|SubsToIptxtxD|
add_button_with_icon|spammode|`wSpam Mode|staticPurpleFrame|5770|
add_button_with_icon|open_chat_menu|`wChat|staticPurpleFrame|1250|
add_button_with_icon|open_logs|`wLogs|staticPurpleFrame|1752|
add_spacer|small|
add_button_with_icon||END_LIST|noflags|0||
end_dialog|k||Back|
]]
    if cmd("/logs") or str:find("buttonClicked|open_logs") then
        show_logs_menu()
        return true
    end
local spin_search = ""
function show_spin_logs(query)
    spin_search = query or ""
    local d = "set_default_color|`o\n"
    d = d .. "set_bg_color|10, 10, 10, 180\n"
    d = d .. "set_border_color|180, 180, 180, 180\n"
    d = d .. "add_label_with_icon|big|`bRoulette Logs|left|32|\n"
    d = d .. "add_text_input|spin_search|Search Logs:|" .. spin_search .. "|30|\n"
    d = d .. "add_button|btn_search_spin|Search|\n"
    d = d .. "add_spacer|small|\n"
    local found = false
    for _, v in ipairs(spin_logs) do
        local log = tostring(v)
        if spin_search == ""
            or log:lower():find(spin_search:lower(), 1, true) then
            log = log:gsub("^(%S+)", "`2%1`o", 1)
            d = d .. "add_textbox|" .. log .. "|left|\n"
            found = true
        end
    end
    if not found then
        d = d .. "add_textbox|`4No logs found.|left|\n"
    end
    d = d .. "add_spacer|small|\n"
    d = d .. "add_button|back_to_logs|`wBack to Menu|\n"
    d = d .. "end_dialog|spin_logs_view|Close||\n"
    dialog(d)
end
if str:find("buttonClicked|btn_world_logs", 1, true) then
    show_world_logs()
    return true
elseif str:find("buttonClicked|btn_spin_logs", 1, true) then
    show_spin_logs("")
    return true
end
if str:find("action|dialog_return", 1, true)
    and (str:find("dialog_name|logs_view", 1, true) or str:find("dialog_name|spin_logs_view", 1, true)) then
    local button = str:match("buttonClicked|([^\r\n]*)")
    if button == "btn_search_spin" then
        local query = str:match("\nspin_search|([^\r\n]*)") or ""
        show_spin_logs(query)
        return true
    elseif button == "btn_search_world_player" then
        local query = str:match("\nworld_player_search|([^\r\n]*)") or ""
        world_logs_search = query
        show_world_logs(query)
        return true
    elseif button == "btn_clear_world_logs" then
        world_logs = {}
        show_world_logs("")
        return true
    elseif button == "btn_world_logs_back" then
        world_logs_search = ""
        show_logs_menu()
        return true
    elseif button == "back_to_logs" then
        show_logs_menu()
        return true
    end
end
    if str:find("dialog_name|logs_view") and str:find("buttonClicked|back_to_logs") then
        show_logs_menu()
        return true
    end
if cmd("/relog") then
    if not checkworld() then
        ontext("`4[ RELOG ] Wait until you are fully inside a world.")
        return true
    end

    local currentWorld = ""
    if type(GetWorldName) == "function" then
        local ok, value = pcall(GetWorldName)
        if ok and type(value) == "string" then
            currentWorld = value:gsub("^%s*(.-)%s*$", "%1")
        end
    end

    -- Relog returns to the exact world where /relog was issued.
    -- Do not use the SAVE WORLD destination here.
    local destination = currentWorld
    if destination == "" or destination:upper() == "EXIT" then
        ontext("`4[ RELOG ] Current world name is unavailable.")
        return true
    end
    if relogPending then
        ontext("`9[ RELOG ] Already in progress.")
        return true
    end

    relogWorld = destination
    relogPending = true

    -- Send the exit packet before overlays, logs, or thread creation.
    -- This makes the packet the very next operation after setting relog state.
    SendPacket(3, "action|quit_to_exit")

    runThread(function()
        local exited = false

        -- Ultra-fast polling: check every 5ms for the world exit.
        -- The actual disconnect/exit is still controlled by the game server.
        for attempt = 1, 600 do
            Sleep(5)

            local worldName = ""
            if type(GetWorldName) == "function" then
                local ok, value = pcall(GetWorldName)
                if ok and type(value) == "string" then
                    worldName = value
                end
            end

            worldName = worldName:gsub("^%s*(.-)%s*$", "%1"):upper()
            if worldName == "" or worldName == "EXIT"
                or worldName == "LOADING" or worldName == "CONNECTING"
                or not checkworld() then
                exited = true
                break
            end
        end

        local target = relogWorld
        if exited and type(target) == "string" and target ~= "" then
            -- Rejoin immediately after exit detection; no extra settle delay.
            warpDestination(target, "Relog")
            relogPending = false
            ontext("`2[ RELOG ] Rejoining `w" .. target)
        else
            relogPending = false
            ontext("`4[ RELOG ] Exit was not detected. Try /relog again.")
        end
    end)
    return true
end
if cmd("/rejoin") then
if not checkworld() then
    ontext("`4[ WORLD CHECK ] Wait until you are fully inside a world.")
    return true
end
SendPacket(3,"action|join_request\nname|"..GetWorldName())
log("`2Rejoin world successfully.")
return true
end
if str:find("buttonClicked|btn_kou", 1, true) then
    local url = "wa.me/+6283844384411"
    if type(openURL) == "function" then
        openURL(url)
    elseif type(OpenURL) == "function" then
        OpenURL(url)
    else
        log("`4API openURL tidak ditemukan di Growlauncher.")
    end
    return true
end
if str:find("buttonClicked|btkbutton") then
btk()
return true
end
if str:find("buttonClicked|open_chat_menu", 1, true) then
    openChatPrefixMenu()
    return true
end

if str:find("buttonClicked|spammode", 1, true) then
    openSpamTextDialog()
    return true
end
    if str:find("buttonClicked|Save", 1, true) then
        blink_color = getCheckbox(
            str,
            "blink_color",
            blink_color
        )
        prefSetSafe("blink_color", blink_color)
        pref:save()
        applyChecklistBlink()
        log("`2Checklist Saved")
        return true
    end
if str:find("action|friends\ndelay") or str:find("buttonClicked|bk0") or str == ("action|dialog_return\ndialog_name|socialportal\n") then
    dialog(mmenu)
    return true
end
if str:find("buttonClicked|friends") then
SendPacket(2,"action|friends\ndelay|0\n")
return true
end
if str:find("buttonClicked|weatherr") or cmd("/weatherid") then
weather()
return true
end
if str:find("buttonClicked|visual_gems_mode") then
visual_gems_mode = not visual_gems_mode
saveGemToggleConfig()
ontext("`9VISUAL GEMS MODE: " .. (visual_gems_mode and "`2ON" or "`4OFF"))
return true
end
local weatherChoice = str:match("buttonClicked|weather_(%d+)")
if weatherChoice then
    weatherChoice = tonumber(weatherChoice)
    if weatherChoice >= 1 and weatherChoice <= 40 then
        savedWeather = weatherChoice
        prefSetSafe("saved_weather", savedWeather)
        pref:save()
        applySavedVisualWeather()
        return true
    end
end
if str:find("buttonClicked|mod_menu") or cmd("/modmenu") then
checklist()
return true
end
if str:find("dialog_name|kou_floating_dialog") then
    if str:find("buttonClicked|kou_float_search_btn") then
        kou_floating_search = str:match("kou_float_search|([^\n]*)") or ""
        kouFloatingDialog()
        return true
    end
    if str:find("buttonClicked|kou_float_clear_btn") then
        kou_floating_search = ""
        kouFloatingDialog()
        return true
    end
    if str:find("buttonClicked|kou_float_refresh") then
        kouFloatingDialog()
        return true
    end
    local index = str:match("buttonClicked|kou_float_(%d+)")
    if index then
        kouFloatingTeleport(index)
        return true
    end
end
if str:find("buttonClicked|posplayer1") then
player1loc = true
log("`9[ ACTION REQUIRED ] Punch the display.")
ontext("`9[ ACTION REQUIRED ] Punch the display.")
return true
elseif str:find("buttonClicked|posplayer2") then
player2loc = true
log("`9[ ACTION REQUIRED ] Punch the display.")
ontext("`9[ ACTION REQUIRED ] Punch the display.")
return true
end
if str:find("buttonClicked|posplayer3") then
player3loc = true
log("`9[ ACTION REQUIRED ] Punch the display.")
ontext("`9[ ACTION REQUIRED ] Punch the display.")
return true
elseif str:find("buttonClicked|posplayer4") then
player4loc = true
log("`9[ ACTION REQUIRED ] Punch the display.")
ontext("`9[ ACTION REQUIRED ] Punch the display.")
return true
end
if str:find("buttonClicked|gemsright1") then
gemsright1 = true
log("`9[ ACTION REQUIRED ] Punch the chandelier.")
ontext("`9[ ACTION REQUIRED ] Punch the chandelier.")
return true
elseif str:find("buttonClicked|gemsright2") then
gemsright2 = true
log("`9[ ACTION REQUIRED ] Punch the chandelier.")
ontext("`9[ ACTION REQUIRED ] Punch the chandelier.")
return true
elseif str:find("buttonClicked|gemsright3") then
gemsright3 = true
log("`9[ ACTION REQUIRED ] Punch the chandelier.")
ontext("`9[ ACTION REQUIRED ] Punch the chandelier.")
return true
elseif str:find("buttonClicked|gemsright4") then
gemsright4 = true
log("`9[ ACTION REQUIRED ] Punch the chandelier.")
ontext("`9[ ACTION REQUIRED ] Punch the chandelier.")
return true
elseif str:find("buttonClicked|gemsright5") then
gemsright5 = true
log("`9[ ACTION REQUIRED ] Punch the chandelier.")
ontext("`9[ ACTION REQUIRED ] Punch the chandelier.")
return true
elseif str:find("buttonClicked|gemsright6") then
gemsright6 = true
log("`9[ ACTION REQUIRED ] Punch the chandelier.")
ontext("`9[ ACTION REQUIRED ] Punch the chandelier.")
return true
elseif str:find("buttonClicked|gemsright7") then
gemsright7 = true
log("`9[ ACTION REQUIRED ] Punch the chandelier.")
ontext("`9[ ACTION REQUIRED ] Punch the chandelier.")
return true
elseif str:find("buttonClicked|gemsright8") then
gemsright8 = true
log("`9[ ACTION REQUIRED ] Punch the chandelier.")
ontext("`9[ ACTION REQUIRED ] Punch the chandelier.")
return true
end
if str:find("buttonClicked|gemsleft1") then
gemsleft1 = true
log("`9[ ACTION REQUIRED ] Punch the chandelier.")
ontext("`9[ ACTION REQUIRED ] Punch the chandelier.")
return true
elseif str:find("buttonClicked|gemsleft2") then
gemsleft2 = true
log("`9[ ACTION REQUIRED ] Punch the chandelier.")
ontext("`9[ ACTION REQUIRED ] Punch the chandelier.")
return true
elseif str:find("buttonClicked|gemsleft3") then
gemsleft3 = true
log("`9[ ACTION REQUIRED ] Punch the chandelier.")
ontext("`9[ ACTION REQUIRED ] Punch the chandelier.")
return true
elseif str:find("buttonClicked|gemsleft4") then
gemsleft4 = true
log("`9[ ACTION REQUIRED ] Punch the chandelier.")
ontext("`9[ ACTION REQUIRED ] Punch the chandelier.")
return true
elseif str:find("buttonClicked|gemsleft5") then
gemsleft5 = true
log("`9[ ACTION REQUIRED ] Punch the chandelier.")
ontext("`9[ ACTION REQUIRED ] Punch the chandelier.")
return true
elseif str:find("buttonClicked|gemsleft6") then
gemsleft6 = true
log("`9[ ACTION REQUIRED ] Punch the chandelier.")
ontext("`9[ ACTION REQUIRED ] Punch the chandelier.")
return true
elseif str:find("buttonClicked|gemsleft7") then
gemsleft7 = true
log("`9[ ACTION REQUIRED ] Punch the chandelier.")
ontext("`9[ ACTION REQUIRED ] Punch the chandelier.")
return true
elseif str:find("buttonClicked|gemsleft8") then
gemsleft8 = true
log("`9[ ACTION REQUIRED ] Punch the chandelier.")
ontext("`9[ ACTION REQUIRED ] Punch the chandelier.")
return true
elseif str:find("buttonClicked|backpos") then
backpos = true
log("`9[ POSITION SAVED ] Punch return position.")
ontext("`9[ POSITION SAVED ] Punch return position.")
return true
end
if cmd("/checktile") then
checktile = not checktile
ontext("`2TILE CHECK: " .. (checktile and "`2ON" or "`4OFF"))
log("`2TILE CHECK: " .. (checktile and "`2ON" or "`4OFF"))
return true
end
if str:find("buttonClicked|fcbgl") or cmd("/cv") then
toggleAutoConvert()
return true
end
if str:find("buttonClicked|auto_crime") or cmd("/crime") then
autocrime = not autocrime
ontext("`2AUTO CRIME: " .. (autocrime and "`2ON" or "`4OFF"))
return true
end
     local arrozAmount = input:match("^/arroz%s+(%d+)$")
     if arrozAmount then
         local amount = tonumber(arrozAmount)
         runAbcdDropTask("Arroz", function()
             local ok, dropped = safeDropItem(4604, amount, true)
             if ok then
                 ontalk("`2[ DROP COMPLETE ] `0" .. dropped .. " `9Arroz delivered!")
                 log("`2[ DROP COMPLETE ] `0" .. dropped .. " `9Arroz delivered!")
             end
         end)
         return true
     end
local amount = input:match("^/arroz%d+ (%d+)$")
if amount then
    local mode = tonumber(input:match("^/arroz([1-4]) "))
    if mode then
        runAbcdDropTask("Arroz" .. tostring(mode), function()
            execute_arroz(mode, tonumber(amount))
        end)
    end
    return true
end
if string.match(input, "^/dd (%d+)$") then
    local amount = tonumber(string.match(input, "^/dd (%d+)$"))
    runAbcdDropTask("DD", function()
        local cur_dl, cur_bgl = inv(1796), inv(7188)
        local totalDLValue = (cur_bgl * 100) + cur_dl
        if totalDLValue < amount then
            ontext("`4DD dibatalkan: saldo DL tidak cukup. Diminta " .. tostring(amount) .. ", tersedia " .. tostring(totalDLValue) .. ".")
            log("`4[DD] Dibatalkan sebelum drop: requested " .. tostring(amount) .. " DL, available " .. tostring(totalDLValue) .. " DL.")
            return
        end
        local b_drop = math.floor(amount / 100)
        local d_drop = amount % 100
        if cur_bgl < b_drop then
            local diff = b_drop - cur_bgl
            b_drop = cur_bgl
            d_drop = d_drop + (diff * 100)
        end
        local max_dl_100s = math.floor(cur_dl / 100)
        local replace_bgl = math.min(max_dl_100s, b_drop)
        b_drop = b_drop - replace_bgl
        d_drop = d_drop + (replace_bgl * 100)
        if cur_dl < d_drop then wear(7188) end
        local okB, gotB = true, 0
        local okD, gotD = true, 0
        if b_drop > 0 then okB, gotB = autodrop(7188, b_drop, true, true) end
        if okB and d_drop > 0 then okD, gotD = autodrop(1796, d_drop, true, true) end
        if okB and okD and gotB == b_drop and gotD == d_drop then
            local parts = {}
            if gotB > 0 then table.insert(parts, tostring(gotB) .. " BGL") end
            if gotD > 0 then table.insert(parts, tostring(gotD) .. " DL") end
            notifyDropSummary(parts)
        else
            ontext("`4DD drop belum terkonfirmasi. Log sukses dibatalkan.")
            log("`4[DD] Drop tidak lengkap/terkonfirmasi.")
        end
    end)
    return true
end
if string.match(input, "^/db (%d+)$") then
    local jumlah = tonumber(string.match(input, "^/db (%d+)$"))
    if jumlah > 0 then
        runAbcdDropTask("DB", function()
            local ok, dropped = safeDropItem(7188, jumlah, true)
            if ok then
                notifyDropSummary({tostring(dropped) .. " BGL"})
            end
        end)
    end
    return true
end
if string.match(input, "^/cd (%d+)$") then
    local target = tonumber(string.match(input, "^/cd (%d+)$"))
    if abcdDropTaskBusy then
        ontext("`4[ DROP BUSY ] Another drop operation is still running.")
        return true
    end
    abcdDropTaskBusy = true
    runThread(function()
        local taskOK, taskErr = pcall(function()
        if not checkworld() or target <= 0 then return end

        -- /cd amount is expressed in WL value. First ensure there is enough
        -- total currency, then convert DL only when the remaining WL portion
        -- cannot be covered by the current WL stack.
        local function totalBalanceWL()
            return (tonumber(inv(7188)) or 0) * 10000
                + (tonumber(inv(1796)) or 0) * 100
                + (tonumber(inv(242)) or 0)
        end

        local available = totalBalanceWL()
        if available < target then
            ontext("`4CD cancelled: insufficient balance. Need " ..
                tostring(target) .. " WL, available " .. tostring(available) .. " WL.")
            log("`4[CD] Cancelled: insufficient total balance.")
            return
        end

        local function calculateDropAmounts()
            local bgl = tonumber(inv(7188)) or 0
            local dl = tonumber(inv(1796)) or 0
            local wl = tonumber(inv(242)) or 0

            local b_drop = math.floor(target / 10000)
            b_drop = math.min(b_drop, bgl)
            local remaining = target - (b_drop * 10000)

            local d_drop = math.floor(remaining / 100)
            d_drop = math.min(d_drop, dl)
            remaining = remaining - (d_drop * 100)

            local w_drop = remaining
            return b_drop, d_drop, w_drop, dl, wl
        end

        local b_drop, d_drop, w_drop, dl_before, wl_before = calculateDropAmounts()

        -- If WL remainder is not available but DL exists, equip DL to convert
        -- it into WL. Wait for the backpack update before recalculating; do not
        -- proceed using stale inventory values.
        if wl_before < w_drop and dl_before > d_drop then
            local neededWL = w_drop - wl_before
            local convertCount = math.ceil(neededWL / 100)
            for _ = 1, convertCount do
                if not checkworld() then return end
                local beforeDL = tonumber(inv(1796)) or 0
                local beforeWL = tonumber(inv(242)) or 0
                if beforeDL <= d_drop then break end
                if not wear(1796) then break end

                local converted = false
                for attempt = 1, 40 do
                    if not checkworld() then return end
                    local nowDL = tonumber(inv(1796)) or 0
                    local nowWL = tonumber(inv(242)) or 0
                    if nowDL < beforeDL and nowWL > beforeWL then
                        converted = true
                        break
                    end
                    Sleep(50)
                end
                if not converted then
                    ontext("`4CD paused: DL-to-WL conversion was not confirmed.")
                    log("`4[CD] DL-to-WL conversion not confirmed; drop aborted.")
                    return
                end
            end
            b_drop, d_drop, w_drop = calculateDropAmounts()
        end

        -- Final preflight against the live inventory after conversion.
        if (tonumber(inv(7188)) or 0) < b_drop
            or (tonumber(inv(1796)) or 0) < d_drop
            or (tonumber(inv(242)) or 0) < w_drop then
            ontext("`4CD cancelled: denomination balance is still insufficient.")
            log("`4[CD] Preflight failed after conversion.")
            return
        end

        -- Send BGL, DL and WL drop packet pairs back-to-back. For example,
        -- /cd 105 sends 1 DL and 5 WL without waiting between the two drops.
        local entries = {
            {id = 7188, amount = b_drop},
            {id = 1796, amount = d_drop},
            {id = 242, amount = w_drop}
        }
        local dropOK, confirmed = dropMultipleImmediate(entries)
        local gotB = confirmed[7188] or 0
        local gotD = confirmed[1796] or 0
        local gotW = confirmed[242] or 0

        if dropOK and gotB == b_drop and gotD == d_drop and gotW == w_drop then
            local parts = {}
            if gotB > 0 then table.insert(parts, tostring(gotB) .. " BGL") end
            if gotD > 0 then table.insert(parts, tostring(gotD) .. " DL") end
            if gotW > 0 then table.insert(parts, tostring(gotW) .. " WL") end
            notifyDropSummary(parts)
        else
            ontext("`4CD failed: drop was not confirmed. No success notification sent.")
            log("`4[CD] One or more denomination drops were not confirmed.")
        end
        end)
        abcdDropTaskBusy = false
        if not taskOK then
            log("`4[CD] Worker error: " .. tostring(taskErr))
            ontext("`4CD failed. Check the system log.")
        end
    end)
    return true
end
if cmd("/bal") then
showBalanceSystemLog()
return true
end
if cmd("/daw") then
    runAbcdDropTask("DAW", function()
        if not checkworld() then return end

        -- Snapshot and preflight all denominations before dropping anything.
        local wl = tonumber(inv(242)) or 0
        local dl = tonumber(inv(1796)) or 0
        local bgl = tonumber(inv(7188)) or 0
        local snapshot = {
            { id = 242, amount = wl, label = "WL" },
            { id = 1796, amount = dl, label = "DL" },
            { id = 7188, amount = bgl, label = "BGL" }
        }

        for _, item in ipairs(snapshot) do
            if item.amount > 0 and (tonumber(inv(item.id)) or 0) < item.amount then
                log("`4[ DAW ABORTED ] Inventory changed before drop. Nothing else was sent.")
                return
            end
        end

        local okW, gotW = true, 0
        local okD, gotD = true, 0
        local okB, gotB = true, 0

        -- Packets are sent immediately; only the post-send server confirmation
        -- is awaited before moving to the next denomination.
        if wl > 0 then okW, gotW = autodrop(242, wl, true, true) end
        if okW and dl > 0 then okD, gotD = autodrop(1796, dl, true, true) end
        if okW and okD and bgl > 0 then okB, gotB = autodrop(7188, bgl, true, true) end

        if okW and okD and okB and gotW == wl and gotD == dl and gotB == bgl then
            local result = "`2Dropped: `9" .. bgl .. " BGL  `9" .. dl .. " DL  `9" .. wl .. " WL"
            ontext(result); ontalk(result); log(result)
        else
            log("`4[ DAW PENDING ] WL " .. tostring(gotW) .. "/" .. tostring(wl)
                .. " | DL " .. tostring(gotD) .. "/" .. tostring(dl)
                .. " | BGL " .. tostring(gotB) .. "/" .. tostring(bgl))
        end
    end)
    return true
end
        if cmd("/gemsrepeat") or str:find("buttonClicked|gems_repeat") then
        gemsrepeat = not gemsrepeat
        saveGemToggleConfig()
        ontext("`2Gems Repeat : " .. (gemsrepeat and "`2ON" or "`4OFF"))
        runThread(function()
repeatgems()
end)
        return true
    end
    if auto_bgl_mode then
    toggleAutoConvert()
    end
if cmd("/res") then
growtopia.notify("`2Respawn Succesful.")
log("`2Respawn Succesful.")
SendPacket(2,"action|respawn")
return true
end
    if cmd("/reme") then
        Config.gameMode = "reme"
        log("Mode: REME")
        ontext("Mode: REME")
        return true
    end
    if cmd("/leme") then
        Config.gameMode = "leme"
        log("Mode: LEME")
        ontext("Mode: LEME")
        return true
    end
    if cmd("/lewa") then
        Config.gameMode = "lewa"
        log("Mode: lewa")
        ontext("Mode: LEWA")
        return true
    end
     if cmd("/zzz") then
SendPacket(2,"action|input\n|text|Collected `2+"..cg.." Gems")
log("`9Gems `7Lu `#"..cg.."`7 y")
cg = 0
return false
end
     if cmd("/tb") then
     log("Block has been Taked")
     takeblock()
     return true
     end
if string.match(input, "/tp (%d+) (%d+)") then
local x = string.match(input, "/tp (%d+)")
local y = string.match(input, "/tp "..x.." (%d+)")
FindPath(x, y)
ontalk("`2Succesfully teleport to Pos `0"..x.." "..y.."!")
log("`2Succesfully teleport to Pos `0"..x.." "..y.."!")
return true
end
if cmd("/setup") or str:find("buttonClicked|setupbtkk")then
btk()
kou()
log("`2Opening setup BTK")
return true
end
    if str:find([[
action|dialog_return
dialog_name|setupcoy
taxkuy|(%d+%.?%d*)]]) then
taxset = str:match("taxkuy|(%d+%.?%d*)")
ontalk("`4TAX SET TO: `9"..taxset.."")
log("`4TAX SET TO: `9"..taxset.."")
return true
  end
if str:find("/settax (%d+%.?%d*)") then
    taxset = tonumber(str:match("/settax (%d+%.?%d*)"))
    if taxset and taxset >= 0 and taxset <= 100 then
        ontext("`2Tax set to: `w" .. taxset .. "%")
    else
        ontext("`4[ TAX ERROR ] Tax must be between 0 and 100.")
    end
    return true
end
    if cmd("/acc") then
        auto_accept_mode = not auto_accept_mode
        ontext("`2AUTO-ACCEPT ACCESS: " .. (auto_accept_mode and "`2ON" or "`4OFF"))
        return true
    end
  if cmd("/gems") then
  punchgems = not punchgems
  ontext("`2PUNCH GEMS: " .. (punchgems and "`2ON" or "`4OFF"))
  log("`2PUNCH GEMS: " .. (punchgems and "`2ON" or "`4OFF"))
  return true
  end
if cmd("/pos1") then
player1x = math.floor(GetLocal().posX / 32)
player1y = math.floor(GetLocal().posY / 32)
ontext("[ POSITION SAVED ] Player 1")
greenbox(player1x, player1y)
return true
end
if cmd("/pos2") then
player2x = math.floor(GetLocal().posX / 32)
player2y = math.floor(GetLocal().posY / 32)
ontext("[ POSITION SAVED ] Player 2")
greenbox(player2x, player2y)
return true
end
if cmd("/pos3") then
player3x = math.floor(GetLocal().posX / 32)
player3y = math.floor(GetLocal().posY / 32)
ontext("[ POSITION SAVED ] Player 3")
greenbox(player3x, player3y)
return true
end
if cmd("/pos4") then
player4x = math.floor(GetLocal().posX / 32)
player4y = math.floor(GetLocal().posY / 32)
ontext("[ POSITION SAVED ] Player 4")
greenbox(player4x, player4y)
return true
end
if cmd("/remove1") then
player1x = nil
player1y = nil
ontext("[ POSITION REMOVED ] Player 1")
return true
end
if cmd("/remove2") then
player2x = nil
player2y = nil
ontext("[ POSITION REMOVED ] Player 2")
return true
end
if cmd("/remove3") then
player3x = nil
player3y = nil
ontext("[ POSITION REMOVED ] Player 3")
return true
end
if cmd("/remove4") then
player4x = nil
player4y = nil
ontext("[ POSITION REMOVED ] Player 4")
return true
end
if cmd("/removeweather") or cmd("/weather remove") or cmd("/weather reset") then
    removeVisualWeather()
    log("`2Visual weather dikembalikan ke default.")
    return true
end
if string.match(input, "^/weather (%d+)$") then
    local id = tonumber(string.match(input, "^/weather (%d+)$"))
    if id and id >= 1 and id <= 40 then
        savedWeather = id
        prefSetSafe("saved_weather", savedWeather)
        pref:save()
        applySavedVisualWeather()
        log("Weather changed to ID: " .. id)
    else
        log("`4Weather ID harus antara 1 sampai 40.")
    end
    return true
end
if cmd("/blink") then
    checklist.blinkMode = not checklist.blinkMode
    prefSetSafe("checklist_blinkMode", checklist.blinkMode)
    pref:save()
    applyChecklistBlink()
    ontext("`2BLINKING SKIN: " .. (blinking and "`2ON" or "`4OFF"))
    log("`2BLINKING SKIN: " .. (blinking and "`2ON" or "`4OFF"))
    return true
end
    if string.match(input, "/bet (%d+)") then
        Aount = tonumber(match)
        local total_picked = Aount * 2
        local tax_deduction = math.floor(stax / 100 * total_picked)
        saved_tax = tax_deduction
        local payout_after_tax = total_picked - tax_deduction
        ontext("`w[ BET1 ] : `9" .. Aount .. " WL\n`w[ BET2 ] : `9" .. Aount .. " WL\n`w[ TOTAL ] : `9" .. total_picked .. " WL\n`w [ PAYOUT ] : `9" .. payout_after_tax .. " WL\n`4 [ TAX ] : `9" .. tax_deduction .. " WL")
        log("`w[ BET1 ] : `9" .. Aount .. " WL\n`w[ BET2 ] : `9" .. Aount .. " WL\n`w[ TOTAL ] : `9" .. total_picked .. " WL\n`w [ PAYOUT ] : `9" .. payout_after_tax .. " WL\n`4 [ TAX ] : `9" .. tax_deduction .. " WL")
        return true
    end
if str:find("/calc ", 1, true) then
    local expression = str:match("/calc%s+(.+)")
    if expression then
        local result = calculate(expression)
        if result ~= nil then
            ontext(
                "`w" .. expression ..
                " `2= `w" .. tostring(result)
            )
            ontalk(
                "`w" .. expression ..
                " `2= `w" .. tostring(result)
            )
            log(
                "`2Calculator: `w" .. expression ..
                " `2= `w" .. tostring(result)
            )
        else
            ontext("`4[ CALCULATOR ERROR ] Invalid expression.")
        end
    else
        ontext("`4[ USAGE ] /calc 10+20+30")
    end
    return true
end
if cmd("/tp") then
take()
return true
end
if cmd("/dt") then
    runAbcdDropTask("DT", function() droptax() end)
    return true
end
-- Radar feature removed.
    if cmd("/w1") then
        runAbcdDropTask("w1", function() execute_payout(1) end)
        return true
    end
    if cmd("/w2") then
        runAbcdDropTask("w2", function() execute_payout(2) end)
        return true
    end
    if cmd("/w3") then
        runAbcdDropTask("w3", function() execute_payout(3) end)
        return true
    end
    if cmd("/w4") then
        runAbcdDropTask("w4", function() execute_payout(4) end)
        return true
    end
    if cmd("/gd") then
        runAbcdDropTask("gd", function() execute_payout(5) end)
        return true
    end
if string.match(input, "/drop (%d+) (%d+)") then
local id = string.match(input, "/drop (%d+)")
local amount = string.match(input, "/drop "..id.." (%d+)")
    if id and amount then
        posX, posY = getLocal().posX + 32, getLocal().posY
    sendPacketRaw(true, {
            type = 14,
            value = tonumber(id),
            netid = -1,
            secnetid = 1,
            padding4 = tonumber(amount),
            x = posX,
            y = posY
        })
end
        return true
    end
if string.match(input, "^/split%s+(%d+)$") then
    local pct = tonumber(string.match(input, "^/split%s+(%d+)$"))
    pct = math.max(0, math.min(100, pct))
    runAbcdDropTask("SPLIT", function()
        local wl = inv(242) or 0
        local dl = inv(1796) or 0
        local bgl = inv(7188) or 0
        local total_wl = wl + (dl * 100) + (bgl * 10000)
        local target = math.floor(total_wl * pct / 100)
        if target <= 0 then
            ontext("`4[ DROP ABORTED ] Nothing to drop.")
            return
        end
        local b_drop = math.min(math.floor(target / 10000), bgl)
        local rem = target - (b_drop * 10000)
        local d_drop = math.min(math.floor(rem / 100), dl)
        rem = rem - (d_drop * 100)
        local w_drop = math.min(rem, wl)
        local actual = (b_drop * 10000) + (d_drop * 100) + w_drop
        if actual <= 0 then
            ontext("`4[ DROP ABORTED ] No items are available to drop.")
            return
        end
        if b_drop > 0 then autodrop(7188, b_drop, true) end
        if d_drop > 0 then autodrop(1796, d_drop, true) end
        if w_drop > 0 then autodrop(242, w_drop, true) end
        ontext("`2[ DROP COMPLETE ] `9" .. b_drop .. " BGL  `9" .. d_drop .. " DL  `9" .. w_drop .. " WL")
    end)
    return true
end
return false
end
local telephoneListInjecting = false
local vendingOwnedInjecting = false
local vendingLastCostWL, vendingLastGetAmount, vendingLastItemId, vendingLastItemName, vendingLastStock = nil, nil, nil, nil, nil
local wrenchButtonInjecting = false
local kouDarkDialogProcessing = false

local KouDarkDialog = {
    enabled = true,
    bg = "10, 10, 10, 180",
    border = "180, 180, 180, 180"
}

local function kouReplaceDialogColor(payload, key, value)
    if type(payload) ~= "string" then return payload end
    local found = false
    local result = {}

    for line in (payload .. "\n"):gmatch("(.-)\n") do
        if line:match("^" .. key .. "|") then
            result[#result + 1] = key .. "|" .. value .. "|"
            found = true
        else
            result[#result + 1] = line
        end
    end

    if not found then
        table.insert(result, 1, key .. "|" .. value .. "|")
    end
    return table.concat(result, "\n")
end

local function kouApplyDarkDialog(payload)
    if type(payload) ~= "string" then return payload end
    payload = kouReplaceDialogColor(payload, "set_bg_color", KouDarkDialog.bg)
    payload = kouReplaceDialogColor(payload, "set_border_color", KouDarkDialog.border)
    return payload
end





function var(var)
    if type(var) ~= "table" then
        return false
    end
    var.v1 = tostring(var.v1 or "")

    if var.v1 == "OnConsoleMessage" and type(var.v2) == "string" then
        local nativeText = var.v2:lower()
        local isLockNotice = nativeText:find("world lock", 1, true)
            or nativeText:find("diamond lock", 1, true)
            or nativeText:find("blue gem lock", 1, true)
            or nativeText:find("world locks", 1, true)
            or nativeText:find("diamond locks", 1, true)
            or nativeText:find("blue gem locks", 1, true)
        local isCollectOrDrop = nativeText:find("collect", 1, true)
            or nativeText:find("pick up", 1, true)
            or nativeText:find("dropped", 1, true)
            or nativeText:find("drop", 1, true)
        if isLockNotice and isCollectOrDrop then
            return true
        end
    end

    if var.v1 == "OnDialogRequest" and type(var.v2) == "string" then
        local d = var.v2
        if d:find("drop", 1, true) and (
            d:find("242", 1, true)
            or d:find("1796", 1, true)
            or d:find("7188", 1, true)
            or d:find("4604", 1, true)
        ) then
            return true
        end
    end

    -- Replace the OnSpawn name field. Keep the spin number suffix visible.
    if var.v1 == "OnSpawn" and type(var.v2) == "string" then
        local spawnNetId = tonumber(var.v2:match("|netID|(%-?%d+)|") or var.v2:match("|netid|(%-?%d+)|"))
        var.v2 = var.v2:gsub("(|name|)(.-)(|)", function(prefix, playerName, suffix)
            local clean = getCleanName(playerName)
            if spawnNetId and clean ~= "" and clean ~= "[ HIDDEN ]"
                and clean ~= "[`#HIDDEN`w]" and clean ~= "[#HIDDENw]" then
                -- Keep the first real name by NetID; never overwrite it with a rendered label.
                abcdOriginalNamesByNetId[spawnNetId] = abcdOriginalNamesByNetId[spawnNetId] or clean
            elseif spawnNetId and abcdOriginalNamesByNetId[spawnNetId] then
                clean = abcdOriginalNamesByNetId[spawnNetId]
            end
            local key = clean:gsub("`.", ""):lower():match("^%s*(.-)%s*$") or clean:lower()
            if abcdHideAllNames or abcdHiddenNames[key] then
                local spin = spinNumbersByName and spinNumbersByName[key]
                local numberText = ""
                if spin and spin.number then
                    numberText = " `#[ " .. tostring(spin.color or "`b") .. tostring(spin.number) .. "`# ]"
                end
                return prefix .. "[`#HIDDEN`w]" .. numberText .. suffix
            end
            return prefix .. playerName .. suffix
        end, 1)
    end

    -- Do not globally discard incoming variants during connection/loading.
    -- World-dependent actions below must check checkworld() at the point of use.
        if auto_accept_hide_ticks > 0
            and var.v1:find("OnDialogRequest", 1, true)
            and type(var.v2) == "string" then
            if var.v2:find("acceptlock", 1, true)
                or var.v2:find("acceptaccess", 1, true) then
                return true
            end
        end
    if checkworld() and auto_accept_mode and var.v1:find("OnConsoleMessage") and var.v2:find("wants to add you to a") then
        local my_netid = tonumber(GetLocal().netid) or tonumber(GetLocal().netID) or 0
        SendPacket(2, "action|wrench\n|netid|" .. my_netid)
        SendPacket(2, "action|dialog_return\ndialog_name|popup\nnetID|" .. my_netid .. "|\nbuttonClicked|acceptlock")
        SendPacket(2, "action|dialog_return\ndialog_name|acceptaccess")
        auto_accept_hide_ticks = 10
        ontext("`2[ ACCESS GRANTED ]")
    end



    -- Vending owned-count injection. Re-send the modified dialog once under a
    -- guard because some Growlauncher builds expose OnVariant payloads read-only.
    if var.v1 == "OnDialogRequest"
        and type(var.v2) == "string"
        and not vendingOwnedInjecting then
    local originalDialog = var.v2
    local lowerDialog = originalDialog:lower()
    -- Avoid duplicate rows if another dialog modifier replays an already edited dialog.
    local alreadyInjected = lowerDialog:find("owned in backpack:", 1, true) ~= nil
        or lowerDialog:find("world locks owned:", 1, true) ~= nil
    local lines = {}
    for line in (originalDialog .. "\n"):gmatch("(.-)\n") do
    lines[#lines + 1] = line
    end
    local function clean(s)
    return (tostring(s or ""):gsub("`.", ""))
    end
    local function parseRow(line)
    local fields = {}
    for field in (line .. "|"):gmatch("(.-)|") do
    fields[#fields + 1] = field
    end
    local label = clean(fields[3] or "")
    local id = tonumber(line:match("|left|%s*(%d+)%s*|"))
    or tonumber(fields[5])
    or tonumber(line:match("|(%d+)|%s*$"))
    local amountText = label:match("([%d,%.]+)%s*[xX]")
    or label:match("^%s*([%d,%.]+)%s+")
    local function toAmount(value)
    if not value then return nil end
    value = value:gsub(",", "")
    return tonumber(value)
    end
    local amount = toAmount(amountText)
    if not amount then
    local fallback = clean(line):match("([%d,%.]+)%s*[xX]")
    amount = toAmount(fallback)
    end
    return amount, id, label
    end
    local section = nil
    local costWL, getAmount, getItemId, getItemName, machineStock
    for _, line in ipairs(lines) do
    local plain = clean(line):lower()
    if plain:find("you will cost", 1, true)
    or plain:find("for a cost of", 1, true) then
    section = "cost"
    elseif plain:find("you will get", 1, true) then
    section = "get"
    elseif plain:find("how many would you like to buy", 1, true)
    or plain:find("how many would you like to sell", 1, true) then
    section = "quantity"
    elseif plain:find("machine contains a total of", 1, true) then
    machineStock = tonumber(plain:match("total of%s+(%d+)"))
    elseif (line:find("add_label_with_icon|", 1, true)
    or line:find("add_button_with_icon|", 1, true)) and section then
    local amount, id, label = parseRow(line)
    if section == "cost" and id == 242 and amount then
    costWL = amount
    elseif section == "get" and id and id ~= 242 and amount then
    getAmount, getItemId = amount, id
    getItemName = label:gsub("^%s*[%d,%.]+%s*[xX]%s*", "")
    end
    end
    end
    if costWL and getAmount and getItemId then
    vendingLastCostWL = costWL
    vendingLastGetAmount = getAmount
    vendingLastItemId = getItemId
    vendingLastItemName = getItemName
    vendingLastStock = machineStock
    end
    local isQuantityDialog = lowerDialog:find("how many would you like to buy", 1, true) ~= nil
    local isOfferDialog = lowerDialog:find("you will cost", 1, true) ~= nil
    and lowerDialog:find("you will get", 1, true) ~= nil
    if (isQuantityDialog or isOfferDialog) and not alreadyInjected then
    local itemId = getItemId or vendingLastItemId
    local itemName = getItemName or vendingLastItemName or "Item"
    local priceWL = costWL or vendingLastCostWL
    local perBuy = getAmount or vendingLastGetAmount
    local function readInventoryAmount(targetId)
    targetId = tonumber(targetId)
    if not targetId then return 0 end
    if type(GetInventory) == "function" then
    local ok, inventory = pcall(GetInventory)
    if ok and type(inventory) == "table" then
    for _, entry in pairs(inventory) do
    local entryId = tonumber(entry.id or entry.itemid or entry.item_id or entry.itemID)
    if entryId == targetId then
    return math.max(0, tonumber(entry.amount or entry.count or entry.quantity or entry.item_count) or 0)
    end
    end
    end
    end
    if type(inv) == "function" then
    local ok, value = pcall(inv, targetId)
    if ok then return math.max(0, tonumber(value) or 0) end
    end
    return 0
    end
    local owned = readInventoryAmount(itemId)
    local plainDialog = clean(originalDialog):lower():gsub(",", "")
    local wlOwned = tonumber(plainDialog:match("you%s+have%s+(%d+)%s+world%s+locks?"))
    if not wlOwned then
    for balance in plainDialog:gmatch("you%s+have%s+([%d]+)%s+world%s+locks?") do
    wlOwned = tonumber(balance)
    break
    end
    end
    if not wlOwned then
    wlOwned = readInventoryAmount(242)
    end
    wlOwned = math.max(0, tonumber(wlOwned) or 0)
    local totalCanBuy = nil
    if priceWL and priceWL > 0 and perBuy and perBuy > 0 then
    local grossItems = (wlOwned / priceWL) * perBuy
    local afterBackpack = math.max(0, grossItems - owned)
    totalCanBuy = math.floor(afterBackpack + 1e-9)
    local stock = machineStock or vendingLastStock
    if stock and stock >= 0 then
    totalCanBuy = math.min(totalCanBuy, math.max(0, stock))
    end
    end
    local additions = {}
    additions[#additions + 1] = "add_textbox|`wWorld Locks Owned: `2" .. wlOwned .. "|left|"
    if itemId then
    additions[#additions + 1] = "add_textbox|`wOwned in Backpack: `2" .. owned .. " `w" .. itemName .. "|left|"
    end
    if priceWL and perBuy then
    additions[#additions + 1] = "add_textbox|`wPrice (Items/WL): `2" .. perBuy .. "/" .. priceWL .. " (`w" .. perBuy .. " items per " .. priceWL .. " WL)|left|"
    end
    if totalCanBuy ~= nil then
    additions[#additions + 1] = "add_textbox|`wTotal Items Can Buy: `2" .. totalCanBuy .. "|left|"
    else
    additions[#additions + 1] = "add_textbox|`wTotal Items Can Buy: `4Price data not detected|left|"
    end
    if isQuantityDialog then
    local insertAt = #lines
    for i, line in ipairs(lines) do
    if clean(line):lower():find("how many would you like to buy", 1, true) then
    insertAt = i
    break
    end
    end
    for i = #additions, 1, -1 do table.insert(lines, insertAt, additions[i]) end
    elseif isOfferDialog then
    local insertAt = #lines + 1
    for i, line in ipairs(lines) do
    if line:find("end_dialog|", 1, true) then insertAt = i; break end
    end
    for i = #additions, 1, -1 do table.insert(lines, insertAt, additions[i]) end
    end
    local updated = table.concat(lines, "\n")
    updated = kouApplyDarkDialog(updated)
    if updated ~= originalDialog and type(SendVariant) == "function" then
    vendingOwnedInjecting = true
    local okSend, sendErr = pcall(function()
    SendVariant({v1 = "OnDialogRequest", v2 = updated})
    end)
    vendingOwnedInjecting = false
    if okSend then return true end
    log("`4[KOU VENDING] Inject error: " .. tostring(sendErr))
    end
    end
    end

    if var.v1 == "OnSpawn" then
        startSpinRestore()
        if type(runThread) == "function" and type(Sleep) == "function" then
            runThread(function()
                for attempt = 1, 8 do
                    Sleep(350)
                    if checkworld() and refreshHiddenNameTags then
                        pcall(refreshHiddenNameTags)
                    end
                end
            end)
        end
        applySavedVisualWeather()
    end
    if var.v1 == "OnConsoleMessage" then
        local consoleText = tostring(var.v2 or ""):lower()

        -- Show the balance during the login/loading sequence. "Logging on" is
        -- later than server discovery, so inventory values are more likely ready.
        if consoleText:find("logging on", 1, true)
            or consoleText:find("logged on", 1, true) then
            pcall(showBalanceSystemLog)
        end

        if consoleText:find("entering", 1, true)
            or consoleText:find("joined", 1, true)
            or consoleText:find("entered", 1, true) then
            startSpinRestore()
            if type(runThread) == "function" and type(Sleep) == "function" then
                runThread(function()
                    for attempt = 1, 8 do
                        Sleep(350)
                        if checkworld() and refreshHiddenNameTags then
                            pcall(refreshHiddenNameTags)
                        end
                    end
                end)
            end
            applySavedVisualWeather()
        end
    end
if var.v1 == "OnDialogRequest" and type(var.v2) == "string"
    and var.v2:find("end_dialog|phonecall", 1, true)
    and not (Config and Config.autoConvert)
    and not telephoneListInjecting then
    local dialog = var.v2
    if not dialog:find("Telephone Number List", 1, true) then
        local telephoneList = [[
set_bg_color|10, 10, 10, 180|
set_border_color|180, 180, 180, 180|
add_spacer|small|
add_smalltext|`9Telephone Number List:|
add_smalltext|`w77777 `9- `wNobody  `w00000 `9- `wOperator|
add_smalltext|`w41100 - 41199  `9- `wWarehouse / Mystery Voice|
add_smalltext|`w12345 `9- `wCrazy Jim  `w53785 `9- `wSales-Man|
add_smalltext|`w90210 `9- `wBeverly Hills  `w02893 `9- `wGrowTech Pharma|
add_smalltext|`w30912 `9- `wGrowtopizza `w52368 `9- `wRemove Ghost|
]]
        local updatedDialog = dialog:gsub(
            "end_dialog|phonecall",
            telephoneList .. "end_dialog|phonecall",
            1
        )
        if updatedDialog ~= dialog and type(SendVariant) == "function" then
            telephoneListInjecting = true
            local okSend, sendErr = pcall(function()
                SendVariant({v1 = "OnDialogRequest", v2 = updatedDialog})
            end)
            telephoneListInjecting = false
            if okSend then
                return true
            end
            log("`4[Telephone] Inject error: " .. tostring(sendErr))
        end
    end
end
-- Add a new button after World Lock Bank without removing original dialog content.
if var.v1 == "OnDialogRequest"
    and type(var.v2) == "string"
    and var.v2:find("open_worldlock_storage", 1, true)
    and not var.v2:find("button_kou_project", 1, true)
    and not wrenchButtonInjecting then

    local originalDialog = var.v2

    local colorbg = "set_bg_color|10, 10, 10, 180|\n"
    local bordercolor = "set_border_color|180, 180, 180, 180|\n"

    local newButton =
        "add_custom_button|button_kou_project|image:/storage/emulated/0/Android/media/launcher.powerkuy.growlauncher/ScriptLua/buttonmenu.rttex;image_size:512,512;width:0.19;|\n"

    local marker = "add_custom_button|open_worldlock_storage"
    local markerStart = originalDialog:find(marker, 1, true)

    if markerStart then
        local lineEnd = originalDialog:find("\n", markerStart, true)

        if lineEnd then
            local insertAt = lineEnd + 1

            local updatedDialog =
                originalDialog:sub(1, insertAt - 1)
                .. newButton
                .. originalDialog:sub(insertAt)

            -- Sisipkan warna tanpa menghapus isi dialog asli
            updatedDialog = updatedDialog:gsub(
                "(set_default_color[^\n]*\n)",
                "%1" .. colorbg .. bordercolor,
                1
            )

            if type(SendVariant) == "function" then
                wrenchButtonInjecting = true

                local ok, err = pcall(function()
                    SendVariant({
                        v1 = "OnDialogRequest",
                        v2 = updatedDialog
                    })
                end)

                wrenchButtonInjecting = false

                if ok then
                    return true
                end

                log("`4[WrenchMenu] Injection error: " .. tostring(err))
            end
        else
            log("`4[WrenchMenu] World Lock Bank line ending not found.")
        end
    end
end

   if var.v1 == "OnConsoleMessage" and tostring(var.v2 or ""):find("list of valid", 1, true) then
log("`4Gada Command Begitu Njing")
return true
end
   if var.v1 == "OnConsoleMessage" and tostring(var.v2 or ""):find("World Locked", 1, true) then
showBalanceSystemLog()
return true
end
   if var.v1 == "OnConsoleMessage" and tostring(var.v2 or ""):find("powerhelp", 1, true) then
log("`4/proxy For menu")
return true
end
   if var.v1 == "OnConsoleMessage" and tostring(var.v2 or ""):find("World Locked", 1, true) then
showBalanceSystemLog()
return true
end
   if var.v1 == "OnConsoleMessage" and tostring(var.v2 or ""):find("Where would", 1, true) then
showBalanceSystemLog()
return true
end
if var.v1 == "OnTalkBubble" and var.v3 and checkworld() then
    local msg = tostring(var.v3)
    if msg:find("spun the wheel and got", 1, true) then
        uidplayer = tonumber(var.v2)
        spintext = msg
        local clean = msg:gsub("`.", "")
        local num = tonumber(clean:match("got.-(%d+)"))
        local isFakeSpin = msg:find("OID:", 1, true) ~= nil
            or (msg:find("<", 1, true) ~= nil and msg:find(">", 1, true) ~= nil)
        if isFakeSpin then
            local fakeChat = msg:match("player_chat=(.+)") or msg
            var.v3 = "`7[`4FAKE``] " .. fakeChat
        elseif num then
            spinNumberColor = msg:match("got.-(`.)%d+") or "`b"
            -- Resolve the player's real name from the NetID cache first.
            -- GetPlayerList/GetLocal may already contain the rendered [HIDDEN] name.
            local playerName = abcdOriginalNamesByNetId[tonumber(uidplayer)]
                or spinNameOriginals[uidplayer]
                or getPlayerName(uidplayer)
            if playerName and playerName ~= "" then
                playerName = getCleanName(playerName)
                if playerName ~= "[ HIDDEN ]"
                    and playerName ~= "[`#HIDDEN`w]"
                    and playerName ~= "[#HIDDENw]" then
                    spinNameOriginals[uidplayer] = playerName
                    abcdOriginalNamesByNetId[tonumber(uidplayer)] = playerName
                    local spinKey = normalizeSpinName(playerName)
                    -- Always replace the cached value with the newest wheel result,
                    -- even while the visible nametag is hidden.
                    spinNumbersByName[spinKey] = {
                        baseName = playerName,
                        number = tostring(num),
                        color = spinNumberColor
                    }
                    local nameWithSpin = buildPlayerDisplayName(
                        playerName, tostring(num), spinNumberColor, uidplayer
                    )
                    sendSpinNameOnce(nameWithSpin, uidplayer)
                end
            end
            if Config.gameMode == "number_only" or Config.gameMode == "number" then
                var.v3 = "`w[ `2REAL`w ] " .. spinNumberColor .. tostring(num)
            else
                var.v3 = "`7[ `2REAL`` ] " .. msg
            end
        end
        return true
    end
end
if var.v1 == "OnConsoleMessage" and var.v2 then
    local console_msg = tostring(var.v2)
    local isFakeSpin = console_msg:find("OID:", 1, true) ~= nil
        or (console_msg:find("<", 1, true) ~= nil and console_msg:find(">", 1, true) ~= nil)
    if console_msg:find("spun the wheel and got", 1, true) then
        local text_to_check = spintext or console_msg
        local clean_text = text_to_check:gsub("`.", "")
        local num = tonumber(clean_text:match("got.-(%d+)"))
        local number_color = spinNumberColor or text_to_check:match("got.-(`.)%d+") or "`w"
        local spin_log_name = text_to_check:match("^(.-)%s+spun the wheel and got")
            or clean_text:match("^(.-)%s+spun the wheel and got")
            or "Unknown Player"
        local spin_log_result = number_color .. tostring(num or "")
        if not num then
            spintext = nil
            spinNumberColor = nil
            uidplayer = nil
            return false
        end
        local localPlayer = (type(GetLocal) == "function" and GetLocal()) or nil
        local target_uid = uidplayer
            or (type(localPlayer) == "table" and tonumber(localPlayer.netid))
            or (type(localPlayer) == "table" and tonumber(localPlayer.netID))
            or -1
        local timestamp = os.date("%H:%M:%S")
        if Config.gameMode == "number_only" then
            if isFakeSpin then
                if target_uid ~= -1 then
                    SendVariant({
                        v1 = "OnTalkBubble",
                        v2 = target_uid,
                        v3 = "`w[ `4FAKE`w ] " .. number_color .. tostring(num),
                        v4 = 0,
                        v5 = 0
                    })
                end
                SendVariant({
                    v1 = "OnConsoleMessage",
                    v2 = "`w[ `4FAKE`w ] " .. number_color .. tostring(num)
                })
            else
                if target_uid ~= -1 then
                    SendVariant({
                        v1 = "OnTalkBubble",
                        v2 = target_uid,
                        v3 = "`w[ `^REAL`w ] " .. number_color .. tostring(num),
                        v4 = 0,
                        v5 = 0
                    })
                end
                SendVariant({
                    v1 = "OnConsoleMessage",
                    v2 = "`w[ `^REAL`w ] " .. number_color .. tostring(num)
                })
            end
            add_log(
                spin_logs,
                "`w[ `4" .. timestamp .. " `w] " .. spin_log_name
                    .. " `wspun the wheel and got `w" .. spin_log_result
            )
            spintext = nil
            spinNumberColor = nil
            uidplayer = nil
            return true
        end
                if Config.gameMode == "number" then
            if isFakeSpin then
                if target_uid ~= -1 then
                    SendVariant({
                        v1 = "OnTalkBubble",
                        v2 = target_uid,
                        v3 = "`w[ `4FAKE`w ] `w" .. (spintext or console_msg),
                        v4 = 0,
                        v5 = 0
                    })
                end
                SendVariant({
                    v1 = "OnConsoleMessage",
                    v2 = "`w[ `4FAKE`w ] `w" .. console_msg
                })
            else
                if target_uid ~= -1 then
                    SendVariant({
                        v1 = "OnTalkBubble",
                        v2 = target_uid,
                        v3 = "`w[ `^REAL`w ] `w" .. (spintext or console_msg),
                        v4 = 0,
                        v5 = 0
                    })
                end
                SendVariant({
                    v1 = "OnConsoleMessage",
                    v2 = "`w[ `^REAL`w ] `w" .. console_msg
                })
            end
            add_log(
                spin_logs,
                "`w[ `4" .. timestamp .. " `w] " .. spin_log_name
                    .. " `wspun the wheel and got `w" .. spin_log_result
            )
            spintext = nil
            uidplayer = nil
            return true
        end
        local logic = ""
        local point
        if Config.gameMode == "reme" then
            point = (math.floor(num / 10) + (num % 10)) % 10
            if point == 0 then
                logic = " `w[ `^REME : `b" .. point .. " `2X3!`w ]"
            elseif point == 1 then
                logic = " `w[ `^REME : `b" .. point .. " `4AUTO LOSE`w ]"
            else
                logic = " `w[ `^REME : `b" .. point .. "`w ]"
            end
        elseif Config.gameMode == "leme" then
            point = (math.floor(num / 10) + (num % 10)) % 10
            if point == 1 then
                logic = " `w[ `^LEME : `b" .. point .. " `2X3!`w ]"
            elseif point == 0 then
                logic = " `w[ `^LEME : `b" .. point .. " `2X4!`w ]"
            elseif point == 9 then
                logic = " `w[ `^LEME : `b" .. point .. " `4AUTO LOSE`w ]"
            else
                logic = " `w[ `^LEME : `b" .. point .. "`w ]"
            end
        elseif Config.gameMode == "lewa" then
            point = num % 10
            if num == 0 then
                point = 1
            end
            if point == 0 then
                logic = " `w[ `^LEWA : `b" .. point .. " `2X7!`w ]"
            elseif point == 9 then
                logic = " `w[ `^LEWA : `b" .. point .. " `2X3!`w ]"
            elseif point == 1 or point == 2 or point == 3 then
                logic = " `w[ `^LEWA : `b" .. point .. " `4AUTO LOSE`w ]"
            else
                logic = " `w[ `^LEWA : `b" .. point .. "`w ]"
            end
        end
        if isFakeSpin then
            if target_uid ~= -1 then
                SendVariant({
                    v1 = "OnTalkBubble",
                    v2 = target_uid,
                    v3 = "`w[ `4FAKE`w ] `w" .. (spintext or console_msg) .. logic,
                    v4 = 0,
                    v5 = 0
                })
            end
            SendVariant({
                v1 = "OnConsoleMessage",
                v2 = "`w[ `4FAKE`w ] `w" .. console_msg .. logic
            })
        else
            if target_uid ~= -1 then
                SendVariant({
                    v1 = "OnTalkBubble",
                    v2 = target_uid,
                    v3 = "`w[ `^REAL`w ] `w" .. (spintext or console_msg) .. logic,
                    v4 = 0,
                    v5 = 0
                })
            end
            SendVariant({
                v1 = "OnConsoleMessage",
                v2 = "`w[ `^REAL`w ] `w" .. console_msg .. logic
            })
        end
        add_log(
            spin_logs,
            "`w[ `4" .. timestamp .. " `w] " .. spin_log_name
                .. " `wspun the wheel and got `w" .. spin_log_result .. logic
        )
        spintext = nil
        uidplayer = nil
        return true
    end
    LogToConsole("" .. systemlog .. " " .. console_msg)
    return true
end
if autocrime then
    local crimeItemNames = {
        [2292] = "Superpower - Heat Vision",
        [2294] = "Superpower - Incinerate",
        [2296] = "Superpower - Flame On!",
        [2298] = "Superpower - Liquify",
        [2300] = "Superpower - Overheat",
        [2308] = "Superpower - Ice Shards",
        [2310] = "Superpower - Frost Breath",
        [2312] = "Superpower - Ice Barrier",
        [2314] = "Superpower - Puddle",
        [2316] = "Superpower - Frozen Mirror",
        [2320] = "Superpower - Super Strength",
        [2322] = "Superpower - Super Speed",
        [2324] = "Superpower - Enrage",
        [2326] = "Superpower - Crush",
        [2328] = "Superpower - Regeneration",
        [2332] = "Superpower - Shocking Fist",
        [2334] = "Superpower - Thunderstorm",
        [2336] = "Superpower - Overcharge",
        [2338] = "Superpower - Megawatt Pulse"
    }
    local function logCrimeItem(itemID)
        local itemName = crimeItemNames[tonumber(itemID)] or "Unknown Item"
        ontext("`2[Crime] `wUsing: `9" .. itemName)
    end
    if var.v1 == "OnDialogRequest" and type(var.v2) == "string" then
        local dialog = var.v2
        local isCrimeDialog =
            dialog:find("|Battle!|", 1, true)
            or dialog:find("Fighting Crime", 1, true)
            or dialog:find("crime_edit", 1, true)
        if not isCrimeDialog then
            return false
        end
        if dialog:find("Devil Ham``%'s `2Crush`` card `4melted") then
            liq = "yes"
        end
        if dialog:find("Ms%. Terry") and dialog:find("Ban Hammer") then
            ban = "yes"
        end
        if dialog:find("|Battle%!|") then
            x = dialog:match("tilex|(%d+)")
            y = dialog:match("tiley|(%d+)")
            log("`0 Crime :" .. (dialog:match("add_textbox|(.*)`` is") or "Unknown"))
            if dialog:find("Crime in Progress", 1, true) then
                c1 = 2298
                c2 = 2308
                c3 = 2320
                c4 = 2324
                c5 = 2332
            end
            if dialog:find("Jimmy Snow", 1, true) then
                use1, use2, use3 = c5, c4, c3
            elseif dialog:find("Big Bertha", 1, true) then
                use1, use2, use3 = c1, c4, c3
            elseif dialog:find("Shockinator", 1, true) then
                use1, use2, use3 = c4, c3, c1
            elseif dialog:find("The Firebug", 1, true) then
                use1, use2, use3 = c2, c1, c5
            elseif dialog:find("Generic Thug", 1, true)
                or dialog:find("Kat 5", 1, true) then
                use1, use2, use3 = c4, c3, c2
            elseif dialog:find("Professor Pummel", 1, true) then
                c1, c2, c3, c4, c5 = 2296, 2298, 2300, 2320, 2324
                use1, use2, use3 = c3, c2, c1
            elseif dialog:find("Z%. Everett Koop") then
                c1, c2, c3, c4, c5 = 2296, 2298, 2300, 2320, 2324
                use1, use2, use3 = c3, c1, c2
            elseif dialog:find("Dr%. Destructo") then
                c1, c2, c3, c4, c5 = 2298, 2308, 2310, 2314, 2316
                step = "0"
                use1, use2, use3 = c1, c3, c5
            elseif dialog:find("Dragon Hand", 1, true)
                or dialog:find("Almighty Seth", 1, true) then
                c1, c2, c3, c4, c5 = 2308, 2312, 2314, 2326, 2328
                use1, use2, use3 = c5, c4, 6969
            elseif dialog:find("Devil Ham", 1, true) then
                c1, c2, c3, c4, c5 = 2298, 2332, 2334, 2336, 2338
                use1, use2, use3, use4, use5 = c1, c4, c5, c3, c2
                liq = "no"
                step = "1"
            elseif dialog:find("Ms%. Terry") then
                c1, c2, c3, c4, c5 = 2294, 2316, 2322, 2328, 2338
                use1, use2, use3, use4, use5 = c1, c2, c3, c4, c5
                ban = "no"
            end
            if x and y and c1 and c2 and c3 and c4 and c5 then
                SendPacket(
                    2,
                    "action|dialog_return\n" ..
                    "dialog_name|crime_edit\n" ..
                    "tilex|" .. x .. "|\n" ..
                    "tiley|" .. y .. "|\n" ..
                    "state|0||\n" ..
                    "buttonClicked|button_ok\n\n" ..
                    "c" .. c1 .. "|1\n" ..
                    "c" .. c2 .. "|1\n" ..
                    "c" .. c3 .. "|1\n" ..
                    "c" .. c4 .. "|1\n" ..
                    "c" .. c5 .. "|1\n"
                )
            end
        elseif dialog:find("Fighting Crime", 1, true)
            and dialog:find("Devil Ham", 1, true) then
            if liq == "no" then
                if use1 and dialog:find("c" .. use1, 1, true) then
                    use = use1
                else
                    use = "passturn"
                end
            elseif use2 and dialog:find("c" .. use2, 1, true) and step == "0" then
                step = "1"
                use = use2
            elseif use3 and dialog:find("c" .. use3, 1, true) then
                use = use3
            elseif use4 and dialog:find("c" .. use4, 1, true) then
                use = use4
            elseif use5 and dialog:find("c" .. use5, 1, true) then
                use = use5
            else
                use = "passturn"
            end
            if tonumber(use) then
                logCrimeItem(use)
            end
            if x and y then
                SendPacket(
                    2,
                    "action|dialog_return\n" ..
                    "dialog_name|crime_edit\n" ..
                    "tilex|" .. x .. "|\n" ..
                    "tiley|" .. y .. "|\n" ..
                    "state|1||\n" ..
                    "buttonClicked|c" .. use
                )
            end
        elseif dialog:find("Fighting Crime", 1, true)
            and dialog:find("Ms%. Terry") then
            if dialog:find("is going to play `%d") then
                local enemyMove = dialog:match("is going to play `(%d)")
                if enemyMove == "2" then
                    use = use1
                elseif enemyMove == "4" then
                    use = use2
                elseif enemyMove == "9" then
                    use = use4
                elseif enemyMove == "1" then
                    use = use5
                end
            elseif use3 and dialog:find("c" .. use3, 1, true) then
                use = use3
            elseif use5 and dialog:find("c" .. use5, 1, true) and ban == "yes" then
                use = use5
            elseif use1 and dialog:find("c" .. use1, 1, true) then
                use = use1
            elseif use4 and dialog:find("c" .. use4, 1, true) then
                use = use4
            elseif use5 and dialog:find("c" .. use5, 1, true) then
                use = use5
            elseif use2 and dialog:find("c" .. use2, 1, true) then
                use = use2
            else
                use = "passturn"
            end
            use = use or "passturn"
            if tonumber(use) then
                logCrimeItem(use)
            end
            if x and y then
                SendPacket(
                    2,
                    "action|dialog_return\n" ..
                    "dialog_name|crime_edit\n" ..
                    "tilex|" .. x .. "|\n" ..
                    "tiley|" .. y .. "|\n" ..
                    "state|1||\n" ..
                    "buttonClicked|c" .. use
                )
            end
        elseif dialog:find("Fighting Crime", 1, true)
            and dialog:find("Dr%. Destructo") then
            if use1 and dialog:find("c" .. use1, 1, true) and step == "0" then
                use = use1
                step = "1"
            elseif use2 and dialog:find("c" .. use2, 1, true) then
                use = use2
            elseif use3 and dialog:find("c" .. use3, 1, true) then
                use = use3
            else
                use = "passturn"
            end
            if tonumber(use) then
                logCrimeItem(use)
            end
            if x and y then
                SendPacket(
                    2,
                    "action|dialog_return\n" ..
                    "dialog_name|crime_edit\n" ..
                    "tilex|" .. x .. "|\n" ..
                    "tiley|" .. y .. "|\n" ..
                    "state|1||\n" ..
                    "buttonClicked|c" .. use
                )
            end
        elseif dialog:find("Fighting Crime", 1, true) then
            if use1 and dialog:find("c" .. use1, 1, true) then
                use = use1
            elseif use2 and dialog:find("c" .. use2, 1, true) then
                use = use2
            elseif use3 and dialog:find("c" .. use3, 1, true) then
                use = use3
            else
                use = "passturn"
            end
            if tonumber(use) then
                logCrimeItem(use)
            end
            if x and y then
                SendPacket(
                    2,
                    "action|dialog_return\n" ..
                    "dialog_name|crime_edit\n" ..
                    "tilex|" .. x .. "|\n" ..
                    "tiley|" .. y .. "|\n" ..
                    "state|1||\n" ..
                    "buttonClicked|c" .. use
                )
            end
        end
        return true
    end
end
        if var.v1 == "OnTalkBubble" and var.v3 then
        if tostring(var.v3):find("You need to be", 1, true) then
            return true
        end
    end
    -- Apply global dark theme LAST, after Vending/Telephone and other dialog edits.
    -- This ordering prevents the theme hook from swallowing custom dialog text.
    if KouDarkDialog.enabled
        and not kouDarkDialogProcessing
        and var.v1 == "OnDialogRequest"
        and type(var.v2) == "string" then

        local originalDialog = var.v2
        local modifiedDialog = kouApplyDarkDialog(originalDialog)

        if modifiedDialog ~= originalDialog and type(SendVariant) == "function" then
            kouDarkDialogProcessing = true
            local ok, err = pcall(function()
                SendVariant({v1 = "OnDialogRequest", v2 = modifiedDialog})
            end)
            kouDarkDialogProcessing = false

            if ok then
                return true
            end
            log("`4[KOU DARK] Error: " .. tostring(err))
        end
    end

    return false
end
-- Centralized lock collection notifications. The object UID cache prevents
-- duplicate Logs/OnTalk/OnText when Punch Collect and packet-11 share a path.
lockCollectNoticeCache = lockCollectNoticeCache or {}
lockCollectPending = lockCollectPending or {}

local function getLockInventoryCount(itemID)
    if type(inv) == "function" then
        local ok, count = pcall(inv, tonumber(itemID))
        if ok then return tonumber(count) or 0 end
    end
    if type(growtopia) == "table" and type(growtopia.checkInventory) == "function" then
        local ok, count = pcall(growtopia.checkInventory, tonumber(itemID))
        if ok then return tonumber(count) or 0 end
    end
    return nil
end

function notifyCollectedLock(itemID, amount, objectUID)
    itemID = tonumber(itemID)
    amount = math.max(1, tonumber(amount) or 1)
    local lockNames = {
        [242] = {name = "World Locks", color = "`9"},
        [1796] = {name = "Diamond Locks", color = "`1"},
        [7188] = {name = "Blue Gem Locks", color = "`e"}
    }
    local info = lockNames[itemID]
    if not info then return false end

    local message = "`2Collected " .. info.color .. "+" .. tostring(amount)
        .. " " .. info.name
    if type(log) == "function" then pcall(log, message)
    elseif type(LogToConsole) == "function" then pcall(LogToConsole, message) end
    if type(ontext) == "function" then pcall(ontext, message) end
    if type(ontalk) == "function" then pcall(ontalk, message) end
    return true
end

-- A collect request is only a request, not proof of collection.
-- Confirm by observing the lock count actually increase in the backpack.
function confirmLockCollected(itemID, expectedAmount, objectUID)
    itemID = tonumber(itemID)
    if itemID ~= 242 and itemID ~= 1796 and itemID ~= 7188 then return false end

    local before = getLockInventoryCount(itemID)
    if before == nil then return false end

    -- One pending inventory watcher per lock type. If several objects are
    -- collected together, the observed inventory delta is aggregated once.
    local key = tostring(itemID)
    if lockCollectPending[key] then return false end
    lockCollectPending[key] = true

    if type(runThread) ~= "function" or type(Sleep) ~= "function" then
        lockCollectPending[key] = nil
        return false
    end

    runThread(function()
        local confirmedAmount = 0
        for attempt = 1, 15 do
            Sleep(100)
            if not checkworld() then break end
            local current = getLockInventoryCount(itemID)
            if current and current > before then
                confirmedAmount = current - before
                break
            end
        end

        lockCollectPending[key] = nil
        if confirmedAmount > 0 and checkworld() then
            local now = (type(os) == "table" and type(os.clock) == "function")
                and os.clock() or 0
            local last = lockCollectNoticeCache[key]
            if last == nil or now == 0 or (now - last) >= 1.5 then
                lockCollectNoticeCache[key] = now
                notifyCollectedLock(itemID, confirmedAmount, objectUID)
            end

        end
    end)
    return true
end

function raw(a)
if type(a) ~= "table" then
    return false
end
if not checkworld() then
    return false
end
-- Block every outgoing collect packet (type 11) while /nocollect is ON.
-- Notify the player whenever a collect attempt is blocked.
if a.type == 11 and abcdNoCollect then
    local blockedMessage = "`4Collect Disable"
    if type(ontext) == "function" then
        pcall(ontext, blockedMessage)
    end
    if type(log) == "function" then
        pcall(log, blockedMessage)
    elseif type(LogToConsole) == "function" then
        pcall(LogToConsole, blockedMessage)
    end
    return true
end
        if auto_accept_hide_ticks > 0 then auto_accept_hide_ticks = auto_accept_hide_ticks - 1 end
if a.type == 11 and checkworld() then
    local objects = GetObjectListSafe()
    if type(objects) == "table" then
        for _, obj in pairs(objects) do
            if type(obj) == "table"
                and tonumber(obj.id or obj.uid or obj.object_id) == tonumber(a.value) then
                local collectedItemID = tonumber(obj.itemid or obj.itemID or obj.id_item)
                local collectedAmount = math.max(1, tonumber(obj.amount or obj.count) or 1)
                if collectedItemID == 112 then
                    cg = (tonumber(cg) or 0) + collectedAmount
                    if show_gems_collected then
                        collectedCounterGems = (tonumber(collectedCounterGems) or 0) + collectedAmount
                    end
                elseif collectedItemID == 242 or collectedItemID == 1796 or collectedItemID == 7188 then
                    confirmLockCollected(collectedItemID, collectedAmount,
                        obj.uid or obj.object_id or obj.id or a.value)
                end
                break
            end
        end
    end
end
-- PUNCH COLLECT: trigger only on the actual punch action, not movement/path packets.
-- Packet type 0 is also used for movement, so it must never trigger collection.
if a.type == 3 and tonumber(a.value) == 18 and punch_collect_enabled
    and not abcdNoCollect and not punchCollectBusy and checkworld() then
    local punchX, punchY = tonumber(a.px), tonumber(a.py)
    if punchX and punchY then
        local objects = GetObjectListSafe()
        if type(objects) == "table" then
            local targets = {}
            for _, obj in pairs(objects) do
                if type(obj) == "table" then
                    -- GetObjectList commonly exposes floating-object positions
                    -- as x/y (pixel coordinates); support alternate struct names too.
                    local objectId = tonumber(obj.id or obj.uid or obj.object_id)
                    local objectX = tonumber(obj.x or obj.posX
                        or (obj.pos and (obj.pos.x or obj.pos.posX)))
                    local objectY = tonumber(obj.y or obj.posY
                        or (obj.pos and (obj.pos.y or obj.pos.posY)))

                    if objectId and objectX and objectY then
                        -- a.px/a.py are the punched tile coordinates.
                        -- Collect only objects whose pixel position falls inside
                        -- that exact 32x32 tile, not nearby/adjacent tiles.
                        local left = punchX * 32
                        local top = punchY * 32
                        local right = left + 32
                        local bottom = top + 32

                        local samePunchedTile =
                            objectX >= left and objectX < right
                            and objectY >= top and objectY < bottom

                        if samePunchedTile then
                            targets[#targets + 1] = {
                                id = objectId, x = objectX, y = objectY,
                                itemID = tonumber(obj.itemid or obj.itemID or obj.id_item or obj.itemId),
                                amount = math.max(1, tonumber(obj.amount or obj.count) or 1),
                                uid = obj.uid or obj.object_id or obj.id
                            }
                        end
                    end
                end
            end
            if #targets > 0 then
                punchCollectBusy = true
                for _, target in ipairs(targets) do
                    if not checkworld() or abcdNoCollect then break end
                    local sendOK = false
                    if type(SendPacketRaw) == "function" then
                        sendOK = pcall(SendPacketRaw, false, {
                            type = 11, value = target.id,
                            px = punchX, py = punchY,
                            x = target.x, y = target.y
                        })
                    end

                    -- Update the Show Collected Gems counter from Punch Collect
                    -- directly; SendPacketRaw does not always pass through raw().
                    -- The outgoing collect packet is sent only for the selected
                    -- object around the punched tile.
                    if sendOK and tonumber(target.itemID) == 112
                        and show_gems_collected then
                        collectedCounterGems = (tonumber(collectedCounterGems) or 0)
                            + math.max(1, tonumber(target.amount) or 1)
                    elseif sendOK and (target.itemID == 242 or target.itemID == 1796 or target.itemID == 7188) then
                        confirmLockCollected(target.itemID, target.amount, target.uid or target.id)
                    end
                end
                punchCollectBusy = false
            end
        end
    end
end
if a.type == 3 then
cg = 0
end
if visual_gems_mode and checkworld() then
    if type(a) == "table" then
        if a.type == 0 then
            local tx = a.px or (a.x and math.floor(a.x / 32))
            local ty = a.py or (a.y and math.floor(a.y / 32))
            if tx and ty then
                triggerParticleAt1(tx, ty, 80)
            end
        end
    end
    end
if takerighton == true then
if a.type == 3 and a.value == 18 then
takerightx = a.px
takerighty = a.py
greenbox(takerightx, takerighty)
takerighton = false
btk()
log("`9RIGHT TAKE POSITION: `2DONE")
ontalk("`9RIGHT TAKE POSITION: `2DONE")
end end
if takelefton == true then
if a.type == 3 and a.value == 18 then
takeleftx = a.px
takelefty = a.py
greenbox(takeleftx, takelefty)
takelefton = false
btk()
log("`9LEFT TAKE POSITION: `2DONE")
ontalk("`9LEFT TAKE POSITION: `2DONE")
end end
if player1loc == true then
if a.type == 3 and a.value == 18 then
player1x = a.px
player1y = a.py
greenbox(player1x, player1y)
player1loc = false
btk()
log("`9PLAYER 1 POSITION: `2DONE")
ontalk("`9PLAYER 1 POSITION: `2DONE")
end end
if player2loc == true then
if a.type == 3 and a.value == 18 then
player2x = a.px
player2y = a.py
greenbox(player2x, player2y)
player2loc = false
btk()
log("`9PLAYER 2 POSITION: `2DONE")
ontalk("`9PLAYER 2 POSITION: `2DONE")
end end
if player3loc == true then
if a.type == 3 and a.value == 18 then
player3x = a.px
player3y = a.py
greenbox(player3x, player3y)
player3loc = false
btk()
log("`9PLAYER 3 POSITION: `2DONE")
ontalk("`9PLAYER 3 POSITION: `2DONE")
end end
if player4loc == true then
if a.type == 3 and a.value == 18 then
player4x = a.px
player4y = a.py
greenbox(player4x, player4y)
player4loc = false
btk()
log("`9PLAYER 4 POSITION: `2DONE")
ontalk("`9PLAYER 4 POSITION: `2DONE")
end end
if gemsright1 == true then
if a.type == 3 and a.value == 18 then
gemsrightx1 = a.px
gemsrighty1 = a.py
greenbox(gemsrightx1, gemsrighty1)
gemsright1 = false
tile = {
pos1 = {
{x = gemsrightx1, y = gemsrighty1}, {x = gemsrightx2, y = gemsrighty2}, {x = gemsrightx3, y = gemsrighty3}
},
pos2 = {
{x = gemsleftx1, y = gemslefty1}, {x = gemsleftx2, y = gemslefty2}, {x = gemsleftx3, y = gemslefty3}
}
}
btk()
log("`9RIGHT GEM POSITION 1: `2DONE")
ontalk("`9RIGHT GEM POSITION 1: `2DONE")
end end
if gemsright2 == true then
if a.type == 3 and a.value == 18 then
gemsrightx2 = a.px
gemsrighty2 = a.py
greenbox(gemsrightx2, gemsrighty2)
gemsright2 = false
tile = {
pos1 = {
{x = gemsrightx1, y = gemsrighty1}, {x = gemsrightx2, y = gemsrighty2}, {x = gemsrightx3, y = gemsrighty3}
},
pos2 = {
{x = gemsleftx1, y = gemslefty1}, {x = gemsleftx2, y = gemslefty2}, {x = gemsleftx3, y = gemslefty3}
}
}
btk()
log("`9RIGHT GEM POSITION 2: `2DONE")
ontalk("`9RIGHT GEM POSITION 2: `2DONE")
end end
if gemsright3 == true then
if a.type == 3 and a.value == 18 then
gemsrightx3 = a.px
gemsrighty3 = a.py
greenbox(gemsrightx3, gemsrighty3)
gemsright3 = false
tile = {
pos1 = {
{x = gemsrightx1, y = gemsrighty1}, {x = gemsrightx2, y = gemsrighty2}, {x = gemsrightx3, y = gemsrighty3}
},
pos2 = {
{x = gemsleftx1, y = gemslefty1}, {x = gemsleftx2, y = gemslefty2}, {x = gemsleftx3, y = gemslefty3}
}
}
btk()
log("`9RIGHT GEM POSITION 3: `2DONE")
ontalk("`9RIGHT GEM POSITION 3: `2DONE")
end end
if gemsright4 == true then
if a.type == 3 and a.value == 18 then
gemsrightx4 = a.px
gemsrighty4 = a.py
greenbox(gemsrightx4, gemsrighty4)
gemsright4 = false
tile = {
pos1 = {
{x = gemsrightx1, y = gemsrighty1}, {x = gemsrightx2, y = gemsrighty2}, {x = gemsrightx3, y = gemsrighty3}, {x = gemsrightx4, y = gemsrighty4}, {x = gemsrightx5, y = gemsrighty5}
},
pos2 = {
{x = gemsleftx1, y = gemslefty1}, {x = gemsleftx2, y = gemslefty2}, {x = gemsleftx3, y = gemslefty3}, {x = gemsleftx4, y = gemslefty4}, {x = gemsleftx5, y = gemslefty5}
}
}
btk()
log("`9RIGHT GEM POSITION 4: `2DONE")
ontalk("`9RIGHT GEM POSITION 4: `2DONE")
end end
if gemsright5 == true then
if a.type == 3 and a.value == 18 then
gemsrightx5 = a.px
gemsrighty5 = a.py
greenbox(gemsrightx5, gemsrighty5)
gemsright5 = false
tile = {
pos1 = {
{x = gemsrightx1, y = gemsrighty1}, {x = gemsrightx2, y = gemsrighty2}, {x = gemsrightx3, y = gemsrighty3}, {x = gemsrightx4, y = gemsrighty4}, {x = gemsrightx5, y = gemsrighty5}
},
pos2 = {
{x = gemsleftx1, y = gemslefty1}, {x = gemsleftx2, y = gemslefty2}, {x = gemsleftx3, y = gemslefty3}, {x = gemsleftx4, y = gemslefty4}, {x = gemsleftx5, y = gemslefty5}
}
}
btk()
log("`9RIGHT GEM POSITION 5: `2DONE")
ontalk("`9RIGHT GEM POSITION 5: `2DONE")
end end
if gemsright6 == true then
if a.type == 3 and a.value == 18 then
gemsrightx6 = a.px
gemsrighty6 = a.py
greenbox(gemsrightx6, gemsrighty6)
gemsright6 = false
tile = {
pos1 = {
{x = gemsrightx1, y = gemsrighty1}, {x = gemsrightx2, y = gemsrighty2}, {x = gemsrightx3, y = gemsrighty3}, {x = gemsrightx4, y = gemsrighty4}, {x = gemsrightx5, y = gemsrighty5}, {x = gemsrightx6, y = gemsrighty6}, {x = gemsrightx7, y = gemsrighty7}, {x = gemsrightx8, y = gemsrighty8}
},
pos2 = {
{x = gemsleftx1, y = gemslefty1}, {x = gemsleftx2, y = gemslefty2}, {x = gemsleftx3, y = gemslefty3}, {x = gemsleftx4, y = gemslefty4}, {x = gemsleftx5, y = gemslefty5}, {x = gemsleftx6, y = gemslefty6}, {x = gemsleftx7, y = gemslefty7}, {x = gemsleftx8, y = gemslefty8}
}
}
btk()
log("`9RIGHT GEM POSITION 6: `2DONE")
ontalk("`9RIGHT GEM POSITION 6: `2DONE")
end end
if gemsright7 == true then
if a.type == 3 and a.value == 18 then
gemsrightx7 = a.px
gemsrighty7 = a.py
greenbox(gemsrightx7, gemsrighty7)
gemsright7 = false
tile = {
pos1 = {
{x = gemsrightx1, y = gemsrighty1}, {x = gemsrightx2, y = gemsrighty2}, {x = gemsrightx3, y = gemsrighty3}, {x = gemsrightx4, y = gemsrighty4}, {x = gemsrightx5, y = gemsrighty5}, {x = gemsrightx6, y = gemsrighty6}, {x = gemsrightx7, y = gemsrighty7}, {x = gemsrightx8, y = gemsrighty8}
},
pos2 = {
{x = gemsleftx1, y = gemslefty1}, {x = gemsleftx2, y = gemslefty2}, {x = gemsleftx3, y = gemslefty3}, {x = gemsleftx4, y = gemslefty4}, {x = gemsleftx5, y = gemslefty5}, {x = gemsleftx6, y = gemslefty6}, {x = gemsleftx7, y = gemslefty7}, {x = gemsleftx8, y = gemslefty8}
}
}
btk()
log("`9RIGHT GEM POSITION 7: `2DONE")
ontalk("`9RIGHT GEM POSITION 7: `2DONE")
end end
if gemsright8 == true then
if a.type == 3 and a.value == 18 then
gemsrightx8 = a.px
gemsrighty8 = a.py
greenbox(gemsrightx8, gemsrighty8)
gemsright8 = false
tile = {
pos1 = {
{x = gemsrightx1, y = gemsrighty1}, {x = gemsrightx2, y = gemsrighty2}, {x = gemsrightx3, y = gemsrighty3}, {x = gemsrightx4, y = gemsrighty4}, {x = gemsrightx5, y = gemsrighty5}, {x = gemsrightx6, y = gemsrighty6}, {x = gemsrightx7, y = gemsrighty7}, {x = gemsrightx8, y = gemsrighty8}
},
pos2 = {
{x = gemsleftx1, y = gemslefty1}, {x = gemsleftx2, y = gemslefty2}, {x = gemsleftx3, y = gemslefty3}, {x = gemsleftx4, y = gemslefty4}, {x = gemsleftx5, y = gemslefty5}, {x = gemsleftx6, y = gemslefty6}, {x = gemsleftx7, y = gemslefty7}, {x = gemsleftx8, y = gemslefty8}
}
}
btk()
log("`9RIGHT GEM POSITION 8: `2DONE")
ontalk("`9RIGHT GEM POSITION 8: `2DONE")
end end
if gemsleft1 == true then
if a.type == 3 and a.value == 18 then
gemsleftx1 = a.px
gemslefty1 = a.py
greenbox(gemsleftx1, gemslefty1)
gemsleft1 = false
tile = {
pos1 = {
{x = gemsrightx1, y = gemsrighty1}, {x = gemsrightx2, y = gemsrighty2}, {x = gemsrightx3, y = gemsrighty3}, {x = gemsrightx4, y = gemsrighty4}, {x = gemsrightx5, y = gemsrighty5}
},
pos2 = {
{x = gemsleftx1, y = gemslefty1}, {x = gemsleftx2, y = gemslefty2}, {x = gemsleftx3, y = gemslefty3}, {x = gemsleftx4, y = gemslefty4}, {x = gemsleftx5, y = gemslefty5}
}
}
btk()
log("`9LEFT GEM POSITION 1: `2DONE")
ontalk("`9LEFT GEM POSITION 1: `2DONE")
end end
if gemsleft2 == true then
if a.type == 3 and a.value == 18 then
gemsleftx2 = a.px
gemslefty2 = a.py
greenbox(gemsleftx2, gemslefty2)
gemsleft2 = false
tile = {
pos1 = {
{x = gemsrightx1, y = gemsrighty1}, {x = gemsrightx2, y = gemsrighty2}, {x = gemsrightx3, y = gemsrighty3}, {x = gemsrightx4, y = gemsrighty4}, {x = gemsrightx5, y = gemsrighty5}
},
pos2 = {
{x = gemsleftx1, y = gemslefty1}, {x = gemsleftx2, y = gemslefty2}, {x = gemsleftx3, y = gemslefty3}, {x = gemsleftx4, y = gemslefty4}, {x = gemsleftx5, y = gemslefty5}
}
}
btk()
log("`9LEFT GEM POSITION 2: `2DONE")
ontalk("`9LEFT GEM POSITION 2: `2DONE")
end end
if gemsleft3 == true then
if a.type == 3 and a.value == 18 then
gemsleftx3 = a.px
gemslefty3 = a.py
greenbox(gemsleftx3, gemslefty3)
gemsleft3 = false
tile = {
pos1 = {
{x = gemsrightx1, y = gemsrighty1}, {x = gemsrightx2, y = gemsrighty2}, {x = gemsrightx3, y = gemsrighty3}, {x = gemsrightx4, y = gemsrighty4}, {x = gemsrightx5, y = gemsrighty5}
},
pos2 = {
{x = gemsleftx1, y = gemslefty1}, {x = gemsleftx2, y = gemslefty2}, {x = gemsleftx3, y = gemslefty3}, {x = gemsleftx4, y = gemslefty4}, {x = gemsleftx5, y = gemslefty5}
}
}
btk()
log("`9LEFT GEM POSITION 3: `2DONE")
ontalk("`9LEFT GEM POSITION 3: `2DONE")
end end
if gemsleft4 == true then
if a.type == 3 and a.value == 18 then
gemsleftx4 = a.px
gemslefty4 = a.py
greenbox(gemsleftx4, gemslefty4)
gemsleft4 = false
tile = {
pos1 = {
{x = gemsrightx1, y = gemsrighty1}, {x = gemsrightx2, y = gemsrighty2}, {x = gemsrightx3, y = gemsrighty3}, {x = gemsrightx4, y = gemsrighty4}, {x = gemsrightx5, y = gemsrighty5}
},
pos2 = {
{x = gemsleftx1, y = gemslefty1}, {x = gemsleftx2, y = gemslefty2}, {x = gemsleftx3, y = gemslefty3}, {x = gemsleftx4, y = gemslefty4}, {x = gemsleftx5, y = gemslefty5}
}
}
btk()
log("`9LEFT GEM POSITION 4: `2DONE")
ontalk("`9LEFT GEM POSITION 4: `2DONE")
end end
if gemsleft5 == true then
if a.type == 3 and a.value == 18 then
gemsleftx5 = a.px
gemslefty5 = a.py
greenbox(gemsleftx5, gemslefty5)
gemsleft5 = false
tile = {
pos1 = {
{x = gemsrightx1, y = gemsrighty1}, {x = gemsrightx2, y = gemsrighty2}, {x = gemsrightx3, y = gemsrighty3}, {x = gemsrightx4, y = gemsrighty4}, {x = gemsrightx5, y = gemsrighty5}
},
pos2 = {
{x = gemsleftx1, y = gemslefty1}, {x = gemsleftx2, y = gemslefty2}, {x = gemsleftx3, y = gemslefty3}, {x = gemsleftx4, y = gemslefty4}, {x = gemsleftx5, y = gemslefty5}
}
}
btk()
log("`9LEFT GEM POSITION 5: `2DONE")
ontalk("`9LEFT GEM POSITION 5: `2DONE")
end end
if gemsleft6 == true then
if a.type == 3 and a.value == 18 then
gemsleftx6 = a.px
gemslefty6 = a.py
greenbox(gemsleftx6, gemslefty6)
gemsleft6 = false
tile = {
pos1 = {
{x = gemsrightx1, y = gemsrighty1}, {x = gemsrightx2, y = gemsrighty2}, {x = gemsrightx3, y = gemsrighty3}, {x = gemsrightx4, y = gemsrighty4}, {x = gemsrightx5, y = gemsrighty5}, {x = gemsrightx6, y = gemsrighty6}, {x = gemsrightx7, y = gemsrighty7}, {x = gemsrightx8, y = gemsrighty8}
},
pos2 = {
{x = gemsleftx1, y = gemslefty1}, {x = gemsleftx2, y = gemslefty2}, {x = gemsleftx3, y = gemslefty3}, {x = gemsleftx4, y = gemslefty4}, {x = gemsleftx5, y = gemslefty5}, {x = gemsleftx6, y = gemslefty6}, {x = gemsleftx7, y = gemslefty7}, {x = gemsleftx8, y = gemslefty8}
}
}
btk()
log("`9LEFT GEM POSITION 6: `2DONE")
ontalk("`9LEFT GEM POSITION 6: `2DONE")
end end
if gemsleft7 == true then
if a.type == 3 and a.value == 18 then
gemsleftx7 = a.px
gemslefty7 = a.py
greenbox(gemsleftx7, gemslefty7)
gemsleft7 = false
tile = {
pos1 = {
{x = gemsrightx1, y = gemsrighty1}, {x = gemsrightx2, y = gemsrighty2}, {x = gemsrightx3, y = gemsrighty3}, {x = gemsrightx4, y = gemsrighty4}, {x = gemsrightx5, y = gemsrighty5}, {x = gemsrightx6, y = gemsrighty6}, {x = gemsrightx7, y = gemsrighty7}, {x = gemsrightx8, y = gemsrighty8}
},
pos2 = {
{x = gemsleftx1, y = gemslefty1}, {x = gemsleftx2, y = gemslefty2}, {x = gemsleftx3, y = gemslefty3}, {x = gemsleftx4, y = gemslefty4}, {x = gemsleftx5, y = gemslefty5}, {x = gemsleftx6, y = gemslefty6}, {x = gemsleftx7, y = gemslefty7}, {x = gemsleftx8, y = gemslefty8}
}
}
btk()
log("`9LEFT GEM POSITION 7: `2DONE")
ontalk("`9LEFT GEM POSITION 7: `2DONE")
end end
if gemsleft8 == true then
if a.type == 3 and a.value == 18 then
gemsleftx8 = a.px
gemslefty8 = a.py
greenbox(gemsleftx8, gemslefty8)
gemsleft8 = false
tile = {
pos1 = {
{x = gemsrightx1, y = gemsrighty1}, {x = gemsrightx2, y = gemsrighty2}, {x = gemsrightx3, y = gemsrighty3}, {x = gemsrightx4, y = gemsrighty4}, {x = gemsrightx5, y = gemsrighty5}, {x = gemsrightx6, y = gemsrighty6}, {x = gemsrightx7, y = gemsrighty7}, {x = gemsrightx8, y = gemsrighty8}
},
pos2 = {
{x = gemsleftx1, y = gemslefty1}, {x = gemsleftx2, y = gemslefty2}, {x = gemsleftx3, y = gemslefty3}, {x = gemsleftx4, y = gemslefty4}, {x = gemsleftx5, y = gemslefty5}, {x = gemsleftx6, y = gemslefty6}, {x = gemsleftx7, y = gemslefty7}, {x = gemsleftx8, y = gemslefty8}
}
}
btk()
log("`9LEFT GEM POSITION 8: `2DONE")
ontalk("`9LEFT GEM POSITION 8: `2DONE")
end end
if backpos == true then
if a.type == 3 and a.value == 18 then
backposx = a.px
backposy = a.py
greenbox(backposx, backposy)
backpos = false
btk()
log("`9RETURN POSITION `2DONE")
ontalk("`9RETURN POSITION `2DONE")
end end
if checktile then
if a.type == 3 then
ontext("`#X : `3"..a.px.." `6Y : `9"..a.py)
log("`#X : `3"..a.px.." `6Y : `9"..a.py)
end
end
return false
end
function OnGamePacket(game)
    if not checkworld() then return false end
    if visual_gems_mode and type(game) == "table"
        and tonumber(game.type) == 14
        and tonumber(game.value or game.itemid or game.itemID) == 112 then
        local gx = tonumber(game.x or game.posX)
        local gy = tonumber(game.y or game.posY)
        if gx and gy then
            -- Use the same tile rounding as the floating-object scanner.
            local tx = math.floor((gx + 8) / 32)
            local ty = math.floor((gy + 8) / 32)
            triggerParticleAt(tx, ty, 150)
        end
    end
    return false
end
function OnValue(packetType, name, value)
    if name == "cheat_antilag" or name == "antilag" or name == "Antilag" then
        local enabled = normalizePrefBool(value, false)
        antilag = enabled
        if saveAntiLagPref(enabled) then
            log("`2[Antilag] Preference tersimpan: " .. (enabled and "ON" or "OFF"))
            ontext("`2Antilag " .. (enabled and "ON" or "OFF") .. " - saved")
        else
            log("`4[Antilag] Preference gagal disimpan.")
            ontext("`4[ ANTILAG ERROR ] Failed to save settings.")
        end
        return true
    end
-- JSON UI buttons are delivered through onValue, not necessarily onSendPacket.
-- Handle GrowScan aliases before the world-state guard so the dialog can open
-- and show an empty result safely when no world is loaded.
if name == "scan_floating" then
    GS.floatingSearch = ""
    local ok, err = pcall(gsShowList, "floating")
    if not ok then log("`4[GrowScan] Floating dialog error: " .. tostring(err)) end
    return true
end
if name == "scan_block" then
    GS.blockSearch = ""
    local ok, err = pcall(gsShowList, "blocks")
    if not ok then log("`4[GrowScan] Blocks dialog error: " .. tostring(err)) end
    return true
end
if name == "growscan_open" then
    local ok, err = pcall(gsShowMain)
    if not ok then log("`4[GrowScan] Main dialog error: " .. tostring(err)) end
    return true
end

-- CSN CENTER: World 1 uses the same save/teleport flow as World 2.
if name == "save_world" then
    local destination = tostring(value or ""):gsub("^%s*(.-)%s*$", "%1")
    local worldName = parseWarpDestination(destination)
    if worldName then
        saveworldsaved = destination
        local ok, err = pcall(function()
            prefSetSafe("save_world", saveworldsaved)
            pref:save()
        end)
        if ok then
            ontext("`2[ WORLD 1 SAVED ] `w" .. saveworldsaved)
            log("`2[World 1] Saved: " .. saveworldsaved)
        else
            log("`4[World 1] Save failed: " .. tostring(err))
        end
    else
        ontext("`4[ INVALID FORMAT ] Use world|doorID, example: projectkou|23.")
    end
    return true
end
if name == "wptosave" then
    warpDestination(saveworldsaved, "World 1")
    return true
end

-- CSN CENTER: persistent second world destination.
if name == "save_world_2" then
    local destination = tostring(value or ""):gsub("^%s*(.-)%s*$", "%1")
    local worldName = parseWarpDestination(destination)
    if worldName then
        savedWorld2 = destination
        local ok, err = pcall(function()
            prefSetSafe("saved_world_2", savedWorld2)
            pref:save()
        end)
        if ok then
            ontext("`2[ WORLD 2 SAVED ] `w" .. savedWorld2)
            log("`2[World 2] Saved: " .. savedWorld2)
        else
            log("`4[World 2] Save failed: " .. tostring(err))
        end
    else
        ontext("`4[ INVALID FORMAT ] Use world|doorID, example: projectkou|23.")
    end
    return true
end
if name == "warp_world_2" then
    warpDestination(savedWorld2, "World 2")
    return true
end

-- UI value changes are allowed outside a world. World-dependent actions
-- must validate checkworld()/player/object data inside their own handlers.
if name == "checkcollectedgems" then
    ontext("`2[ GEM REPORT ] `wSending your collected gem total...")
    SendPacket(2, "action|input\n|text|Collected `#+" .. tostring(cg) .. " `7Gems")
    log("`2[ GEM REPORT ] `wCollected `#" .. tostring(cg) .. " `7Gems")
    cg = 0
    return true
end

if name == "btkbutton" then
    ontext("`2[ BTK ] `wStarting BTK action...")
    btk()
    kou()
    return true
end

if name == "takebet" then
    ontext("`2[ BET ] `wProcessing bet collection...")
    take()
    return true
end

if name == "droptax" then
    ontext("`e[ TAX DROP ] `wStarting tax drop...")
    runAbcdDropTask("DT", function() droptax() end)
    return true
end

if name == "win1" then
    ontext("`2[ PAYOUT 1 ] `wProcessing payout...")
    runAbcdDropTask("win1", function() execute_payout(1) end)
    return true
end
if name == "win2" then
    ontext("`2[ PAYOUT 2 ] `wProcessing payout...")
    runAbcdDropTask("win2", function() execute_payout(2) end)
    return true
end
if name == "win3" then
    ontext("`2[ PAYOUT 3 ] `wProcessing payout...")
    runAbcdDropTask("win3", function() execute_payout(3) end)
    return true
end
if name == "win4" then
    ontext("`2[ PAYOUT 4 ] `wProcessing payout...")
    runAbcdDropTask("win4", function() execute_payout(4) end)
    return true
end
if name == "droppayout" then
    ontext("`2[ PAYOUT ] `wProcessing payout drop...")
    runAbcdDropTask("droppayout", function() execute_payout(5) end)
    return true
end

if name == "takingblock" then
    ontext("`2[ BLOCK COLLECT ] `wCollecting nearby blocks...")
    takeblock()
    log("`2[ BLOCK COLLECT ] `wBlock collection action triggered.")
    return true
end

if name == "checkgemss" then
    checkgems()
    return true
end

if name == "game_mode" then
    local selectedMode = tonumber(value)
    if not selectedMode then
        selectedMode = tonumber(tostring(value):match("(%d+)"))
    end
    if not selectedMode or selectedMode < 0 or selectedMode > 4 then
        log("`4[Game Mode] Invalid selection: " .. tostring(value))
        return true
    end

    selectedMode = math.floor(selectedMode)
    savedGameMode = selectedMode
    Config.gameMode = gameModeNames[selectedMode + 1]
    spin_mode = savedSpinModes[selectedMode + 1]

    local saved = prefSetSafe("game_mode", selectedMode)
    if saved then
        log("`2Game Mode: " .. tostring(spin_mode) .. " (saved)")
        ontext("`2Game Mode: `w" .. tostring(spin_mode))
    else
        log("`4[Game Mode] Failed to save selection.")
        ontext("`4[Game Mode] Failed to save selection.")
    end
    return true
end
if name == "Growz V2" then
    growz_enabled = normalizePrefBool(value, false)
    prefSetSafe("growz_enabled", growz_enabled)
    pref:save()
    toggleNotice("Growz V2", growz_enabled)
    return true
end
        if name == "speed_growz" then
        local newSpeed = tonumber(value)
        if newSpeed == nil then return true end
        speed_growz = math.max(0, math.min(8, newSpeed))
        prefSetSafe("speed_growz", speed_growz)
        log("`9GROWZ SPEED`w: `2" .. tostring(speed_growz))
        if type(ontext) == "function" then
            ontext("`9GROWZ SPEED`w: `2" .. tostring(speed_growz))
        end
        return true
    end

            if name == "no_collect_toggle" or name == "No Collect" then
    abcdNoCollect = normalizePrefBool(value, false)
    local status = abcdNoCollect and "ON" or "OFF"
    log("`2[No Collect] " .. status)
    if type(ontext) == "function" then ontext("`2NO COLLECT: " .. status) end
    return true
end
            if name == "punch_collect_toggle" then
    punch_collect_enabled = normalizePrefBool(value, false)

    -- Keep Show Collected Gems as an independent toggle.
    -- When both features are ON, Punch Collect's type-11 pickups pass through
    -- the same existing type-11 gem counter/text handling as manual pickups.
    local status = punch_collect_enabled and "ON" or "OFF"
    log("`2[Punch Collect] " .. status)
    if type(ontext) == "function" then
        ontext("`2PUNCH COLLECT: " .. status)
    end
    return true
end
            if name == "Fast Take" then
    fasttake = normalizePrefBool(value, false)
    prefSetSafe("fasttake", fasttake)
    pref:save()
    toggleNotice("Fast Take", fasttake)
    return true
        end
        if name == "config_cheat_noparticle" then
        noparticle = normalizePrefBool(value, false)
        prefSetSafe("noparticle", noparticle)
        pref:save()
        toggleNotice("No Particle", noparticle)
        return true
        end
        if name == "cheat_config_fastdrop_active" then
        fastdrop = normalizePrefBool(value, false)
        prefSetSafe("fastdrop", fastdrop)
        pref:save()
        toggleNotice("Fast Drop", fastdrop)
        return true
        end
    if name == "selected_item" then
        local selectedItemID = findItemID(value)
        if selectedItemID then
            log("`2[ID FINDER] [ ITEM FOUND ]")
            log("`wName: `9" .. tostring(value))
            log("`wID: `9" .. tostring(selectedItemID))
            ontext("ID: " .. tostring(selectedItemID))
            ontalk("`2[ ITEM FOUND ]")
            ontalk("`wName: `9" .. tostring(value))
            ontalk("`wID: `9" .. tostring(selectedItemID))
            if growtopia.checkInventory(selectedItemID) then
                log("`2Status: Item ada di inventory")
            else
                log("`4Status: Item tidak ada di inventory")
            end
        else
            log("`4[ID FINDER] [ ITEM NOT FOUND ] Item ID could not be resolved.")
            log("`wName: `9" .. tostring(value))
            ontext("[ ITEM NOT FOUND ] Item ID could not be resolved.")
            ontalk("`4[ ITEM NOT FOUND ] Item ID could not be resolved.")
        end
        return true
    end
        if name == "scan_gems1x" then
        ScanGemsParticle()
        return true
end
    if name == "scan_gems_repeat" then
        local enabled = gemsrepeat
        if value ~= nil then
            local valueText = tostring(value):lower()
            enabled = value == true or value == 1
                or valueText == "1" or valueText == "true" or valueText == "on"
        end
        gemsrepeat = enabled
        saveGemToggleConfig()
        toggleNotice("Gems Repeat", gemsrepeat)
        if gemsrepeat then
            runThread(function()
                repeatgems()
            end)
        end
        return true
    end
if name == "scan_gems" then
        local enabled = visual_gems_mode
        if value ~= nil then
            local valueText = tostring(value):lower()
            enabled = value == true or value == 1
                or valueText == "1" or valueText == "true" or valueText == "on"
        end
        visual_gems_mode = enabled
        saveGemToggleConfig()
        if visual_gems_mode then
            runThread(function()
                if visual_gems_mode then
                    ScanGemsParticle()
                end
            end)
        end
        toggleNotice("Visual Gems Mode", visual_gems_mode)
        return true
    end
    if name == "show_collected_gems_toggle" then
        local normalizedValue = tostring(value):lower()
        local enabled = value == true
            or value == 1
            or normalizedValue == "1"
            or normalizedValue == "true"
            or normalizedValue == "on"
        show_gems_collected = enabled
        collectedCounterGems = 0
        lastGemGainTime = 0
        toggleNotice("Show Collected Gems", show_gems_collected)
        return true
    end
    if name == "world_collect_drop_logs_toggle" then
        local normalized = tostring(value):lower()
        local enabled = value == true or value == 1 or value == "1"
            or normalized == "true" or normalized == "on"
        world_collect_drop_logs_enabled = enabled
        prefSetSafe("world_collect_drop_logs_enabled", enabled)
        pref:save()
        wcd_snapshot, wcd_world, wcd_inventory_snapshot = nil, nil, nil
        toggleNotice("Collect/Drop Logs", enabled)
        return true
    end
    if tostring(name or ""):lower() == "spinlogss" then
        ontext("`2[ SPIN LOGS ] `wOpening spin history...")
        show_spin_logs("")
        return true
    end
    if name == "collect/droppedlock" then
        ontext("`2[ WORLD LOGS ] `wOpening collect and drop history...")
        show_world_logs()
        return true
    end
return false
end
if type(runThread) == "function" and type(Sleep) == "function" then
    runThread(function()
        while true do
            if spamText.running then
                if checkworld() then
                    local ok, err = pcall(function()
                        local message = tostring(spamText.message or "")
                        if spamText.randomColor then
                            local colors = {"0", "1", "2", "3", "4", "5", "6", "7", "8", "9", "a", "b", "c", "d", "e", "f"}
                            local color = colors[math.random(1, #colors)]
                            message = "`" .. color .. " " .. message
                        end
                        SendPacket(2, "action|input\n|text|" .. message)
                    end)
                    if not ok then
                        log("`4[SpamText] Gagal mengirim pesan: " .. tostring(err))
                        spamText.running = false
                    end
                    Sleep(math.max(1000, spamText.interval))
                else
                    Sleep(500)
                end
            else
                Sleep(250)
            end
        end
    end)
end
if type(runThread) == "function" and type(Sleep) == "function" then
    runThread(function()
        while true do
            pcall(wcd_scan_world)
            Sleep(350)
        end
    end)
end
-- ============================================================
-- GLOBAL SAFETY WRAPPERS
-- Protect every registered callback from nil APIs / bad states.
-- World-dependent handlers also retain their own checkworld().
-- ============================================================
local function makeSafeHook(callback, hookName)
    return function(...)
        if type(callback) ~= "function" then return false end
        local packed = { pcall(callback, ...) }
        if not packed[1] then
            pcall(function()
                log("`4[Kou Safety] " .. tostring(hookName) .. " error: " .. tostring(packed[2]))
            end)
            return false
        end
        return (table.unpack or unpack)(packed, 2)
    end
end

local hookApi = addHook or AddHook
if type(hookApi) == "function" then
    hookApi(makeSafeHook(hook, "onSendPacket"), "onSendPacket")
    hookApi(makeSafeHook(var, "onVariant"), "onVariant")
    hookApi(makeSafeHook(raw, "onSendPacketRaw"), "onSendPacketRaw")
    hookApi(makeSafeHook(OnValue, "onValue"), "onValue")
    hookApi(makeSafeHook(OnGamePacket, "onGamePacket"), "onGamePacket")
    local applyApi = applyHook or ApplyHook
    if type(applyApi) == "function" then
        local ok, err = pcall(applyApi)
        if not ok then pcall(log, "`4[Kou Safety] applyHook error: " .. tostring(err)) end
    end
else
    log("`4[Kou Project] Hook API addHook tidak tersedia.")
end
