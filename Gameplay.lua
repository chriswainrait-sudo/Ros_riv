local S=RR.State
local function active(id) return S[id] or S.AutoFarm and (id=='AutoParry' or id=='AutoSave' or id=='AutoServe' or id=='AutoPlay' or id=='AutoPosition' or id=='AutoRematch' or id=='AntiAFK') end
RR.Enabled=active
Tabs.Main:AddSection('Automation','Left')
local function refreshSwingRadius()
    local option=Options.ParryRadius
    if option and option.SetDisabled then option:SetDisabled(not (S.AutoSwingV1 or S.AutoParry)) end
end
local function selectSwing(id,other,enabled)
    if enabled then
        S[other]=false
        local option=Options[other]
        if option and option.Value then option:SetValue(false) end
        RR.NeedsRuntime=true
        RR.NextScan=0
    end
    if RR.ResetNativeSwing then RR.ResetNativeSwing() end
    refreshSwingRadius()
end
RR.Toggle(Tabs.Main,'AutoSwingV1','AutoSwing_v1',false,function(enabled) selectSwing('AutoSwingV1','AutoParry',enabled) end)
RR.Toggle(Tabs.Main,'AutoParry','AutoSwing_v2',false,function(enabled) selectSwing('AutoParry','AutoSwingV1',enabled) end)
RR.Toggle(Tabs.Main,'AutoCharge','Charged Shots',false,function()
    if RR.ResetNativeSwing then RR.ResetNativeSwing() end
end)
RR.Slider(Tabs.Main,'ParryRadius','Auto Swing Radius',7.5,7.5,24.5,1,.5)
refreshSwingRadius()
RR.Toggle(Tabs.Main,'InstantDashToBall','Auto Dash To Ball',false,function(enabled)
    if enabled then RR.NeedsRuntime=true;RR.NextScan=0
    elseif RR.StopLandingDash then RR.StopLandingDash() end
end)
function RR.AutoSwingMode()
    if S.AutoSwingV1 then return 1 end
    if active('AutoParry') then return 2 end
end
RR.Toggle(Tabs.Main,'AutoSave','Auto Save')
RR.Toggle(Tabs.Main,'AutoServe','Auto Serve')
RR.Toggle(Tabs.Main,'AutoAbility','Auto Ability')
RR.Slider(Tabs.Main,'SaveHeight','Save Height',7,2,18,1)
Tabs.Main:AddSection('Match & Farm','Right')
RR.Toggle(Tabs.Main,'AutoPlay','Auto Play')
RR.Dropdown(Tabs.Main,'QueueMode','Match Mode',{'1v1','2v2','3v3'},'1v1')
RR.Toggle(Tabs.Main,'AutoRematch','Auto Rematch')
RR.Toggle(Tabs.Main,'AutoFarm','Auto Farm')
RR.Toggle(Tabs.Main,'AutoPosition','Auto Position')
RR.Toggle(Tabs.Main,'AutoDash','Auto Dash')
RR.Toggle(Tabs.Main,'AutoClaim','Auto Claim Level Rewards')
RR.Toggle(Tabs.Main,'AntiAFK','Anti AFK')
RR.Toggle(Tabs.Main,'ResumeTeleport','Resume After Teleport',true)
Tabs.Main:AddSection('Shot Curve','Left')
RR.Toggle(Tabs.Main,'AutoCurveCamera','Auto Curve',false,function(enabled)
    if enabled then RR.NeedsRuntime=true;RR.NextScan=0
    elseif RR.ClearCurve then RR.ClearCurve() end
end)
RR.Dropdown(Tabs.Main,'CurveDirection','Curve Direction',{'Left','Right','Up','Down','Alternate'},'Left')
Tabs.Rage:AddSection('Advanced Returns','Left')
RR.Toggle(Tabs.Rage,'PerfectRelease','Perfect Release')
RR.Toggle(Tabs.Rage,'AutoSmash','Auto Smash')
RR.Toggle(Tabs.Rage,'CornerAim','Corner Aim')
RR.Slider(Tabs.Rage,'SmashHeight','Smash Height',6,2,18,1)
Tabs.Rage:AddSection('Court Control','Right')
RR.Toggle(Tabs.Rage,'Intercept','Predictive Intercept')
RR.Toggle(Tabs.Rage,'AutoJump','Auto Jump To Ball')
RR.Toggle(Tabs.Rage,'EmergencyDash','Emergency Dash')
RR.Slider(Tabs.Rage,'InterceptLead','Intercept Ahead',.3,.05,.9,2)
RR.Slider(Tabs.Rage,'MoveThreshold','Move Threshold',3,1,10,1)
Tabs.Rage:AddSection('Cooldowns (Test)','Left')
RR.Toggle(Tabs.Rage,'ReduceCooldowns','Reduce Cooldowns')
RR.Slider(Tabs.Rage,'CooldownPercent','Cooldown Remaining (%)',50,0,100)
RR.Toggle(Tabs.Rage,'NoSwingCD','No Swing Cooldown')
RR.Toggle(Tabs.Rage,'NoSetCD','No Set Cooldown')
RR.Toggle(Tabs.Rage,'NoAbilityCD','No Ability Cooldown')
RR.Toggle(Tabs.Rage,'NoDashCD','No Dash Cooldown')
Tabs.Rage:AddParagraph({Title='Test Functions',Content='Changes local cooldowns. The server may still reject an early repeat.'})
local lastSwing,lastServe,lastDash,lastJump,lastQueue,lastClaim,lastMove,lastAbility=0,0,0,0,0,0,0,0
local ownedCharge,chargeBall,hitBall,hitAt,wasRematch=false,nil,nil,0,false
local queueBusy=false
local cooldownHooks=setmetatable({},{__mode='k'})
local function cooldownFactor(id)
    if S[id] then return 0 end
    return S.ReduceCooldowns and S.CooldownPercent/100 or 1
