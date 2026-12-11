local f = CreateFrame("Frame")
local function quote(s)
    return '"' .. tostring(s):gsub('[%z\1-\31\\"]', function(c)
        if c == '"' then return '\\"' end
        if c == '\\' then return '\\\\' end
        return string.format("\\u%04x", string.byte(c))
    end) .. '"'
end
local function json(v)
    local t = type(v)
    if t == "string" then return quote(v) end
    if t == "number" or t == "boolean" then return tostring(v) end
    if t ~= "table" then return "null" end
    local out = {}
    if v.__array then
        for i = 1, #v do out[#out+1] = json(v[i]) end
        return "[" .. table.concat(out, ",") .. "]"
    end
    for k,x in pairs(v) do
        if type(k) == "string" then out[#out+1] = quote(k) .. ":" .. json(x) end
    end
    table.sort(out)
    return "{" .. table.concat(out, ",") .. "}"
end
local CLASS_TOKENS = {WARRIOR=true,PALADIN=true,HUNTER=true,ROGUE=true,PRIEST=true,SHAMAN=true,MAGE=true,WARLOCK=true,DRUID=true}
local function requestRoster()
    if C_GuildInfo and C_GuildInfo.GuildRoster then pcall(C_GuildInfo.GuildRoster)
    elseif GuildRoster then pcall(GuildRoster) end
end
local function collectGuildMembers()
    if not GetNumGuildMembers or not GetGuildRosterInfo then return nil end
    local n = GetNumGuildMembers()
    if type(n)~="number" or n<1 or n>5000 then return nil end
    local members, seen = {__array=true}, {}
    for i=1,n do
        -- Only name, level, class. Notes, GUIDs and online status are never exported.
        local ok,name,_,_,level,_,_,_,_,_,_,class = pcall(GetGuildRosterInfo,i)
        if ok and type(name)=="string" and name~="" and type(class)=="string" and CLASS_TOKENS[class] and not seen[name:lower()] then
            local lv=tonumber(level)
            if lv and lv>=1 and lv<=100 then
                seen[name:lower()]=true
                members[#members+1]={name=name,level=lv,classToken=class}
            end
        end
    end
    if #members>0 then return members end
end
local function detectedIdentity()
    local function safe(fn,...)
        if type(fn) ~= "function" then return nil end
        local ok,value = pcall(fn,...)
        if not ok or (issecretvalue and issecretvalue(value)) then return nil end
        return value
    end
    local rules = Enum and Enum.GameRule
    local query = C_GameRules and C_GameRules.IsGameRuleActive
    local function rule(key)
        if not rules or rules[key] == nil then return nil end
        local v = safe(query,rules[key])
        if type(v) == "boolean" then return v end
        return nil
    end
    local hardcore,pvp,rp = rule("HardcoreRuleset"),rule("PvPRuleset"),rule("RPRuleset")
    local ruleset = ""
    if hardcore == true then ruleset="Hardcore"
    elseif hardcore == false and pvp ~= nil and rp ~= nil then
        if pvp and rp then ruleset="RP-PvP"
        elseif pvp then ruleset="PvP"
        elseif rp then ruleset="RP-PvE"
        else ruleset="PvE" end
    end
    local regions = {[1]="US",[2]="KR",[3]="EU",[4]="TW",[5]="CN"}
    local regionId = safe(GetCurrentRegion)
    local region = type(regionId)=="number" and regions[regionId] or ""
    local faction = safe(UnitFactionGroup,"player")
    if faction~="Alliance" and faction~="Horde" then faction="" end
    return region or "",ruleset,faction
end
local function collect()
    local guild = GetGuildInfo("player")
    if not guild then return nil, "Not in a guild" end
    if not C_Calendar or not C_Calendar.GetNumGuildEvents or not C_Calendar.GetGuildEventInfo then
        return nil, "Guild calendar API unavailable"
    end
    local count = C_Calendar.GetNumGuildEvents()
    if type(count) ~= "number" then return nil, "Calendar not ready" end
    local events = {__array=true}
    for i=1,count do
        local info = C_Calendar.GetGuildEventInfo(i)
        if type(info) ~= "table" then return nil, "Unexpected calendar API response at index " .. i end
        local d = info.startTime or info.date or info.eventTime
        local title = info.title or info.name
        if type(title) ~= "string" then return nil, "Missing event title" end
        local dateText
        if type(d) == "table" and d.year and d.month and (d.monthDay or d.day) then
            dateText = string.format("%04d-%02d-%02dT%02d:%02d:00",d.year,d.month,d.monthDay or d.day,d.hour or 0,d.minute or 0)
        elseif type(info.year) == "number" and info.month and (info.monthDay or info.day) then
            dateText = string.format("%04d-%02d-%02dT%02d:%02d:00",info.year,info.month,info.monthDay or info.day,info.hour or 0,info.minute or 0)
        end
        if not dateText then return nil, "Missing event date; inspect /gs debug" end
        events[#events+1] = {
            id = tostring(info.eventID or info.eventId or info.calendarEventID or (title .. "|" .. dateText)),
            title = title, startTime = dateText,
            description = type(info.description) == "string" and info.description or "",
            eventType = tostring(info.eventType or info.calendarType or ""),
            inviteStatus = tostring(info.inviteStatus or "")
        }
    end
    local region,ruleset,faction = detectedIdentity()
    -- Legacy transport realm remains stable until the server migrates the guild.
    return {schemaVersion=1,guild=guild,realm="Forever",region=region,ruleset=ruleset,faction=faction,exportedAt=time(),events=events}
end
local scan
local autoEnabled = true
local queued = false
local lastAttempt = 0
local ownEvent = nil
local function calendarVisible()
    return CalendarFrame and CalendarFrame:IsShown()
end
local function busy()
    return (InCombatLockdown and InCombatLockdown()) or calendarVisible() or (C_Calendar and C_Calendar.IsEventOpen and C_Calendar.IsEventOpen())
end
local function closeOwnedEvent()
    if not ownEvent then return end
    local current = C_Calendar.GetEventIndex()
    if current and current.offsetMonths == ownEvent.offsetMonths and current.monthDay == ownEvent.monthDay and current.eventIndex == ownEvent.eventIndex and not calendarVisible() and not (InCombatLockdown and InCombatLockdown()) then
        pcall(C_Calendar.CloseEvent)
    end
    ownEvent = nil
end
local function finish(data, automatic)
    data.exportedAt = time()
    local ok, members = pcall(collectGuildMembers)
    if ok and members then data.guildMembers=members end
    local payload = json(data)
    GuildsyncDB = {payload=payload, autoEnabled=autoEnabled}
    local total = 0
    for _,event in ipairs(data.events) do total = total + #(event.participants or {}) end
    if not automatic then
        print("|cff55ff88Guildwatch:|r " .. #data.events .. " events, " .. total .. " participant entries prepared (" .. #payload .. " bytes).")
        print("|cffffff00Guildwatch:|r Type /reload manually or log out to write SavedVariables to disk.")
    end
end
local function export(automatic)
    local function report(message)
        if not automatic then print(message) end
    end
    if automatic and busy() then return end
    requestRoster()
    lastAttempt = GetTime()
    if scan then report("Guildwatch: scan already running"); return end
    if automatic and C_Calendar and C_Calendar.OpenCalendar then pcall(C_Calendar.OpenCalendar) end
    local ok, data, err = pcall(collect)
    if not ok or not data then report("Guildwatch: " .. tostring(ok and err or data)); return end
    scan = true
    local i, failures = 0, 0
    local function nextEvent()
        i = i + 1
        local e = data.events[i]
        if not e then
            scan = nil
            report("Guildwatch: " .. failures .. " participant lists unavailable.")
            if automatic and (failures > 0 or #data.events == 0) then
                report("Guildwatch: incomplete automatic scan; previous snapshot retained. Use /gs sync to export an intentionally empty calendar.")
            else finish(data, automatic) end
            return
        end
        local function skip(reason)
            report("Guildwatch: " .. e.title .. ": " .. tostring(reason or "unknown error"))
            failures = failures + 1
            e.participantsComplete = false
            C_Timer.After(0.3,nextEvent)
        end
        local success, idx = pcall(C_Calendar.GetGuildEventSelectionInfo,i)
        if not success or not idx then skip("no selection index: " .. tostring(idx)); return end
        local day = C_Calendar.GetDayEvent(idx.offsetMonths,idx.monthDay,idx.eventIndex)
        if not day then skip("day event missing"); return end
        if day.eventID and tostring(day.eventID) ~= e.id and day.title ~= e.title then skip("event mismatch: " .. tostring(day.eventID) .. " / " .. tostring(day.title)); return end
        if automatic and busy() then
            scan = nil
            report("Guildwatch: automatic scan deferred; previous snapshot retained.")
            return
        end
        if C_Calendar.IsEventOpen() then C_Calendar.CloseEvent() end
        local attempts, complete, notified, stable, lastSignature = 0, false, false, 0, nil
        local listener = CreateFrame("Frame")
        listener:RegisterEvent("CALENDAR_UPDATE_INVITE_LIST")
        listener:SetScript("OnEvent",function(_,_,hasCompleteList)
            notified = true
            if hasCompleteList == true then complete = true end
        end)
        local opened, result = pcall(C_Calendar.OpenEvent,idx.offsetMonths,idx.monthDay,idx.eventIndex)
        if not opened or result == false then listener:UnregisterAllEvents(); skip("OpenEvent failed: " .. tostring(result)); return end
        ownEvent = idx
        local function read()
            if automatic and ((InCombatLockdown and InCombatLockdown()) or (CalendarFrame and CalendarFrame:IsShown())) then
                listener:UnregisterAllEvents()
                scan = nil
                -- Do not close a calendar that the player is now using. If combat started,
                -- cleanup the addon-owned selection when combat ends.
                if calendarVisible() then ownEvent = nil end
                return
            end
            attempts = attempts + 1
            local current = C_Calendar.GetEventIndex()
            local info = C_Calendar.GetEventInfo()
            local matched = current and current.offsetMonths == idx.offsetMonths and current.monthDay == idx.monthDay and current.eventIndex == idx.eventIndex and info and info.title == e.title
            if matched and not C_Calendar.IsActionPending() then
                local list = {__array=true}
                local n = C_Calendar.GetNumInvites()
                local valid = type(n) == "number"
                if valid then
                    for j=1,n do
                        local p = C_Calendar.EventGetInvite(j)
                        if not p or not p.name then valid = false; break end
                        list[#list+1] = {name=p.name,class=tostring(p.classFilename or ""),className=tostring(p.className or ""),status=tonumber(p.inviteStatus) or -1,level=tonumber(p.level) or 0}
                    end
                end
                if valid then
                    local signature = json(list)
                    if signature == lastSignature then stable = stable + 1 else stable = 0; lastSignature = signature end
                    if not complete and not (notified and n > 0 and stable >= 4) and not (n > 0 and stable >= 8) then
                        valid = false
                    end
                end
                if valid then
                    report("Guildwatch: " .. e.title .. ": " .. n .. " participants")
                    e.participants=list
                    e.participantsComplete=true
                    e.description=info.description or ""
                    listener:UnregisterAllEvents()
                    if automatic then closeOwnedEvent() else C_Calendar.CloseEvent(); ownEvent = nil end
                    C_Timer.After(0.3,nextEvent)
                    return
                end
            end
            if attempts >= 40 then
                listener:UnregisterAllEvents()
                if automatic then closeOwnedEvent() elseif C_Calendar.IsEventOpen() then C_Calendar.CloseEvent(); ownEvent = nil end
                skip("timeout; matched=" .. tostring(matched) .. ", pending=" .. tostring(C_Calendar.IsActionPending()) .. ", inviteUpdate=" .. tostring(notified) .. ", complete=" .. tostring(complete) .. ", count=" .. tostring(C_Calendar.GetNumInvites()))
            else C_Timer.After(0.25,read) end
        end
        C_Timer.After(0.25,read)
    end
    report("Guildwatch: scanning participant lists. Do not interact with calendar.")
    nextEvent()
end
local function automaticTick()
    if autoEnabled and not scan and not busy() then export(true) end
end
local function queueAutomatic()
    if not autoEnabled or scan or queued or GetTime()-lastAttempt < 30 then return end
    queued = true
    C_Timer.After(5,function()
        queued = false
        automaticTick()
    end)
end
SLASH_GUILDSYNC1 = "/gs"
SLASH_GUILDSYNC2 = "/guildsync"
SLASH_GUILDSYNC3 = "/guildwatch"
SLASH_GUILDSYNC4 = "/gw"
SlashCmdList.GUILDSYNC = function(msg)
    if msg == "realm" then
        local region,ruleset,faction=detectedIdentity()
        print("Guildwatch: region=" .. (region~="" and region or "unknown") .. ", ruleset=" .. (ruleset~="" and ruleset or "unknown") .. ", faction=" .. (faction~="" and faction or "unknown"))
    elseif msg == "debug" then
        if C_Calendar and C_Calendar.GetGuildEventInfo then
            local ok, info = pcall(C_Calendar.GetGuildEventInfo,1)
            if ok and type(info)=="table" then for k,v in pairs(info) do print(tostring(k),tostring(v)); if type(v)=="table" then for a,b in pairs(v) do print("  "..tostring(a),tostring(b)) end end end else print(tostring(info)) end
        end
    elseif msg == "auto off" then
        autoEnabled = false
        if not GuildsyncDB then GuildsyncDB = {} end
        GuildsyncDB.autoEnabled = false
        print("Guildwatch: automatic scans disabled.")
    elseif msg == "auto on" then
        autoEnabled = true
        if not GuildsyncDB then GuildsyncDB = {} end
        GuildsyncDB.autoEnabled = true
        automaticTick()
    elseif msg == "sync" then
        export()
    elseif msg == "export" then export()
    else print("Guildwatch: /gs export | /gs sync | /gs debug | /gs realm | /gs auto on | /gs auto off") end
end
f:RegisterEvent("PLAYER_LOGIN")
f:RegisterEvent("PLAYER_LOGOUT")
f:RegisterEvent("PLAYER_REGEN_ENABLED")
pcall(f.RegisterEvent,f,"CALENDAR_UPDATE_EVENT_LIST")
pcall(f.RegisterEvent,f,"CALENDAR_UPDATE_GUILD_EVENTS")
f:SetScript("OnEvent",function(_,event)
    if event=="PLAYER_LOGIN" then
        autoEnabled = not GuildsyncDB or GuildsyncDB.autoEnabled ~= false
        requestRoster()
        if C_Calendar and C_Calendar.OpenCalendar then pcall(C_Calendar.OpenCalendar) end
        C_Timer.After(20, automaticTick)
        C_Timer.NewTicker(300, automaticTick)
    elseif event=="PLAYER_REGEN_ENABLED" then
        if not scan then closeOwnedEvent() end
        queueAutomatic()
    elseif event=="CALENDAR_UPDATE_EVENT_LIST" or event=="CALENDAR_UPDATE_GUILD_EVENTS" then
        queueAutomatic()
    elseif event=="PLAYER_LOGOUT" then
        -- Keep last completed asynchronous scan; logout cannot wait for invites.
    end
end)
