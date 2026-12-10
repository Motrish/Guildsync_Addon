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
    local realm = GetRealmName()
    if type(realm) ~= "string" or not realm:match("%S") then realm = "Forever" end
    return {schemaVersion=1,guild=guild,realm=realm,exportedAt=time(),events=events}
end
local function export()
    local ok, data, err = pcall(collect)
    if not ok or not data then print("|cffff5555Guildsync:|r " .. tostring(ok and err or data)); return false end
    GuildsyncDB = {payload=json(data)}
    print("|cff55ff88Guildsync:|r " .. #data.events .. " events exported. /reload or logout to save.")
    return true
end
SLASH_GUILDSYNC1 = "/gs"
SLASH_GUILDSYNC2 = "/guildsync"
SlashCmdList.GUILDSYNC = function(msg)
    if msg == "debug" then
        if C_Calendar and C_Calendar.GetGuildEventInfo then
            local ok, info = pcall(C_Calendar.GetGuildEventInfo,1)
            if ok and type(info)=="table" then for k,v in pairs(info) do print(tostring(k),tostring(v)); if type(v)=="table" then for a,b in pairs(v) do print("  "..tostring(a),tostring(b)) end end end else print(tostring(info)) end
        end
    elseif msg == "sync" then
        if export() then ReloadUI() end
    elseif msg == "export" then export()
    else print("Guildsync: /gs export | /gs sync | /gs debug") end
end
f:RegisterEvent("PLAYER_LOGIN")
f:RegisterEvent("PLAYER_LOGOUT")
f:SetScript("OnEvent",function(_,event)
    if event=="PLAYER_LOGIN" then
        if C_Calendar and C_Calendar.OpenCalendar then pcall(C_Calendar.OpenCalendar) end
        print("Guildsync loaded. Open calendar, then /gs sync.")
    elseif event=="PLAYER_LOGOUT" then
        -- Preserve the last explicit export if calendar data is unavailable.
        local ok,data=pcall(collect)
        if ok and data and #data.events>0 then GuildsyncDB={payload=json(data)} end
    end
end)