end
local function restoreResult(original,self,key,value,...)
    local saved=self[key]
    self[key]=value
    local result=table.pack(pcall(original,self,...))
    self[key]=saved
    if not result[1] then error(result[2],0) end
    return table.unpack(result,2,result.n)
end
local function installCooldowns()
    local racket=(S.ReduceCooldowns or S.NoSwingCD or S.NoSetCD) and RR.Get('ReplicatedFirst.Classes.RacketHandler')
    if racket and racket.Moves then
        for _,kind in ipairs({'Swing','Set'}) do
            local move=racket.Moves[kind]
            local id=kind=='Swing' and 'NoSwingCD' or 'NoSetCD'
            if move and not cooldownHooks[move] then
                local did=RR.Hook(move,'Cooldown',function(original,self,duration)
                    local factor=cooldownFactor(id)
                    return original(self,(duration or self.CooldownDuration)*factor)
                end)
                if did then
                    cooldownHooks[move]=true
                    RR.Hook(move,'CanUse',function(original,self,...)
                        if S[id] and self.IsCooldown then return restoreResult(original,self,'IsCooldown',false,...) end
                        return original(self,...)
                    end)
                end
            end
        end
    end
    local handler=(S.ReduceCooldowns or S.NoAbilityCD) and RR.Get('ReplicatedFirst.Classes.AbilityHandler')
    if handler and not cooldownHooks[handler] then
        local did=RR.Hook(handler,'GetAbilityCooldown',function(original,self,...)
            local duration=original(self,...)
            if type(duration)=='number' then return duration*cooldownFactor('NoAbilityCD') end
            return duration
        end)
        if did then
            cooldownHooks[handler]=true
            RR.Hook(handler,'CanUse',function(original,self,name,...)
                if S.NoAbilityCD and self.AbilityCooldowns and self.AbilityCooldowns[name] then
                    local old=self.AbilityCooldowns[name]
                    self.AbilityCooldowns[name]=false
                    local result=table.pack(pcall(original,self,name,...))
                    self.AbilityCooldowns[name]=old
                    if not result[1] then error(result[2],0) end
                    return table.unpack(result,2,result.n)
                end
                return original(self,name,...)
            end)
        end
    end
    local control=(S.ReduceCooldowns or S.NoDashCD) and RR.Control()
    local movement=control and control.Movement
    if movement and not cooldownHooks[movement] then
        RR.Hook(movement,'Dash',function(original,self,...)
            if cooldownFactor('NoDashCD')<1 and not self.DashDirection and (self.DashUsed or 0)>0 and self:GetDashDuration()<=0 then self.DashUsed=0 end
            return original(self,...)
        end)
        local did=RR.Hook(movement,'GetCanDash',function(original,self,...)
            local factor=cooldownFactor('NoDashCD')
            if factor>=1 or self.DashDirection or os.clock()-(self.DashTick or 0)<self:GetDashDuration()+.25*factor then return original(self,...) end
            local used,tick,reset=self.DashUsed,self.DashTick,self._dashResetTask
            self.DashUsed,self.DashTick,self._dashResetTask=0,-math.huge,nil
            local result=table.pack(pcall(original,self,...))
            self.DashUsed,self.DashTick,self._dashResetTask=used,tick,reset
            if not result[1] then error(result[2],0) end
            return table.unpack(result,2,result.n)
        end)
        if did then cooldownHooks[movement]=true end
    end
end
function RR.Target()
    local root=RR.Root()
    local floor=RR.Floor()
    if not root then return end
    if not floor then return end
    local here=floor.CFrame:PointToObjectSpace(root.Position)
    local sign=here.Z>=0 and -1 or 1
    local enemies=RR.Enemies()
    local best,bestScore=nil,-math.huge
    for _,x in ipairs({-.34,0,.34}) do
        local point=floor.CFrame:PointToWorldSpace(Vector3.new(floor.Size.X*x,4,sign*floor.Size.Z*.35))
        local score=#enemies==0 and -math.abs(x) or math.huge
        for _,player in ipairs(enemies) do local p=RR.Root(player); score=math.min(score,(p.Position-point).Magnitude) end
        if S.CornerAim and x==0 then score=-math.huge end
        if score>bestScore then best,bestScore=point,score end
    end
    return best
end
local curveBindings=setmetatable({},{__mode='k'})
local curveSign,curveCharging,curveStart=1,false,0
local curveBase,curveMode,curveUntil,curveRoute,curveShotSign
local curveOwner={}
local curveInitialCamera=Workspace.CurrentCamera
local function aimEnabled()
    return S.AutoCurveCamera or S.CornerAim or S.AutoSmash or S.AutoFarm
