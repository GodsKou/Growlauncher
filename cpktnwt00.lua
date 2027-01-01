local function logAndTalk(message)
log(message)
ontalk(message)
end
pref = require("preferences")
pref:new("KouProjectConfig")
pref:load()
local function prefGetSafe(key, default)
local ok, value = pcall(function() return pref:get(key, default) end)
if ok and value ~= nil then return value end
return default
end
local function toBool(value, default)
if value == true or value == 1 then return true end
if value == false or value == 0 or value == nil then return value == nil and default == true or false end
if type(value) == "string" then
local v = value:lower():match("^%s*(.-)%s*$")
if v == "1" or v == "true" or v == "yes" or v == "on" then return true end
if v == "0" or v == "false" or v == "no" or v == "off" or v == "" then return false end
end
return default == true
end
local function prefBool(key, default)
return toBool(prefGetSafe(key, default), default)
end
local function prefSetSafe(key, value, save)
local ok, err = pcall(function()
pref:set(key, value)
if save ~= false then pref:save() end
end)
if not ok then
if type(log) == "function" then
log("`4[Preferences] Gagal menyimpan " .. tostring(key) .. ": " .. tostring(err))
end
return false
end
return true
end
-- Hide requirement-style text bubbles; default OFF and do not save until changed.
hideLevelEnabled = prefBool("hide_level_enabled", false)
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
prefSetSafe("chat_prefix_enabled", chatPrefixEnabled, false)
prefSetSafe("chat_prefix_left", chatPrefixLeft, false)
prefSetSafe("chat_prefix_right", chatPrefixRight, false)
prefSetSafe("chat_prefix_random_color", chatPrefixRandomColor, false)
prefSetSafe("chat_prefix_text", chatPrefixText, false)
prefSetSafe("chat_auto_me_enabled", chatAutoMeEnabled, false)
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
local function getLocalPlayerSafe()
local getter = GetLocal or getLocal
if type(getter) ~= "function" then return nil end
local ok, player = pcall(getter)
return ok and type(player) == "table" and player or nil
end
local function getCurrentWorldName()
local getter = getWorld or getworld
if type(getter) == "function" then
local ok, world = pcall(getter)
if ok and type(world) == "table" then
local name = world.name or world.worldName
if type(name) == "string" and name ~= "" then
return name:match("^%s*(.-)%s*$")
end
end
end
if type(GetWorldName) == "function" then
local ok, name = pcall(GetWorldName)
if ok and type(name) == "string" and name ~= "" then
return name:match("^%s*(.-)%s*$")
end
end
return nil
end
local function checkworld()
local worldName = getCurrentWorldName()
if not worldName then return false end
local upperName = worldName:upper()
if worldName == "" or upperName == "EXIT" or upperName == "LOADING"
or upperName == "CONNECTING" then return false end
local player = getLocalPlayerSafe()
local netid = player and tonumber(player.netid or player.netID)
return netid ~= nil and netid > 0
end
-- Air Vent Auto Color: one world scan, then update only tiles changed by packets.
airventColorEnabled = toBool(prefGetSafe("vdoor_enabled", false), false)
vwheelId = tonumber(prefGetSafe("vwheel_id", 0)) or 0
vwheelTiles = {}
vwheelWorld = nil
airventColorCache = {}
airventColorWorld = nil
airventColorIds = {[2810]=true,[7164]=true,[224]=true,[3126]=true,[5036]=true,[1162]=true,[60]=true}

local function updateAirventColor(x, y)
    x, y = tonumber(x), tonumber(y)
    if not airventColorEnabled or not x or not y or not checkworld() then return end

    local ok, tile = pcall(getTile, x, y)
    if not ok or not tile or not airventColorIds[tonumber(tile.fg)] then
        airventColorCache[x .. ":" .. y] = nil
        return
    end

    airventColorCache[x .. ":" .. y] = true
    local flag = tonumber(getFlag(tile))
    if not flag then return end

    local id = tonumber(tile.fg)
    local color = math.floor(flag / 8192) % 8
    local status = flag - color * 8192
    local isOpen = (id == 598 or id == 4352) and flag == 64
        or (id ~= 598 and id ~= 4352 and math.floor(status / 128) % 2 == 1)
    local wanted = isOpen and 16384 or 8192
    if color * 8192 ~= wanted then pcall(setFlag, tile, status + wanted) end
end

local function scanAirvents()
    if not airventColorEnabled or not checkworld() or type(getTiles) ~= "function" then return end
    airventColorCache = {}
    airventColorWorld = getCurrentWorldName()
    for _, tile in pairs(getTiles() or {}) do
        if tile and airventColorIds[tonumber(tile.fg)] then
            updateAirventColor(tile.x, tile.y)
        end
    end
end

local function updateAirventLater(x, y)
    if type(runThread) == "function" and type(Sleep) == "function" then
        runThread(function()
            Sleep(120)
            updateAirventColor(x, y)
        end)
    else
        updateAirventColor(x, y)
    end
end

local function scanVWheel()
    if not checkworld() or type(getTiles) ~= "function" then return end
    vwheelTiles = {}
    for _, tile in pairs(getTiles() or {}) do
        if tile and tonumber(tile.fg) == 758 then
            local key = tostring(tile.x) .. ":" .. tostring(tile.y)
            vwheelTiles[key] = {x = tonumber(tile.x), y = tonumber(tile.y)}
            if vwheelId > 0 then pcall(setFg, tile, vwheelId) end
        end
    end
    vwheelWorld = getCurrentWorldName()
end

local function updateVWheel(x, y)
    x, y = tonumber(x), tonumber(y)
    if vwheelId <= 0 or not x or not y or not checkworld() then return end
    local tile = getTile(x, y)
    if tile and tonumber(tile.fg) == 758 then
        vwheelTiles[x .. ":" .. y] = {x = x, y = y}
        pcall(setFg, tile, vwheelId)
    end
end

local function getSafeWorldList(...)
if not checkworld() then return nil end
for i = 1, select("#", ...) do
local getter = select(i, ...)
if type(getter) == "function" then
local ok, result = pcall(getter)
if ok and type(result) == "table" and next(result) ~= nil then return result end
end
end
return nil
end
local function GetObjectListSafe()
return getSafeWorldList(getObjectList, GetObjectList)
end
local function GetPlayerListSafe()
return getSafeWorldList(getPlayerList, GetPlayerList, GetPlayers)
end
local function objectPosition(object)
if type(object) ~= "table" then return nil, nil end
local pos = type(object.pos) == "table" and object.pos or {}
return tonumber(object.posX or object.pos_x or pos.x or pos.posX or object.x),
       tonumber(object.posY or object.pos_y or pos.y or pos.posY or object.y)
