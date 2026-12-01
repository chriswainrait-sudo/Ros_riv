

local PRIME_ENV = (getgenv and getgenv()) or _G
local PRIME_RUNTIME_KEY = "__PRIME_RACKET_RIVALS_RUNTIME_V2"
local previousRuntime = PRIME_ENV[PRIME_RUNTIME_KEY]
if type(previousRuntime) == "table" and type(previousRuntime.Shutdown) == "function" then
    pcall(previousRuntime.Shutdown)
end

local PrimeRuntime = {
    Shutdown = nil,
    Connections = {},
    Cleanups = {},
    IsShuttingDown = false
}
PRIME_ENV[PRIME_RUNTIME_KEY] = PrimeRuntime
PrimeRuntime.Errors = {}
local readThreadIdentity = getthreadidentity or getidentity
local writeThreadIdentity = setthreadidentity or setidentity
function PrimeRuntime.Protect(callback, ...)
    local identity
    if type(readThreadIdentity) == "function" and type(writeThreadIdentity) == "function" then
        local ok, current = pcall(readThreadIdentity)
        if ok then identity = current end
    end
    local result = table.pack(pcall(callback, ...))
    if identity ~= nil then
        local restored, failure = pcall(writeThreadIdentity, identity)
        if not restored then return false, "Context restore failed: " .. tostring(failure) end
    end
    return table.unpack(result, 1, result.n)
end
function PrimeRuntime.Run(n, f)
    local ok, e = PrimeRuntime.Protect(f)
    if not ok then
        table.insert(PrimeRuntime.Errors, n .. ": " .. tostring(e))
        warn("RacketRivals/" .. n .. ": " .. tostring(e))
    end
    return ok
end

local function TrackRuntimeConnection(connection)
    if connection then
        table.insert(PrimeRuntime.Connections, connection)
    end
    return connection
end

local function TrackRuntimeCleanup(callback)
    if type(callback) == "function" then
        table.insert(PrimeRuntime.Cleanups, callback)
    end
    return callback
end