end
local function getCurveRoute()
    local env=getgenv and getgenv() or _G
    local key='__LIQ_RR_CAMERA_CURVE_V1'
    local route=env[key]
    if route then return route end
    if type(hookmetamethod)~='function' or type(getnamecallmethod)~='function' then return end
    route={Scopes=setmetatable({},{__mode='k'})}
    local previousIndex
    local function read(object,field)
        local scope=route.Scopes[coroutine.running()]
        if scope and (object==scope.Camera or object==scope.CachedCamera) and field=='CFrame' then return scope.Frame end
        return previousIndex(object,field)
    end
    local ok,result=pcall(hookmetamethod,game,'__index',type(newcclosure)=='function' and newcclosure(read) or read)
    if not ok or type(result)~='function' then return end
    previousIndex=result
    local previousCall
    local function call(object,...)
        if route.Provider and object==route.Remote and getnamecallmethod()=='FireServer' and select('#',...)==4 then
            local x,y,z,timestamp=...
            if type(x)=='number' and type(y)=='number' and type(z)=='number' and type(timestamp)=='number' then
                local direction=route.Provider()
                if direction then return previousCall(object,direction.X,direction.Y,direction.Z,timestamp) end
            end
        end
        return previousCall(object,...)
    end
    ok,result=pcall(hookmetamethod,game,'__namecall',type(newcclosure)=='function' and newcclosure(call) or call)
    if not ok or type(result)~='function' then env[key]=route;return end
    previousCall=result
    route.Ready=true
    env[key]=route
    return route
end
function RR.ClearCurve()
    curveCharging,curveBase,curveUntil=false,nil,nil
    RR.CurveFrame=nil
    if curveRoute and curveRoute.Owner==curveOwner then curveRoute.Provider,curveRoute.Owner=nil,nil end
    if RR.CurveCamera then RR.CurveCamera:Destroy();RR.CurveCamera=nil end
end
local function curveFrame(alpha)
    local camera=Workspace.CurrentCamera
    local root=RR.Root()
    if not camera or not root then return end
    local base=curveBase or camera.CFrame
    local direction=base.LookVector
    if S.CornerAim or S.AutoSmash or S.AutoFarm then
        local target=RR.Target()
        if target then
            local flat=Vector3.new(target.X-root.Position.X,0,target.Z-root.Position.Z)
            if flat.Magnitude>.01 then
                local pitch=S.AutoSmash and root.Position.Y>target.Y+S.SmashHeight and -25 or 12
                direction=flat.Unit*math.cos(math.rad(pitch))+Vector3.yAxis*math.sin(math.rad(pitch))
            end
        end
    end
    local frame=CFrame.lookAt(camera.CFrame.Position,camera.CFrame.Position+direction)
    if S.AutoCurveCamera then
        local mode=curveMode or S.CurveDirection
        local sign=mode=='Left' and 1 or mode=='Right' and -1 or curveShotSign or curveSign
        local yaw=(mode=='Left' or mode=='Right' or mode=='Alternate') and sign*40*alpha or 0
        local pitch=mode=='Up' and 25*alpha or mode=='Down' and -25*alpha or 0
        frame=frame*CFrame.Angles(math.rad(pitch),math.rad(yaw),0)
    end
    if not RR.CurveCamera then
        RR.CurveCamera=Instance.new('Camera')
        RR.CurveCamera.Name='LiquidationRacketAimCamera'
        RR.CurveCamera.CameraType=Enum.CameraType.Scriptable
    end
    RR.CurveCamera.CFrame=frame
    RR.CurveCamera.FieldOfView=camera.FieldOfView
    RR.CurveCamera.Focus=camera.Focus
    RR.CurveFrame=frame
    return camera,frame
end
local function updateCurve()
    if PrimeRuntime.IsShuttingDown or not aimEnabled() or RR.Value('PLAYER_ACTIVE_STATE')==false then
        if RR.CurveCamera or curveCharging then RR.ClearCurve() end
        return
    end
    curveRoute=curveRoute or getCurveRoute()
    if not curveRoute or not curveRoute.Ready then RR.Faults.AutoCurve='Camera routing is unavailable.';return end
    local remote=ReplicatedStorage:FindFirstChild('ReplicateCamLook')
    if remote and (remote:IsA('UnreliableRemoteEvent') or remote:IsA('RemoteEvent')) then curveRoute.Remote=remote end
    curveRoute.Owner=curveOwner
    curveRoute.Provider=function()
        if not PrimeRuntime.IsShuttingDown and aimEnabled() and RR.CurveFrame then return RR.CurveFrame.LookVector end
    end
    local racket=RR.Get('ReplicatedFirst.Classes.RacketHandler')
    local swing=racket and racket.Moves and racket.Moves.Swing
    local now=os.clock()
    if swing and swing.IsCharging then
        if not curveCharging then
            curveCharging,curveStart,curveMode,curveShotSign=true,now,S.CurveDirection,curveSign
            local camera=Workspace.CurrentCamera
            curveBase=camera and camera.CFrame
        end
        curveFrame(math.clamp((now-curveStart)/.12,0,1))
    elseif curveUntil and now<curveUntil then curveFrame(1)
    else curveCharging,curveBase,RR.CurveFrame=false,nil,nil end
    if not swing or curveBindings[swing] then return end
    local nativeCamera=curveInitialCamera
    local inspect=getupvalues or debug and debug.getupvalues
    if type(inspect)=='function' then
        local ok,values=pcall(inspect,swing._useEnd)
        if ok and type(values)=='table' then
            for _,value in pairs(values) do if typeof(value)=='Instance' and value:IsA('Camera') then nativeCamera=value;break end end
        end
    end
    local installed=RR.Hook(swing,'_useEnd',function(original,self,...)
        if PrimeRuntime.IsShuttingDown or not aimEnabled() or RR.Value('PLAYER_ACTIVE_STATE')==false then return original(self,...) end
        if not curveCharging then
            local camera=Workspace.CurrentCamera
            curveBase,curveMode,curveShotSign=camera and camera.CFrame,S.CurveDirection,curveSign
        end
        local camera,frame=curveFrame(1)
        if not camera or not frame then return original(self,...) end
        curveUntil=os.clock()+.18
        local thread=coroutine.running()
        local prior=curveRoute.Scopes[thread]
        curveRoute.Scopes[thread]={Camera=camera,CachedCamera=nativeCamera,Frame=frame}
        local remote=curveRoute.Remote
        if remote then
            local direction=frame.LookVector
            pcall(remote.FireServer,remote,direction.X,direction.Y,direction.Z,Workspace:GetServerTimeNow())
        end
        local results=table.pack(pcall(original,self,...))
        curveRoute.Scopes[thread]=prior
        curveCharging=false
        if S.CurveDirection=='Alternate' then curveSign=-curveSign end
        RR.Faults.AutoCurve=not results[1] and tostring(results[2]):sub(1,160) or nil
        if not results[1] then error(results[2],0) end
        return table.unpack(results,2,results.n)
    end)
    if installed then curveBindings[swing]=true end
    RR.AimAvailable=installed==true or curveBindings[swing]==true