end
growz_enabled = prefBool("growz_enabled", false)
saveworldsaved = tostring(prefGetSafe("save_world", "") or "")
speed_growz = tonumber(prefGetSafe("speed_growz", 3)) or 3
speed_growz = math.max(0, math.min(8, speed_growz))
local function saveAntiLagPref(value)
local enabled = toBool(value, false)
local ok, err = pcall(function()
prefSetSafe("antilag", enabled, false)
prefSetSafe("cheat_antilag", enabled, false)
pref:save()
end)
if not ok then
return false
end
return true
end
antilag = prefBool("antilag", prefBool("cheat_antilag", false))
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
prefSetSafe("checklist_blinkMode", checklist.blinkMode, false)
pref:save()
end)
if not ok then
log("`4[Checklist] Gagal menyimpan: " .. tostring(err))
return false
end
log("`2[Checklist] Konfigurasi berhasil disimpan.")
return true
end
local optionTabs = {
visual = {
title = "VISUAL",
items = {
{"blink_mode", "Blink Mode", function() return checklist.blinkMode end},
{"scan_gems", "Visual Gems Mode", function() return visual_gems_mode end},
{"scan_gems_repeat", "Gems Repeat", function() return gemsrepeat end},
{"show_collected_gems_toggle", "Show Collected Gems", function() return show_gems_collected end},
{"airvent_color_toggle", "Air Vent Auto Color", function() return airventColorEnabled == true end}
}
},
player = {
title = "PLAYER",
items = {
{"pos_pull", "Position Pull", function() return fast.enabled end},
{"set_pull_mode", "Set Pull Mode", function() return fast.set_mode end},
{"punch_collect_toggle", "Punch Collect", function() return punch_collect_enabled end},
{"no_collect_toggle", "No Collect", function() return NoCollect end},
{"hide_level_toggle", "Hide Level Bubble", function() return hideLevelEnabled == true end},
{"checktile", "Tile Check", function() return checktile end}
}
},
performance = {
title = "PERFORMANCE",
items = {
{"cheat_antilag", "Antilag", function() return antilag end},
{"config_cheat_noparticle", "No Particle", function() return noparticle end},
{"cheat_config_fastdrop_active", "Fast Drop", function() return fastdrop end},
{"Fast Take", "Fast Take", function() return fasttake end},
{"Growz V2", "Growz V2", function() return growz_enabled end}
}
},
automation = {
title = "AUTOMATION",
items = {
{"auto_convert_option", "Fast Change BGL", function() return Config.autoConvert == true end},
{"auto_crime_option", "Auto Crime", function() return autocrime == true end},
}
},
monitoring = {
title = "MONITORING",
items = {
{"mods_online_monitor", "Mods Online", function() return modsOnlineMonitor == true end},
{"fps_monitor", "FPS Monitor", function() return fpsMonitor == true end},
{"ping_monitor", "Ping Monitor", function() return pingMonitor == true end}
}
},
logs = {
title = "LOGS",
items = {
{"world_collect_drop_logs_toggle", "Collect/Drop Logs", function() return world_collect_drop_logs_enabled end}
}
}
}
local currentOptionTab = "visual"
local function openChecklist(tab)
tab = optionTabs[tab] and tab or "visual"
currentOptionTab = tab
local selected = optionTabs[tab]
local tabs = {
{"visual", "VISUAL", 934},          -- Weather / visual display
{"player", "PLAYER", 9474},         -- Social / player
{"performance", "PERFORMANCE", 7188}, -- Utility / performance tools
{"automation", "AUTOMATION", 2380}, -- Auto Crime
{"logs", "LOGS", 1752},             -- Logs
{"monitoring", "MONITOR", 7188}     -- Live monitor
}
local d = {
"set_default_color|`o",
"set_bg_color|10, 10, 10, 180|",
"set_border_color|180, 180, 180, 180|",
"add_quick_exit|",
"add_label_with_icon|big|`w[KillYourIdol] Options|left|32|",
"add_smalltext|`wSelect category, then enable or disable its features.|",
"add_spacer|small|",
"text_scaling_string|SubsToIptxtxD|"
}
for index, item in ipairs(tabs) do
local tabId, label, iconID = item[1], item[2], item[3]
local frame = tabId == tab and "staticYellowFrame" or "staticBlueFrame"
d[#d + 1] = string.format(
"add_button_with_icon|option_tab_%s|`w%s|%s|%d|",
tabId, label, frame, iconID
)
end
d[#d + 1] = "add_button_with_icon||END_LIST|noflags|0||"
d[#d + 1] = "text_scaling_string|SubsToIptxtxD|"
d[#d + 1] = "add_spacer|small|"
d[#d + 1] = "add_label|medium|`9" .. selected.title .. " SETTINGS|left|"
d[#d + 1] = "add_smalltext|`7Manage the features in this category below.|left|"
d[#d + 1] = "add_spacer|small|"
local optionDescriptions = {
blink_mode = "Enable or disable the blinking visual effect.",
scan_gems = "Display the visual gem counter and gem effects.",
scan_gems_repeat = "Repeat the gem visual effect when gems are detected.",
show_collected_gems_toggle = "Show the visual count of collected gems.",
airvent_color_toggle = "Closed Air Vent (flag 0/32) = red; open Air Vent (flag 128/160) = green.",
pos_pull = "Enable the Position Pull feature.",
set_pull_mode = "Enable mode for setting or removing pull positions.",
punch_collect_toggle = "Collect nearby floating items when punching.",
no_collect_toggle = "Block automatic item collection packets.",
hide_level_toggle = "Hide text bubbles that indicate a level or requirement restriction.",
checktile = "Enable tile checking for the related player functions.",
cheat_antilag = "Reduce background rendering to help improve performance.",
config_cheat_noparticle = "Disable particle rendering effects.",
cheat_config_fastdrop_active = "Enable the Fast Drop feature.",
["Fast Take"] = "Pick up nearby items instantly using Fast Take.",
["Growz V2"] = "Enable Growz V2 movement modifications.",
auto_convert_option = "Automatically handle the Fast Change BGL process.",
auto_crime_option = "Automatically perform the configured crime action.",
world_collect_drop_logs_toggle = "Record collect and drop activity in the world logs.",
mods_online_monitor = "Show online moderator status in the in-world overlay using native /mods.",
fps_monitor = "Show FPS in the in-world monitoring overlay.",
ping_monitor = "Show network ping in the in-world monitoring overlay."
}
for _, item in ipairs(selected.items) do
local key, label, getter = item[1], item[2], item[3]
local ok, enabled = pcall(getter)
enabled = ok and enabled == true
d[#d + 1] = "add_checkbox|" .. key .. "|`w" .. label .. "|" ..
(enabled and "1" or "0") .. "|"
local description = optionDescriptions[key]
if description then
d[#d + 1] = "add_smalltext|`7" .. description .. "|left|"
end
end
if tab == "monitoring" then
    d[#d + 1] = "add_smalltext|`7Monitoring status appears as an in-world overlay, like the preview.|left|"
    d[#d + 1] = "add_smalltext|`7Mods refresh automatically every 30 seconds while enabled.|left|"
    d[#d + 1] = "add_button|monitor_refresh|`2REFRESH MODS NOW|noflags|0|"
end
d[#d + 1] = "add_spacer|small|"
d[#d + 1] = "add_button|option_close|`wCLOSE|noflags|0|"
d[#d + 1] = "add_button|option_save|`2SAVE CHANGES|noflags|0|"
d[#d + 1] = "add_smalltext|`7Save applies your changes and keeps this menu open.|left|"
d[#d + 1] = "end_dialog|checklist_dialog|||"
SendVariant({v1 = "OnDialogRequest", v2 = table.concat(d, "\n")})
end
local function applyChecklistOptions(fields)
if fields.blink_mode ~= nil then
checklist.blinkMode = toBool(fields.blink_mode)
saveChecklist()
applyChecklistBlink()
end
local aliases = {
"scan_gems",
"scan_gems_repeat",
"show_collected_gems_toggle",
"airvent_color_toggle",
"pos_pull",
"set_pull_mode",
"punch_collect_toggle",
"no_collect_toggle",
"hide_level_toggle",
"cheat_antilag",
"config_cheat_noparticle",
"cheat_config_fastdrop_active",
"Fast Take",
"Growz V2",
"world_collect_drop_logs_toggle",
"mods_online_monitor",
"fps_monitor",
"ping_monitor"
}
local optionStateGetters = {}
for _, category in pairs(optionTabs) do
for _, item in ipairs(category.items) do
optionStateGetters[item[1]] = item[3]
end
end
for _, alias in ipairs(aliases) do
if fields[alias] ~= nil and type(OnValue) == "function" then
local desired = toBool(fields[alias])
local getter = optionStateGetters[alias]
local current = nil
if type(getter) == "function" then
local ok, value = pcall(getter)
if ok then current = value == true end
end
if current == nil or current ~= desired then
local ok, err = pcall(OnValue, 0, alias, desired)
if not ok then
log("`4[Options] " .. alias .. " error: " .. tostring(err))
end
end
end
end
if fields.checktile ~= nil then
local desired = toBool(fields.checktile)
if checktile ~= desired then
checktile = desired
ontext("`9TILE CHECK: " .. (checktile and "`2ON" or "`4OFF"))
end
end
if fields.auto_convert_option ~= nil then
local enabled = toBool(fields.auto_convert_option)
if (Config.autoConvert == true) ~= enabled then
Config.autoConvert = enabled
Config.autoConvertStep = 1
prefSetSafe("auto_convert_enabled", enabled)
log("`9FAST CHANGE BGL: " .. (enabled and "`2ON" or "`4OFF"))
ontext("`9FAST CHANGE BGL: " .. (enabled and "`2ON" or "`4OFF"))
end
end
if fields.auto_crime_option ~= nil then
local enabled = toBool(fields.auto_crime_option)
if autocrime ~= enabled then
autocrime = enabled
ontext("`2AUTO CRIME: " .. (autocrime and "`2ON" or "`4OFF"))
end
end
pcall(function() pref:save() end)
end
local function processChecklistReturn(packet)
local fields = parseChecklistFields(packet)
local button = tostring(fields.buttonClicked or "")
if button == "monitor_refresh" then
    if modsOnlineMonitor and checkworld() then
        modsOnlineLines = {}
        modsRefreshWaiting = true
        pcall(SendPacket, 2, "action|input\n|text|/mods")
    end
    openChecklist("monitoring")
    return true
end
if button == "option_close" then
return true
end
applyChecklistOptions(fields)
local targetTab = button:match("^option_tab_(%w+)$")
if targetTab and optionTabs[targetTab] then
openChecklist(targetTab)
return true
end
if button == "option_save" then
ontext("`2[ OPTIONS ] Settings saved.")
log("`2[ OPTIONS ] Settings saved.")
openChecklist(currentOptionTab)
return true
end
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
            "icon": "MessageCircle",
            "text": "QUICK CHAT",
            "description": "Send quick messages to world chat"
        },
        {
            "text": "Send R1",
            "type": "button",
            "icon": "MessageCircle",
            "alias": "chat_r1"
        },
        {
            "text": "Send R2",
            "type": "button",
            "icon": "MessageCircle",
            "alias": "chat_r2"
        },
        {
            "text": "Send R3",
            "type": "button",
            "icon": "MessageCircle",
            "alias": "chat_r3"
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
},
{
"text": "Local Chat Logs",
"description": "View R1/R2/R3 messages sent by this player",
"type": "button",
"icon": "Chat",
"alias": "quickchat_logs"
}
]
}
]]
loginspoofmeno = [[
{
    "sub_name": "Login Spoof",
    "icon": "Key",
    "description": "Setting for your login information",
    "menu": [
      {
        "type": "label",
        "text": "Login Spoof"
      },
      {
        "type": "input_string",
        "text": "Login directly with ltoken, if ltoken is manually inputted you must configure the MAC and RID",
        "default": "",
        "label": "Input ltoken here or get the ltoken with refresh token",
        "placeholder": "tokenxxxxxxxxx",
        "icon": "ContentPaste",
        "alias": "ltoken_spoof",
        "hidden": true
      },
      {
        "type": "toggle",
        "text": "Enable ltoken login",
        "alias": "ltoken_spoof_enable"
      },
      {
        "type": "button",
        "text": "Clear ltoken",
        "alias": "ltoken_clear"
      },
      {
        "type": "label",
        "text": "Device Identity"
      },
      {
        "type": "dropdown",
        "value": "[\"Android\", \"Windows\"]",
        "default": 1,
        "alias": "login_platform",
        "text": "Platform",
        "description": "Login platform"
      },
      {
        "type": "input_string",
        "text": "MAC Address",
        "default": "",
        "label": "MAC Address",
        "placeholder": "BE:9C:F8:99:E0:D7",
        "icon": "Router",
        "alias": "login_mac"
      },
      {
        "type": "button",
        "text": "Generate MAC",
        "alias": "login_generate_mac"
      },
      {
        "type": "input_string",
        "text": "RID",
        "default": "",
        "label": "RID",
        "placeholder": "0258AD8DE6D8F487027AEC993813AF16",
        "icon": "Fingerprint",
        "alias": "login_rid"
      },
      {
        "type": "button",
        "text": "Generate RID",
        "alias": "login_generate_rid"
      },
      {
        "type": "input_string",
        "text": "WK",
        "default": "",
        "label": "WK",
        "placeholder": "0258AD8DE6D8F487027AEC993813AF16",
        "icon": "Key",
        "alias": "login_wk"
      },
      {
        "type": "button",
        "text": "Generate WK",
        "alias": "login_generate_wk"
      },
      {
        "type": "dialog",
        "text": "Refresh Token",
        "support_text": "Input your refresh token here",
        "menu": [
          {
            "type": "input_string",
            "text": "Refresh Token",
            "default": "",
            "label": "Input refresh token here",
            "placeholder": "....",
            "icon": "ContentPaste",
            "alias": "ltoken_refresh_token"
          }
        ]
      }
    ]
}
]]
hotkeysmeno = [[
{
    "sub_name": "HOTKEYS",
    "icon": "Keyboard",
    "description": "KEYBOARD SHORTCUTS",
    "menu": [
        {
            "type": "labelapp",
            "icon": "Keyboard",
            "text": "HOTKEYS",
            "description": "Configure keyboard shortcuts"
        },
        {
            "type": "labelapp",
            "icon": "Info",
            "text": "Hotkeys module is ready",
            "description": "Shortcut assignments can be added here"
        }
    ]
}
]]
local HOTKEYS_MAX = 5
local hotkeySlots = {}
for i = 1, HOTKEYS_MAX do
hotkeySlots[i] = {
label = tostring(prefGetSafe("hotkey_label_" .. i, "") or ""),
command = tostring(prefGetSafe("hotkey_command_" .. i, "") or "")
}
end
local function hotkeyJsonEscape(value)
return tostring(value or ""):gsub("\\", "\\\\"):gsub('"', '\\"'):gsub("\n", "\n"):gsub("\r", "")
end
local function rebuildHotkeysModule()
local items = {
'{"type":"labelapp","icon":"Keyboard","text":"HOTKEYS","description":"Saved chat command shortcuts"}'
}
for i = 1, HOTKEYS_MAX do
local slot = hotkeySlots[i]
if slot.label ~= "" and slot.command ~= "" then
items[#items + 1] = '{"type":"button","icon":"Bolt","text":"' ..
hotkeyJsonEscape(slot.label) .. '","alias":"hk_run_' .. i .. '"}'
end
end
hotkeysmeno = '{"sub_name":"HOTKEYS","icon":"Keyboard","description":"CUSTOM COMMAND SHORTCUTS","menu":[' ..
table.concat(items, ",") .. ']}'
pcall(addIntoModule, hotkeysmeno, "KOU PROJECT")
end
local function showHotkeysStudio()
local d = "set_default_color|`o\nset_bg_color|10, 10, 10, 180|\nset_border_color|180, 180, 180, 180|\nadd_quick_exit|\n"
d = d .. "add_label_with_icon|big|`wHotkey Studio|left|758|\n"
d = d .. "add_smalltext|`7Create buttons that run chat commands exactly as typed. Maximum 5 shortcuts.|left|\n"
d = d .. "add_spacer|small|\n"
for i = 1, HOTKEYS_MAX do
local slot = hotkeySlots[i]
d = d .. "add_text_input|hk_label_" .. i .. "|`wLabel " .. i .. ":|" ..
slot.label:gsub("|", "") .. "|12|\n"
d = d .. "add_text_input|hk_command_" .. i .. "|`wCommand " .. i .. ":|" ..
slot.command:gsub("|", "") .. "|28|\n"
d = d .. "add_button|hk_remove_" .. i .. "|`9Remove/Clear " .. i .. "|\n"
d = d .. "add_spacer|small|\n"
end
d = d .. "add_button|hk_save|`2Save Shortcuts|\n"
d = d .. "add_button|hk_clear_all|`9Clear All Shortcuts|\n"
d = d .. "end_dialog|hotkeys_studio|||\n"
dialog(d)
end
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
addIntoModule(hotkeysmeno, "KOU PROJECT")
addIntoModule(loginspoofmeno, "KOU PROJECT")
rebuildHotkeysModule()
sendNotification("KOU PROXY")
world_logs = {}
spin_logs = {}
quickchat_logs = {}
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
add_button|btn_quickchat_logs|`wLocal Player `2Chat `wLogs|
add_spacer|small|
add_textbox|`7System Status: `2ONLINE|left|
add_quick_exit||
end_dialog|logs_menu_main|||
]]
dialog(logs_menu)
end
local wcd_snapshot, wcd_world, wcd_inventory_snapshot = nil, nil, nil
local world_logs_search = ""
local lockInfoByID = {
[242] = {unit="WL", name="World Locks", color="`9", value=1},
[1796] = {unit="DL", name="Diamond Locks", color="`1", value=100},
[7188] = {unit="BGL", name="Blue Gem Locks", color="`e", value=10000}
}
local lock_ids = {242, 1796, 7188}
local lockInfoByUnit = {WL = lockInfoByID[242], DL = lockInfoByID[1796], BGL = lockInfoByID[7188]}
local function lockValue(itemID, amount)
local info = lockInfoByID[tonumber(itemID)]
return info and (tonumber(amount) or 0) * info.value or 0
end
local function getLockBalances()
local balances = {}
for _, id in ipairs(lock_ids) do balances[id] = tonumber(inv(id)) or 0 end
return balances
end
local function getLockBalanceWL(balances)
balances = balances or getLockBalances()
local total = 0
for _, id in ipairs(lock_ids) do total = total + lockValue(id, balances[id]) end
return total
end
local function rawPlayerName(player)
return tostring(player and (player.name or player.name4 or player.displayName or player.name3) or "Unknown")
end
local function wcd_player_name(player)
return rawPlayerName(player):gsub("|", "/"):gsub("\n", " "):match("^%s*(.-)%s*$") or "Unknown"
end
local function wcd_my_name()
return wcd_player_name(getLocalPlayerSafe() or {name = nick})
end
local function wcd_nearest_player(x, y, max_distance)
local best, best_distance = "Unknown", (max_distance or 160)
local players = {}
local me = getLocalPlayerSafe()
if me then players[#players + 1] = me end
for _, player in pairs(GetPlayerListSafe() or {}) do
players[#players + 1] = player
end
for _, p in ipairs(players) do
if type(p) == "table" then
local px, py = objectPosition(p)
px, py = px or 0, py or 0
if math.abs(x) > 1000 and math.abs(px) < 1000 then px = px * 32 end
if math.abs(y) > 1000 and math.abs(py) < 1000 then py = py * 32 end
local distance = math.sqrt((px - x)^2 + (py - y)^2)
if distance < best_distance then best, best_distance = wcd_player_name(p), distance end
end
end
return best
end
local function wcd_add_log(action, player, amount, id, world)
local info = lockInfoByID[tonumber(id)]
local arrow = action == "COLLECT" and "`w<<" or "`w>>"
local action_color = action == "COLLECT" and "`2" or "`4"
local msg = "`w[ `4" .. os.date("%H:%M:%S") .. " `w] `w[ " .. action_color .. action .. " `w] " ..
tostring(player or "Unknown") .. " in `2" .. tostring(world) .. " `b" .. arrow .. " " ..
(info and info.color or "`w") .. tostring(amount) .. " `w" .. (info and info.unit or "LOCK")
add_log(world_logs, msg)
end
local function wcd_scan_world()
local world = world_collect_drop_logs_enabled == true and checkworld() and getCurrentWorldName() or nil
if not world or world == "" or world:upper() == "EXIT" then
wcd_snapshot, wcd_world, wcd_inventory_snapshot = nil, nil, nil
return
end
if world ~= wcd_world then
wcd_world, wcd_snapshot, wcd_inventory_snapshot = world, nil, nil
end
local inv_now = getLockBalances()
local delta = {}
for _, id in ipairs(lock_ids) do delta[id] = inv_now[id] - ((wcd_inventory_snapshot and wcd_inventory_snapshot[id]) or inv_now[id]) end
local objects = GetObjectListSafe()
if type(objects) ~= "table" then return end
local current = {}
for _, obj in pairs(objects) do
if type(obj) == "table" then
local id = tonumber(obj.itemid or obj.itemID or obj.id_item) or -1
if lockInfoByID[id] then
local x, y = objectPosition(obj)
x, y = x or 0, y or 0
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
d = d .. "add_button|btn_search_world_player|`9Search Player|\nadd_spacer|small|\n"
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
d = d .. "add_spacer|small|\nadd_button|btn_clear_world_logs|`9Clear Logs|\n"
d = d .. "add_button|btn_world_logs_back|`9Back to Menu|\nend_dialog|logs_view|Close||\n"
dialog(d)
end

function show_quickchat_logs()
    local d = "set_default_color|`o\nset_bg_color|10, 10, 10, 180\nset_border_color|180, 180, 180, 180\n"
    d = d .. "add_label_with_icon|big|`bLocal Player Chat Logs|left|1794|\n"
    d = d .. "add_smalltext|`7Messages sent using BJ buttons R1 / R2 / R3|\nadd_spacer|small|\n"
    if #quickchat_logs == 0 then
        d = d .. "add_textbox|`7No quick-chat logs recorded yet.|left|\n"
    else
        for _, entry in ipairs(quickchat_logs) do
            d = d .. "add_textbox|" .. tostring(entry) .. "|left|\n"
        end
    end
    d = d .. "add_spacer|small|\nadd_button|btn_clear_quickchat_logs|`4Clear Chat Logs|\n"
    d = d .. "add_button|back_to_logs|`9Back to Menu|\nend_dialog|quickchat_logs_view|Close||\n"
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
local localPlayerAtStart = getLocalPlayerSafe()
nick = (type(localPlayerAtStart) == "table" and localPlayerAtStart.name) or "Player"
cg = 0
local savedPositions = {
player1 = {}, player2 = {}, takeLeft = {}, takeRight = {}, back = {}
}
local gemPositions = {left = {}, right = {}}
for i = 1, 8 do
    gemPositions.left[i], gemPositions.right[i] = {}, {}
end
local function saveGemToggleConfig()
local ok, err = pcall(function()
prefSetSafe("visual_gems_mode_enabled", visual_gems_mode == true, false)
prefSetSafe("gems_repeat_enabled", gemsrepeat == true, false)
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
if savedWeather == 0 then savedWeather = nil end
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
local weatherApplyPendingWorld = nil
local weatherAppliedWorld = nil
local function scheduleSavedVisualWeather()
if not savedWeather or type(runThread) ~= "function" or type(Sleep) ~= "function" then
return false
end
local targetWorld = (getCurrentWorldName() or ""):upper()
if not targetWorld or targetWorld == "" then return false end
if weatherAppliedWorld == targetWorld or weatherApplyPendingWorld == targetWorld then
return true
end
weatherApplyPendingWorld = targetWorld
runThread(function()
Sleep(1400)
if weatherApplyPendingWorld ~= targetWorld then return end
weatherApplyPendingWorld = nil
if not checkworld() or (getCurrentWorldName() or ""):upper() ~= targetWorld then
return
end
if applySavedVisualWeather() then
weatherAppliedWorld = targetWorld
end
end)
return true
end
if type(runThread) == "function" and type(Sleep) == "function" then
runThread(function()
while true do
if not checkworld() then
weatherAppliedWorld = nil
end
Sleep(500)
end
end)
end
local function removeVisualWeather()
savedWeather = nil
pcall(function()
prefSetSafe("saved_weather", 0, false)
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
local function sendChatInput(text)
if not checkworld() or type(SendPacket) ~= "function" then return false end
return pcall(SendPacket, 2, "action|input\n|text|" .. tostring(text or ""))
end
function message(hax)
return sendChatInput("(troll) " .. tostring(hax or ""))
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
if type(inv) == "function" and (tonumber(inv(id)) or 0) <= 0 then return false end
local pkt = {type = 10, value = id}
local ok = pcall(SendPacketRaw, false, pkt)
return ok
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
function showBalanceSystemLog()
local balances = getLockBalances()
local wl, dl, bgl = balances[242], balances[1796], balances[7188]
local totalWL = getLockBalanceWL(balances)
LogToConsole("`1Your Balance `w: " .. tostring(totalWL)
.. ", " .. tostring(bgl) .. " `1BGL `w" .. tostring(dl)
.. " `1DL `w" .. tostring(wl) .. " `1WL")
end
function ontalk(str)
local me = getLocalPlayerSafe()
if not me then return end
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
local prefix, state, suffix =
message:match("^(.-)(ON)(%s*%-%s*saved%s*)$")
if not prefix then
prefix, state = message:match("^(.-)(ON)%s*$")
end
if not prefix then
prefix, state = message:match("^(.-)(OFF)%s*$")
end
if prefix and state then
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
function greenbox(x, y)
SendPacketRaw(true, {
type = 38,
netid = tonumber(string.format("%02d%02d", y, x))
})
end
local function setPullListMarker(x, y)
x, y = tonumber(x), tonumber(y)
if not x or not y or not checkworld() then return false end
if type(sendPacketRaw) ~= "function" or type(runThread) ~= "function" then
return false
end
local px = (math.floor(x) * 32) + 16
local py = (math.floor(y) * 32) + 16
runThread(function()
local ok, err = pcall(function()
for particleIndex = 1, 10 do
if not checkworld() then return end
sendPacketRaw(true, {
type = 17,
x = px,
y = py,
xspeed = 0,
yspeed = 88
})
if particleIndex < 10 then
Sleep(800)
end
end
end)
if not ok and type(log) == "function" then
log("`4[PtList] Particle error: " .. tostring(err))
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
id = tonumber(id)
local getter = GetInventory or getInventory
if not id or type(getter) ~= "function" then return 0 end
local ok, inventory = pcall(getter)
if not ok or type(inventory) ~= "table" then return 0 end
for _, item in pairs(inventory) do
local i_id = item.id or item.itemid or item.item_id or item.itemID
local i_amt = item.amount or item.count or item.quantity or item.item_count or 0
if tonumber(i_id) == id then
return math.max(0, tonumber(i_amt) or 0)
end
end
return 0
end
checkitm = inv
local gemsRepeatThreadRunning = false
function repeatgems()
if gemsRepeatThreadRunning then return end
if type(Sleep) ~= "function" then
log("`4[Gems Repeat] Sleep API is unavailable.")
return
end
if type(ScanGemsParticle) ~= "function" then
log("`4[Gems Repeat] ScanGemsParticle is unavailable.")
return
end
gemsRepeatThreadRunning = true
local ok, err = pcall(function()
while gemsrepeat do
local worldOk, inWorld = pcall(checkworld)
if worldOk and inWorld then
local scanOk, scanErr = pcall(ScanGemsParticle)
if not scanOk then
log("`4[Gems Repeat] Scan error: " .. tostring(scanErr))
end
Sleep(800)
else
Sleep(250)
end
end
end)
gemsRepeatThreadRunning = false
if not ok then
log("`4[Gems Repeat] Worker error: " .. tostring(err))
end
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
Sleep(250)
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
log("`9FAST CHANGE BGL: " .. status)
ontext("`9FAST CHANGE BGL: " .. status)
end
local function notifyDropSummary(parts)
if type(parts) ~= "table" or #parts == 0 then return end
local lockInfo = lockInfoByUnit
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
log(message)
end
local function sendDropBatch(id, amount)
id, amount = tonumber(id), math.floor(tonumber(amount) or 0)
if not id or id <= 0 or amount <= 0 or not checkworld() then return false end
return pcall(function()
SendPacket(2, "action|drop\n|itemID|" .. id)
if not checkworld() then error("world changed during drop") end
SendPacket(2, "action|dialog_return\ndialog_name|drop_item\nitemID|" .. id .. "|\ncount|" .. amount)
end)
end

local function dropItem(id, amount, report)
id = tonumber(id)
local left = math.floor(tonumber(amount) or 0)
local function fail(message, detail)
if report then
ontext("`4" .. message)
if detail then log("`4[ DROP ABORTED ] " .. detail) end
end
return false, 0
end
if not id or id <= 0 or left <= 0 then
return fail("[ DROP ERROR ] Invalid amount specified.")
end
if not checkworld() then
return fail("[ DROP ERROR ] You must be inside a world.")
end
local available = tonumber(inv(id)) or 0
if available < left then
return fail("[ DROP ABORTED ] Insufficient inventory: " .. available .. " / " .. left .. " item.",
"Item " .. id .. ", available " .. available .. ", requested " .. left)
end
local total = 0
while left > 0 do
local batch = math.min(left, 200)
if not checkworld() or not sendDropBatch(id, batch) then
if report then
log("`4[ DROP ERROR ] Packet send failed for item " .. id .. ", requested " .. left)
ontext("`4[ DROP ERROR ] Could not send drop packets.")
end
return false, total
end
total, left = total + batch, left - batch
end
return true, total
end

local function dropMultipleImmediate(entries)
if type(entries) ~= "table" or not checkworld() then return false, {} end
local normalized, indexById = {}, {}
for _, entry in ipairs(entries) do
local id = tonumber(entry.id)
local amount = math.floor(tonumber(entry.amount) or 0)
if id and id > 0 and amount > 0 then
local index = indexById[id]
if index then
normalized[index].amount = normalized[index].amount + amount
else
indexById[id] = #normalized + 1
normalized[#normalized + 1] = {id = id, amount = amount}
end
end
end
for _, entry in ipairs(normalized) do
local available = tonumber(inv(entry.id)) or 0
if entry.amount > available then
ontext("`4Drop aborted: insufficient inventory for item " .. entry.id .. " (" .. available .. "/" .. entry.amount .. ")")
return false, {}
end
end
local sent = {}
for _, entry in ipairs(normalized) do
if not checkworld() then return false, sent end
local ok, dropped = dropItem(entry.id, entry.amount)
sent[entry.id] = dropped or 0
if not ok or dropped ~= entry.amount then
log("`4[Drop] Packet failed for item " .. entry.id)
ontext("`4Drop packet failed. Check system log.")
return false, sent
end
end
return true, sent
end

rdrop = dropItem
autodrop = dropItem

function pos(px,py)
local hasil
if not px and not py then
hasil = "`bTap Me``"
else
hasil = "`b[`2X: `5"..px.."`w,`2Y: `5"..py.."`b]"
end
return hasil
end
local function refreshGemTiles(count)
tile = {pos1 = {}, pos2 = {}}
for i = 1, count do
 local right, left = gemPositions.right[i] or {}, gemPositions.left[i] or {}
 tile.pos1[i] = {x = right.x, y = right.y}
 tile.pos2[i] = {x = left.x, y = left.y}
end
end
refreshGemTiles(8)
local function pointInTile(x, y, point, tolerance)
x, y = tonumber(x), tonumber(y)
local tx, ty = tonumber(point and point.x), tonumber(point and point.y)
if not x or not y or not tx or not ty then return false end
tolerance = tonumber(tolerance) or 10
return x >= tx * 32 - tolerance and x <= (tx + 1) * 32 + tolerance
and y >= ty * 32 - tolerance and y <= (ty + 1) * 32 + tolerance
end

local function collectFromTiles(objects, tiles)
for _, obj in pairs(objects) do
local x, y = objectPosition(obj)
if x and y and obj.id then
for _, point in pairs(tiles or {}) do
if pointInTile(x, y, point, 10) then
SendPacketRaw(false, {type = 11, value = obj.id, x = x, y = y})
break
end
end
end
end
end

local function countGemsInTiles(objects, tiles)
local total, counted = 0, {}
for _, obj in pairs(objects) do
if tonumber(obj.itemid) == 112 then
local amount, id = tonumber(obj.amount) or 0, obj.id
local x, y = objectPosition(obj)
if amount > 0 and x and y then
for _, point in pairs(tiles or {}) do
if pointInTile(x, y, point, 10) then
if id == nil or not counted[id] then
 total = total + amount
if id ~= nil then counted[id] = true end
end
break
end
end
end
end
end
return total
end

function takeblock()
if not checkworld() then return end
local objects = GetObjectListSafe() or {}
collectFromTiles(objects, tile.pos1)
collectFromTiles(objects, tile.pos2)
return false
end

function checkgems()
if not checkworld() then return end
local objects = GetObjectListSafe() or {}
local p1, p2 = countGemsInTiles(objects, tile.pos2), countGemsInTiles(objects, tile.pos1)
local function gemScoreLine(color1, color2)
return color1 .. tostring(p1) .. " `w: [ Player1 ] `bVs `w[ Player2 ] `w: " .. color2 .. tostring(p2)
end
local color1, color2, result, winner = "`w", "`w", "`9Nothing Winner `wTIE!", 0
if p1 > 21 and p2 > 21 then
if p1 < p2 then
color1, color2, result, winner = "`2", "`4", "`9Player1 `2WIN! `9Lowest > `221", 1
elseif p2 < p1 then
color1, color2, result, winner = "`4", "`2", "`9Player2 `2WIN! `9Lowest > `221", 2
end
elseif p1 > 21 then
color1, color2, result, winner = "`4", "`2", "`9Player2 `2WIN! `9Player1 > `421", 2
elseif p2 > 21 then
color1, color2, result, winner = "`2", "`4", "`9Player1 `2WIN! `9Player2 > `421", 1
elseif p1 > p2 then
color1, color2, result, winner = "`2", "`4", "`9Player1 `2WIN! `9P1 > P2", 1
elseif p2 > p1 then
color1, color2, result, winner = "`4", "`2", "`9Player2 `2WIN! `9P2 > P1", 2
end
local score = gemScoreLine(color1, color2)
sendChatInput(score)
if winner == 1 then cg1 = p1 elseif winner == 2 then cg2 = p2 end
ontalk(result)
log(result)
ontext(score)
return false
end
local dropCurrencyAmount
local function getSavedPlayerRoute(mode)
local target, compare
if mode == 1 then
 target, compare = savedPositions.player1, savedPositions.player2
elseif mode == 2 then
 target, compare = savedPositions.player2, savedPositions.player1
else
 return nil, nil, nil, false
end
if type(target) ~= "table" then return nil, nil, nil, true end
return tonumber(target.x), tonumber(target.y), compare and tonumber(compare.x), true
end
function execute_payout(mode)
if (tonumber(Aount) or 0) <= 0 then ont("`4Warning: Bet value is 0."); return false end
local total = tonumber(Aount) * 2
local jumlah = math.floor(total - math.floor((tonumber(taxset) or 5) / 100 * total))
local earnedwls = total - jumlah
local me = getLocalPlayerSafe()
if not me then return false end
SendVariant({v1 = "OnTalkBubble", v2 = me.netID or me.netid, v3 = "`2Earned `9+" .. earnedwls .. " `2WL.", v5 = 1})
if mode == 3 then
local player = getLocalPlayerSafe()
if player then greenbox(math.floor(player.posX / 32), math.floor(player.posY / 32)) end
else
local x, y, compareX = getSavedPlayerRoute(mode)
if x and y then
 greenbox(x, y)
 path(x, y, compareX and x < compareX or false)
end
end
local ok = dropCurrencyAmount(jumlah, "WL")
if not ok then ontext("`4[PAYOUT] Drop could not be completed.") end
Aount = 0
return ok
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
local targetX, targetY, compareX, validMode = getSavedPlayerRoute(mode)
if not validMode then
ontext("`4Warning: Invalid mode.")
return false
end
if not targetX or not targetY then
ontext("`4Warning: Player position is not set.")
return false
end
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
local ok = autodrop(4604, count)
if ok then
ontext("`2[ DROP COMPLETE ] `9" .. count .. " `0Arroz")
log("`2[ DROP COMPLETE ] `9" .. count .. " `0Arroz")
else
ontext("`4Drop [ ARROZ DROP FAILED ] Operation failed or was interrupted.")
end
return ok
end
local function saveBtkPlayerPosition(slot, label)
local player = getLocalPlayerSafe()
if not player or not tonumber(player.posX) or not tonumber(player.posY) then
ontext("`4[ POSITION ERROR ] Player position is unavailable.")
return false
end
local position = savedPositions[slot]
position.x, position.y = math.floor(player.posX / 32), math.floor(player.posY / 32)
ontext("[ POSITION SAVED ] " .. label)
greenbox(position.x, position.y)
return true
end
function btk()
local function gemButtons(side, player)
local buttons = {}
for i = 1, 5 do
local point = gemPositions[side][i]
buttons[#buttons + 1] = "add_button|gems" .. side .. i .. "|`0" .. player .. " " .. i
.. ": " .. pos(point.x, point.y) .. "|noflags|0|"
end
return table.concat(buttons, "\n") .. "\n"
end
local setupbtk = [[
set_bg_color|2, 0, 1, 100|
add_label_with_icon|big|`2Configuration BTK|left|11550|
add_spacer|small|
add_text_input|taxkuy|`wInput Tax Amount|]] .. taxset .. [[|12|
add_textbox|`0Current Tax: `b[`2]] .. taxset .. [[%`b]|
add_spacer|small|
add_label_with_icon|small|`bPosition Gems Left:|left|340|
]] .. gemButtons("left", "Player1") .. [[add_spacer|small|
add_label_with_icon|small|`5Position Gems Right:|left|340|
]] .. gemButtons("right", "Player2") .. [[add_spacer|small|
add_label_with_icon|small|`bPosition Display:|left|12854|
add_button|posplayer1|`0Pos Display Player 1: ]] .. pos(savedPositions.player1.x, savedPositions.player1.y) .. [[|noflags|0|
add_button|posplayer2|`0Pos Display Player 2 : ]] .. pos(savedPositions.player2.x, savedPositions.player2.y) .. [[|noflags|0|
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
local positions = {
{x = savedPositions.player1.x, y = savedPositions.player1.y},
{x = savedPositions.player2.x, y = savedPositions.player2.y}
}
if type(savedPositions.player1.x) ~= "number" or type(savedPositions.player1.y) ~= "number"
or type(savedPositions.player2.x) ~= "number" or type(savedPositions.player2.y) ~= "number" then
ontext("`4[ SETUP REQUIRED ] Configure Player 1 and Player 2 positions first.")
return true
end
local objects = GetObjectListSafe()
if type(objects) ~= "table" or next(objects) == nil then
ontext("`4[ SCAN COMPLETE ] No collectible objects found.")
return true
end
local totals, targets = {0, 0}, {}
for _, obj in pairs(objects) do
if type(obj) == "table" then
local ox, oy = objectPosition(obj)
local objectId = tonumber(obj.id)
local itemId = tonumber(obj.itemid or obj.itemID)
local amount = tonumber(obj.amount or obj.count) or 1
if ox and oy and objectId and itemId then
local value = lockValue(itemId, amount)
if value > 0 then
local bx, by = math.floor(ox / 32), math.floor(oy / 32)
targets[#targets + 1] = {id=objectId, x=ox, y=oy, bx=bx, by=by, value=value}
for n, pos in ipairs(positions) do
if math.max(math.abs(bx-pos.x), math.abs(by-pos.y)) <= 1 then
totals[n] = totals[n] + value
break
end
end
end
end
end
end
local total_pos1, total_pos2 = totals[1], totals[2]
if total_pos1 <= 0 and total_pos2 <= 0 then
ontext("`4[ SCAN COMPLETE ] No locks found at the configured positions.")
return true
end
if total_pos1 ~= total_pos2 then
ontext("`4[ BET MISMATCH ] Bet values do not match.\n" ..
"`w[ Player1 ] : `9" .. total_pos1 ..
"\n`w[ Player2 ] : `9" .. total_pos2)
return true
end
if not checkworld() then return false end
local liveObjects = GetObjectListSafe()
if type(liveObjects) ~= "table" or next(liveObjects) == nil then return true end
local liveIds = {}
for _, obj in pairs(liveObjects) do
if type(obj) == "table" and tonumber(obj.id) then liveIds[tonumber(obj.id)] = true end
end
local total_picked = 0
for _, target in ipairs(targets) do
if liveIds[target.id] and checkworld() then
for _, pos in ipairs(positions) do
if math.max(math.abs(target.bx-pos.x), math.abs(target.by-pos.y)) <= 1 then
local ok = pcall(SendPacketRaw, false, {
px=target.bx, py=target.by, type=11,
value=target.id, x=target.x, y=target.y
})
if ok then total_picked = total_picked + target.value end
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
local ok, entries = dropCurrencyAmount(saved_tax, "WL", true)
if not ok then
ontext("`4[ TAX DROP FAILED ] Drop could not be completed.")
log("`4[Tax] Drop tidak lengkap/terkonfirmasi.")
return false
end
local amounts = {}
for _, entry in ipairs(entries) do amounts[entry.id] = entry.amount end
local result = "`0[ [ DROP COMPLETE ] Tax ] : " .. (amounts[7188] or 0) .. " `eBGL  `0"
.. (amounts[1796] or 0) .. " `1DL  `0" .. (amounts[242] or 0) .. " `9WL"
ontext(result); log(result)
saved_tax = 0
return true
end

floating_objects = {}
floating_search = ""
function kouFloatingScan()
floating_objects = {}
if not checkworld() then return false end
local objects = GetObjectListSafe()
if type(objects) ~= "table" or next(objects) == nil then return false end
for _, obj in pairs(objects) do
if obj then
local itemid = tonumber(obj.itemid) or 0
local amount = tonumber(obj.amount) or 1
local object_id = tonumber(obj.id) or 0
if itemid > 0 then
local px, py = objectPosition(obj)
px, py = px or 0, py or 0
local tile_x = math.floor(px / 32)
local tile_y = math.floor(py / 32)
local item_info = getItemInfoByID(itemid)
local item_name = "Unknown Item"
if item_info and item_info.name then
item_name = tostring(item_info.name)
end
table.insert(floating_objects, {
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
table.sort(floating_objects, function(a, b)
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
if floating_search == "" then
return true
end
local item_name = tostring(obj.name or ""):lower()
local keyword = tostring(floating_search or ""):lower()
return item_name:find(keyword, 1, true) ~= nil
end
function kouFloatingDialog()
kouFloatingScan()
local lines = {}
local shown = 0
table.insert(lines, "set_default_color|`o")
table.insert(lines, "add_label_with_icon|big|`9Floating Items|left|32|")
table.insert(lines, "add_smalltext|`7Total Floating Items: `2" .. tostring(#floating_objects) .. "|left|")
table.insert(lines, "add_spacer|small|")
table.insert(lines, "add_text_input|float_search|`wSearch Item Name|" .. floating_search .. "|30|")
table.insert(lines, "add_button|float_search_btn|`9Search|noflags|")
table.insert(lines, "add_button|float_clear_btn|`9Clear Search|noflags|")
table.insert(lines, "add_spacer|small|")
for i, obj in ipairs(floating_objects) do
if kouFloatingMatch(obj) then
shown = shown + 1
local text = "`2" .. obj.name .. " `7x" .. tostring(obj.amount) .. " `o[" .. tostring(obj.x) .. "," .. tostring(obj.y) .. "]"
table.insert(lines, "add_button_with_icon|float_" .. tostring(i) .. "|" .. text .. "|static|" .. tostring(obj.itemid) .. "|")
end
end
if shown == 0 then
table.insert(lines, "add_smalltext|`4No floating item found.|left|")
end
table.insert(lines, "add_spacer|small|")
table.insert(lines, "add_smalltext|`7Showing: `2" .. tostring(shown) .. " `7items|left|")
table.insert(lines, "add_button_with_icon||END_LIST|noflags|0||")
table.insert(lines, "text_scaling_string|SubsToIptxtxD|")
table.insert(lines, "add_button|float_refresh|`9Refresh Scan|noflags|")
table.insert(lines, "end_dialog|floating_dialog|Close||")
dialog(table.concat(lines, "\n"))
end
function kouFloatingTeleport(index)
if not checkworld() then return false end
index = tonumber(index)
if not index then return false end
local cached = floating_objects[index]
if type(cached) ~= "table" then return false end
local targetId = tonumber(cached.id)
local targetX, targetY = tonumber(cached.x), tonumber(cached.y)
if not targetId or not targetX or not targetY then return false end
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
local px, py = objectPosition(obj)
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
local function triggerParticleAt(tx, ty, delay, retries, repeats, eventKey)
if type(runThread) ~= "function" or type(Sleep) ~= "function" then return end
if not checkworld() then return end
tx, ty = tonumber(tx), tonumber(ty)
if not tx or not ty then return end
local key = tostring(tx) .. ":" .. tostring(ty) .. ":" .. tostring(eventKey or "default")
if pendingParticleTiles[key] then return end
pendingParticleTiles[key] = true
retries, repeats = math.max(1, tonumber(retries) or 15), math.max(1, tonumber(repeats) or 1)
runThread(function()
local ok, err = pcall(function()
local total = 0
for attempt = 1, retries do
Sleep(attempt == 1 and (delay or 100) or 100)
if not checkworld() then return end
total = getTotalGemsAtTile(tx, ty)
if total > 0 then break end
end
for attempt = 1, repeats do
if total <= 0 or not checkworld() then break end
spawnGemsParticle(tx, ty, total)
if attempt < repeats then Sleep(800) end
end
end)
pendingParticleTiles[key] = nil
if not ok then log("`4[Visual Gems] Particle error: " .. tostring(err)) end
end)
end
function showchatgems()
if not checkworld() then return false end
runThread(function()
Sleep(1000)
if not checkworld() then return end
local amount = tonumber(cg) or 0
if amount <= 0 then return end
sendChatInput("Collected `#+" .. amount .. " `7Gems")
log("`9Gems `7Lu `#" .. amount .. "`7 y")
cg = 0
end)
return true
end
function ScanGemsParticle()
if not checkworld() then return end
local objects = GetObjectListSafe()
if type(objects) ~= "table" then return end
for _, obj in pairs(objects) do
if type(obj) == "table" and tonumber(obj.itemid) == 112 then
local px, py = objectPosition(obj)
if px and py then
local x = math.floor((px + 8) / 32)
local y = math.floor((py + 8) / 32)
triggerParticleAt(x, y, 0)
end
end
end
end

-- Start saved Gems Repeat only after its scan function is defined.
if gemsrepeat == true and type(runThread) == "function" then
runThread(function() repeatgems() end)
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
return sendChatInput(message)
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
local HiddenNames = {}
local HideAllNames = false
punchCollectBusy = false
punchCollectArmed = false
punchCollectArmPackets = 0
punchCollectArmedX = nil
punchCollectArmedY = nil
do
local okAll, savedAll = pcall(function() return prefGetSafe("_hide_all_names", false) end)
if okAll then HideAllNames = savedAll == true or savedAll == "1" end
local ok, saved = pcall(function() return prefGetSafe("_hidden_names", "") end)
if ok and type(saved) == "string" and saved ~= "" then
for line in saved:gmatch("[^\r\n]+") do
local clean = tostring(line):gsub("`.", ""):lower():match("^%s*(.-)%s*$")
if clean and clean ~= "" then HiddenNames[clean] = line end
end
end
end
local function saveHiddenNames()
local names = {}
for _, originalName in pairs(HiddenNames) do
if type(originalName) == "string" and originalName ~= "" then
names[#names + 1] = originalName:gsub("[\r\n]", " ")
end
end
table.sort(names, function(a, b) return a:lower() < b:lower() end)
local ok, err = pcall(function()
prefSetSafe("_hidden_names", table.concat(names, "\n"), false)
prefSetSafe("_hide_all_names", HideAllNames, false)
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
if HideAllNames or HiddenNames[hiddenKey] then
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
local OriginalNamesByNetId = {}
local function rememberOriginalPlayerName(netid, rawName)
netid = tonumber(netid)
if not netid or type(rawName) ~= "string" or rawName == "" then return nil end
local clean = getCleanName(rawName)
if clean == "[ HIDDEN ]" or clean == "[#HIDDENw]" or clean == "[`#HIDDEN`w]" then
return nil
end
OriginalNamesByNetId[netid] = clean
return clean
end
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
local me = getLocalPlayerSafe()
if me and tonumber(me.netid or me.netID) == tonumber(netid) then
return getCleanName(me.name)
end
return nil
end
local function cacheOriginalPlayerNames()
if not checkworld() then return end
local players = GetPlayerListSafe()
if type(players) == "table" then
for _, player in pairs(players) do
if type(player) == "table" then
rememberOriginalPlayerName(player.netid or player.netID, player.name)
end
end
end
local me = getLocalPlayerSafe()
if me then
rememberOriginalPlayerName(me.netid or me.netID or me.netId, me.name)
end
end
refreshHiddenNameTags = function()
if not checkworld() then return end
cacheOriginalPlayerNames()
local function restoreOne(netid, rawName)
netid = tonumber(netid)
if not netid then return end
local baseName = OriginalNamesByNetId[netid]
if not baseName or baseName == "" then
baseName = rememberOriginalPlayerName(netid, rawName)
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
local me = getLocalPlayerSafe()
if me then restoreOne(me.netid or me.netID or me.netId, me.name) end
end
local function applyCachedSpinNames()
if not checkworld() then
return
end
local players = GetPlayerListSafe()
if type(players) ~= "table" or next(players) == nil then return end
for _, player in pairs(players) do
if type(player) == "table" then
local netid = tonumber(player.netid or player.netID)
local rawName = player.name
if netid and type(rawName) == "string" and rawName ~= "" then
local baseName = OriginalNamesByNetId[netid] or getCleanName(rawName)
local cached = spinNumbersByName[normalizeSpinName(baseName)]
if cached and cached.number and checkworld() then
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
if checkworld() then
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
local startupPlayer = getLocalPlayerSafe()
local startupName = (type(startupPlayer) == "table" and startupPlayer.name) or "Player"
log("`9Hello, " .. tostring(startupName) .. " Welcome Back")
Sleep(500)
log("`#Ketik /proxy untuk melihat command.")
function openGazette()
local currentPlayer = getLocalPlayerSafe()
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
add_smalltext|`7Command reference. Type commands in chat.|
add_spacer|small|
add_label_with_icon|small|`wGENERAL & MENUS|left|3524|
add_textbox|`2/proxy `w- Open this command center|left|
add_textbox|`2/modmenu `w- Open feature menu|left|
add_textbox|`2/option `w- Open checklist settings|left|
add_textbox|`2/hidelevel `w- Toggle level-requirement text bubble hiding|left|
add_textbox|`2/setup `w- Open BTK / BJ setup|left|
add_textbox|`2/chat `w- Open chat prefix settings|left|
add_textbox|`2/spam `w- Open auto spam text settings|left|
add_textbox|`2/logs `w- Open world logs|left|
add_spacer|small|
add_label_with_icon|small|`wLOCKS & CURRENCY|left|242|
add_textbox|`9/daw `w- Drop all WL, DL and BGL|left|
add_textbox|`9/cd [AMOUNT] `w- Drop custom amount in WL value|left|
add_textbox|`9/dd [AMOUNT] `w- Drop custom amount in DL value|left|
add_textbox|`9/bal `w- Show lock balance|left|
add_textbox|`9/cv `w- Toggle auto BGL conversion|left|
add_textbox|`9/split [PERCENT] `w- Drop a percentage of total lock value|left|
add_textbox|`9/vdrop [ITEM_ID] [AMOUNT] `w- Drop an item by ID and amount|left|
add_textbox|`9/arroz [AMOUNT] `w- Drop Arroz|left|
add_textbox|`9/arroz1 [AMOUNT] / /arroz2 [AMOUNT] `w- Drop Arroz at saved position|left|
add_spacer|small|
add_label_with_icon|small|`wWORLD & MOVEMENT|left|3524|
add_textbox|`2/warp [DESTINATION] `w- Join world; destination may include a door ID|left|
add_textbox|`2/rejoin `w- Rejoin current or saved world|left|
add_textbox|`2/relog `w- Relog character|left|
add_textbox|`2/res `w- Respawn character|left|
add_textbox|`2/tp [X] [Y] `w- FindPath to tile coordinates|left|
add_textbox|`2/tp `w- Run take helper|left|
add_textbox|`2/checktile `w- Toggle tile checking|left|
add_textbox|`2/tb `w- Take block at tile|left|
add_textbox|`2/scanfloating `w- Open floating item scanner|left|
add_textbox|`2/scan `w- Toggle item scan on punch (opens only when items are found)|left|
add_textbox|`2/scanblock `w- Open world block scanner|left|
add_textbox|`2/growscan `w- Open GrowScan|left|
add_textbox|`2/nocollect `w- Toggle collect packet blocking|left|
add_textbox|`2/hideall / /unhideall `w- Hide or restore all player names|left|
add_textbox|`2/hide [PLAYER] / /unhide [PLAYER] `w- Hide or restore one player name; /hide list shows hidden names|left|
add_spacer|small|
add_label_with_icon|small|`wFASTDOOR & POSITION DETECTOR|left|758|
add_textbox|`2/vdoor `w- Toggle Air Vent Color ON/OFF|left|
add_textbox|`2/vwheel [ITEM_ID] / /vwheel off `w- Set local Roulette Wheel texture; no argument/off disables|left|
add_textbox|`2/fastdoor `w- Toggle automatic gateway open/close|left|
add_textbox|`2/wrench 1 `w- Toggle Fast Pull mode|left|
add_textbox|`2/wrench 2 `w- Toggle Fast Kick mode|left|
add_textbox|`2/wrench 3 `w- Toggle Fast World Ban mode|left|
add_textbox|`2/wrench off / /wrenchoff `w- Disable fast wrench actions|left|
add_textbox|`2/pullall `w- Pull all players|left|
add_textbox|`2/kickall `w- Kick all players|left|
add_textbox|`2/banall `w- Ban all players|left|
add_textbox|`2/setpull `w- Enable tile saving; punch tiles to save|left|
add_textbox|`2/pt `w- Toggle saved tile detector|left|
add_textbox|`2/ptlist / /listpt `w- List and mark saved tiles|left|
add_textbox|`2/clearpt `w- Clear saved detector tiles|left|
add_spacer|small|
add_label_with_icon|small|`wCSN / BETTING TOOLS|left|758|
add_textbox|`e/bet [AMOUNT] `w- Calculate bet and payout|left|
add_textbox|`e/settax [PERCENT] `w- Set tax percentage|left|
add_textbox|`e/dt `w- Drop tax|left|
add_textbox|`e/w1 [AMOUNT] / /w2 [AMOUNT] `w- Drop payout to saved position|left|
add_textbox|`e/gd `w- Drop payout using configured mode|left|
add_textbox|`e/pos1 / /pos2 `w- Save player positions|left|
add_textbox|`e/remove1 / /remove2 `w- Clear saved player positions|left|
add_textbox|`e/reme / /leme / /lewa `w- Change game mode|left|
add_spacer|small|
add_label_with_icon|small|`wVISUAL & PLAYER TOOLS|left|934|
add_textbox|`b/weather [ID] `w- Set visual weather (ID 1-61)|left|
add_textbox|`b/weather remove / /weather reset / /removeweather `w- Reset visual weather|left|
add_textbox|`b/weatherid `w- Open weather selector|left|
add_textbox|`b/blink `w- Toggle blinking skin|left|
add_textbox|`b/ame `w- Toggle Auto /me|left|
add_textbox|`b/acc `w- Toggle auto-accept access|left|
add_textbox|`b/crime `w- Toggle auto crime|left|
add_textbox|`b/gems `w- Run Visual Gems scan|left|
add_textbox|`b/punchgems `w- Toggle Punch Gems|left|
add_textbox|`b/gemsrepeat `w- Toggle Gems Repeat|left|
add_textbox|`b/zzz `w- Send collected gems count to chat|left|
add_spacer|small|
add_label_with_icon|small|`wUTILITY|left|7188|
add_textbox|`5/calc [EXPRESSION] `w- Calculate expression (example: /calc 10+20)|left|
add_textbox|`5/search [ITEM] `w- Search item names and IDs|left|
add_textbox|`5/sf [ITEM] `w- Search vending machines for an item|left|
add_spacer|small|
add_smalltext|`7Commands with [AMOUNT], [ID], [X/Y] or [PLAYER] require arguments.|
add_smalltext|`7Only commands supported by this script are listed here.|
add_spacer|small|
add_button|proxy_close|`9Close|
end_dialog|gazz|||
]]
dialog(gazette)
end
openGazette()
local savedRandomColor = prefGetSafe("spam_text_random_color", false)
local spamText = {
message = tostring(prefGetSafe("spam_text_message", "Hello World!")),
messages = {
tostring(prefGetSafe("spam_text_message_1", prefGetSafe("spam_text_message", "Hello World!")) or ""),
tostring(prefGetSafe("spam_text_message_2", "") or ""),
tostring(prefGetSafe("spam_text_message_3", "") or ""),
tostring(prefGetSafe("spam_text_message_4", "") or ""),
tostring(prefGetSafe("spam_text_message_5", "") or "")
},
index = 1,
pool = {},
randomOrder = toBool(prefGetSafe("spam_text_random_order", false), false),
interval = math.max(1000, tonumber(prefGetSafe("spam_text_interval", 3000)) or 3000),
randomColor = savedRandomColor == true or savedRandomColor == "1" or savedRandomColor == "true",
running = false
}
local function openSpamTextDialog()
local status = spamText.running and "`2RUNNING" or "`4STOPPED"
local d = [[
set_default_color|`o
add_label_with_icon|big|`bKou Project `w- Multi Text Chat|left|32|
add_spacer|small|
add_textbox|`7Isi sampai 5 pesan. Pesan dikirim bergantian lalu mengulang dari pesan pertama.|
]]
for i = 1, 5 do
local value = tostring(spamText.messages[i] or ""):gsub("[\r\n]", " "):gsub("|", "/")
d = d .. "add_text_input|spam_text_message_" .. i .. "|Message " .. i .. "|" .. value .. "|200|\n"
end
d = d .. "add_text_input|spam_text_interval|Interval (ms)|" .. tostring(spamText.interval) .. "|10|\n"
d = d .. "add_checkbox|spam_text_random_color|`wRandom Color Mode|" .. (spamText.randomColor and "1" or "0") .. "|\n"
d = d .. "add_checkbox|spam_text_enabled|`wEnable Auto Spam Text|" .. (spamText.running and "1" or "0") .. "|\n"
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
local fields = parseChecklistFields(packet)
local interval = tonumber(fields.spam_text_interval)
local enabled = fields.spam_text_enabled
local randomColor = fields.spam_text_random_color
local randomOrder = fields.spam_text_random_order
local button = fields.buttonClicked
for i = 1, 5 do
local value = fields["spam_text_message_" .. i]
if value ~= nil then spamText.messages[i] = value:gsub("[\r\n]", " ") end
end
spamText.message = spamText.messages[1] or spamText.message
spamText.index = 1
spamText.pool = {}
if interval then
spamText.interval = math.max(1000, math.floor(interval))
end
if button == "spam_text_save" or button == "Apply" then
spamText.randomColor = toBool(randomColor, false)
spamText.randomOrder = toBool(randomOrder, false)
local requestedRunning = toBool(enabled, false)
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
prefSetSafe("spam_text_message", spamText.message, false)
for i = 1, 5 do
prefSetSafe("spam_text_message_" .. i, spamText.messages[i] or "", false)
end
prefSetSafe("spam_text_interval", spamText.interval, false)
prefSetSafe("spam_text_random_color", spamText.randomColor, false)
prefSetSafe("spam_text_random_order", spamText.randomOrder, false)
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
-- Shared item metadata cache used by GrowScan, Item Search, and vend search.
local ItemSearch = {query = "", results = {}, cache = {}, maxId = 20000}
local function searchItemInfo(id)
    id = tonumber(id)
    if not id then return nil end
    local cached = ItemSearch.cache[id]
    if type(cached) == "table" then return cached end
    local ok, info = pcall(getItemInfoByID, id)
    if ok and type(info) == "table" and info.name and info.name ~= "" then
        ItemSearch.cache[id] = info
        return info
    end
end

local GS = {
floatingData = {},
blockData = {},
floatingTotal = 0,
blockTotal = 0,
floatingSearch = "",
blockSearch = "",
punchTileRows = {}
}
-- /scan: saat aktif, setiap tile yang dipukul menampilkan item drop di tile tersebut.
local gsPunchScanEnabled = false
local function gsItemName(id)
id = tonumber(id) or 0
local info = searchItemInfo(id)
return info and tostring(info.name) or ("Item " .. tostring(id))
end
local function gsShowPunchTileItems(tileX, tileY, itemData)
    local rows = {}
    local total = 0
    GS.punchTileRows = {}
    for id, entry in pairs(itemData or {}) do
        id = tonumber(id)
        local amount = type(entry) == "table" and (tonumber(entry.amount) or 0) or (tonumber(entry) or 0)
        if id and id > 0 and amount > 0 then
            local row = {id = id, amount = amount, name = gsItemName(id), objects = type(entry) == "table" and (entry.objects or {}) or {}}
            rows[#rows + 1] = row
            total = total + amount
        end
    end
    table.sort(rows, function(a, b)
        if a.amount == b.amount then return a.name:lower() < b.name:lower() end
        return a.amount > b.amount
    end)

    for i, row in ipairs(rows) do GS.punchTileRows[i] = row end
    local d = "set_default_color|`o\n"
        .. "set_bg_color|10, 10, 10, 180|\n"
        .. "set_border_color|180, 180, 180, 180|\n"
        .. "add_label_with_icon|big|`2GrowScan - Tile Items|left|6016|\n"
        .. "add_smalltext|Tile X: " .. tostring(tileX) .. "  Y: " .. tostring(tileY) .. "|\n"
        .. "add_smalltext|Total Amount: " .. tostring(total) .. "|\n"
        .. "add_smalltext|`7Tap an item to collect it.|\n"
        .. "add_spacer|small|\n"
    if #rows == 0 then
        d = d .. "add_textbox|`4Tidak ada floating item di tile ini.|left|\n"
    else
        for i, row in ipairs(rows) do
            local safeName = tostring(row.name):gsub("|", "/"):gsub("[\r\n]", " ")
            local label = safeName .. " : `w" .. tostring(row.amount) .. " `2- Collect"
            d = d .. "add_label_with_icon_button|small|" .. label
                .. "|left|" .. tostring(row.id) .. "|gs_collect_" .. tostring(i) .. "|\n"
        end
    end
    d = d .. "add_spacer|small|\n"
        .. "end_dialog|growscan_punch_tile||OK|\n"
        .. "add_quick_exit|\n"
    dialog(d)
end

local function gsCollectPunchTileRow(index)
    if not checkworld() then return false end
    local row = GS.punchTileRows[tonumber(index) or -1]
    if type(row) ~= "table" or type(row.objects) ~= "table" then return false end
    if type(SendPacketRaw) ~= "function" then
        ontext("`4[GrowScan] Collect API unavailable.")
        return true
    end
    local collected = 0
    for _, object in ipairs(row.objects) do
        if checkworld() then
            local objectId = tonumber(object.objectId)
            local x, y = tonumber(object.x), tonumber(object.y)
            if objectId and x and y then
                local ok = pcall(SendPacketRaw, false, {
                    type = 11,
                    value = objectId,
                    x = x,
                    y = y,
                    px = math.floor(x / 32),
                    py = math.floor(y / 32)
                })
                if ok then collected = collected + 1 end
            end
        end
    end
    ontext("`2[GrowScan] Collect request: `w" .. row.name .. " `7x" .. tostring(row.amount))
    return true
end

local function gsScanPunchedTile(tileX, tileY)
    if not gsPunchScanEnabled or not checkworld() then return false end
    tileX, tileY = tonumber(tileX), tonumber(tileY)
    if not tileX or not tileY or type(GetObjectListSafe) ~= "function" then return false end

    -- Use the same object-position bounds as Punch Collect; keep the object IDs
    -- so each row in the SF-style dialog can collect that exact floating item.
    local left, top = tileX * 32 - 5, tileY * 32 - 5
    local right, bottom = (tileX + 1) * 32 + 5, (tileY + 1) * 32 + 5
    local found, seen = {}, {}
    local ok, objects = pcall(GetObjectListSafe)
    if not ok or type(objects) ~= "table" then return false end

    for _, obj in pairs(objects) do
        if type(obj) == "table" then
            local objectId = tonumber(obj.id or obj.uid or obj.object_id)
            local pos = obj.pos
            local x = tonumber(obj.posX or obj.x or (type(pos) == "table" and (pos.x or pos.posX)))
            local y = tonumber(obj.posY or obj.y or (type(pos) == "table" and (pos.y or pos.posY)))
            if objectId and x and y and not seen[objectId] then
                if math.abs(x) < 1000 and math.abs(y) < 1000 then x, y = x * 32, y * 32 end
                if x >= left and x <= right and y >= top and y <= bottom then
                    seen[objectId] = true
                    local itemID = tonumber(obj.itemid or obj.itemID or obj.id_item or obj.itemId)
                    local amount = math.max(1, tonumber(obj.amount or obj.count) or 1)
                    if itemID and itemID > 0 then
                        local entry = found[itemID]
                        if not entry then entry = {amount = 0, objects = {}}; found[itemID] = entry end
                        entry.amount = entry.amount + amount
                        entry.objects[#entry.objects + 1] = {objectId = objectId, x = x, y = y}
                    end
                end
            end
        end
    end

    if next(found) == nil then return false end
    gsShowPunchTileItems(tileX, tileY, found)
    return true
end

local function gsScanPunchedTileRetry(tileX, tileY)
    if not gsPunchScanEnabled or not checkworld() then return end
    -- Object list kadang baru ter-update sesudah event punch; ulangi sebentar,
    -- tanpa membuka dialog kosong dan tanpa mengubah alur Punch Collect.
    runThread(function()
        for attempt = 1, 4 do
            if not gsPunchScanEnabled or not checkworld() then return end
            if gsScanPunchedTile(tileX, tileY) then return end
            if attempt < 4 then Sleep(100) end
        end
    end)
end

local function gsContains(value, query)
query = tostring(query or "")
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
local objects = GetObjectListSafe()
if type(objects) ~= "table" then return end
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
add_button|gs_floating|`9Floating Items|
add_button|gs_blocks|`9World Blocks|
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
.. "add_button|gs_search|`9Search|\n"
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
.. "add_button|gs_back|`9Back|\n"
.. "end_dialog|growscan_" .. kind .. "|||\n"
.. "add_quick_exit|\n"
dialog(d)
end
local function showGrowScan(kind)
local ok, err
if kind == "main" then ok, err = pcall(gsShowMain)
else ok, err = pcall(gsShowList, kind) end
if not ok then log("`4[GrowScan] " .. tostring(kind) .. " dialog error: " .. tostring(err)) end
return ok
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
elseif dialogName == "growscan_punch_tile" then
local collectIndex = button:match("^gs_collect_(%d+)$")
if collectIndex then
    gsCollectPunchTileRow(collectIndex)
    return true
end
return false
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
local function showItemSearch(query)
    query = tostring(query or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
    if query == "" then
        ontext("`4Usage: /search item name")
        return
    end
    ItemSearch.query, ItemSearch.results = query, {}
    local function scan()
        local results = {}
        for id = 1, ItemSearch.maxId do
            local info = ItemSearch.cache[id]
            if info == nil then
                info = searchItemInfo(id) or false
                ItemSearch.cache[id] = info
            end
            if type(info) == "table" then
                local name = tostring(info.name or "")
                if not name:lower():match("%sseed$") and gsContains(name, query) then
                    results[#results + 1] = {id = id, info = info}
                end
            end
        end
        ItemSearch.results = results
        local d = "set_default_color|`o\n"
            .. "set_bg_color|10, 10, 10, 180|\n"
            .. "set_border_color|180, 180, 180, 180|\n"
            .. "add_label_with_icon|big|`2Item Search: `w" .. query .. "|left|6016|\n"
            .. "add_smalltext|`7Results: `2" .. #results .. "|\nadd_spacer|small|\n"
        if #results == 0 then
            d = d .. "add_textbox|`4No matching items found.|left|\n"
        else
            for i, row in ipairs(results) do
                local name = tostring(row.info.name):gsub("|", "/"):gsub("[\r\n]", " ")
                d = d .. "add_button_with_icon|itemsearch_" .. i .. "|" .. name .. "|static|" .. row.id .. "|\n"
            end
        end
        d = d .. "add_spacer|small|\nend_dialog|item_search|||\nadd_quick_exit|"
        dialog(d)
    end
    if type(runThread) == "function" then
        runThread(scan)
    else
        scan()
    end
end

local function showItemSearchInfo(id)
    id = tonumber(id)
    local info = id and searchItemInfo(id)
    if type(info) ~= "table" then return false end

    local function field(...)
        for i = 1, select("#", ...) do
            local value = info[select(i, ...)]
            if value ~= nil then return tostring(value) end
        end
        return "0"
    end

    local name = tostring(info.name or ("Item " .. id)):gsub("|", "/"):gsub("[\r\n]", " ")
    local seedId = tonumber(info.seedID or info.seedId or info.seed_id or info.seed)
    if not seedId and type(findItemID) == "function" then
        local ok, found = pcall(findItemID, name .. " Seed")
        if ok then seedId = tonumber(found) end
    end

    local d = "set_default_color|`o\n"
        .. "set_bg_color|10, 10, 10, 180|\n"
        .. "set_border_color|180, 180, 180, 180|\n"
        .. "add_label_with_icon|big|" .. name .. "|left|" .. id .. "|\n"
        .. "add_spacer|small|\n"
        .. "add_textbox|Item ID : " .. id .. "|left|\n"
        .. "add_textbox|Item Rarity : " .. field("rarity") .. "|left|\n"
        .. "add_textbox|Item Type : " .. field("type", "itemType") .. "|left|\n"
        .. "add_textbox|GrowTime : " .. field("growTime", "growtime") .. "|left|\n"
        .. "add_textbox|BreakHits : " .. field("breakHits", "breakhits") .. "|left|\n"
        .. "add_textbox|Clothing Type : " .. field("clothingType", "clothingtype") .. "|left|\n"
        .. (seedId and ("add_textbox|Seed ID : " .. seedId .. "|left|\n") or "")
        .. "add_spacer|small|\nadd_button|itemsearch_back|`9Back|\n"
        .. "end_dialog|item_search_info|||\nadd_quick_exit|"
    dialog(d)
    return true
end

local function handleItemSearchDialog(str)
    if not str:find("action|dialog_return", 1, true) then return false end
    local name = str:match("dialog_name|([^\r\n]*)") or ""
    if name == "item_search" then
        local button = str:match("buttonClicked|([^\r\n]*)") or ""
        local index = tonumber(button:match("^itemsearch_(%d+)$"))
        if index and ItemSearch.results[index] then
            return showItemSearchInfo(ItemSearch.results[index].id)
        end
        return true
    elseif name == "item_search_info" then
        local button = str:match("buttonClicked|([^\r\n]*)") or ""
        if button == "itemsearch_back" then
            showItemSearch(ItemSearch.query)
        end
        return true
    end
    return false
end


-- Search vending machines in the current world: /sf <item name>
local SF = {query = "", results = {}, running = false}

local function sfSearch(query)
query = tostring(query or ""):lower():match("^%s*(.-)%s*$") or ""
if query == "" then ontext("`4Usage: /sf item name"); return end
if not checkworld() then ontext("`4[SF] You must be inside a world."); return end
if SF.running then ontext("`4[SF] Search is already running."); return end

SF.query, SF.results, SF.running = query, {}, true
runThread(function()
    local ok, err = pcall(function()
        local tiles = getTiles()
        if type(tiles) ~= "table" then error("World tile data unavailable") end

        local results = {}
        for _, tile in pairs(tiles) do
            if not checkworld() then return end
            local extra = type(tile) == "table" and tile.extra
            local id = type(extra) == "table" and tonumber(extra.vend_item) or 0
            if id and id > 0 then
                local name = "Item " .. id
                if type(gsItemName) == "function" then
                    local found, value = pcall(gsItemName, id)
                    if found and value and tostring(value) ~= "" then name = tostring(value) end
                end
                if gsContains(name, query) then
                    results[#results + 1] = {
                        x = tonumber(tile.x) or 0, y = tonumber(tile.y) or 0,
                        id = id, name = name, price = tonumber(extra.vend_price) or 0
                    }
                end
            end
        end

        local player = getLocalPlayerSafe()
        local px = player and (tonumber(player.posX) or 0) / 32 or 0
        local py = player and (tonumber(player.posY) or 0) / 32 or 0
        for _, row in ipairs(results) do
            local dx, dy = row.x - px, row.y - py
            row.distance = dx * dx + dy * dy
        end
        table.sort(results, function(a, b) return a.distance < b.distance end)
        SF.results = results

        local d = "set_default_color|`o\n"
            .. "set_bg_color|10, 10, 10, 180|\n"
            .. "set_border_color|180, 180, 180, 180|\n"
            .. "add_label_with_icon|big|`2Vend Search: `w" .. query .. "|left|2978|\n"
            .. "add_textbox|`wFound: `2" .. #results .. " vend(s) `7- nearest first|left|\n"
            .. "add_spacer|small|\n"

        if #results == 0 then
            d = d .. "add_textbox|`4No vend found selling this item.|left|\n"
        else
            for i, row in ipairs(results) do
                local price = row.price > 0 and (row.price .. " WL")
                    or (row.price < 0 and (math.abs(row.price) .. " items/WL") or "Not for sale")
                local label = "`w" .. tostring(row.name):gsub("|", "/"):gsub("[%c]", " ")
                    .. " `2" .. price .. " `7(" .. row.x .. "," .. row.y .. ")"
                d = d .. "add_label_with_icon_button|small|" .. label
                    .. "|left|" .. row.id .. "|sf_item_" .. i .. "|\n"
            end
        end
        d = d .. "add_spacer|small|\nend_dialog|sf_results|||\nadd_quick_exit|"
        dialog(d)
    end)
    SF.running = false
    if not ok then
        log("`4[SF] " .. tostring(err))
        ontext("`4[SF] Failed to open search. Check log for details.")
    end
end)
end

local function sfShowPath(x, y)
    if not checkworld() or type(runThread) ~= "function" or type(sendPacketRaw) ~= "function" then return false end
    x, y = tonumber(x), tonumber(y)
    if not x or not y then return false end

    local player = getLocalPlayerSafe()
    if not player then return false end
    local px = math.floor((tonumber(player.posX) or -32) / 32)
    local py = math.floor((tonumber(player.posY) or -32) / 32)
    if px < 0 or py < 0 then return false end

    local dx, dy = math.abs(x - px), math.abs(y - py)
    local sx, sy = px < x and 1 or -1, py < y and 1 or -1
    local err, cx, cy, points = dx - dy, px, py, {}
    while true do
        points[#points + 1] = {x = cx, y = cy}
        if cx == x and cy == y then break end
        local e2 = 2 * err
        if e2 > -dy then err, cx = err - dy, cx + sx end
        if e2 < dx then err, cy = err + dx, cy + sy end
    end

    -- Repeat the complete player-to-vend trail 20 times, not just 20 total points.
    runThread(function()
        local ok, errMsg = pcall(function()
            for pass = 1, 20 do
                if not checkworld() then return end
                for _, point in ipairs(points) do
                    if not checkworld() then return end
                    sendPacketRaw(true, {
                        type = 17,
                        x = point.x * 32 + 16,
                        y = point.y * 32 + 16,
                        xspeed = 0,
                        yspeed = 88
                    })
                end
                if pass < 20 then Sleep(800) end
            end
        end)
        if not ok and type(log) == "function" then
            log("`4[SF] Particle error: " .. tostring(errMsg))
        end
    end)
    return true
end

local function sfHandleDialog(str)
    if not str:find("action|dialog_return", 1, true) then return false end
    local name = str:match("dialog_name|([^\r\n]*)") or ""
    if name ~= "sf_results" then return false end
    local button = (str:match("buttonClicked|([^\r\n]*)") or ""):gsub("^%s+", ""):gsub("%s+$", "")
    local index = tonumber(button:match("^sf_item_(%d+)$"))
    local row = index and SF.results[index]
    if row then
        local price = row.price > 0 and (row.price .. " WL each")
            or (row.price < 0 and (math.abs(row.price) .. " items per WL") or "Not for sale")
        local marked = sfShowPath(row.x, row.y)
        ontext("`2[SF] `w" .. row.name .. " `7at `w" .. row.x .. "," .. row.y .. " `7- `w" .. price)
        log("`2[SF] " .. row.name .. " | ID " .. row.id .. " | X " .. row.x .. " Y " .. row.y .. " | " .. price .. (marked and " | Path shown" or " | Path failed"))
    end
    return true
end

local DropTaskBusy = false
local function runDropTask(label, callback, threaded)
if DropTaskBusy then
ontext("`4[ DROP BUSY ] Another drop operation is still running.")
return false
end
if type(callback) ~= "function" then return false end
local function execute()
local ok, err = pcall(callback)
DropTaskBusy = false
if not ok then
log("`4[Drop] " .. tostring(label) .. " error: " .. tostring(err))
ontext("`4Drop " .. tostring(label) .. " failed.")
end
return ok
end
DropTaskBusy = true
if threaded then
local ok = type(runThread) == "function" and pcall(runThread, execute)
if not ok then DropTaskBusy = false; return false end
return true
end
return execute()
end

local currencyModes = {
DL = {
unit = "DL", label = "DD",
items = {{id = 7188, value = 100, label = "BGL"}, {id = 1796, value = 1, label = "DL"}},
},
WL = {
unit = "WL", label = "CD",
items = {{id = 7188, value = 10000, label = "BGL"}, {id = 1796, value = 100, label = "DL"}, {id = 242, value = 1, label = "WL"}},
}
}

local function runPayoutTask(label, mode)
return runDropTask(label, function() return execute_payout(mode) end, true)
end
local function getCurrencyPlan(target, mode)
local config = currencyModes[mode]
if not config then return 0, {}, target, {} end
local balances, entries, remaining, total = getLockBalances(), {}, target, 0
for _, item in ipairs(config.items) do
 total = total + (balances[item.id] or 0) * item.value
end
for _, item in ipairs(config.items) do
local count = math.min(math.floor(remaining / item.value), balances[item.id])
entries[#entries + 1] = {id = item.id, amount = count, label = item.label}
remaining = remaining - count * item.value
end
return total, entries, remaining, balances
end

local function waitForConversion(fromID, toID, beforeFrom, beforeTo)
for _ = 1, 40 do
if not checkworld() then return false end
if (tonumber(inv(fromID)) or 0) < beforeFrom and (tonumber(inv(toID)) or 0) > beforeTo then return true end
if type(Sleep) ~= "function" then return false end
Sleep(50)
end
return false
end

dropCurrencyAmount = function(target, mode, silent)
target = math.floor(tonumber(target) or 0)
local config = currencyModes[mode]
if not config or target <= 0 or not checkworld() then return false end
local total, entries, remaining, balances = getCurrencyPlan(target, mode)
if total < target then
ontext("`4" .. config.label .. " cancelled: need " .. target .. " " .. config.unit .. ", available " .. total .. " " .. config.unit .. ".")
log("`4[" .. config.label .. "] Insufficient currency balance.")
return false
end
while remaining > 0 do
local source, destination, beforeFrom, beforeTo
for i = 1, #config.items - 1 do
local item = config.items[i]
local available = balances[item.id] or 0
if available > entries[i].amount then
source, destination = item, config.items[i + 1]
beforeFrom, beforeTo = available, balances[destination.id] or 0
break
end
end
if not source then
ontext("`4" .. config.label .. " paused: no higher-value lock is available to convert.")
log("`4[" .. config.label .. "] Conversion source unavailable.")
return false
end
if not checkworld() or not wear(source.id) then
ontext("`4" .. config.label .. " paused: conversion could not be started.")
log("`4[" .. config.label .. "] Conversion could not be started.")
return false
end
if not waitForConversion(source.id, destination.id, beforeFrom, beforeTo) then
ontext("`4" .. config.label .. " paused: conversion was not confirmed.")
log("`4[" .. config.label .. "] Conversion was not confirmed.")
return false
end
total, entries, remaining, balances = getCurrencyPlan(target, mode)
end
local ok, sent = dropMultipleImmediate(entries)
local parts = {}
if ok then
for _, entry in ipairs(entries) do
local dropped = sent[entry.id] or 0
if dropped ~= entry.amount then ok = false end
if dropped > 0 then parts[#parts + 1] = tostring(dropped) .. " " .. entry.label end
end
end
if ok then
if not silent then notifyDropSummary(parts) end
return true, entries
end
ontext("`4" .. config.label .. " failed: one or more drop packets could not be sent.")
log("`4[" .. config.label .. "] Drop packet send failed.")
return false
end

fast = {
pull = false,
kick = false,
ban = false,
set_mode = false,
enabled = false,
tiles = {},
detected = {},
previous = {},
internal_wrench = false,
suppress_popup_ids = {}
}
function fast.set_action(action)
fast.pull = action == "pull"
fast.kick = action == "kick"
fast.ban = action == "worldban"
end
function fast.get_action()
if fast.pull then return "pull" end
if fast.kick then return "kick" end
if fast.ban then return "worldban" end
end
function fast.reset()
fast.detected = {}
fast.previous = {}
end
function fast.notify(message)
if type(ontext) == "function" then pcall(ontext, message) end
if type(log) == "function" then pcall(log, message) end
end
function fast.label(action)
return ({pull = "PULL", kick = "KICK", worldban = "WORLD BAN"})[action]
or tostring(action or "ACTION"):upper()
end
function fast.show_action(action, id)
local name = getPlayerName(tonumber(id))
if type(name) ~= "string" or name == "" then name = "Unknown" end
local verb = ({pull = "Pulling", kick = "Kicking", worldban = "Banning"})[action]
or "Action"
if type(ontext) == "function" then
ontext("`9" .. verb .. " `w: " .. name)
end
end
function fast.my_id()
local player = getLocalPlayerSafe()
return player and tonumber(player.netID or player.netid) or nil
end
function fast.send(id, action)
id = tonumber(id)
if not id or not action or not checkworld() then return false end
local myID = fast.my_id()
if not myID or id == myID then return false end
fast.suppress_popup_ids[id] = true
fast.internal_wrench = true
pcall(SendPacket, 2, "action|wrench\n|netid|" .. id)
fast.internal_wrench = false
return pcall(SendPacket, 2,
"action|dialog_return\n" ..
"dialog_name|popup\n" ..
"netID|" .. id .. "|\n" ..
"netID|" .. id .. "|\n" ..
"buttonClicked|" .. action)
end
function fast.all(action)
if not checkworld() then
fast.notify("`4[FAST ACTION] `wMasuk world terlebih dahulu.")
return
end
local myID = fast.my_id()
if not myID then
fast.notify("`4[FAST ACTION] `wNetID sendiri tidak ditemukan.")
return
end
local players = GetPlayerListSafe()
if type(players) ~= "table" then
fast.notify("`4[FAST ACTION] `wDaftar player world tidak tersedia.")
return
end
local targets, seen = {}, {}
for _, player in pairs(players) do
if type(player) == "table" then
local id = tonumber(player.netID or player.netid or player.net_id)
if id and id > 0 and id ~= myID and not seen[id] then
seen[id] = true
targets[#targets + 1] = id
end
end
end
if #targets == 0 then
fast.notify("`4[FAST ACTION] `wTidak ada player lain di world.")
return
end
local sent, failed, completed = 0, 0, 0
local total = #targets
local function finishOne(ok)
if ok then
sent = sent + 1
else
failed = failed + 1
end
completed = completed + 1
if completed >= total then
local notification = action == "pull" and "`9Pull All Complete `w: `2"
or action == "kick" and "`4Kick `9All Complete `w: `2"
or "`4Ban `9All Complete `w: `2"
fast.notify(notification .. tostring(sent))
end
end
local function processTarget(id)
if not checkworld() or fast.my_id() ~= myID then
finishOne(false)
return
end
finishOne(fast.send(id, action))
end
if type(runThread) == "function" then
for _, id in ipairs(targets) do
local targetID = id
local ok = pcall(runThread, function()
local success, result = pcall(processTarget, targetID)
if not success then
log("`4[FAST ACTION THREAD] " .. tostring(result))
finishOne(false)
end
end)
if not ok then
finishOne(false)
end
end
else
for _, id in ipairs(targets) do
processTarget(id)
end
end
end
local function fast_bounds(tile)
local x = (tile.x + 0.5) * 32
local y = (tile.y + 0.5) * 32
return x - 24, x + 24, y - 24, y + 24
end
local function fast_inside(x, y, tile)
local left, right, top, bottom = fast_bounds(tile)
return x >= left and x <= right and y >= top and y <= bottom
end
local function fast_crosses(x1, y1, x2, y2, tile)
local left, right, top, bottom = fast_bounds(tile)
local dx, dy = x2 - x1, y2 - y1
local tMin, tMax = 0, 1
local function clip(p, q)
if p == 0 then return q >= 0 end
local r = q / p
if p < 0 then
if r > tMax then return false end
if r > tMin then tMin = r end
else
if r < tMin then return false end
if r < tMax then tMax = r end
end
return true
end
return clip(-dx, x1 - left)
and clip(dx, right - x1)
and clip(-dy, y1 - top)
and clip(dy, bottom - y1)
and tMin <= tMax
end
function fast.detect(pkt)
if not fast.enabled or not checkworld() then return end
local id = tonumber(pkt.netid or pkt.netID or pkt.net_id)
local myID = fast.my_id()
local x = tonumber(pkt.x or pkt.posX or pkt.posx)
local y = tonumber(pkt.y or pkt.posY or pkt.posy)
if not id or id <= 0 or id == myID or not x or not y or x < 0 or y < 0 then
return
end
local last = fast.previous[id]
local current = {}
for i, tile in ipairs(fast.tiles) do
local key = id .. "_" .. tile.x .. "_" .. tile.y
local inside = fast_inside(x, y, tile)
local crossed = last and fast_crosses(last.x, last.y, x, y, tile)
if inside or crossed then
current[key] = true
if not fast.detected[key] then
fast.detected[key] = true
local action = fast.get_action() or "pull"
if fast.send(id, action) then
fast.show_action(action, id)
end
end
end
end
fast.previous[id] = {x = x, y = y}
local prefix = id .. "_"
for key in pairs(fast.detected) do
if key:sub(1, #prefix) == prefix and not current[key] then
fast.detected[key] = nil
end
end
end
-- Monitoring preferences and overlay state.
modsOnlineMonitor = prefBool("mods_online_monitor", false)
fpsMonitor = prefBool("fps_monitor", false)
pingMonitor = prefBool("ping_monitor", false)
modsOnlineLines = modsOnlineLines or {}
modsRefreshWaiting = false
modsCaptureActive = false
modsLastRefresh = 0
monitorModsPosX = tonumber(prefGetSafe("monitor_mods_x", 930)) or 930
monitorModsPosY = tonumber(prefGetSafe("monitor_mods_y", 50)) or 50
monitorStatsPosX = tonumber(prefGetSafe("monitor_stats_x", 930)) or 930
monitorStatsPosY = tonumber(prefGetSafe("monitor_stats_y", 118)) or 118


function hook(packetType, str, packet)
str = tostring(str or "")
-- FastDoor is handled by the OnVariant dialog hook below.
if packetType == 2
and str:find("buttonClicked|gs_back", 1, true) then
gsShowMain()
return true
end
if packetType == 2 and str:find("dialog_name|hotkeys_studio", 1, true) then
local values = {}
for i = 1, HOTKEYS_MAX do
local label = str:match("hk_label_" .. i .. "|([^\n]*)") or ""
local command = str:match("hk_command_" .. i .. "|([^\n]*)") or ""
values[i] = {
label = label:gsub("\r", ""):gsub("|.*$", ""):gsub("^%s*(.-)%s*$", "%1"),
command = command:gsub("\r", ""):gsub("|.*$", ""):gsub("^%s*(.-)%s*$", "%1")
}
end
local removeIndex = tonumber(str:match("buttonClicked|hk_remove_(%d+)"))
if removeIndex and removeIndex >= 1 and removeIndex <= HOTKEYS_MAX then
for i = 1, HOTKEYS_MAX do
if i == removeIndex then
values[i] = {label = "", command = ""}
end
hotkeySlots[i] = values[i]
prefSetSafe("hotkey_label_" .. i, values[i].label, false)
prefSetSafe("hotkey_command_" .. i, values[i].command, false)
end
pcall(function() pref:save() end)
rebuildHotkeysModule()
ontext("`4[ HOTKEYS ] Shortcut " .. removeIndex .. " removed.")
showHotkeysStudio()
return true
end
if str:find("buttonClicked|hk_save", 1, true) then
for i = 1, HOTKEYS_MAX do
if values[i].command ~= "" and values[i].command:sub(1, 1) ~= "/" then
values[i].command = "/" .. values[i].command
end
hotkeySlots[i] = values[i]
prefSetSafe("hotkey_label_" .. i, values[i].label, false)
prefSetSafe("hotkey_command_" .. i, values[i].command, false)
end
local saveOk = pcall(function()
pref:save()
end)
rebuildHotkeysModule()
if saveOk then
ontext("`2[ HOTKEYS ] Shortcuts saved.")
else
ontext("`4[ HOTKEYS ] Failed to save preferences.")
end
return true
elseif str:find("buttonClicked|hk_clear_all", 1, true) then
for i = 1, HOTKEYS_MAX do
hotkeySlots[i] = {label = "", command = ""}
prefSetSafe("hotkey_label_" .. i, "", false)
prefSetSafe("hotkey_command_" .. i, "", false)
end
pcall(function() pref:save() end)
rebuildHotkeysModule()
ontext("`4[ HOTKEYS ] All shortcuts cleared.")
showHotkeysStudio()
return true
end
end
str = tostring(str or "")
local chatInput = nil
if str:find("action|input", 1, true) then
chatInput = str:match("action|input\n|text|([^\r\n]*)")
or str:match("action|input\r\n|text|([^\r\n]*)")
or str:match("action|input\ntext|([^\r\n]*)")
or str:match("action|input\r\ntext|([^\r\n]*)")
end
local input = tostring(chatInput or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
if packetType == 2 and input:match("^/search%s+") then
    showItemSearch(input:match("^/search%s+(.+)$"))
    return true
end
if packetType == 2 and input:match("^/sf%s+") then
    sfSearch(input:match("^/sf%s+(.+)$"))
    return true
end
if packetType == 2 and sfHandleDialog(str) then
    return true
end
if packetType == 2 and handleItemSearchDialog(str) then
    return true
end
if packetType == 2 and (input == "/vwheel" or input:match("^/vwheel%s+")) then
    local arg = input:match("^/vwheel%s+(%S+)$")
    if not arg then
        vwheelId = 0
    elseif arg == "off" or arg == "0" then
        vwheelId = 0
    else
        local id = tonumber(arg)
        if not id or id < 1 then
            ontext("`4Usage: /vwheel [ITEM_ID] or /vwheel off")
            return true
        end
        vwheelId = math.floor(id)
    end
    prefSetSafe("vwheel_id", vwheelId, false)
    pref:save()
    if vwheelId > 0 then
        vwheelTiles = {}
        scanVWheel()
        ontext("`2[VWHEEL] Roulette visual changed to item " .. vwheelId)
        log("`2[VWHEEL] Roulette visual changed to item " .. vwheelId)
    else
        if checkworld() then
            for _, pos in pairs(vwheelTiles) do
                local tile = getTile(pos.x, pos.y)
                if tile then pcall(setFg, tile, 758) end
            end
        end
        vwheelTiles = {}
        vwheelWorld = nil
        ontext("`4[VWHEEL] OFF")
        log("`4[VWHEEL] OFF")
    end
    return true
end
if packetType == 2 and input == "/vdoor" then
    airventColorEnabled = not airventColorEnabled
    prefSetSafe("vdoor_enabled", airventColorEnabled, false)
    pref:save()
    if airventColorEnabled then
        airventColorWorld = nil
        scanAirvents()
        ontext("`9[ VENT COLOR ] `2ON")
        log("`9[ VENT COLOR ] `2ON")
    else
        airventColorCache = {}
        airventColorWorld = nil
        ontext("`9[ VENT COLOR ] `4OFF")
        log("`9[ VENT COLOR ] `4OFF")
    end
    return true
end
if packetType == 2 and input == "/fastdoor" then
    fastdoor_enabled = not fastdoor_enabled
    ontext("`9[ FASTDOOR ] " .. (fastdoor_enabled and "`2ON - Wrench a door" or "`4OFF"))
    return true
end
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
if packetType == 2 and input == "/hidelevel" then
    hideLevelEnabled = not hideLevelEnabled
    prefSetSafe("hide_level_enabled", hideLevelEnabled)
    ontext("`9HIDE LEVEL BUBBLE: " .. (hideLevelEnabled and "`2ON" or "`4OFF"))
    log("`9HIDE LEVEL BUBBLE: " .. (hideLevelEnabled and "`2ON" or "`4OFF"))
    return true
end
if packetType == 2 and input == "/scan" then
    gsPunchScanEnabled = not gsPunchScanEnabled
    local status = gsPunchScanEnabled and "`2ON - Punch tile untuk melihat item" or "`4OFF"
    ontext("`9[ GROWSCAN ] " .. status)
    log("`9[ GROWSCAN ] " .. status)
    return true
end
if packetType == 2 then
if input == "/pullall" then
fast.all("pull")
return true
elseif input == "/kickall" then
fast.all("kick")
return true
elseif input == "/banall" then
fast.all("worldban")
return true
end
fast.cmd = input:match("^/wrench%s+(%S+)$")
if fast.cmd == "1" or fast.cmd == "2" or fast.cmd == "3" then
fast.choice = fast.cmd == "1" and "pull"
or fast.cmd == "2" and "kick" or "worldban"
if fast.get_action() == fast.choice then
fast.set_action(nil)
fast.notify("`9WRENCH " ..
fast.label(fast.choice) .. " : `4OFF")
else
fast.set_action(fast.choice)
fast.notify("`9WRENCH " ..
fast.label(fast.choice) .. " : `2ON")
end
return true
elseif fast.cmd == "off" or input == "/wrenchoff" then
fast.set_action(nil)
fast.notify("`9WRENCH ALL ACTIONS : `4OFF")
return true
elseif input == "/pt" then
fast.enabled = not fast.enabled
fast.reset()
fast.notify("`9POS PULL : " ..
(fast.enabled and "`2ON" or "`4OFF"))
return true
elseif input == "/setpull" then
fast.set_mode = not fast.set_mode
fast.notify("`9SET PULL : " ..
(fast.set_mode and "`2ON - Punch tiles to save" or "`4OFF"))
return true
elseif input == "/clearpt" then
fast.tiles = {}
fast.reset()
return true
elseif input == "/ptlist" or input == "/listpt" then
if #fast.tiles == 0 then
fast.notify("`4No position tiles have been saved.")
return true
end
local savedTiles = {}
for i, tile in ipairs(fast.tiles) do
local x, y = tonumber(tile.x), tonumber(tile.y)
if x and y and x >= 0 and y >= 0 then
savedTiles[#savedTiles + 1] = {x = x, y = y}
end
end
if #savedTiles == 0 then
fast.notify("`4No valid position tiles have been saved.")
return true
end
fast.notify("`9SHOWING ALL SET PULL TILES `w(" .. #savedTiles .. ")")
for i, tile in ipairs(savedTiles) do
local line = "`9Tile " .. i .. " `w- X: `2" ..
tostring(tile.x) .. " `wY: `2" .. tostring(tile.y)
if type(log) == "function" then pcall(log, line) end
end
for _, tile in ipairs(savedTiles) do
if not checkworld() then break end
setPullListMarker(tile.x, tile.y)
end
return true
end
end
if packetType == 2 and not fast.internal_wrench
and str:find("action|wrench", 1, true) then
local id = str:match("[Nn][Ee][Tt][Ii][Dd]%s*|%s*(%d+)")
or str:match("|netid|(%d+)")
local action = fast.get_action()
if id and action then
if fast.send(id, action) then
fast.show_action(action, id)
end
end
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
if packetType == 2 and chatInput and input == "/nocollect" then
NoCollect = not NoCollect
if NoCollect then
log("`2[No Collect] `wON - packet 11 diblokir, item tidak akan di-take.")
if type(ontext) == "function" then ontext("`2[ NO COLLECT ] ENABLED") end
else
log("`4[No Collect] `wOFF - packet 11 kembali diizinkan.")
if type(ontext) == "function" then ontext("`4[ NO COLLECT ] DISABLED") end
end
return true
end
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
HideAllNames = true
saveHiddenNames()
invalidateNameDisplayCache()
if refreshHiddenNameTags then pcall(refreshHiddenNameTags) end
log("`2[Hide Name] `wSemua nametag di world disembunyikan.")
end
return true
end
if unhideAllCommand then
HideAllNames = false
for hiddenKey in pairs(HiddenNames) do
HiddenNames[hiddenKey] = nil
end
cacheOriginalPlayerNames()
saveHiddenNames()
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
for hiddenName in pairs(HiddenNames) do
found = true
log("`7- `w" .. hiddenName)
end
if HideAllNames then log("`7- `wALL PLAYERS (Hide All ON)") end
if not found and not HideAllNames then log("`7No names are hidden.") end
elseif hideTarget ~= "" then
local key = hideTarget:gsub("`.", ""):lower():match("^%s*(.-)%s*$") or hideTarget:lower()
HiddenNames[key] = hideTarget
saveHiddenNames()
invalidateNameDisplayCache()
if refreshHiddenNameTags then pcall(refreshHiddenNameTags) end
log("`2[Hide Name] `w" .. hideTarget .. " `2will appear as [ HIDDEN ].")
end
return true
end
if unhideTarget then
unhideTarget = unhideTarget:gsub("^%s*(.-)%s*$", "%1")
local key = unhideTarget:gsub("`.", ""):lower():match("^%s*(.-)%s*$") or unhideTarget:lower()
if HiddenNames[key] then
HiddenNames[key] = nil
saveHiddenNames()
invalidateNameDisplayCache()
if refreshHiddenNameTags then pcall(refreshHiddenNameTags) end
log("`2[Hide Name] `w" .. unhideTarget .. " `2is no longer hidden.")
else
log("`4[Hide Name] `wName is not in the hidden list.")
end
return true
end
end
local isFloatingButton = str:find("buttonClicked|scan_floating", 1, true)
or str:find("|scan_floating|", 1, true)
or str:find("scan_floating", 1, true)
local isBlockButton = str:find("buttonClicked|scan_block", 1, true)
or str:find("|scan_block|", 1, true)
or str:find("scan_block", 1, true)
local scanKind = (isFloatingButton or cmd("/scanfloating")) and "floating"
    or (isBlockButton or cmd("/scanblock")) and "blocks"
if scanKind then
if scanKind == "floating" then GS.floatingSearch = "" else GS.blockSearch = "" end
showGrowScan(scanKind)
return true
end
if packetType == 2 and cmd("/growscan") then
showGrowScan("main")
return true
end
if str:find("buttonClicked|growscan_open", 1, true) then
showGrowScan("main")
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
if checkworld() and packetType == 2 and not chatPrefixSending and chatInput and input ~= ""
and input:sub(1, 1) ~= "/"
and (chatAutoMeEnabled or (chatPrefixEnabled and chatPrefixText ~= ""
and (chatPrefixLeft or chatPrefixRight))) then
local output = chatInput
if chatPrefixEnabled and chatPrefixText ~= ""
and (chatPrefixLeft or chatPrefixRight) then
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
if chatAutoMeEnabled then
output = "/me " .. output
end
chatPrefixSending = true
local ok, err = pcall(function()
sendChatInput(output)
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
local weatherList = {
{1, "Beach Blast", 830},
{2, "Night", 934},
{3, "Arid", 946},
{4, "No Weather", 932},
{5, "Rainy", 984},
{6, "Harvest Moon", 1060},
{7, "Mars", 1136},
{8, "Spooky", 1210},
{9, "Growganoth", 4150},
{10, "Nothingness", 1490},
{11, "Snowy", 1364},
{12, "Growch", 934},
{13, "Growch Active", 934},
{14, "Sea", 1532},
{15, "Star", 1750},
{16, "Night", 934},
{17, "Night", 2046},
{18, "Party", 2284},
{19, "Pineapple", 2744},
{20, "Snowy Night", 3252},
{21, "Spring", 3446},
{22, "Wolf", 3534},
{23, "No Weather", 932},
{24, "Heatwave Purple", 2260},
{25, "Heatwave Orange", 2254},
{26, "Heatwave Green", 2258},
{27, "Heatwave Blue", 2256},
{28, "Heatwave Orange", 8818},
{29, "Stuff", 3832},
{30, "Pagoda", 4242},
{31, "Apocalypse", 4486},
{32, "Jungle", 4776},
{33, "Balloon", 4892},
{34, "Background Weather", 5000},
{35, "Autumn", 5112},
{36, "Valentine", 5654},
{37, "Paddy", 5716},
{38, "Epoch - Ice", 5026},
{39, "Epoch - Fire", 5024},
{40, "Epoch - SkyLand", 5030},
{41, "Weather 41", 934},
{42, "Matrix", 934},
{43, "Mono", 934},
{44, "Treasure", 934},
{45, "Surg Blast", 934},
{46, "Bountiful", 934},
{47, "Night", 934},
{48, "Star", 934},
{49, "Land Heart of Galaxy", 934},
{50, "Land Hog", 934},
{51, "Celebrity Hills", 934},
{52, "Sea Blast - Bug", 934},
{53, "Legendary Lock", 934},
{54, "Blood Dragon Lock", 934},
{55, "Persia", 934},
{56, "Weather 56", 934},
{57, "Weather 57", 934},
{58, "Radical City Lock", 934},
{59, "Plaza", 934},
{60, "Nebula", 934},
{61, "Protostar Landing", 934},
}
local d = {
"set_default_color|`o",
"set_bg_color|10, 10, 10, 180|",
"set_border_color|180, 180, 180, 180|",
"add_quick_exit|",
"add_label_with_icon|big|`w[KillYourIdol] Weather Visual|left|934|",
"add_smalltext|`wSelect weather yang ingin digunakan|",
"add_spacer|small|",
"text_scaling_string|SubsToIptxtxD|",
"add_button_with_icon|weather_reset|`4Remove Weather|staticBlueFrame|934|",
"add_button_with_icon||END_LIST|noflags|0||",
"text_scaling_string|SubsToIptxtxD|",
}
for index, item in ipairs(weatherList) do
local weatherNumber = item[1]
local weatherName = item[2]
local iconID = item[3]
local frame = tonumber(savedWeather) == weatherNumber
and "staticYellowFrame"
or "staticBlueFrame"
d[#d + 1] = string.format(
"add_button_with_icon|weather_%d|`w%s|%s|%d|",
weatherNumber,
weatherName,
frame,
iconID
)
if index % 8 == 0 then
d[#d + 1] = "add_button_with_icon||END_LIST|noflags|0||"
d[#d + 1] = "text_scaling_string|SubsToIptxtxD|"
end
end
if #weatherList % 8 ~= 0 then
d[#d + 1] = "add_button_with_icon||END_LIST|noflags|0||"
end
d[#d + 1] = "add_spacer|small|"
d[#d + 1] = "add_button|weather_close|`9Close|"
d[#d + 1] = "end_dialog|weather_visual|||"
weatherid = table.concat(d, "\n")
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
add_button_with_icon|open_hotkeys|`wHotkeys|staticPurpleFrame|11192|
add_spacer|small|
add_button_with_icon||END_LIST|noflags|0||
end_dialog|k||Back|
]]
if cmd("/logs") or str:find("buttonClicked|open_logs") then
show_logs_menu()
return true
end
if str:find("buttonClicked|open_hotkeys", 1, true) then
showHotkeysStudio()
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
d = d .. "add_button|back_to_logs|`9Back to Menu|\n"
d = d .. "end_dialog|spin_logs_view|Close||\n"
dialog(d)
end
if str:find("buttonClicked|btn_world_logs", 1, true) then
show_world_logs()
return true
elseif str:find("buttonClicked|btn_spin_logs", 1, true) then
show_spin_logs("")
return true
elseif str:find("buttonClicked|btn_quickchat_logs", 1, true) then
show_quickchat_logs()
return true
end
if str:find("action|dialog_return", 1, true)
and str:find("dialog_name|quickchat_logs_view", 1, true) then
local button = str:match("buttonClicked|([^\r\n]*)")
if button == "btn_clear_quickchat_logs" then
quickchat_logs = {}
show_quickchat_logs()
return true
elseif button == "back_to_logs" then
show_logs_menu()
return true
end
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
local currentWorld = getCurrentWorldName() or ""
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
SendPacket(3, "action|quit_to_exit")
runThread(function()
local exited = false
for attempt = 1, 600 do
Sleep(5)
local worldName = ""
if type(GetWorldName) == "function" then
local ok, value = pcall(GetWorldName)
if ok and type(value) == "string" then worldName = value end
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
SendPacket(3, "action|join_request\nname|" .. (getCurrentWorldName() or ""))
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
if str:find("buttonClicked|hotkeys_back", 1, true) then
dialog(mmenu)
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
prefSetSafe("blink_color", blink_color, false)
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
if str:find("buttonClicked|weather_reset", 1, true) then
removeVisualWeather()
log("`2Visual weather dikembalikan ke default.")
weather()
return true
end
local weatherChoice = str:match("buttonClicked|weather_(%d+)")
if weatherChoice then
weatherChoice = tonumber(weatherChoice)
if weatherChoice >= 1 and weatherChoice <= 61 then
savedWeather = weatherChoice
prefSetSafe("saved_weather", savedWeather, false)
pref:save()
applySavedVisualWeather()
weather()
return true
end
end
if str:find("buttonClicked|mod_menu", 1, true) or cmd("/modmenu") then
-- Open the same main feature dialog used by the Friends shortcut.
dialog(mmenu)
return true
end
if str:find("dialog_name|floating_dialog") then
if str:find("buttonClicked|float_search_btn") then
floating_search = str:match("float_search|([^\n]*)") or ""
kouFloatingDialog()
return true
end
if str:find("buttonClicked|float_clear_btn") then
floating_search = ""
kouFloatingDialog()
return true
end
if str:find("buttonClicked|float_refresh") then
kouFloatingDialog()
return true
end
local index = str:match("buttonClicked|float_(%d+)")
if index then
kouFloatingTeleport(index)
return true
end
end
local playerPosition = str:match("buttonClicked|posplayer([12])")
if playerPosition then
_G["player" .. playerPosition .. "loc"] = true
log("`9[ ACTION REQUIRED ] Punch the display.")
ontext("`9[ ACTION REQUIRED ] Punch the display.")
return true
end
local gemSide, gemIndex = str:match("buttonClicked|gems(%a+)(%d+)")
gemIndex = tonumber(gemIndex)
if (gemSide == "right" or gemSide == "left") and gemIndex and gemIndex >= 1 and gemIndex <= 8 then
_G["gems" .. gemSide .. gemIndex] = true
log("`9[ ACTION REQUIRED ] Punch the chandelier.")
ontext("`9[ ACTION REQUIRED ] Punch the chandelier.")
return true
end
if str:find("buttonClicked|backpos", 1, true) then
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
runDropTask("Arroz", function()
local ok, dropped = dropItem(4604, amount, true)
if ok then
log("`2[ DROP COMPLETE ] `0" .. dropped .. " `9Arroz delivered!")
end
end)
return true
end
local amount = input:match("^/arroz%d+ (%d+)$")
if amount then
local mode = tonumber(input:match("^/arroz([12]) "))
if mode then
runDropTask("Arroz" .. tostring(mode), function()
execute_arroz(mode, tonumber(amount))
end)
end
return true
end
local currencyCommand, currencyAmount = input:match("^/(%a+)%s+(%d+)$")
local currencyMode = currencyCommand == "dd" and "DL" or (currencyCommand == "cd" and "WL" or nil)
if currencyMode then
runDropTask(currencyCommand:upper(), function()
dropCurrencyAmount(tonumber(currencyAmount), currencyMode)
end, true)
return true
end
if cmd("/bal") then
showBalanceSystemLog()
return true
end
if cmd("/daw") then
runDropTask("DAW", function()
local items = {}
for _, id in ipairs(lock_ids) do
items[#items + 1] = {id = id, amount = inv(id)}
end
local ok, sent = dropMultipleImmediate(items)
if ok then
local result = "`2Dropped: `9" .. (sent[7188] or 0) .. " BGL  `9"
.. (sent[1796] or 0) .. " DL  `9" .. (sent[242] or 0) .. " WL"
ontext(result); log(result)
else
log("`4[ DAW PENDING ] WL " .. tostring(sent[242] or 0)
.. " | DL " .. tostring(sent[1796] or 0)
.. " | BGL " .. tostring(sent[7188] or 0))
end
end)
return true
end
if cmd("/gemsrepeat") or str:find("buttonClicked|gems_repeat") then
gemsrepeat = not gemsrepeat
saveGemToggleConfig()
ontext("`2Gems Repeat : " .. (gemsrepeat and "`2ON" or "`4OFF"))
if gemsrepeat then
if type(runThread) == "function" then
runThread(function() repeatgems() end)
else
log("`4[Gems Repeat] runThread API is unavailable.")
end
end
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
sendChatInput("Collected `2+" .. cg .. " Gems")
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
local newTax = tonumber(str:match("taxkuy|(%d+%.?%d*)"))
if newTax and newTax >= 0 and newTax <= 100 then
taxset = newTax
else
taxset = tonumber(taxset) or 5
end
ontalk("`4TAX SET TO: `9" .. taxset .. "%")
log("`4TAX SET TO: `9" .. taxset .. "%")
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
if checkworld() then
ScanGemsParticle()
end
return true
end
if cmd("/punchgems") then
punchgems = not punchgems
ontext("`2PUNCH GEMS: " .. (punchgems and "`2ON" or "`4OFF"))
log("`2PUNCH GEMS: " .. (punchgems and "`2ON" or "`4OFF"))
return true
end
if cmd("/pos1") then saveBtkPlayerPosition("player1", "Player 1"); return true end
if cmd("/pos2") then saveBtkPlayerPosition("player2", "Player 2"); return true end
if cmd("/remove1") then
savedPositions.player1.x = nil
savedPositions.player1.y = nil
ontext("[ POSITION REMOVED ] Player 1")
return true
end
if cmd("/remove2") then
savedPositions.player2.x = nil
savedPositions.player2.y = nil
ontext("[ POSITION REMOVED ] Player 2")
return true
end
if cmd("/removeweather") or cmd("/weather remove") or cmd("/weather reset") then
removeVisualWeather()
log("`2Visual weather dikembalikan ke default.")
return true
end
if string.match(input, "^/weather (%d+)$") then
local id = tonumber(string.match(input, "^/weather (%d+)$"))
if id and id >= 1 and id <= 61 then
savedWeather = id
prefSetSafe("saved_weather", savedWeather, false)
pref:save()
applySavedVisualWeather()
log("Weather changed to ID: " .. id)
else
log("`4Weather ID harus antara 1 sampai 61.")
end
return true
end
if cmd("/blink") then
checklist.blinkMode = not checklist.blinkMode
prefSetSafe("checklist_blinkMode", checklist.blinkMode, false)
pref:save()
applyChecklistBlink()
ontext("`2BLINKING SKIN: " .. (blinking and "`2ON" or "`4OFF"))
log("`2BLINKING SKIN: " .. (blinking and "`2ON" or "`4OFF"))
return true
end
if string.match(input, "/bet (%d+)") then
Aount = tonumber(match)
local total_picked = Aount * 2
local tax_deduction = math.floor((tonumber(taxset) or 5) / 100 * total_picked)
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
if input == "/tp" then
take()
return true
end
if cmd("/dt") then
runDropTask("DT", droptax)
return true
end
if cmd("/w1") then runPayoutTask("w1", 1); return true end
if cmd("/w2") then runPayoutTask("w2", 2); return true end
if cmd("/gd") then runPayoutTask("gd", 5); return true end
if string.match(input, "^/vdrop%s+(%d+)%s+(%d+)$") then
local id, amount = input:match("^/vdrop%s+(%d+)%s+(%d+)$")
id, amount = tonumber(id), tonumber(amount)
if id and amount and amount > 0 and checkworld() then
local localPlayer = getLocalPlayerSafe()
if not localPlayer then return true end
posX, posY = (tonumber(localPlayer.posX) or 0) + 32, tonumber(localPlayer.posY) or 0
sendPacketRaw(true, {
type = 14,
value = id,
netid = -1,
secnetid = 1,
padding4 = amount,
x = posX,
y = posY
})
else
ontext("`4[ VDROP ] Usage: /vdrop [ITEM_ID] [AMOUNT]")
end
return true
end
if string.match(input, "^/split%s+(%d+)$") then
local pct = tonumber(string.match(input, "^/split%s+(%d+)$"))
pct = math.max(0, math.min(100, pct))
runDropTask("SPLIT", function()
local balances = getLockBalances()
local totalWL = getLockBalanceWL(balances)
local target = math.floor(totalWL * pct / 100)
if target <= 0 then
ontext("`4[ DROP ABORTED ] Nothing to drop.")
return
end
local _, entries = getCurrencyPlan(target, "WL")
local hasItems = false
for _, entry in ipairs(entries) do
if entry.amount > 0 then hasItems = true; break end
end
if not hasItems then
ontext("`4[ DROP ABORTED ] No items are available to drop.")
return
end
local ok = dropMultipleImmediate(entries)
if ok then
local parts = {}
for _, entry in ipairs(entries) do
if entry.amount > 0 then parts[#parts + 1] = entry.amount .. " " .. entry.label end
end
notifyDropSummary(parts)
end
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
if type(payload) ~= "string" or payload == "" then return payload end
payload = payload:gsub("\r\n", "\n"):gsub("\r", "\n")
local directive = key .. "|" .. tostring(value) .. "|"
local result = {}
local found = false
for line in (payload .. "\n"):gmatch("(.-)\n") do
local trimmed = line:match("^%s*(.-)%s*$") or line
if trimmed:match("^" .. key .. "%s*|") then
if not found then
result[#result + 1] = directive
found = true
end
else
result[#result + 1] = line
end
end
if not found then
table.insert(result, 1, directive)
end
while #result > 0 and result[1] == "" do
table.remove(result, 1)
end
while #result > 0 and result[#result] == "" do
table.remove(result)
end
return table.concat(result, "\n")
end
local function kouApplyDarkDialog(payload)
if type(payload) ~= "string" or payload == "" then return payload end
payload = kouReplaceDialogColor(payload, "set_bg_color", KouDarkDialog.bg)
payload = kouReplaceDialogColor(payload, "set_border_color", KouDarkDialog.border)
return payload
end
fastdoor_enabled = fastdoor_enabled or false
fastdoor_busy = fastdoor_busy or false

function var(var)
if type(var) ~= "table" then return false end
var.v1 = tostring(var.v1 or "")

-- Autorun safety: ignore world-dependent variants until the player is inside a ready world.
-- Keep console messages available so login/status output still works outside the world.
if not checkworld() and var.v1 ~= "OnConsoleMessage" then return false end

-- Parse the exact native /mods console response, matching the reference implementation.
if var.v1 == "OnConsoleMessage" then
    local modsMessage = tostring(var.v2 or "")
    if modsMessage:find("Mods online:", 1, true) then
        modsOnlineLines = {}
        local modsStr = modsMessage:gsub("Mods online:%s*", "")
        if modsStr ~= "" and modsStr:lower():find("no mods online", 1, true) == nil then
            for modName in modsStr:gmatch("([^,]+)") do
                local cleanName = modName:gsub("`.", ""):gsub("@", ""):gsub("^%s*(.-)%s*$", "%1")
                if cleanName ~= "" then modsOnlineLines[#modsOnlineLines + 1] = "@" .. cleanName end
            end
        end
        modsRefreshWaiting = false
        modsCaptureActive = false
        return true
    end
    if modsRefreshWaiting and modsMessage:find("/mods", 1, true) then return true end
end

-- FASTDOOR / AUTO VENT: detect gateway_edit, invert public state, and hide dialog.
if fastdoor_enabled and not fastdoor_busy and var.v1 == "OnDialogRequest" then
    local payload = tostring(var.v2 or "")
    if payload:find("gateway_edit", 1, true) then
        local x = tonumber(payload:match("embed_data|tilex|(%-?%d+)"))
            or tonumber(payload:match("tilex|%s*(%-?%d+)"))
        local y = tonumber(payload:match("embed_data|tiley|(%-?%d+)"))
            or tonumber(payload:match("tiley|%s*(%-?%d+)"))
        local current = tonumber(payload:match(
            "add_checkbox|checkbox_public|Is open to public|(%d+)"
        )) or tonumber(payload:match("checkbox_public|%s*([01])"))

        if x and y and (current == 0 or current == 1) then
            local newStatus = 1 - current
            fastdoor_busy = true
            local packet = "action|dialog_return\n"
                .. "dialog_name|gateway_edit\n"
                .. "tilex|" .. x .. "|\n"
                .. "tiley|" .. y .. "|\n"
                .. "checkbox_public|" .. newStatus

            local ok, err = pcall(SendPacket, 2, packet)
            fastdoor_busy = false
            if ok then
                local status = newStatus == 1 and "Opened" or "Closed"
                ontext("`2[FASTDOOR] Auto Vent: `w" .. status)
                log("`2[FASTDOOR] Auto Vent: `w" .. status)
            else
                ontext("`4[FASTDOOR] Auto Vent: Send failed")
                log("`4[FASTDOOR] Send failed: " .. tostring(err))
            end
            return true
        end

        log("`4[FASTDOOR] gateway_edit fields missing")
        return true
    end
end
if var.v1 == "OnDialogRequest" and type(var.v2) == "string" then
local dialogLower = var.v2:lower()
local wrenchDialog = var.v2:lower()
if wrenchDialog:find("add_popup_name|wrenchmenu", 1, true) then
local dialogNetID = tonumber(
var.v2:match("[Nn][Ee][Tt][Ii][Dd]%s*|%s*(%d+)")
or var.v2:match("|netid|(%d+)")
)
if dialogNetID and fast.suppress_popup_ids[dialogNetID] then
fast.suppress_popup_ids[dialogNetID] = nil
return true
end
if fast.enabled or fast.get_action() then
return true
end
end
end
if var.v1 == "OnConsoleMessage" then
local msg = tostring(var.v2 or "")
if msg:match("Collected `w(%d+) World Lock``") then
wear(242)
return true
end
end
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
if var.v1 == "OnSpawn" and type(var.v2) == "string" then
local spawnNetId = tonumber(var.v2:match("|netID|(%-?%d+)|") or var.v2:match("|netid|(%-?%d+)|"))
local spawnName = var.v2:match("|name|([^|]*)") or var.v2:match("|Name|([^|]*)")
var.v2 = var.v2:gsub("(|name|)(.-)(|)", function(prefix, playerName, suffix)
local clean = getCleanName(playerName)
if spawnNetId and clean ~= "" and clean ~= "[ HIDDEN ]"
and clean ~= "[`#HIDDEN`w]" and clean ~= "[#HIDDENw]" then
OriginalNamesByNetId[spawnNetId] = OriginalNamesByNetId[spawnNetId] or clean
elseif spawnNetId and OriginalNamesByNetId[spawnNetId] then
clean = OriginalNamesByNetId[spawnNetId]
end
local key = clean:gsub("`.", ""):lower():match("^%s*(.-)%s*$") or clean:lower()
if HideAllNames or HiddenNames[key] then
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
if auto_accept_hide_ticks > 0
and var.v1:find("OnDialogRequest", 1, true)
and type(var.v2) == "string" then
if var.v2:find("acceptlock", 1, true)
or var.v2:find("acceptaccess", 1, true) then
return true
end
end
if checkworld() and auto_accept_mode and var.v1:find("OnConsoleMessage") and var.v2:find("wants to add you to a") then
local me = getLocalPlayerSafe()
local my_netid = me and tonumber(me.netid or me.netID) or 0
SendPacket(2, "action|wrench\n|netid|" .. my_netid)
SendPacket(2, "action|dialog_return\ndialog_name|popup\nnetID|" .. my_netid .. "|\nbuttonClicked|acceptlock")
SendPacket(2, "action|dialog_return\ndialog_name|acceptaccess")
auto_accept_hide_ticks = 10
ontext("`2[ ACCESS GRANTED ]")
end
if var.v1 == "OnDialogRequest"
and type(var.v2) == "string"
and not vendingOwnedInjecting then
local originalDialog = var.v2
local lowerDialog = originalDialog:lower()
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
local owned = inv(itemId)
local plainDialog = clean(originalDialog):lower():gsub(",", "")
local wlOwned = tonumber(plainDialog:match("you%s+have%s+(%d+)%s+world%s+locks?"))
if not wlOwned then
for balance in plainDialog:gmatch("you%s+have%s+([%d]+)%s+world%s+locks?") do
wlOwned = tonumber(balance)
break
end
end
if not wlOwned then
wlOwned = inv(242)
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
scheduleSavedVisualWeather()
end
if var.v1 == "OnConsoleMessage" then
local consoleText = tostring(var.v2 or ""):lower()
if consoleText:find("logging on", 1, true)
or consoleText:find("logged on", 1, true) then
pcall(showBalanceSystemLog)
end
if consoleText:find("entering", 1, true)
or consoleText:find("joined", 1, true)
or consoleText:find("entered", 1, true) then
startSpinRestore()
scheduleSavedVisualWeather()
end
end
if var.v1 == "OnDialogRequest"
and type(var.v2) == "string"
and var.v2:find("end_dialog|phonecall", 1, true)
and Config and Config.autoConvert == true then
if not checkworld() then
Config.autoConvertStep = 1
return true
end
local tilex = tonumber(var.v2:match("tilex|([%-]?%d+)"))
or tonumber(Config.autoConvertX) or 57
local tiley = tonumber(var.v2:match("tiley|([%-]?%d+)"))
or tonumber(Config.autoConvertY) or 41
Config.autoConvertX = tilex
Config.autoConvertY = tiley
local step = tonumber(Config.autoConvertStep) or 1
local number, button
if step == 1 then
number, button = "53785", "chc5"
Config.autoConvertStep = 2
else
number, button = "-34", "chc0"
Config.autoConvertStep = 1
end
local packet = "action|dialog_return\n"
.. "dialog_name|phonecall\n"
.. "tilex|" .. tilex .. "\n"
.. "tiley|" .. tiley .. "\n"
.. "num|" .. number .. "\n"
.. "buttonClicked|" .. button
local sent, sendErr = pcall(function()
SendPacket(2, packet)
end)
if not sent then
Config.autoConvertStep = 1
log("`4[FAST CHANGE BGL] Telephone packet failed: " .. tostring(sendErr))
end
return true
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
if var.v1 == "OnDialogRequest"
and type(var.v2) == "string"
and var.v2:find("add_player_info", 1, true)
and not var.v2:find("button_kou_project", 1, true)
and not wrenchButtonInjecting then
local lineEnd = var.v2:find("\n", var.v2:find("add_player_info", 1, true), true)
if lineEnd and type(SendVariant) == "function" then
local dialog = var.v2:sub(1, lineEnd)
.. "add_spacer|small|\n"
.. "add_custom_button|button_kou_project|image:/storage/emulated/0/Android/media/launcher.powerkuy.growlauncher/ScriptLua/buttonmenu.rttex;image_size:400,260;width:0.19;|\n"
.. "add_button_with_icon||END_LIST|noflags|0||\n"
.. "add_spacer|small|\n"
.. var.v2:sub(lineEnd + 1)
dialog = dialog:gsub(
"(set_default_color[^\n]*\n)",
"%1set_bg_color|10, 10, 10, 180|\nset_border_color|180, 180, 180, 180|\n",
1
)
wrenchButtonInjecting = true
local ok = pcall(function()
SendVariant({v1 = "OnDialogRequest", v2 = dialog})
end)
wrenchButtonInjecting = false
if ok then return true end
log("`4[ProfileButton] Injection error.")
end
end
if var.v1 == "OnConsoleMessage" and tostring(var.v2 or ""):find("list of valid", 1, true) then
log("`4Gada Command Begitu Njing")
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
local playerName = OriginalNamesByNetId[tonumber(uidplayer)]
or spinNameOriginals[uidplayer]
or getPlayerName(uidplayer)
if playerName and playerName ~= "" then
playerName = getCleanName(playerName)
if playerName ~= "[ HIDDEN ]"
and playerName ~= "[`#HIDDEN`w]"
and playerName ~= "[#HIDDENw]" then
spinNameOriginals[uidplayer] = playerName
OriginalNamesByNetId[tonumber(uidplayer)] = playerName
local spinKey = normalizeSpinName(playerName)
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
local localPlayer = getLocalPlayerSafe()
local target_uid = uidplayer
or (type(localPlayer) == "table" and tonumber(localPlayer.netid))
or (type(localPlayer) == "table" and tonumber(localPlayer.netID))
or -1
local timestamp = os.date("%H:%M:%S")
local mode = Config.gameMode
local logic = ""
local point
if mode == "reme" then
point = (math.floor(num / 10) + (num % 10)) % 10
if point == 0 then
logic = " `w[ `^REME : `b" .. point .. " `2X3!`w ]"
elseif point == 1 then
logic = " `w[ `^REME : `b" .. point .. " `4AUTO LOSE`w ]"
else
logic = " `w[ `^REME : `b" .. point .. "`w ]"
end
elseif mode == "leme" then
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
elseif mode == "lewa" then
point = num % 10
if num == 0 then point = 1 end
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
local prefix = isFakeSpin and "`w[ `4FAKE`w ] " or "`w[ `^REAL`w ] "
local talkText, consoleText
if mode == "number_only" then
 talkText, consoleText = number_color .. tostring(num), number_color .. tostring(num)
else
 talkText = "`w" .. (spintext or console_msg) .. logic
 consoleText = "`w" .. console_msg .. logic
end
if target_uid ~= -1 then
SendVariant({
v1 = "OnTalkBubble",
v2 = target_uid,
v3 = prefix .. talkText,
v4 = 0,
v5 = 0
})
end
SendVariant({v1 = "OnConsoleMessage", v2 = prefix .. consoleText})
local logLogic = (mode == "number_only" or mode == "number") and "" or logic
add_log(
spin_logs,
"`w[ `4" .. timestamp .. " `w] " .. spin_log_name
.. " `wspun the wheel and got `w" .. spin_log_result .. logLogic
)
spintext = nil
uidplayer = nil
if mode == "number_only" then spinNumberColor = nil end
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
local function sendCrimeChoice(choice)
choice = choice or "passturn"
if tonumber(choice) then logCrimeItem(choice) end
if x and y then
SendPacket(2, "action|dialog_return\ndialog_name|crime_edit\ntilex|" .. x .. "|\ntiley|" .. y .. "|\nstate|1||\nbuttonClicked|c" .. choice)
end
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
sendCrimeChoice(use)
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
sendCrimeChoice(use)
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
sendCrimeChoice(use)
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
sendCrimeChoice(use)
end
return true
end
end
if hideLevelEnabled and var.v1 == "OnTalkBubble" and var.v3 then
    -- Match level/requirement restriction messages without adding local variables.
    if tostring(var.v3):lower():gsub("`.", ""):find("you need to be", 1, true)
        or tostring(var.v3):lower():gsub("`.", ""):find("must be level", 1, true)
        or tostring(var.v3):lower():gsub("`.", ""):find("need level", 1, true)
        or tostring(var.v3):lower():gsub("`.", ""):find("requires level", 1, true)
        or tostring(var.v3):lower():gsub("`.", ""):find("required level", 1, true)
        or tostring(var.v3):lower():gsub("`.", ""):find("level requirement", 1, true)
        or tostring(var.v3):lower():gsub("`.", ""):find("at least level", 1, true)
        or tostring(var.v3):lower():gsub("`.", ""):find("minimum level", 1, true) then
        return true
    end
end
if KouDarkDialog.enabled
and not kouDarkDialogProcessing
and not vendingOwnedInjecting
and not telephoneListInjecting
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
local info = lockInfoByID[itemID]
if not info then return false end
local message = "`2Collected " .. info.color .. "+" .. tostring(amount)
.. " " .. info.name
if type(log) == "function" then pcall(log, message)
elseif type(LogToConsole) == "function" then pcall(LogToConsole, message) end
if type(ontext) == "function" then pcall(ontext, message) end
return true
end
function confirmLockCollected(itemID, expectedAmount, objectUID)
itemID = tonumber(itemID)
if not lockInfoByID[itemID] then return false end
local before = getLockInventoryCount(itemID)
if before == nil then return false end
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
local capturePositions = {
{"takerighton", "takeRight", "RIGHT TAKE POSITION"},
{"takelefton", "takeLeft", "LEFT TAKE POSITION"},
{"player1loc", "player1", "PLAYER 1 POSITION"},
{"player2loc", "player2", "PLAYER 2 POSITION"},
{"backpos", "back", "RETURN POSITION"}
}

local function captureSelectedPosition(packet)
if tonumber(packet.type) ~= 3 or tonumber(packet.value) ~= 18 then return end
-- Keep the original Growlauncher packet mapping used by BTK:
-- px/py are the coordinates expected by the existing position setup.
local x, y = packet.px, packet.py
if x == nil or y == nil then return end
for _, item in ipairs(capturePositions) do
if _G[item[1]] then
local position = savedPositions[item[2]]
position.x, position.y, _G[item[1]] = x, y, false
greenbox(x, y)
btk()
logAndTalk("`9" .. item[3] .. ": `2DONE")
end
end
for sideIndex = 1, 2 do
local side = sideIndex == 1 and "right" or "left"
for i = 1, 8 do
local flag = "gems" .. side .. i
if _G[flag] then
gemPositions[side][i] = {x = x, y = y}
_G[flag] = false
greenbox(x, y)
local count = side == "right" and (i <= 3 and 3 or (i <= 5 and 5 or 8)) or (i <= 5 and 5 or 8)
refreshGemTiles(count)
btk()
logAndTalk("`9" .. string.upper(side) .. " GEM POSITION " .. i .. ": `2DONE")
end
end
end
end

function raw(a)
if type(a) ~= "table" then
return false
end
if not checkworld() then
return false
end
if fast.set_mode and tonumber(a.type) == 3 and tonumber(a.value) == 18 then
local x, y = tonumber(a.px), tonumber(a.py)
if x and y then
local exists = false
for _, tile in ipairs(fast.tiles) do
if tile.x == x and tile.y == y then
exists = true
break
end
end
if not exists then
table.insert(fast.tiles, {x = x, y = y})
pcall(greenbox, x, y)
local savedMessage = "`9[ SET PULL ] `2Tile saved `w- X: `2" ..
tostring(x) .. " `wY: `2" .. tostring(y)
if type(ontext) == "function" then
pcall(ontext, savedMessage)
end
if type(log) == "function" then
pcall(log, savedMessage)
end
else
local existsMessage = "`9[ SET PULL ] `4Tile already saved `w- X: " ..
tostring(x) .. " Y: " .. tostring(y)
if type(ontext) == "function" then
pcall(ontext, existsMessage)
end
if type(log) == "function" then
pcall(log, existsMessage)
end
end
end
end
if a.type == 11 and NoCollect then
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
-- Gunakan event yang dipakai Punch Collect pada script asli.
-- Jangan mengganti ke type 3/value 18: itu membuat Punch Collect tidak terpanggil.
local isFistPunch = tonumber(a.type) == 0
-- Coordinate source is identical to Punch Collect: px/py, fallback x/y divided by 32.
local punchX = isFistPunch and (tonumber(a.px) or (tonumber(a.x) and math.floor(tonumber(a.x) / 32))) or nil
local punchY = isFistPunch and (tonumber(a.py) or (tonumber(a.y) and math.floor(tonumber(a.y) / 32))) or nil

-- GrowScan memakai event punch yang sama; koordinat tile-nya juga sama dengan Punch Collect.
if isFistPunch and gsPunchScanEnabled and checkworld() and punchX and punchY then
    pcall(gsScanPunchedTileRetry, punchX, punchY)
end

-- Punch Collect: satu kali scan pada tile yang dipukul (+ toleransi 5 pixel).
if isFistPunch and punch_collect_enabled and not NoCollect and checkworld() then

    if punchX and punchY and type(GetObjectListSafe) == "function"
        and type(SendPacketRaw) == "function" then
        local objects = GetObjectListSafe()
        if type(objects) == "table" then
            local left, top = punchX * 32 - 5, punchY * 32 - 5
            local right, bottom = (punchX + 1) * 32 + 5, (punchY + 1) * 32 + 5
            local collectedIDs = {}

            for _, obj in pairs(objects) do
                if type(obj) == "table" then
                    local objectId = tonumber(obj.id or obj.uid or obj.object_id)
                    local pos = obj.pos
                    local x = tonumber(obj.posX or obj.x or (type(pos) == "table" and (pos.x or pos.posX)))
                    local y = tonumber(obj.posY or obj.y or (type(pos) == "table" and (pos.y or pos.posY)))

                    if objectId and x and y and not collectedIDs[objectId] then
                        if math.abs(x) < 1000 and math.abs(y) < 1000 then
                            x, y = x * 32, y * 32
                        end

                        if x >= left and x <= right and y >= top and y <= bottom then
                            collectedIDs[objectId] = true
                            local itemID = tonumber(obj.itemid or obj.itemID or obj.id_item or obj.itemId)
                            local amount = math.max(1, tonumber(obj.amount or obj.count) or 1)
                            local uid = obj.uid or obj.object_id or obj.id

                            if checkworld() and not NoCollect then
                                local ok = pcall(SendPacketRaw, false, {
                                    type = 11,
                                    value = objectId,
                                    x = x,
                                    y = y,
                                    px = math.floor(x / 32),
                                    py = math.floor(y / 32)
                                })
                                if ok then
                                    if itemID == 112 and show_gems_collected then
                                        collectedCounterGems = (tonumber(collectedCounterGems) or 0) + amount
                                    elseif itemID == 242 or itemID == 1796 or itemID == 7188 then
                                        confirmLockCollected(itemID, amount, uid or objectId)
                                    end
                                end
                            end
                        end
                    end
                end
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
triggerParticleAt(tx, ty, 80, 15, 1, "type0")
end
end
end
end
captureSelectedPosition(a)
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

    if type(game) == "table" then
        local packetType = tonumber(game.type)
        if vwheelId > 0 then
            local x, y = tonumber(game.px), tonumber(game.py)
            if packetType == 3 and tonumber(game.value) == 758 then
                updateVWheel(x, y)
            elseif packetType == 5 then
                updateVWheel(x, y)
            elseif packetType == 6 then
                scanVWheel()
            end
        end

        if airventColorEnabled then
            local x, y = tonumber(game.px), tonumber(game.py)
            if packetType == 3 and airventColorIds[tonumber(game.value)] then
                -- New vent placed: wait briefly for the client tile data to update.
                updateAirventLater(x, y)
            elseif packetType == 5 then
                -- Door state changed: refresh only the affected tile.
                updateAirventLater(x, y)
            elseif packetType == 6 then
                -- Bulk world update: rescan once for changed/new tiles.
                scanAirvents()
            end
        end
    end

    if type(game) == "table" and tonumber(game.type) == 0 and fast.enabled then
        fast.detect(game)
    end

    if type(game) == "table" and tonumber(game.type) == 14
        and tonumber(game.value or game.itemid or game.itemID) == 112 then
        -- Re-scan immediately when the gem object packet updates (spawn/amount change).
        if gemsrepeat and type(ScanGemsParticle) == "function" then
            pcall(ScanGemsParticle)
        end
        if visual_gems_mode then
            local gx, gy = tonumber(game.x or game.posX), tonumber(game.y or game.posY)
            if gx and gy then
                triggerParticleAt(math.floor((gx + 8) / 32), math.floor((gy + 8) / 32), 150, 15, 3, "type14")
            end
        end
    end
    return false
end
local function loginRandomHex(length)
    local out = {}
    for i = 1, length do
        out[i] = string.format("%X", math.random(0, 15))
    end
    return table.concat(out)
end

local function saveWorldSlot(slot, value)
local key = slot == 1 and "save_world" or "saved_world_2"
local label = "World " .. slot
local destination = tostring(value or ""):gsub("^%s*(.-)%s*$", "%1")
if not parseWarpDestination(destination) then
ontext("`4[ INVALID FORMAT ] Use world|doorID, example: projectkou|23.")
return false
end
if slot == 1 then saveworldsaved = destination else savedWorld2 = destination end
local ok, err = pcall(function()
prefSetSafe(key, destination, false)
pref:save()
end)
if ok then
ontext("`2[ " .. string.upper(label) .. " SAVED ] `w" .. destination)
log("`2[" .. label .. "] Saved: " .. destination)
else
log("`4[" .. label .. "] Save failed: " .. tostring(err))
end
return ok
end

local function loginEditField(alias, generated)
    local ok = false
    if type(editValue) == "function" then
        ok = pcall(editValue, alias, generated)
    end
    if not ok and type(setValue) == "function" then
        ok = pcall(setValue, alias, generated)
    end
    if ok then
        if type(sendNotification) == "function" then
            pcall(sendNotification, "`2Login Spoof: " .. alias .. " generated")
        elseif type(log) == "function" then
            pcall(log, "`2Login Spoof: " .. alias .. " generated")
        end
    else
        if type(log) == "function" then
            pcall(log, "`4Login Spoof: gagal memperbarui " .. alias)
        end
    end
end

local savedToggleSettings = {
["Growz V2"] = {"growz_enabled", "growz_enabled"},
["Fast Take"] = {"fasttake", "fasttake"},
["config_cheat_noparticle"] = {"noparticle", "noparticle", "No Particle"},
["cheat_config_fastdrop_active"] = {"fastdrop", "fastdrop", "Fast Drop"}
}

local function applySavedToggle(name, value, setting)
local enabled = toBool(value, false)
_G[setting[1]] = enabled
prefSetSafe(setting[2], enabled, false)
pref:save()
toggleNotice(setting[3] or name, enabled)
return true
end

local function applyRuntimeToggle(field, value, label)
local enabled = toBool(value, false)
_G[field] = enabled
local status = enabled and "ON" or "OFF"
log("`2[" .. label .. "] " .. status)
if type(ontext) == "function" then ontext("`2" .. string.upper(label) .. ": " .. status) end
return true
end

function OnValue(packetType, name, value)
if name == "mods_online_monitor" then
    modsOnlineMonitor = toBool(value, false)
    prefSetSafe("mods_online_monitor", modsOnlineMonitor)
    if modsOnlineMonitor then
        modsOnlineLines = {}
        modsRefreshWaiting = false
        modsCaptureActive = false
        pcall(ontext, "`9MODS ONLINE `2ON")
    else
        modsRefreshWaiting = false
        modsCaptureActive = false
        pcall(ontext, "`9MODS ONLINE `4OFF")
    end
    return true
elseif name == "fps_monitor" then
    fpsMonitor = toBool(value, false)
    prefSetSafe("fps_monitor", fpsMonitor)
    pcall(ontext, "`9FPS MONITOR: " .. (fpsMonitor and "`2ON" or "`4OFF"))
    return true
elseif name == "ping_monitor" then
    pingMonitor = toBool(value, false)
    prefSetSafe("ping_monitor", pingMonitor)
    pcall(ontext, "`9PING MONITOR: " .. (pingMonitor and "`2ON" or "`4OFF"))
    return true
end
local quickChat = ({chat_r1 = "R1", chat_r2 = "R2", chat_r3 = "R3"})[name]
if quickChat then
    -- Do not call GetLocal/GetWorld or LogToConsole from this button callback:
    -- some launcher builds expose these through wrappers that can throw nil-index errors.
    local localName = tostring(nick or "Local Player")
    local sentAt = os.date("%d %b %Y %H:%M:%S")
    local entry = "`7[" .. sentAt .. "] `w" .. localName .. "`w: " .. quickChat

    -- Logging must never prevent the quick-chat action from being sent.
    pcall(function()
        if type(add_log) == "function" and type(quickchat_logs) == "table" then
            add_log(quickchat_logs, entry)
        end
    end)

    pcall(function()
        if type(sendChatInput) == "function" then
            sendChatInput(quickChat)
        elseif type(SendPacket) == "function" then
            SendPacket(2, "action|input\\n|text|" .. quickChat)
        end
    end)
    return true
end
local setting = savedToggleSettings[name]
if setting then return applySavedToggle(name, value, setting) end
if name == "airvent_color_toggle" then
airventColorEnabled = toBool(value, false)
prefSetSafe("vdoor_enabled", airventColorEnabled)
pref:save()
if airventColorEnabled then
airventColorWorld = nil
scanAirvents()
pcall(ontext, "`9Air Vent Auto Color: `2ON")
else
airventColorCache = {}
airventColorWorld = nil
pcall(ontext, "`9Air Vent Auto Color: `4OFF")
end
return true
end
if name == "login_generate_mac" then
    local bytes = {"02"}
    for i = 2, 6 do bytes[i] = loginRandomHex(2) end
    loginEditField("login_mac", table.concat(bytes, ":"))
    return true
end
if name == "login_generate_rid" then
    loginEditField("login_rid", loginRandomHex(32))
    return true
end
if name == "login_generate_wk" then
    loginEditField("login_wk", loginRandomHex(32))
    return true
end
local slotIndex = tostring(name or ""):match("^hk_run_(%d+)$")
if slotIndex then
local index = tonumber(slotIndex)
local command = tostring(hotkeySlots[index] and hotkeySlots[index].command or "")
if command ~= "" then
if command:sub(1, 1) ~= "/" then command = "/" .. command end
local commandPacket = "action|input\n|text|" .. command
local handled = false
if type(hook) == "function" then
local ok, result = pcall(hook, 2, commandPacket)
handled = ok and result == true
end
if not handled then
SendPacket(2, commandPacket)
end
end
return true
end
if name == "pos_pull" or name == "position_detector_toggle"
or name == "position_detector" or name == "pt_toggle" then
fast.enabled = toBool(value, false)
fast.reset()
fast.notify("`9POS PULL : " ..
(fast.enabled and "`2ON" or "`4OFF"))
return true
end
if name == "set_pull_mode" then
fast.set_mode = toBool(value, false)
fast.notify("`9SET PULL : " ..
(fast.set_mode and "`2ON - Punch tiles to save" or "`4OFF"))
return true
end
if name == "cheat_antilag" or name == "antilag" or name == "Antilag" then
local enabled = toBool(value, false)
antilag = enabled
if saveAntiLagPref(enabled) then
ontext("`9ANTILAG : " .. (enabled and "`2ON" or "`4OFF"))
else
ontext("`9ANTILAG : `4FAILED")
end
return true
end
local scanKinds = {scan_floating = "floating", scan_block = "blocks", growscan_open = "main"}
local scanKind = scanKinds[name]
if scanKind then
if scanKind == "floating" then GS.floatingSearch = ""
elseif scanKind == "blocks" then GS.blockSearch = "" end
showGrowScan(scanKind)
return true
end
if name == "save_world" then
saveWorldSlot(1, value)
return true
end
if name == "wptosave" then
warpDestination(saveworldsaved, "World 1")
return true
end
if name == "save_world_2" then
saveWorldSlot(2, value)
return true
end
if name == "warp_world_2" then
warpDestination(savedWorld2, "World 2")
return true
end
if name == "checkcollectedgems" then
ontext("`2[ GEM REPORT ] `wSending your collected gem total...")
sendChatInput("Collected `#+" .. tostring(cg) .. " `7Gems")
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
runDropTask("DT", droptax)
return true
end
if name == "win1" then
ontext("`2[ PAYOUT 1 ] `wProcessing payout...")
runPayoutTask("win1", 1)
return true
end
if name == "win2" then
ontext("`2[ PAYOUT 2 ] `wProcessing payout...")
runPayoutTask("win2", 2)
return true
end
if name == "droppayout" then
ontext("`2[ PAYOUT ] `wProcessing payout drop...")
runPayoutTask("droppayout", 5)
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
return applyRuntimeToggle("NoCollect", value, "No Collect")
end
if name == "hide_level_toggle" or name == "Hide Level Bubble" then
local newValue = toBool(value, hideLevelEnabled)
if newValue ~= hideLevelEnabled then
hideLevelEnabled = newValue
prefSetSafe("hide_level_enabled", hideLevelEnabled)
ontext("`9HIDE LEVEL BUBBLE: " .. (hideLevelEnabled and "`2ON" or "`4OFF"))
end
return true
end
if name == "punch_collect_toggle" then
return applyRuntimeToggle("punch_collect_enabled", value, "Punch Collect")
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
runThread(function()
pcall(ScanGemsParticle)
end)
return true
end
if name == "scan_gems_repeat" then
local enabled = toBool(value, gemsrepeat)
gemsrepeat = enabled
saveGemToggleConfig()
toggleNotice("Gems Repeat", gemsrepeat)
if gemsrepeat then
if type(runThread) == "function" then
runThread(function() repeatgems() end)
else
log("`4[Gems Repeat] runThread API is unavailable.")
end
end
return true
end
if name == "scan_gems" then
local enabled = toBool(value, visual_gems_mode)
visual_gems_mode = enabled
saveGemToggleConfig()
toggleNotice("Visual Gems Mode", visual_gems_mode)
return true
end
if name == "show_collected_gems_toggle" then
local enabled = toBool(value, false)
show_gems_collected = enabled
collectedCounterGems = 0
lastGemGainTime = 0
toggleNotice("Show Collected Gems", show_gems_collected)
return true
end
if name == "world_collect_drop_logs_toggle" then
local enabled = toBool(value, false)
world_collect_drop_logs_enabled = enabled
prefSetSafe("world_collect_drop_logs_enabled", enabled, false)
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
if tostring(name or ""):lower() == "quickchat_logs" then
ontext("`2[ CHAT LOGS ] `wOpening local player chat history...")
show_quickchat_logs()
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
if spamText.randomOrder then
if #spamText.pool == 0 then
for slot = 1, 5 do
if tostring(spamText.messages[slot] or "") ~= "" then
spamText.pool[#spamText.pool + 1] = slot
end
end
end
if #spamText.pool > 0 then
local pick = math.random(1, #spamText.pool)
spamText.index = table.remove(spamText.pool, pick)
end
end
local message = tostring(spamText.messages[spamText.index] or "")
if message == "" then
for scan = 1, 5 do
spamText.index = (spamText.index % 5) + 1
message = tostring(spamText.messages[spamText.index] or "")
if message ~= "" then break end
end
end
if message == "" then
Sleep(math.max(1000, spamText.interval))
else
if spamText.randomColor then
local colors = {"0", "1", "2", "3", "4", "5", "6", "7", "8", "9", "a", "b", "c", "d", "e", "f"}
local color = colors[math.random(1, #colors)]
message = "`" .. color .. " " .. message
end
sendChatInput(message)
spamText.index = (spamText.index % 5) + 1
end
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
-- Movable in-world monitoring overlay. Positions and toggles are saved in preferences.
-- Keep monitoring state in one shared table to avoid exhausting Lua's 200-local limit.
KouMonitorState = KouMonitorState or {
    frameCount = 0,
    lastFpsTime = os.clock(),
    fpsValue = 0,
    modsPosInit = false,
    statsPosInit = false
}
function drawMovableMonitor(id, title, px, py, drawContent, saveX, saveY, initialized)
    -- Apply the saved position only once. Reapplying it every frame fights ImGui dragging.
    if not initialized then
        ImGui.SetNextWindowPos(ImVec2(px, py), ImGui.Cond.Always)
        initialized = true
    end
    ImGui.SetNextWindowBgAlpha(0.90)
    local flags = ImGui.WindowFlags.NoTitleBar + ImGui.WindowFlags.AlwaysAutoResize + ImGui.WindowFlags.NoResize
    ImGui.Begin(title .. "##" .. id, true, flags)

    -- Fixed-size drag handle prevents the invisible hitbox from expanding the window.
    ImGui.SetCursorPos(ImVec2(0, 0))
    ImGui.InvisibleButton("##drag_" .. id, ImVec2(180, 24))
    if ImGui.IsItemActive() and ImGui.IsMouseDragging(0) then
        local drag = ImGui.GetMouseDragDelta(0)
        local pos = ImGui.GetWindowPos()
        px, py = pos.x + drag.x, pos.y + drag.y
        ImGui.SetWindowPos(ImVec2(px, py))
        ImGui.ResetMouseDragDelta(0)
        prefSetSafe(saveX, px, false)
        prefSetSafe(saveY, py, false)
    end
    ImGui.SetCursorPosY(24)
    local ok, err = pcall(drawContent)
    if not ok then log("`4[Monitor UI] " .. tostring(err)) end
    ImGui.End()
    return px, py, initialized
end
function OnDrawImGui(deltaTime)
    if not (modsOnlineMonitor or fpsMonitor or pingMonitor) then return end
    if not checkworld() or type(ImGui) ~= "table" or type(ImVec2) ~= "function" or type(ImVec4) ~= "function" or type(ImGui.Cond) ~= "table" or type(ImGui.WindowFlags) ~= "table" then return end
    local now = os.clock()
    KouMonitorState.frameCount = KouMonitorState.frameCount + 1
    if now - KouMonitorState.lastFpsTime >= 1 then
        KouMonitorState.fpsValue = KouMonitorState.frameCount
        KouMonitorState.frameCount = 0
        KouMonitorState.lastFpsTime = now
    end
    local screen = {x = 1280, y = 720}
    if type(GetScreenSize) == "function" then
        local ok, size = pcall(GetScreenSize)
        if ok and type(size) == "table" then screen = size end
    end
    if modsOnlineMonitor then
        monitorModsPosX, monitorModsPosY, KouMonitorState.modsPosInit = drawMovableMonitor("mods", "Kou Mods Monitor", monitorModsPosX, monitorModsPosY, function()
            ImGui.Spacing()
            if #modsOnlineLines == 0 then
                ImGui.TextColored(ImVec4(1.0, 0.8, 0.0, 1.0), "No mods online")
            else
                ImGui.TextColored(ImVec4(1.0, 0.8, 0.0, 1.0), "Mods Online:")
                ImGui.SameLine()
                for i, name in ipairs(modsOnlineLines) do
                    if i > 1 then ImGui.SameLine(); ImGui.Text(","); ImGui.SameLine() end
                    ImGui.TextColored(ImVec4(0.9, 0.4, 0.7, 1.0), tostring(name))
                end
            end
            ImGui.Spacing()
        end, "monitor_mods_x", "monitor_mods_y", KouMonitorState.modsPosInit)
    end
    if fpsMonitor or pingMonitor then
        if not modsOnlineMonitor and monitorStatsPosX == 930 and monitorStatsPosY == 118 then monitorStatsPosY = 50 end
        monitorStatsPosX, monitorStatsPosY, KouMonitorState.statsPosInit = drawMovableMonitor("stats", "Kou Stats Monitor", monitorStatsPosX, monitorStatsPosY, function()
            ImGui.Spacing()
            if fpsMonitor then
                local fpsColor = ImVec4(0.2, 1.0, 0.2, 1.0)
                if KouMonitorState.fpsValue < 30 then fpsColor = ImVec4(1.0, 0.2, 0.2, 1.0) elseif KouMonitorState.fpsValue < 50 then fpsColor = ImVec4(1.0, 0.8, 0.0, 1.0) end
                ImGui.TextColored(fpsColor, "FPS: " .. tostring(KouMonitorState.fpsValue))
            end
            if fpsMonitor and pingMonitor then ImGui.SameLine(); ImGui.Text(" | "); ImGui.SameLine() end
            if pingMonitor then
                local pingValue = 0
                if type(getPing) == "function" then
                    local ok, value = pcall(getPing)
                    if ok and type(value) == "number" then pingValue = value end
                end
                local pingColor = ImVec4(0.2, 1.0, 0.2, 1.0)
                if pingValue > 200 or pingValue == 0 then pingColor = ImVec4(1.0, 0.2, 0.2, 1.0) elseif pingValue > 100 then pingColor = ImVec4(1.0, 0.8, 0.0, 1.0) end
                ImGui.TextColored(pingColor, "Ping: " .. tostring(pingValue) .. " ms")
            end
            ImGui.Spacing()
        end, "monitor_stats_x", "monitor_stats_y", KouMonitorState.statsPosInit)
    end
end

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
hookApi(makeSafeHook(OnGamePacket, "onGamePacket"), "onGamePacket")
hookApi(makeSafeHook(OnDrawImGui, "ondrawimgui"), "ondrawimgui")
if type(runThread) == "function" and type(Sleep) == "function" then
    runThread(function()
        while true do
            if modsOnlineMonitor and checkworld() then
                modsOnlineLines = {}
                modsCaptureActive = false
                modsRefreshWaiting = true
                modsLastRefresh = os.clock()
                pcall(SendPacket, 2, "action|input\n|text|/mods")
                Sleep(3000)
                modsRefreshWaiting = false
                modsCaptureActive = false
                Sleep(7000)
            else
                modsRefreshWaiting = false
                modsCaptureActive = false
                Sleep(1000)
            end
        end
    end)
    runThread(function()
        while true do
            if checkworld() then
                local world = getCurrentWorldName()
                if vwheelId > 0 and world and world ~= vwheelWorld then
                    Sleep(300)
                    if vwheelId > 0 and checkworld() and getCurrentWorldName() == world then
                        scanVWheel()
                    end
                end
                if airventColorEnabled and world and world ~= airventColorWorld then
                    Sleep(300)
                    if airventColorEnabled and checkworld()
                        and getCurrentWorldName() == world then
                        scanAirvents()
                    end
                end
            elseif not checkworld() then
                airventColorWorld = nil
            end
            Sleep(500)
        end
    end)
end

local applyApi = applyHook or ApplyHook
if type(applyApi) == "function" then
local ok, err = pcall(applyApi)
if not ok then pcall(log, "`4[Kou Safety] applyHook error: " .. tostring(err)) end
end
else
log("`4[Kou Project] Hook API addHook tidak tersedia.")
end
