# Rebuilds the copy-paste/ files from src/. Run from the repo root: python3 tools/bundle_copy_paste.py copy-paste
import re,sys
root='src/'
def body(path, name):
    s=open(root+path).read()
    s=s.replace('--!strict\n','')
    s=re.sub(r'^local \w+ = require\(.*\)\n','',s,flags=re.M)
    s=s.replace('export type','type')
    s=re.sub(r'\bFloorGen\.(Room|FloorInfo)\b','any',s)
    lines=['\t'+l if l.strip() else '' for l in s.strip('\n').split('\n')]
    return f'-- ===== {name} =====\nlocal {name} = (function()\n' + '\n'.join(lines) + '\nend)()\n'
def main(path):
    s=open(root+path).read().replace('--!strict\n','')
    s=re.sub(r'^local \w+ = require\(.*\)\n','',s,flags=re.M)
    s=s.replace('require(game:GetService("ReplicatedStorage").Shared.Config)','Config')
    s=re.sub(r'\bFloorGen\.(Room|FloorInfo)\b','any',s)
    return '-- ===== Main =====\n'+s.strip('\n')+'\n'
hdr='local Config = require(game:GetService("ReplicatedStorage"):WaitForChild("Config"))\n\n'
server=('-- Floorbreak SERVER. Put this in a Script named "Server" inside ServerScriptService.\n'+hdr+
  body('shared/TimeScale.luau','TimeScale')+'\n'+body('shared/Animals.luau','Animals')+'\n'+body('server/SlowMo.luau','SlowMo')+'\n'+body('server/Doors.luau','Doors')+'\n'+body('server/Avatar.luau','Avatar')+'\n'+body('server/Enemies.luau','Enemies')+'\n'+body('server/Combat.luau','Combat')+'\n'+body('server/Build.luau','Build')+'\n'+body('server/Furniture.luau','Furniture')+'\n'+body('server/TestMap.luau','TestMap')+'\n'+body('server/FloorGen.luau','FloorGen')+'\n'+body('server/Levels.luau','Levels')+'\n'+main('server/Main.server.luau'))
client=('-- Floorbreak CLIENT. Put this in a LocalScript named "Client" inside StarterPlayer > StarterPlayerScripts.\n'+hdr+
  body('shared/TimeScale.luau','TimeScale')+'\n'+body('shared/Animals.luau','Animals')+'\n'+body('client/Movement.luau','Movement')+'\n'+body('client/Hud.luau','Hud')+'\n'+body('client/CameraFeel.luau','CameraFeel')+'\n'+body('client/SlowMoEffects.luau','SlowMoEffects')+'\n'+body('client/Breach.luau','Breach')+'\n'+body('client/LevelHud.luau','LevelHud')+'\n'+body('client/Gun.luau','Gun')+'\n'+body('client/BackupControls.luau','BackupControls')+'\n'+main('client/Main.client.luau'))
cfg='-- Floorbreak CONFIG. Put this in a ModuleScript named "Config" inside ReplicatedStorage.\n'+open(root+'shared/Config.luau').read()
out=sys.argv[1]
open(out+'/1-Config.lua','w').write(cfg)
open(out+'/2-Server.lua','w').write(server)
open(out+'/3-Client.lua','w').write(client)