end
TrackRuntimeConnection(RunService.RenderStepped:Connect(function()
    local ok,failure=pcall(updateCurve)
    if not ok then RR.Faults.AutoCurve=tostring(failure):sub(1,160);RR.ClearCurve() end
end))
TrackRuntimeCleanup(RR.ClearCurve)
local nativeInput,nativeHit,nativeBall= nil,-math.huge,nil
local nativePressedAt,nativeAttempted,nativeSawAway=0,false,false
local nativeOutsideSince,nativeRetryAt=nil,0
local nativeHeldBall,nativeHeldRoot,nativeCharging,nativeAwaySince
local function swingEnabled() return RR.AutoSwingMode()~=nil or S.PerfectRelease or S.AutoSmash end
local function chargingEnabled(mode)
    return mode~=nil and S.AutoCharge or S.PerfectRelease or S.AutoSmash
end
local function chargeDuration()
    local data=RR.Modules and RR.Modules['ReplicatedStorage.DataBins.SharedData']
    local constants=data and data.GAME and data.GAME.CONSTANTS
    local value=constants and tonumber(constants.SWING_CHARGE_DURATION)
    return value and value>=.05 and value<=3 and value or .4
end
RR.SwingEnabled=swingEnabled
function RR.ReleaseNative()
    local input=nativeInput
    if input and input.IsPressed and type(input.Release)=='function' then pcall(input.Release,input) end
    if not input or not input.IsPressed then
        nativeInput,nativeHeldBall,nativeHeldRoot,nativeCharging,nativeAwaySince=nil,nil,nil,nil,nil
    end
end
function RR.ResetNativeSwing()
    RR.ReleaseNative()
    RR.ShadowMotion=nil
    nativeBall,nativeAttempted,nativeSawAway=nil,false,false
    nativeOutsideSince,nativeRetryAt=nil,0
end
local function nativeSwing(dt)
    local now=os.clock()
    local mode=RR.AutoSwingMode()
    local charge=chargingEnabled(mode)
    local sample=mode==1 and RR.CircleSnapshot() or mode==2 and RR.ShadowSnapshot() or mode~=1 and mode~=2 and RR.Snapshot()
    RR.SwingSample=sample
    local root,h=RR.Root()
    if not root or not h or h.Health<=0 then RR.ResetNativeSwing();return end
    local radius=(S.AutoSwingV1 or S.AutoParry) and math.clamp(tonumber(S.ParryRadius) or 7.5,7.5,24.5) or 7.5
    local distance=sample and (sample.Position-root.Position).Magnitude
    local identity=sample and (mode==2 and sample.Ball or sample.Id or sample.Ball)
    local delta=sample and sample.Position-root.Position
    local velocity=sample and sample.Velocity-root.AssemblyLinearVelocity
    local closing=sample and distance>.01 and -delta:Dot(velocity)/distance or 0
    if charge and (RR.Value('PLAYER_ACTIVE_STATE')==false or RR.Value('PLAYER_SERVE_STATE')==true or UserInputService:GetFocusedTextBox()) then
        RR.ReleaseNative();return
    end
    if nativeInput and nativeInput.IsPressed then
        local abort=not sample or identity~=nativeHeldBall or root~=nativeHeldRoot or distance>180
        local release=abort or now-nativePressedAt>=math.max(1.2,chargeDuration()+.8)
        if nativeCharging then
            if not charge or distance and distance<=radius then release=true end
            if sample and closing<-.5 then
                nativeAwaySince=nativeAwaySince or now
                if now-nativeAwaySince>.12 then release=true end
            else nativeAwaySince=nil end
        elseif now-nativePressedAt>=.015 then release=true end
        if release then RR.ReleaseNative();nativeHit=now end
        return
    end
    if not sample then nativeBall,nativeAttempted,nativeOutsideSince=nil,false,nil;return end
    if identity~=nativeBall then nativeBall,nativeAttempted,nativeOutsideSince=identity,false,nil end
    if distance>=radius+(mode==2 and 2 or 8) then
        nativeOutsideSince=nativeOutsideSince or now
        if nativeAttempted and now-nativeOutsideSince>=(mode==2 and .06 or .2) and now-nativeHit>=(mode==2 and .25 or .6) then nativeAttempted=false end
    else nativeOutsideSince=nil end
    if nativeAttempted or now-nativeHit<(mode==2 and .25 or .6) or now<nativeRetryAt then return end
    local startRadius=charge and math.min(180,radius+math.max(closing,0)*(chargeDuration()+.1)) or radius
    if distance>startRadius or distance>radius and closing<=1 then return end
    if charge then
        local racket=RR.NativeRacket
        local swing=racket and racket.Moves and racket.Moves.Swing
        if swing and type(swing.CanUse)=='function' then
            local ok,allowed=pcall(swing.CanUse,swing,true)
            if not ok or not allowed then return end
        end
    end
    local button=RR.FindSwingGUI()
    if not button then return end
    local input=button.Manifest.Input
    if input.IsPressed or UserInputService:GetFocusedTextBox() then return end
    nativeRetryAt=now+.12
    local ok,errorText=pcall(input._InputBegan,input,nil,nil,true)
    if not ok or not input.IsPressed then
        RR.Faults.SwingInput=not ok and tostring(errorText):sub(1,160) or 'Swing input was not accepted.'
        return
    end
    nativeAttempted,nativeHit=true,now
    nativeInput,nativePressedAt=input,now
    nativeHeldBall,nativeHeldRoot,nativeCharging,nativeAwaySince=identity,root,charge,nil
