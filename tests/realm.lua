local logged
SlashCmdList={}
CreateFrame=function() return {RegisterEvent=function()end,SetScript=function()end} end
print=function(v) logged=v end
Enum={GameRule={HardcoreRuleset=1,PvPRuleset=2,RPRuleset=3}}
local flags={}
C_GameRules={IsGameRuleActive=function(id) return flags[id] end}
GetCurrentRegion=function() return 3 end
UnitFactionGroup=function() return "Alliance" end
dofile("Guildsync/Guildsync.lua")
local function check(h,p,r,expected)
  flags={h,p,r}
  SlashCmdList.GUILDSYNC("realm")
  assert(logged=="Guildwatch: region=EU, ruleset="..expected..", faction=Alliance",logged)
end
check(false,false,false,"PvE")
check(false,true,false,"PvP")
check(false,false,true,"RP-PvE")
check(false,true,true,"RP-PvP")
check(true,false,false,"Hardcore")
check(false,nil,false,"unknown")
C_GameRules.IsGameRuleActive=function()error("unavailable")end
check(false,false,false,"unknown")