local UIEnvironment
local NexusUI, Window, Tabs, Options
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local UserInputService = game:GetService("UserInputService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local LocalPlayer = Players.LocalPlayer
local IS_MOBILE
local function Shutdown()
    if PrimeRuntime.IsShuttingDown then return end
    PrimeRuntime.IsShuttingDown = true
    if Options then
        for _, option in pairs(Options) do
            if type(option) == "table" and option.IsToggle and option.Value then pcall(option.SetValue, option, false) end
        end
    end
    local activeWindow = Window or UIEnvironment and UIEnvironment.Window
    if activeWindow then
        pcall(activeWindow.Destroy, activeWindow)
    elseif UIEnvironment then
        local ui = NexusUI or UIEnvironment.NexusUI
        if ui and type(ui.UnloadFeatures) == "function" then pcall(ui.UnloadFeatures, ui) end
        local parent = UIEnvironment.GuiParent
        local partial = parent and parent:FindFirstChild("NexusRacketRivalsUI")
        if partial then pcall(partial.Destroy, partial) end
    end
    for index = #PrimeRuntime.Cleanups, 1, -1 do pcall(PrimeRuntime.Cleanups[index]) end
    table.clear(PrimeRuntime.Cleanups)
    for _, connection in ipairs(PrimeRuntime.Connections) do
        pcall(function() if connection and connection.Connected then connection:Disconnect() end end)
    end
    table.clear(PrimeRuntime.Connections)
    if PRIME_ENV[PRIME_RUNTIME_KEY] == PrimeRuntime then PRIME_ENV[PRIME_RUNTIME_KEY] = nil end
end
PrimeRuntime.Shutdown = Shutdown

function PrimeRuntime.Require(module)
    error('Direct game module initialization is disabled.',0)
end

local RR = {Modules = {}, Pending = {}, Retry = {}, Faults = {}, State = {}, Cache = {}, Hooks = {}}
PrimeRuntime.Game = RR
function RR.Path(path)
    local node = game
    for name in path:gmatch('[^.]+') do node = node and node:FindFirstChild(name); if not node then return end end
    return node
end
function RR.Get(path)
    if RR.Modules[path] ~= nil then return RR.Modules[path] end
    if PrimeRuntime.IsShuttingDown then return end
    RR.ScanRuntime()
    if RR.Modules[path]~=nil then return RR.Modules[path] end
    RR.Faults[path]='Waiting for an existing game object; module initialization is disabled.'
end
function RR.Value(name)
    local values = RR.Get('ReplicatedStorage.Values')
    if not values then return end
    local ok, result = pcall(function() return values[name]:Get() end)
    if ok then return result end
end
function RR.Control()
    return RR.Get('ReplicatedFirst.Classes.PlayerControl')
end
function RR.Root(player)
    local char = (player or LocalPlayer).Character
    return char and char:FindFirstChild('HumanoidRootPart'), char and char:FindFirstChildOfClass('Humanoid')
end
function RR.Active() return RR.Value('PLAYER_ACTIVE_STATE') == true end
function RR.ValidSwingButton(button)
    if type(button)~='table' then return false end
    local manifest=rawget(button,'Manifest')
    local config=type(manifest)=='table' and rawget(manifest,'Config')
    if type(config)~='table' or rawget(config,'ButtonClass')~='SwingInputButton' then return false end
    local ok,valid=pcall(function()
        local input=rawget(manifest,'Input')
        local object=rawget(button,'Object')
        local gui=LocalPlayer:FindFirstChildOfClass('PlayerGui')
        return config and config.ButtonClass=='SwingInputButton' and input and type(input._InputBegan)=='function' and type(input.Release)=='function'
            and gui and typeof(object)=='Instance' and object:IsDescendantOf(gui)
    end)
    return ok and valid==true
end
function RR.ValidDashButton(button)
    if type(button)~='table' then return false end
    local manifest=rawget(button,'Manifest')
    local config=type(manifest)=='table' and rawget(manifest,'Config')
    if type(config)~='table' or config.ButtonClass~='DashInputButton' then return false end
    local ok,valid=pcall(function()
        local input=manifest.Input
        local object=button.Object
        local gui=LocalPlayer:FindFirstChildOfClass('PlayerGui')
        return input and type(input._InputBegan)=='function' and type(input.Release)=='function'
            and gui and typeof(object)=='Instance' and object:IsDescendantOf(gui)
    end)
    return ok and valid==true
end
function RR.FindDashInput()
    if RR.ValidDashButton(RR.DashButton) then return RR.DashButton.Manifest.Input end
    local manifest=RR.DashManifest
    local input=type(manifest)=='table' and manifest.Input
    local config=type(manifest)=='table' and manifest.Config
    if type(config)=='table' and config.ButtonClass=='DashInputButton' and type(input)=='table'
        and type(input._InputBegan)=='function' and type(input.Release)=='function' then return input end
    RR.ScanRuntime()
end
function RR.FindSwingGUI()
    if RR.ValidSwingButton(RR.SwingButton) and rawget(RR.SwingButton,'VirtualKey') then return RR.SwingButton end
    if os.clock()<(RR.NextGuiSearch or 0) then return end
    RR.NextGuiSearch=os.clock()+1
    local gui=LocalPlayer:FindFirstChildOfClass('PlayerGui')
    local inputs=gui and gui:FindFirstChild('INPUT_BUTTONS')
    if not inputs then RR.Faults.SwingInput='Waiting for game input UI.'; return end
    local ok,manager=pcall(game.GetService,game,'VirtualInputManager')
    if not ok then manager=nil end
    if not manager and not (type(keypress)=='function' and type(keyrelease)=='function') then
        RR.Faults.SwingInput='Native key input is unavailable.'
        return
    end
    local key=Enum.KeyCode.F
    for _,node in ipairs(inputs:GetDescendants()) do
        if node.Name=='Swing_Button' then
            local frame=node:FindFirstChild('KeybindFrame')
            local keyboard=frame and frame:FindFirstChild('Keyboard')
            local label=keyboard and keyboard:FindFirstChild('TextLabel')
            if label then
                local found,value=pcall(function() return Enum.KeyCode[label.Text] end)
                if found and value and value~=Enum.KeyCode.Unknown then key=value end
            end
            break
        end
    end
    local input={Enabled=true,IsPressed=false}
    local route
    function input:_InputBegan()
        if self.IsPressed or UserInputService:GetFocusedTextBox() then return end
        local worked,failure=false,nil
        if manager then worked,failure=pcall(manager.SendKeyEvent,manager,true,key,false,game) end
        if worked then route='native key'
        elseif key==Enum.KeyCode.F and type(keypress)=='function' and type(keyrelease)=='function' then
            worked,failure=pcall(keypress,0x46)
            if worked then route='key input' end
        end
        if not worked then RR.Faults.SwingInput='Key press failed: '..tostring(failure); return end
        self.IsPressed=true
        RR.InputRoute=route
        RR.Faults.SwingInput=nil
    end
    function input:Release()
        if not self.IsPressed then return end
        local worked,failure
        if route=='native key' then worked,failure=pcall(manager.SendKeyEvent,manager,false,key,false,game)
        else worked,failure=pcall(keyrelease,0x46) end
        if worked then self.IsPressed=false else RR.Faults.SwingInput='Key release failed: '..tostring(failure) end
    end
    RR.SwingButton={VirtualKey=true,Object=inputs,Manifest={Config={ButtonClass='SwingInputButton'},Input=input},Route='native key'}
    RR.SwingManifest=RR.SwingButton.Manifest
    RR.Faults.SwingInput=nil
    return RR.SwingButton
end
function RR.DecodeBallPacket(payload)
    if typeof(payload)~='buffer' or buffer.len(payload)~=35 then return end
    local offset=0
    local function read(bits,signed)
        local value,shift=0,0
        while bits>0 do
            local byte=math.floor(offset/8)
            local bit=offset%8
            local n=math.min(bits,8-bit)
            value+=bit32.extract(buffer.readu8(payload,byte),bit,n)*2^shift
            offset+=n
            shift+=n
            bits-=n
        end
        if signed and value>=2^(shift-1) then value-=2^shift end
        return value
    end
    local id=tostring(read(10,false))
    offset+=64
    local position=Vector3.new(read(23,true)/1000,read(23,true)/1000,read(23,true)/1000)
    local velocity=Vector3.new(read(24,true)/1000,read(24,true)/1000,read(24,true)/1000)
    if position.Magnitude>10000 or velocity.Magnitude>5000 then return end
    return id,position,velocity
end
RR.Packets={}
RR.BallFolders={}
RR.BallRoots=setmetatable({},{__mode='k'})
RR.WorldMarkers=setmetatable({},{__mode='k'})
RR.WorldOffsets={}
function RR.StartWorldProbe()
    if RR.WorldProbeStarted then return end
    local fx=Workspace:FindFirstChild('FX')
    if not fx then return end
    RR.WorldProbeStarted=true
    local function observe(part)
        if part:IsA('BasePart') and part.Name=='TrailPart' and part:FindFirstChild('A1') and part:FindFirstChild('A2') and part:FindFirstChild('A3') then RR.WorldMarkers[part]=os.clock() end
    end
    for _,part in ipairs(fx:GetChildren()) do observe(part) end
    TrackRuntimeConnection(fx.ChildAdded:Connect(observe))
end
function RR.UpdateWorldProbe()
    RR.StartWorldProbe()
    local root=RR.Root()
    if not root then return end
    local now=os.clock()
    local marker,latest=nil,-math.huge
    for part,born in pairs(RR.WorldMarkers) do
        local a1=part.Parent and part:FindFirstChild('A1')
        local trail=a1 and a1:FindFirstChildOfClass('Trail')
        if now-born>.5 or not part.Parent then RR.WorldMarkers[part]=nil
        elseif trail and trail.Enabled and born>latest and (part.Position-root.Position).Magnitude<350 then marker,latest=part,born end
    end
    if not marker then RR.ProbeSample=nil; return end
    local packet,count=nil,0
    for _,item in pairs(RR.Packets) do
        if now-item.Time<=.25 then packet,count=item,count+1 end
    end
    if count~=1 then RR.ProbeSample=nil; return end
    local age=now-packet.Time
    local localPosition=packet.Position+packet.Velocity*math.clamp(age-.032,-.032,.05)
    local offset=marker.Position-localPosition
    local previous=RR.WorldOffsets[packet.Id]
    if previous and (previous.Offset-offset).Magnitude<10 then offset=previous.Offset*.75+offset*.25 end
    RR.WorldOffsets[packet.Id]={Offset=offset,Time=now}
    RR.ProbeSample={Id=packet.Id,Position=marker.Position,Time=now}
end
function RR.RegisterBallFolder(folder)
    if typeof(folder)~='Instance' or not folder:IsA('Folder') or not folder.Name:match('^%d+$') then return end
    if folder:GetAttribute('SpawnPosition')~=nil or folder:GetAttribute('GameId')~=nil then RR.BallFolders[folder.Name]=folder end
end
function RR.WorldPacket(packet)
    local calibration=RR.WorldOffsets[packet.Id]
    if calibration then return packet.Position+calibration.Offset,'calibrated' end
    local folder=RR.BallFolders[packet.Id]
    if not folder then
        for root in pairs(RR.BallRoots) do
            local child=root:FindFirstChild(packet.Id)
            if child then folder=child; RR.BallFolders[packet.Id]=child; break end
        end
    end
    if not folder then return packet.Position,'unresolved' end
    local spawn=folder:GetAttribute('SpawnPosition')
    local gameId=folder:GetAttribute('GameId')
    packet.GameId=gameId
    if typeof(spawn)~='Vector3' then return packet.Position,'unresolved' end
    local courts=Workspace:FindFirstChild('Courts')
    local court=courts and gameId and courts:FindFirstChild(tostring(gameId))
    local map=court and court:FindFirstChild('Map')
    local floor=map and (map:FindFirstChild('OccludeFloor') or map:FindFirstChild('Floor'))
    if not floor then return packet.Position,'unresolved' end
    local function within(position)
        local p=floor.CFrame:PointToObjectSpace(position)
        return math.abs(p.X)<=floor.Size.X*.5+25 and math.abs(p.Z)<=floor.Size.Z*.5+25 and p.Y>=-10 and p.Y<=180
    end
    if within(packet.Position) then return packet.Position,'world' end
    local translated=packet.Position+spawn
    if within(translated) then return translated,'spawn-relative' end
    return packet.Position,'unresolved'
end
RR.NativeBalls=setmetatable({},{__mode='k'})
function RR.Field(object,key)
    if type(object)=='table' then
        local value=rawget(object,key)
        if value~=nil then return value end
    elseif typeof(object)~='Instance' then return end
    local ok,value=pcall(function() return object[key] end)
    if ok then return value end
end
function RR.Vector(value)
    if typeof(value)~='Vector3' and typeof(value)~='vector' then return end
    local x,y,z=value.X,value.Y,value.Z
    if x~=x or y~=y or z~=z or math.abs(x)>1e6 or math.abs(y)>1e6 or math.abs(z)>1e6 then return end
    return Vector3.new(x,y,z)
end
RR.RetiredBalls={}
function RR.BallPosition(ball)
    if typeof(ball)=='Instance' then
        if ball:IsA('BasePart') and ball.Parent then return RR.Vector(ball.Position) end
        return
    end
    if type(ball)~='table' then return end
    local position=RR.Vector(RR.Field(ball,'Position'))
    if position then return position end
    local frame=RR.Field(ball,'_lastCFrame')
    if typeof(frame)=='CFrame' then return RR.Vector(frame.Position) end
end
function RR.BallUsable(ball)
    if typeof(ball)=='Instance' then return ball:IsA('BasePart') and ball.Parent~=nil and not ball.Anchored and ball.Transparency<1 end
    if type(ball)~='table' or RR.Field(ball,'Destroyed') or RR.Field(ball,'_destroyed') or RR.Field(ball,'Anchored') then return false end
    local id=RR.Field(ball,'Id')
    return not (id and RR.RetiredBalls[tostring(id)] and os.clock()-RR.RetiredBalls[tostring(id)]<2)
end
function RR.AcceptBallPacket(action,payload)
    if PrimeRuntime.IsShuttingDown then return end
    if action=='Destroy' then
        local id=tostring(payload)
        RR.RetiredBalls[id]=os.clock()
        RR.Packets[id],RR.WorldOffsets[id]=nil,nil
        if RR.SwingMotion and RR.SwingMotion.Id==id then RR.SwingMotion=nil end
        if RR.LastPacket and RR.LastPacket.Id==id then RR.LastPacket=nil end
        return
    end
    if action~='Update' then return end
    local ok,id,p,v=pcall(RR.DecodeBallPacket,payload)
    if not ok or not id or not RR.Vector(p) or not RR.Vector(v) then return end
    local now=os.clock()
    if RR.RetiredBalls[id] and now-RR.RetiredBalls[id]<.5 then return end
    RR.RetiredBalls[id]=nil
    local packet=RR.Packets[id] or {Ball={Id=id,Radius=.5,Anchored=false,Transparency=0}}
    local dt=packet.Time and now-packet.Time or 0
    local acceleration=Vector3.zero
    if packet.Velocity and dt>.003 and dt<.12 then
        local a=(v-packet.Velocity)/dt
        if a.Magnitude<=6000 then acceleration=(packet.Acceleration or Vector3.zero):Lerp(a,.55) end
    end
    packet.Acceleration=acceleration
    packet.Id,packet.Position,packet.Velocity,packet.Time=id,p,v,now
    packet.Ball.Position,packet.Ball.Velocity=p,v
    RR.Packets[id]=packet
    RR.LastPacket=packet
    RR.PacketCount=(RR.PacketCount or 0)+1
end
function RR.StartPackets()
    if RR.PacketListening then
        if RR.RefreshPacketObjects and not RR.RefreshingPackets and os.clock()>=(RR.NextPacketRefresh or 0) and (not RR.LastPacket or os.clock()-RR.LastPacket.Time>.3) then
            RR.NextPacketRefresh=os.clock()+2
            RR.RefreshingPackets=true
            task.spawn(function()
                pcall(RR.RefreshPacketObjects)
                RR.RefreshingPackets=false
            end)
        end
        return
    end
    RR.PacketListening=true
    local seen={}
    local roots={}
    local function metadata(object)
        RR.RegisterBallFolder(object)
        if typeof(object)~='Instance' or not object:IsA('Folder') or roots[object] then return end
        if object.Name~='Folder' and object.Name~='BallReplicationFolder' then return end
        roots[object]=true
        RR.BallRoots[object]=true
        for _,child in ipairs(object:GetChildren()) do RR.RegisterBallFolder(child) end
        TrackRuntimeConnection(object.ChildAdded:Connect(RR.RegisterBallFolder))
    end
    local function add(remote)
        if typeof(remote)~='Instance' or seen[remote] then return end
        if remote.Name~='Action' and remote.Name~='BallReplication' and remote.Name~='BallReplicationUnreliable' then return end
        if not remote:IsA('RemoteEvent') and not remote:IsA('UnreliableRemoteEvent') then return end
        seen[remote]=true
        local ok,connection=pcall(function() return remote.OnClientEvent:Connect(RR.AcceptBallPacket) end)
        if ok and connection then RR.PacketRemoteCount=(RR.PacketRemoteCount or 0)+1; TrackRuntimeConnection(connection) end
    end
    task.spawn(function()
        local folder=ReplicatedStorage:FindFirstChild('Remotes')
        if folder then for _,remote in ipairs(folder:GetDescendants()) do add(remote) end end
        local ballFolder=ReplicatedStorage:FindFirstChild('BallReplicationFolder')
        if ballFolder then metadata(ballFolder) end
        RR.RefreshPacketObjects=function()
            if type(getnilinstances)=='function' then
                local ok,objects=pcall(getnilinstances)
                if ok and type(objects)=='table' then
                    for i,remote in ipairs(objects) do
                        if PrimeRuntime.IsShuttingDown then return end
                        add(remote)
                        metadata(remote)
                        if i%250==0 then task.wait() end
                    end
                end
            end
        end
        pcall(RR.RefreshPacketObjects)
        TrackRuntimeConnection(ReplicatedStorage.DescendantAdded:Connect(function(object) add(object); metadata(object) end))
    end)
end
function RR.LatestPacket(ball)
    local root=RR.Root()
    if not root then return end
    local position=RR.BallPosition(ball) or root.Position
    local best,score=nil,math.huge
    local now=os.clock()
    for id,packet in pairs(RR.Packets) do
        local age=now-packet.Time
        if age>2 then RR.Packets[id],RR.WorldOffsets[id]=nil,nil
        elseif age>=0 and age<=.35 then
            local world,space=RR.WorldPacket(packet)
            packet.WorldPosition,packet.Space=world,space
            local distance=(world-position).Magnitude
            if space~='unresolved' and distance<score then best,score=packet,distance end
        end
    end
    return best
end
function RR.ScanRuntime()
    if RR.SwingEnabled and RR.SwingEnabled() and not RR.NeedsRuntime then return end
    if RR.Scanning or PrimeRuntime.IsShuttingDown or os.clock()<(RR.NextScan or 0) then return end
    RR.NextScan=os.clock()+2
    if type(getgc)~='function' then RR.Faults.BallState='Read-only game state access is unavailable.'; return end
    RR.Scanning=true
    task.spawn(function()
        local ok,objects=pcall(getgc,true)
        if ok and type(objects)=='table' then
            local slice=os.clock()
            local function remember(path,value) RR.Modules[path],RR.Faults[path]=value,nil end
            for i,value in ipairs(objects) do
                if PrimeRuntime.IsShuttingDown or RR.SwingEnabled and RR.SwingEnabled() and not RR.NeedsRuntime then break end
                if type(value)=='table' then
                    local position=rawget(value,'Position')
                    local velocity=rawget(value,'Velocity')
                    if (typeof(position)=='Vector3' or typeof(position)=='vector') and (typeof(velocity)=='Vector3' or typeof(velocity)=='vector')
                        and (rawget(value,'serverPhysicsTime')~=nil or rawget(value,'_lastCFrame')~=nil or rawget(value,'Body')~=nil) then RR.NativeBalls[value]=true end
                    if typeof(rawget(value,'_lastCFrame'))=='CFrame' and (rawget(value,'Body')~=nil or rawget(value,'Type')~=nil) then RR.NativeBalls[value]=true end
                    if RR.ValidSwingButton(value) then RR.SwingButton=value; RR.SwingManifest=rawget(value,'Manifest') end
                    if RR.ValidDashButton(value) then RR.DashButton=value; RR.DashManifest=rawget(value,'Manifest') end
                    if type(RR.Field(value,'ALL_BALLS'))=='table' and RR.Field(value,'OnActiveBallChanged') then RR.BallService=value end
                    local config=rawget(value,'Config')
                    if type(config)=='table' and type(rawget(value,'Input'))=='table' then
                        if rawget(config,'ButtonClass')=='SwingInputButton' and (not RR.SwingManifest or rawget(value,'Input').Enabled) then RR.SwingManifest=value end
                        if rawget(config,'ButtonClass')=='SetInputButton' then RR.SetManifest=value end
                        if rawget(config,'ButtonClass')=='DashInputButton' then RR.DashManifest=value end
                    end
                    local moves=rawget(value,'Moves')
                    if type(moves)=='table' and type(rawget(moves,'Swing'))=='table' and type(rawget(moves,'Set'))=='table' and rawget(value,'Lock') then RR.NativeRacket=value end
                    if rawget(value,'Owner')==LocalPlayer and type(rawget(value,'Inventory'))=='table' and type(rawget(value,'Movement'))=='table' then RR.NativeControl=value end
                    if type(rawget(value,'GetStatForPlayer'))=='function' and type(rawget(value,'GetRealValue'))=='function' and type(rawget(value,'GetModifierForPlayer'))=='function' then RR.NativeStats=value end
                    if value==RR.NativeRacket then remember('ReplicatedFirst.Classes.RacketHandler',value) end
                    if value==RR.NativeControl then remember('ReplicatedFirst.Classes.PlayerControl',value) end
                    if type(rawget(value,'Courts'))=='table' and rawget(value,'OnCourtChanged') then remember('ReplicatedFirst.Classes.CourtHandler',value) end
                    if type(rawget(value,'AbilityCooldowns'))=='table' and type(rawget(value,'SlotLocks'))=='table' then remember('ReplicatedFirst.Classes.AbilityHandler',value) end
                    if rawget(value,'PLAYER_ACTIVE_STATE') and rawget(value,'PLAYER_SERVE_STATE') then remember('ReplicatedStorage.Values',value) end
                    if rawget(value,'RACKET_USE_MOVE') and rawget(value,'USE_SWING') then remember('ReplicatedStorage.Actions.ClientActions',value) end
                    if type(rawget(value,'GAME'))=='table' and type(rawget(value,'BALL_REMOTE_REPLICATION_ORDER'))=='table' then remember('ReplicatedStorage.DataBins.SharedData',value) end
                    if type(rawget(value,'Bored'))=='table' and type(rawget(value,'Facepalm'))=='table' and rawget(rawget(value,'Bored'),'AnimationId') then remember('ReplicatedStorage.DataBins.EmoteData',value) end
                    if type(config)=='table' and rawget(config,'ButtonClass')=='SwingInputButton' then remember('ReplicatedFirst.Core.Inputs.Swing',value) end
                    if type(config)=='table' and rawget(config,'ButtonClass')=='SetInputButton' then remember('ReplicatedFirst.Core.Inputs.Set',value) end
                end
                if i%500==0 and os.clock()-slice>.003 then task.wait(); slice=os.clock() end
            end
        else RR.Faults.BallState='Unable to read the active game state.' end
        RR.Scanning=false
        RR.NextScan=os.clock()+3
        if RR.BallService and RR.SwingManifest then RR.Faults.BallState=nil end
    end)
end
function RR.Ball()
    if not RR.BallService or not RR.ValidSwingButton(RR.SwingButton) then RR.ScanRuntime() end
    local current=RR.Field(RR.BallService,'CURRENT_ACTIVE_BALL')
    if RR.BallUsable(current) and RR.BallPosition(current) then return current end
    RR.ScanRuntime()
    local root=RR.Root()
    local balls=RR.Field(RR.BallService,'ALL_BALLS')
    local best,nearest=nil,math.huge
    local function consider(ball)
        if not root or not RR.BallUsable(ball) then return end
        local position=RR.BallPosition(ball)
        if not position then return end
        local distance=(position-root.Position).Magnitude
        if distance<nearest then best,nearest=ball,distance end
    end
    if type(balls)=='table' then for _,ball in pairs(balls) do consider(ball) end end
    for ball in pairs(RR.NativeBalls) do consider(ball) end
    return best
end
function RR.Court()
    local handler = RR.Get('ReplicatedFirst.Classes.CourtHandler')
    return handler and handler.CurrentCourt
end
function RR.Floor()
    local court = RR.Court()
    return court and court.Map and court.Map:FindFirstChild('OccludeFloor')
end
function RR.Reach()
    return 12
end
function RR.ContactReach()
    return 12
end
function RR.ClampCourt(position, own)
    local floor, root = RR.Floor(), RR.Root()
    if not floor or not root then return end
    local p, r = floor.CFrame:PointToObjectSpace(position), floor.CFrame:PointToObjectSpace(root.Position)
    local x = math.max(1, floor.Size.X * .5 - 5)
    local z = math.max(6, floor.Size.Z * .5 - 6)
    local sign = r.Z >= 0 and 1 or -1
    local depth = own and math.clamp(p.Z * sign, 7, z) * sign or math.clamp(p.Z, -z, z)
    return floor.CFrame:PointToWorldSpace(Vector3.new(math.clamp(p.X,-x,x), p.Y, depth))
end
function RR.Enemies()
    local list, floor, root = {}, RR.Floor(), RR.Root()
    if not floor or not root then return list end
    local r = floor.CFrame:PointToObjectSpace(root.Position)
    for _, player in ipairs(Players:GetPlayers()) do
        local p, humanoid = RR.Root(player)
        if player ~= LocalPlayer and p and humanoid and humanoid.Health > 0 then
            local q = floor.CFrame:PointToObjectSpace(p.Position)
            local opposed = LocalPlayer.Team ~= nil and player.Team ~= nil and player.Team ~= LocalPlayer.Team or q.Z * r.Z < 0
            if opposed and math.abs(q.X) < floor.Size.X*.6 and math.abs(q.Z) < floor.Size.Z*.6 and math.abs(q.Y) < 20 then list[#list+1] = player end
        end
    end
    return list
end
function RR.PacketSnapshot()
    RR.UpdateWorldProbe()
    local packet=RR.LatestPacket(nil)
    if not packet then RR.Sample=nil; return end
    local age=os.clock()-packet.Time
    local probe=RR.ProbeSample
    local live=probe and probe.Id==packet.Id and os.clock()-probe.Time<.1
    local position=live and probe.Position or (packet.WorldPosition or packet.Position)+packet.Velocity*math.clamp(age-.032,-.032,.05)
    RR.Sample={Ball=packet.Ball,Position=position,Velocity=packet.Velocity,Time=packet.Time,Age=age,Source=live and 'rendered ball' or 'packet/'..tostring(packet.Space),Id=packet.Id}
    return RR.Sample
end
RR.CircleParts=setmetatable({},{__mode='k'})
RR.CircleMotion=setmetatable({},{__mode='k'})
function RR.CircleSnapshot(peek)
    local root=RR.Root()
    local fx=Workspace:FindFirstChild('FX')
    if not root or not fx then if not peek then RR.Sample=nil end; return end
    local now=os.clock()
    if now>=(RR.NextCircleSearch or 0) then
        RR.NextCircleSearch=now+.1
        for _,part in ipairs(fx:GetDescendants()) do
            if part:IsA('BasePart') and part.Name~='PlayerRadiusPart' then
                local gui=part:FindFirstChild('SurfaceGui')
                local a1=part:FindFirstChild('A1')
                if gui and a1 and gui:FindFirstChild('HeightFrame') and gui:FindFirstChild('ShadowLabel') then
                    if not RR.CircleParts[part] then
                        RR.CircleSerial=(RR.CircleSerial or 0)+1
                        RR.CircleParts[part]={Id='circle '..RR.CircleSerial,Anchored=false,Transparency=0,Radius=.5}
                    end
                end
            end
        end
    end
    local selected,score=nil,math.huge
    for part,ball in pairs(RR.CircleParts) do
        if part.Parent and part:IsDescendantOf(fx) then
            local gui=part:FindFirstChild('SurfaceGui')
            local a1=part:FindFirstChild('A1')
            local label=gui and gui:FindFirstChild('ShadowLabel')
            if gui and gui.Enabled and a1 and label and label.Visible and label.ImageTransparency<1 then
                local position=a1.WorldPosition
                local distance=(position-root.Position).Magnitude
                if distance<score and a1.Position.Y>=0 and a1.Position.Y<300 then
                    selected={Part=part,Ball=ball,Position=position,Height=a1.Position.Y,Frame=gui:FindFirstChild('HeightFrame')}
                    score=distance
                end
            end
        else RR.CircleParts[part],RR.CircleMotion[part]=nil,nil end
    end
    if not selected then if not peek then RR.Sample=nil end; return end
    local previous=RR.CircleMotion[selected.Part]
    local dt=previous and now-previous.Time or 0
    local velocity=previous and dt>.001 and dt<.25 and (selected.Position-previous.Position)/dt or Vector3.zero
    if not peek then RR.CircleMotion[selected.Part]={Position=selected.Position,Time=now} end
    local ground=selected.Part.Position
    local delta=ground-root.Position
    local sample={Ball=selected.Ball,Id=selected.Ball.Id,Marker=selected.Part,GroundPosition=ground,Position=selected.Position,Velocity=velocity,Time=now,Age=0,Source='landing circle',Height=selected.Height,
        GroundDistance=Vector3.new(delta.X,0,delta.Z).Magnitude,CircleSize=selected.Part.Size.X,InnerScale=selected.Frame and selected.Frame.Size.X.Scale or 0}
    if not peek then RR.Sample=sample end
    return sample
end
function RR.Snapshot()
    RR.StartPackets()
    local ball=RR.Ball()
    local position=RR.BallPosition(ball)
    local now=os.clock()
    if position and RR.BallUsable(ball) then
        local velocity=RR.Vector(RR.Field(ball,typeof(ball)=='Instance' and 'AssemblyLinearVelocity' or 'Velocity'))
        if not velocity then
            local previous=RR.XYZSample
            local dt=previous and now-previous.Time or 0
            velocity=previous and previous.Ball==ball and dt>.001 and dt<.3 and (position-previous.Position)/dt or Vector3.zero
        end
        local id=RR.Field(ball,'Id')
        RR.Sample={Ball=ball,Position=position,Velocity=velocity,Time=now,Age=0,Source='ball XYZ',Id=id and tostring(id)}
        RR.XYZSample=RR.Sample
        return RR.Sample
    end
    RR.UpdateWorldProbe()
    local packet=RR.LatestPacket(nil)
    if packet and packet.Space~='unresolved' and packet.WorldPosition and now-packet.Time<=.35 then
        local age=math.max(0,now-packet.Time)
        local probe=RR.ProbeSample
        local rendered=probe and probe.Id==packet.Id and now-probe.Time<.1
        local p=rendered and probe.Position or packet.WorldPosition+packet.Velocity*math.clamp(age-.032,0,.08)
        RR.Sample={Ball=packet.Ball,Position=p,Velocity=packet.Velocity,Time=packet.Time,Age=age,Source=rendered and 'rendered ball XYZ' or 'world packet XYZ',Id=packet.Id}
        RR.XYZSample=RR.Sample
        return RR.Sample
    end
    RR.Sample=nil
end
function RR.SwingPosition(ball)
    if typeof(ball)=='Instance' and ball:IsA('BasePart') then return ball.Position end
    if type(ball)~='table' then return end
    local position=rawget(ball,'Position')
    if typeof(position)=='Vector3' or typeof(position)=='vector' then return Vector3.new(position.X,position.Y,position.Z) end
    local frame=rawget(ball,'_lastCFrame')
    if typeof(frame)=='CFrame' then return frame.Position end
end
function RR.SwingBall()
    if not RR.BallService or not RR.ValidSwingButton(RR.SwingButton) then RR.ScanRuntime() end
    local current=RR.BallService and rawget(RR.BallService,'CURRENT_ACTIVE_BALL')
    if current then return current end
    local root=RR.Root()
    local balls=RR.BallService and rawget(RR.BallService,'ALL_BALLS')
    local best,nearest=nil,math.huge
    local function consider(ball)
        local position=RR.SwingPosition(ball)
        if not root or not position or rawget(ball,'Destroyed') or rawget(ball,'_destroyed') or rawget(ball,'Transparency')==1 then return end
        local distance=(position-root.Position).Magnitude
        if distance<nearest then best,nearest=ball,distance end
    end
    if root and type(balls)=='table' then
        for _,ball in pairs(balls) do consider(ball) end
    end
    for ball in pairs(RR.NativeBalls) do consider(ball) end
    return best
end
RR.SwingMotion=nil
function RR.ClearSwingMotion()
    RR.SwingMotion=nil
end
function RR.SwingPrediction(motion,now)
    local age=math.max(0,now-motion.Time)
    if age>.55 then return end
    local acceleration=(motion.Acceleration or Vector3.zero)*math.clamp(1-age/.16,0,1)
    return {Ball=motion.Ball,Id=motion.Id,Position=motion.Position+motion.Velocity*age+acceleration*(.5*age*age),
        Velocity=motion.Velocity+acceleration*age,Time=motion.Time,Age=age,Source=age>.001 and 'ball XYZ/predicted' or 'ball XYZ'}
end
function RR.SwingSnapshot()
    RR.StartPackets()
    local now=os.clock()
    local ball=RR.SwingBall()
    local position=RR.SwingPosition(ball)
    local previous=RR.SwingMotion
    if position then
        local isPart=typeof(ball)=='Instance'
        local invalid=isPart and (not ball.Parent or ball.Anchored or ball.Transparency>=1)
            or not isPart and (rawget(ball,'Destroyed') or rawget(ball,'_destroyed') or rawget(ball,'Anchored') or rawget(ball,'Transparency')==1)
        if invalid then RR.SwingMotion=nil;RR.Sample=nil;return end
        local velocity=isPart and ball.AssemblyLinearVelocity or rawget(ball,'Velocity')
        local stamp=not isPart and rawget(ball,'serverPhysicsTime')
        local same=previous and previous.Ball==ball
        local dt=same and now-previous.Time or 0
        if typeof(velocity)~='Vector3' and typeof(velocity)~='vector' then
            velocity=same and dt>.001 and dt<.3 and (position-previous.Position)/dt or Vector3.zero
        end
        velocity=RR.Vector(velocity)
        position=RR.Vector(position)
        if not velocity or not position then RR.SwingMotion=nil;RR.Sample=nil;return end
        local changed=not same or (position-previous.Position).Magnitude>.0001 or stamp~=previous.Stamp
            or (velocity-previous.Velocity).Magnitude>.0001
        if changed then
            local acceleration=Vector3.zero
            if same and dt>.003 and dt<.12 then
                local a=(velocity-previous.Velocity)/dt
                if a.Magnitude<=6000 then acceleration=(previous.Acceleration or Vector3.zero):Lerp(a,.55) end
            end
            local id=type(ball)=='table' and rawget(ball,'Id')
            previous={Ball=ball,Id=id and tostring(id),Position=position,Velocity=velocity,Acceleration=acceleration,Time=now,Stamp=stamp}
            RR.SwingMotion=previous
        elseif velocity.Magnitude<.01 then
            previous.Time=now
        end
        local sample=RR.SwingPrediction(previous,now)
        if sample then RR.Sample=sample;return sample end
    end
    local selected,nearest=nil,math.huge
    local root=RR.Root()
    if root then
        for id,packet in pairs(RR.Packets) do
            local age=now-packet.Time
            if age>=0 and age<=.55 and (not ball or type(ball)=='table' and tostring(rawget(ball,'Id'))==id) then
                local world,space=RR.WorldPacket(packet)
                if space~='unresolved' and RR.Vector(world) then
                    local prediction=world+packet.Velocity*age
                    local distance=(prediction-root.Position).Magnitude
                    if distance<nearest then selected,nearest={Packet=packet,Position=world},distance end
                end
            end
        end
    end
    if selected then
        local packet=selected.Packet
        if not previous or previous.Id~=packet.Id or packet.Time>previous.Time then
            previous={Ball=previous and previous.Id==packet.Id and previous.Ball or packet.Ball,Id=packet.Id,
                Position=selected.Position,Velocity=packet.Velocity,Acceleration=packet.Acceleration or Vector3.zero,Time=packet.Time}
            RR.SwingMotion=previous
        end
    end
    if previous then
        if type(previous.Ball)=='table' and (rawget(previous.Ball,'Destroyed') or rawget(previous.Ball,'_destroyed')) then RR.SwingMotion=nil;RR.Sample=nil;return end
        local sample=RR.SwingPrediction(previous,now)
        if sample then RR.Sample=sample;return sample end
    end
    RR.Sample=nil
end
function RR.Predict(seconds, steps)
    local sample = RR.Sample
    if not sample then return {} end
    local ball, p, velocity = sample.Ball, sample.Position, sample.Velocity
    local update = RR.Get('ReplicatedStorage.VelocityUpdate')
    local state = {Velocity=velocity, CurveInfluence=ball.CurveInfluence or Vector3.zero, OverrideSpeed=ball.OverrideSpeed,
        Speed=type(ball.Speed)=='number' and ball.Speed or Vector3.new(velocity.X,0,velocity.Z).Magnitude,
        TerminalVelocity=type(ball.TerminalVelocity)=='number' and ball.TerminalVelocity or 16,
        DesiredVelocityInfluence=ball.DesiredVelocityInfluence or Vector3.zero, DragFactor=type(ball.DragFactor)=='number' and ball.DragFactor or 1,
        collideTick=ball.collideTick, Force=Vector3.zero}
    local points, dt = {p}, seconds / steps
    local now = Workspace:GetServerTimeNow()
    for i=1,steps do
        if update then
            local ok, nextVelocity = pcall(update, state, now+i*dt, dt)
            if ok and nextVelocity then velocity=nextVelocity else velocity += Vector3.new(0,-16*dt,0) end
        else velocity += Vector3.new(0,-16*dt,0) end
        state.Velocity=velocity
        p += velocity*dt
        if p.X ~= p.X or p.Y ~= p.Y or p.Z ~= p.Z then break end
        points[#points+1] = p
        local floor=RR.Floor()
        if floor and p.Y <= floor.Position.Y+floor.Size.Y*.5+(ball.Radius or .5) then break end
    end
    return points
end
function RR.Toggle(tab,id,title,default,callback)
    RR.State[id] = default == true
    return tab:AddToggle(id,{Title=title,Default=default or false,Callback=function(value)
        RR.State[id] = value == true
        if callback then callback(value == true) end
    end})
end
function RR.Slider(tab,id,title,default,min,max,round,step)
    RR.State[id] = default
    return tab:AddSlider(id,{Title=title,Default=default,Min=min,Max=max,Rounding=round or 0,Step=step,Callback=function(v) RR.State[id]=v end})
end
function RR.Dropdown(tab,id,title,values,default,callback)
    RR.State[id]=default
    return tab:AddDropdown(id,{Title=title,Values=values,Default=default,Multi=false,Callback=function(v)
        RR.State[id]=v
        if callback then callback(v) end
    end})
end
function RR.Hook(object,key,replacement)
    if type(object)~='table' or type(object[key])~='function' then return end
    local original=object[key]
    local function wrapped(...) return replacement(original,...) end
    local ok=pcall(function() object[key]=wrapped end)
    if not ok then return end
    TrackRuntimeCleanup(function() if object[key]==wrapped then object[key]=original end end)
    return true
end
function RR.Notify(message)
    pcall(function() game:GetService('StarterGui'):SetCore('SendNotification',{Title='Racket Rivals',Text=message,Duration=5}) end)
end