end
function RR.Release()
    if not swingEnabled() then RR.ReleaseNative() end
    if not ownedCharge then return end
    ownedCharge=false
    local racket=RR.Get('ReplicatedFirst.Classes.RacketHandler')
    local client=RR.Get('ReplicatedStorage.Actions.ClientActions')
    local swing=racket and racket.Moves and racket.Moves.Swing
    if swing and swing.IsCharging and client then pcall(function() client.RACKET_USE_MOVE:Fire('Swing',false) end) end
end
local function beginCharge(racket,client,ball)
    local swing=racket.Moves.Swing
    if swing.IsCharging then return true end
    if racket.Lock.Locked or not swing:CanUse(true) then return false end
    client.RACKET_USE_MOVE:Fire('Swing',true)
    if swing.IsCharging then ownedCharge,chargeBall=true,ball; return true end
    return false
end
local function jump(root,humanoid,now)
    if now-lastJump<.65 or humanoid.FloorMaterial==Enum.Material.Air then return end
    local control=RR.Control()
    if control and control.Movement and control.Movement.CanJump==false then return end
    lastJump=now
    humanoid.Jump=true
end
local function dash(now)
    if RR.LandingDashJob or now-lastDash<.8 then return end
    local control=RR.Control()
    local actions=RR.Get('ReplicatedStorage.Actions')
    if not control or not control.Movement or not actions then return end
    if control.Movement:GetCanDash() then lastDash=now; actions.USE_DASH:Fire() end
end
local landingReady,landingMarker,landingAttempt=true,nil,0
function RR.StopLandingDash(arrived)
    local job=RR.LandingDashJob
    RR.LandingDashJob=nil
    if not job then return end
    if job.PressOwned and job.Input.IsPressed then pcall(job.Input.Release,job.Input) end
    local movement=job.Movement
    if arrived and job.Started and (not movement or movement._dashId==job.Id) then
        if movement and movement._dashConn then movement._dashConn:Disconnect();movement._dashConn=nil end
        if job.Body and job.Body.Parent then job.Body.Velocity,job.Body.MaxForce=Vector3.zero,Vector3.zero end
        if job.Humanoid.Parent then job.Humanoid:Move(Vector3.zero,false) end
    end
end
local function landingTarget(ground,root,floor)
    if not ground or not floor or not floor.Parent then return end
    local point=floor.CFrame:PointToObjectSpace(ground)
    local here=floor.CFrame:PointToObjectSpace(root.Position)
    local sign=here.Z>=0 and 1 or -1
    if math.abs(point.X)>floor.Size.X*.5 or math.abs(point.Z)>floor.Size.Z*.5 or point.Z*sign<2 then return end
    return Vector3.new(ground.X,root.Position.Y,ground.Z)
end
local function dashCeiling(root)
    local character=LocalPlayer.Character
    local head=character and character:FindFirstChild('Head')
    return head and head:IsA('BasePart') and head.Position.Y+head.Size.Y*.5+.5 or root.Position.Y+root.Size.Y*.5+.5
