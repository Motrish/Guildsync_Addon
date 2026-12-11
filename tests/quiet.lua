local messages,queue,frames={}, {}, {}
local ticker
print=function(...) messages[#messages+1]=tostring((...)) end
SlashCmdList={}
CreateFrame=function()
    local frame={}
    function frame:RegisterEvent() end
    function frame:UnregisterAllEvents() end
    function frame:SetScript(_,fn) self.callback=fn end
    frames[#frames+1]=frame
    return frame
end
C_Timer={
    After=function(_,fn) queue[#queue+1]=fn end,
    NewTicker=function(_,fn) ticker=fn end
}
local function drain()
    local count=0
    while #queue>0 do
        count=count+1
        assert(count<1000,"Unbounded scan")
        table.remove(queue,1)()
    end
end
GetTime=function() return 100 end
time=function() return 1796942272 end
GetGuildInfo=function() return "Test Guild" end
local open=false
local fail=false
C_Calendar={
    OpenCalendar=function() end,
    GetNumGuildEvents=function() return 1 end,
    GetGuildEventInfo=function() return {eventID=1,title="Test Raid",startTime={year=2026,month=12,day=20,hour=20}} end,
    GetGuildEventSelectionInfo=function() if not fail then return {offsetMonths=0,monthDay=20,eventIndex=1} end end,
    GetDayEvent=function() return {eventID=1,title="Test Raid"} end,
    IsEventOpen=function() return open end,
    OpenEvent=function() open=true;return true end,
    CloseEvent=function() open=false end,
    GetEventIndex=function() return {offsetMonths=0,monthDay=20,eventIndex=1} end,
    GetEventInfo=function() return {title="Test Raid",description=""} end,
    IsActionPending=function() return false end,
    GetNumInvites=function() return 1 end,
    EventGetInvite=function() return {name="Testmage",classFilename="MAGE",inviteStatus=6,level=60} end
}
dofile("Guildsync/Guildsync.lua")
frames[1].callback(frames[1],"PLAYER_LOGIN")
drain()
assert(#messages==0,"Automatic success or login printed chat messages")
assert(GuildsyncDB and GuildsyncDB.payload:find("Testmage",1,true),"Automatic scan did not export")
local previous=GuildsyncDB.payload
fail=true
ticker()
drain()
assert(#messages==0,"Automatic incomplete scan printed chat messages")
assert(GuildsyncDB.payload==previous,"Incomplete scan replaced snapshot")
fail=false
SlashCmdList.GUILDSYNC("sync")
drain()
assert(#messages>0,"Manual diagnostics missing")