end
local function updateLandingDash(now)
    if not S.InstantDashToBall or RR.Value('PLAYER_ACTIVE_STATE')==false or RR.Value('PLAYER_SERVE_STATE') or S.Fly then
        RR.StopLandingDash();landingReady,landingMarker=true,nil;return
    end
    local root,humanoid=RR.Root()
    if not root or not humanoid or humanoid.Health<=0 or UserInputService:GetFocusedTextBox() then RR.StopLandingDash();return end
    local job=RR.LandingDashJob
    if job then
        if root~=job.Root or humanoid~=job.Humanoid or LocalPlayer.Character~=job.Character then RR.StopLandingDash();return end
        if job.PressOwned and now-job.Requested>=.04 then
            if job.Input.IsPressed then pcall(job.Input.Release,job.Input) end
            if not job.Input.IsPressed then job.PressOwned=false end
        end
        local movement=job.Movement
        local body=movement and movement.BodyVel or job.Body or root:FindFirstChildWhichIsA('BodyVelocity')
        if not job.Started then
            local started=movement and movement._dashId~=job.BeforeId and movement.DashDirection
                or not movement and body and body.MaxForce.Magnitude>job.BeforeForce
                or not movement and not job.BeforeDashing and humanoid:GetAttribute('Dashing')==true
            if started and body then
                job.Started,job.Id,job.StartedAt,job.Body=true,movement and movement._dashId,now,body
                landingReady,lastDash=false,now
            elseif now-job.Requested>.35 then landingAttempt=now;RR.StopLandingDash();return end
        end
        if job.Started and (movement and (movement._dashId~=job.Id or not movement.DashDirection) or now-job.StartedAt>job.Duration+.2) then RR.StopLandingDash();return end
        if now>=(job.NextForecast or 0) then
            job.NextForecast=now+.035
            local sample=RR.ShadowSnapshot()
            if sample and sample.Marker==job.Marker and sample.Velocity.Y<0 and sample.Height>.4 then
                local impact=RR.LandingPrediction(sample,job.Floor,true)
                local target=landingTarget(impact,root,job.Floor)
                if target and (target-job.Target).Magnitude<6 then job.Target=target end
            end
        end
        local delta=job.Target-root.Position
        delta=Vector3.new(delta.X,0,delta.Z)
        if delta.Magnitude>.2 then humanoid:Move(delta.Unit,false) end
        return
    end
    local sample=RR.ShadowSnapshot()
    if not sample then landingReady,landingMarker=true,nil;RR.LandingForecast=nil;return end
    if landingMarker~=sample.Marker or sample.Velocity.Y>2 then landingReady=true end
    landingMarker=sample.Marker
    if not landingReady or sample.Height<.4 or sample.Velocity.Y>=-.05 or sample.Position.Y>dashCeiling(root) or now-landingAttempt<.4 then return end
    local floor=RR.Floor()
    local impact=RR.LandingPrediction(sample,floor,true)
    local target=landingTarget(impact,root,floor)
    if not target then landingReady=true;return end
    local delta=target-root.Position
    local distance=delta.Magnitude
    if distance<1 or distance>160 then return end
    local movement=RR.FindMovement()
    if movement and (movement.DashDirection or not movement:GetCanDash()) then return end
    local duration=movement and movement:GetDashDuration() or .5
    local reach=(movement and tonumber(movement.DashDistance) or 35)*.6
    if humanoid.FloorMaterial==Enum.Material.Air then reach+=11 end
    if distance>reach*1.25 then return end
    local params=movement and movement.CharacterParams
    if not params then
        params=RaycastParams.new()
        params.FilterType=Enum.RaycastFilterType.Exclude
        params.FilterDescendantsInstances={LocalPlayer.Character}
        params.RespectCanCollide=true
    end
    local hit=Workspace:Blockcast(root.CFrame,root.Size,delta,params)
    if hit and hit.Instance and hit.Instance.Anchored and hit.Instance.CanCollide then return end
    local input=RR.FindDashInput()
    if not input or not input.Enabled or input.IsPressed then return end
    landingAttempt=now
    humanoid:Move(delta.Unit,false)
    local body=movement and movement.BodyVel or root:FindFirstChildWhichIsA('BodyVelocity')
    RR.LandingDashJob={Root=root,Humanoid=humanoid,Character=LocalPlayer.Character,Input=input,Movement=movement,Marker=sample.Marker,Floor=floor,
        Requested=now,PressOwned=true,Direction=delta.Unit,Target=target,Duration=duration,BeforeId=movement and movement._dashId,
        BeforeDashing=humanoid:GetAttribute('Dashing'),BeforeForce=body and body.MaxForce.Magnitude or 0}
    local ok,failure=pcall(input._InputBegan,input,nil,nil,true)
    if not ok or not input.IsPressed then
        RR.Faults.LandingDash=not ok and tostring(failure):sub(1,160) or 'Dash input is not ready.'
        RR.StopLandingDash()
    else RR.Faults.LandingDash=nil end
end
local function brakeLandingDash(dt)
    local job=RR.LandingDashJob
    if not job or not job.Started then return end
    local root,humanoid=RR.Root()
    local movement=job.Movement
    if root~=job.Root or humanoid~=job.Humanoid or not root or not root.Parent or humanoid.Health<=0
        or movement and movement._dashId~=job.Id or not job.Body or not job.Body.Parent then RR.StopLandingDash();return end
    local delta=job.Target-root.Position
    delta=Vector3.new(delta.X,0,delta.Z)
    local distance=delta.Magnitude
    local velocity=job.Body.Velocity
    local nativeSpeed=Vector3.new(velocity.X,0,velocity.Z).Magnitude
    if nativeSpeed<.01 and not job.PeakSpeed then return end
    job.PeakSpeed=math.max(job.PeakSpeed or 0,nativeSpeed)
    local radius=math.clamp(job.PeakSpeed*.03,1.2,2.6)
    local ratio=math.clamp(distance/radius,0,1)
    local smooth=ratio*ratio*(3-2*ratio)
    local speed=math.min(nativeSpeed,nativeSpeed*smooth,distance/math.max(dt,1/240))
    if distance<=.18 and speed<2 then RR.StopLandingDash(true);return end
    if distance>.001 then
        local direction=delta.Unit
        job.Body.Velocity=Vector3.new(direction.X*speed,velocity.Y,direction.Z*speed)
    end
end
TrackRuntimeConnection(RunService.PreSimulation:Connect(function(dt)
    local ok,failure=pcall(brakeLandingDash,dt)
    if not ok then RR.Faults.LandingDash=tostring(failure):sub(1,160);RR.StopLandingDash() end
end))
TrackRuntimeCleanup(RR.StopLandingDash)
local function queueMatch()
    if queueBusy or os.clock()-lastQueue<20 then return end
    local search=RR.Value('MATCHMAKING_SEARCHING')
    if type(search)=='table' and next(search) or search and type(search)~='table' then return end
    if RR.Value('PARTY_LOCAL_IS_LEADER')==false or RR.Value('MATCHMAKING_MATCH_TYPE') then return end
    local ui=RR.Get('ReplicatedFirst.ui')
    if not ui then return end
    local page=ui:GetPage('PlayPage')
    local gm=page and page.GamemodeClass
    if not gm or gm._busy then return end
    local candidate
    local shared=RR.Get('ReplicatedStorage.DataBins.SharedData')
    local enum=shared and shared.MATCHMAKING and shared.MATCHMAKING.GAME_MODE_ENUMS[S.QueueMode] or S.QueueMode
    local casual=shared and shared.MATCHMAKING and shared.MATCHMAKING.MATCH_TYPE_ENUMS.Casual or 'Casual'
    for _,button in ipairs(gm.AllGamemodeButtons or {}) do
        if button.MatchTypeEnum==casual and button.GamemodeEnum==enum and button.CanUse~=false then candidate=button; break end
    end
    if not candidate or not candidate.Object then return end
    queueBusy=true
    lastQueue=os.clock()
    task.spawn(function()
        local ok,err=pcall(function()
            local selected={}
            for mode in pairs(gm.AllSelectedGamemodes) do selected[#selected+1]=mode end
            for _,mode in ipairs(selected) do
                local object=candidate.Object
                for _,b in ipairs(gm.AllGamemodeButtons) do if b.GamemodeEnum==mode then object=b.Object; break end end
                gm:SelectGamemode(gm.SelectedMatchTypeEnum,mode,object)
            end
            gm:SelectGamemode(candidate.MatchTypeEnum,candidate.GamemodeEnum,candidate.Object)
            if gm.FindMatchButton and gm.FindMatchButton.CanUse~=false then gm.FindMatchButton.Function() end
        end)
        if not ok then RR.Faults.AutoPlay=tostring(err):sub(1,160) end
        queueBusy=false
    end)
end
local slowTick=0
local function update(dt)
    if PrimeRuntime.IsShuttingDown then return end
    RR.NeedsRuntime=S.InstantDashToBall or swingEnabled() or S.AutoCurveCamera or S.CornerAim or S.ReduceCooldowns or S.NoSwingCD or S.NoSetCD or S.NoAbilityCD or S.NoDashCD or active('AutoSave') or active('AutoServe') or active('AutoPosition') or S.AutoAbility or S.Intercept or S.AutoJump or active('AutoPlay') or active('AutoRematch') or S.AutoClaim or S.AutoSmash
    if swingEnabled() then
        local ok,err=pcall(nativeSwing,dt)
        RR.Faults.SwingInputLoop=not ok and tostring(err):sub(1,180) or nil
    else RR.ReleaseNative() end
    local now=os.clock()
    local dashOk,dashError=pcall(updateLandingDash,now)
    if not dashOk then RR.Faults.LandingDash=tostring(dashError):sub(1,160);RR.StopLandingDash() end
    slowTick+=dt
    if slowTick>=1 then
        slowTick=0
        if S.AutoCurveCamera or S.CornerAim or S.AutoSmash or S.AutoFarm then updateCurve() end
        if S.ReduceCooldowns or S.NoSwingCD or S.NoSetCD or S.NoAbilityCD or S.NoDashCD then installCooldowns() end
        if active('AutoPlay') and not RR.Active() then queueMatch() end
        local rematch=active('AutoRematch') and RR.Value('MATCHMAKING_CAN_REMATCH')==true
        if not rematch then wasRematch=false end
        local actions=(rematch or S.AutoClaim) and RR.Get('ReplicatedStorage.Actions')
        if rematch and active('AutoRematch') and not wasRematch and actions then
            wasRematch=true
            actions.MATCHMAKING_REMATCH_VOTE:Fire()
        end
        if S.AutoClaim and now-lastClaim>30 and RR.Value('LEVEL_REWARD_AVAILABLE')==true and actions then
            lastClaim=now
            actions.PLAYER_LEVEL_CLAIM_ALL_REWARDS:Fire()
        end
    end
    local combat=active('AutoSave') or active('AutoServe') or active('AutoPosition') or S.AutoAbility or S.AutoSmash or S.Intercept or S.AutoJump
    local ballVisuals=S.BallHighlight or S.BallTrail or S.BallTrajectory or S.LandingMarker
    local sample
    if combat or ballVisuals then sample=RR.Snapshot() elseif swingEnabled() then sample=RR.SwingSample else RR.Sample=nil end
    if not combat then RR.Release(); return end
    local root,humanoid=RR.Root()
    if not root or not humanoid or humanoid.Health<=0 or not RR.Active() then RR.Release(); return end
    local racket=RR.Get('ReplicatedFirst.Classes.RacketHandler')
    local client=RR.Get('ReplicatedStorage.Actions.ClientActions')
    if not racket or not client then return end
    if RR.Value('PLAYER_SERVE_STATE') then
        RR.Release()
        if active('AutoServe') and now-lastServe>1.2 and not racket.Lock.Locked then
            local actions=RR.Get('ReplicatedStorage.Actions')
            if actions then lastServe=now; actions.USE_SERVE:Fire() end
        end
        return
    end
    if not sample then RR.Release(); return end
    local ball,p,v=sample.Ball,sample.Position,sample.Velocity
    if ball.Anchored or ball.Transparency==1 then RR.Release(); return end
    if chargeBall and chargeBall~=ball then RR.Release(); chargeBall=nil end
    local delta=p-root.Position
    local relative=v-root.AssemblyLinearVelocity
    local distance=delta.Magnitude
    local closing=distance>.01 and -delta:Dot(relative)/distance or 0
    local incoming=closing>1
    local floor=RR.Floor()
    local floorY=floor and floor.Position.Y+floor.Size.Y*.5 or root.Position.Y-3
    local reach=RR.Reach()
    local horizon=math.clamp((LocalPlayer:GetNetworkPing() or 0),0,.2)
    local future=delta+relative*horizon
    local expected=future.Magnitude<distance
    local parry=swingEnabled()
    if hitBall==ball and now-hitAt<.22 then incoming=false end
    if S.AutoSmash or S.AutoJump then
        if incoming and distance<reach+12 and p.Y>root.Position.Y+S.SmashHeight then jump(root,humanoid,now) end
    end
    if active('AutoSave') and incoming and p.Y-floorY<S.SaveHeight and v.Y<0 and distance<=reach-.15 and not racket.Lock.Locked then
        local set=racket.Moves.Set
        if set and set:CanUse() and not racket.Moves.Swing.IsCharging and not (nativeInput and nativeInput.IsPressed) and not (swingEnabled() and nativeAttempted and now-nativeHit<.6) then
            client.RACKET_USE_MOVE:Fire('Set')
            lastSwing,hitBall,hitAt=now,ball,now
            return
        end
    end
    if S.AutoAbility and incoming and distance<reach+5 and racket.Moves.Swing.IsCooldown and now-lastAbility>.5 then
        local handler=RR.Get('ReplicatedFirst.Classes.AbilityHandler')
        local champions=RR.Get('ReplicatedStorage.DataBins.ChampionUtils')
        local inventory=RR.Get('ReplicatedFirst.Core.Inventory')
        local actions=RR.Get('ReplicatedStorage.Actions')
        if handler and champions and inventory and actions then
            local name=champions.GetAbilityForSlotIndex(inventory:Get(),1)
            if name and (S.NoAbilityCD or not handler.AbilityCooldowns[name]) and handler:CanUse(name) then
                lastAbility=now
                actions.ABILITY_USE_CTC:Fire(name)
            end
        end
    end
    if not RR.LandingDashJob and (active('AutoPosition') or S.Intercept) and floor and incoming and now-lastMove>.09 and now>(RR.ManualUntil or 0) then
        local predicted=p+v*(S.Intercept and S.InterceptLead or .18)
        if RR.PredictedPoints then
            for _,point in ipairs(RR.PredictedPoints) do if point.Y<=root.Position.Y+4 then predicted=point; break end end
        end
        local position=RR.ClampCourt(Vector3.new(predicted.X,root.Position.Y,predicted.Z),true)
        if position then
            local travel=(position-root.Position).Magnitude
            if travel>S.MoveThreshold then
                humanoid:MoveTo(position)
                RR.Moving=true
                if (S.AutoDash or S.EmergencyDash) and travel>20 then dash(now) end
            end
        end
        lastMove=now
    elseif RR.Moving and not (active('AutoPosition') or S.Intercept) then humanoid:Move(Vector3.zero); RR.Moving=false end
end
TrackRuntimeConnection(RunService.Heartbeat:Connect(function(dt)
    local ok,err=pcall(update,dt)
    if not ok then RR.Faults.Gameplay=tostring(err):sub(1,180) else RR.Faults.Gameplay=nil end
end))
TrackRuntimeConnection(UserInputService.InputBegan:Connect(function(input,processed)
    if processed then return end
    if input.KeyCode==Enum.KeyCode.W or input.KeyCode==Enum.KeyCode.A or input.KeyCode==Enum.KeyCode.S or input.KeyCode==Enum.KeyCode.D then RR.ManualUntil=os.clock()+.6 end
end))
TrackRuntimeConnection(UserInputService.TouchMoved:Connect(function() RR.ManualUntil=os.clock()+.35 end))
TrackRuntimeConnection(LocalPlayer.Idled:Connect(function()
    if not active('AntiAFK') then return end
    local vu=game:GetService('VirtualUser')
    pcall(function() vu:CaptureController(); vu:ClickButton2(Vector2.zero) end)
end))
TrackRuntimeCleanup(function()
    RR.ResetNativeSwing()
    RR.Release()
    local _,h=RR.Root()
    if RR.Moving and h then h:Move(Vector3.zero) end
end)
TrackRuntimeConnection(LocalPlayer.CharacterRemoving:Connect(function() RR.StopLandingDash(); RR.ResetNativeSwing(); RR.Release(); RR.Sample=nil; RR.XYZSample=nil; RR.SwingSample=nil; chargeBall=nil; RR.Moving=false end))
local queuedTeleport=false
if LocalPlayer.OnTeleport then
    TrackRuntimeConnection(LocalPlayer.OnTeleport:Connect(function(state)
        if state==Enum.TeleportState.Failed then queuedTeleport=false; return end
        if queuedTeleport or not S.ResumeTeleport or PrimeRuntime.IsShuttingDown then return end
        if state~=Enum.TeleportState.Started and state~=Enum.TeleportState.InProgress then return end
        if not RR.ResumeSource or not (S.AutoFarm or S.AutoPlay or S.AutoRematch) then return end
        local queue=queue_on_teleport or queueonteleport or syn and syn.queue_on_teleport
        if type(queue)~='function' then RR.Faults.Teleport='Automatic resume is not supported by this runtime.'; return end
        local config={}
        for id,value in pairs(S) do if type(value)=='boolean' or type(value)=='number' or type(value)=='string' then config[id]=value end end
        local json=game:GetService('HttpService'):JSONEncode(config)
        local source=string.format('local e=getgenv and getgenv() or _G e.PRIME_RR_SESSION=%q local f=assert(loadstring(%q)) local r=f() if r and r.Game then r.Game.ResumeSource=%q end',json,RR.ResumeSource,RR.ResumeSource)
        local ok,errorText=pcall(queue,source)
        if ok then queuedTeleport=true else RR.Faults.Teleport=tostring(errorText):sub(1,160) end
    end))
end
