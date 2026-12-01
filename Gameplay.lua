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
RR.Slider(Tabs.Main,'ParryRadius','Auto Swing Radius',7.5,7.5,24.5,1,.5)
refreshSwingRadius()
RR.Toggle(Tabs.Main,'InstantDashToBall','Instant Dash To Ball',false,function(enabled)
    if enabled then RR.NeedsRuntime=true;RR.NextScan=0
    elseif RR.StopLandingDash then RR.StopLandingDash() end
end)
function RR.AutoSwingMode()
    if S.AutoSwingV1 then return 1 end
    if active('AutoParry') then return 2 end
end
RR.Toggle(Tabs.Main,'AutoSave','Auto Save')
RR.Toggle(Tabs.Main,'AutoCharge','Auto Charge')
RR.Toggle(Tabs.Main,'AutoServe','Auto Serve')
RR.Toggle(Tabs.Main,'AutoAbility','Auto Ability')
RR.Slider(Tabs.Main,'ParryLead','Prediction (ms)',35,0,140)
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
Tabs.Main:AddSection('Direction','Left')
RR.Toggle(Tabs.Main,'DirectionalAim','Directional Aim')
RR.Dropdown(Tabs.Main,'AimMode','Aim Mode',{'Open Court','Nearest Opponent','Farthest Opponent','Camera','Manual'},'Open Court')
RR.Slider(Tabs.Main,'AimPitch','Shot Elevation',12,-35,65)
RR.Slider(Tabs.Main,'AimYaw','Manual Angle',0,-180,180)
RR.Toggle(Tabs.Main,'AutoCurve','Auto Curve')
RR.Dropdown(Tabs.Main,'CurveSide','Curve Side',{'Alternate','Left','Right','Away From Opponent'},'Alternate')
RR.Slider(Tabs.Main,'CurveAngle','Curve Angle',22,0,65)
Tabs.Main:AddParagraph({Title='Auto Curve',Content='Tilts your shots automatically. The actual curve depends on your racket and its Spin.'})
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
local queueBusy,curveFlip=false,1
local hooked=false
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
function RR.Target(mode)
    local root=RR.Root()
    local floor=RR.Floor()
    if not root then return end
    local camera=Workspace.CurrentCamera
    if mode=='Camera' then return camera and root.Position+camera.CFrame.LookVector*100 end
    if mode=='Manual' then return root.Position+CFrame.Angles(0,math.rad(S.AimYaw),0).LookVector*100 end
    if not floor then return camera and root.Position+camera.CFrame.LookVector*100 end
    local here=floor.CFrame:PointToObjectSpace(root.Position)
    local sign=here.Z>=0 and -1 or 1
    local enemies=RR.Enemies()
    if mode=='Nearest Opponent' or mode=='Farthest Opponent' then
        local best,bestDistance=nil,mode=='Nearest Opponent' and math.huge or -math.huge
        for _,player in ipairs(enemies) do
            local target=RR.Root(player)
            local distance=(target.Position-root.Position).Magnitude
            if mode=='Nearest Opponent' and distance<bestDistance or mode=='Farthest Opponent' and distance>bestDistance then best,bestDistance=target,distance end
        end
        if best then return best.Position end
    end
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
local function installAim()
    if hooked then return end
    local actions=RR.Get('ReplicatedStorage.Actions')
    if not actions then return end
    local ok,event=pcall(function() return actions.USE_SWING end)
    if not ok then return end
    hooked=RR.Hook(event,'Fire',function(original,self,...)
        if PrimeRuntime.IsShuttingDown or not RR.Active() then return original(self,...) end
        local args=table.pack(...)
        if args.n>=17 and args[6]==true and (S.DirectionalAim or S.AutoCurve or S.CornerAim or S.AutoSmash or S.AutoFarm) then
            local root=RR.Root()
            local target=RR.Target((S.CornerAim or S.AutoFarm) and 'Open Court' or S.AimMode)
            if root and target then
                local flat=Vector3.new(target.X-root.Position.X,0,target.Z-root.Position.Z)
                if flat.Magnitude>.01 then
                    local elevation=math.rad(S.AimPitch)
                    if S.AutoSmash and root.Position.Y>target.Y+S.SmashHeight then elevation=math.rad(-25) end
                    local direction=flat.Unit*math.cos(elevation)+Vector3.yAxis*math.sin(elevation)
                    if S.AutoCurve then
                        local side=S.CurveSide=='Left' and -1 or S.CurveSide=='Right' and 1 or curveFlip
                        if S.CurveSide=='Away From Opponent' then
                            local enemies=RR.Enemies()
                            local enemy=enemies[1] and RR.Root(enemies[1])
                            if enemy then side=flat:Cross(enemy.Position-root.Position).Y>=0 and -1 or 1 end
                        end
                        direction=CFrame.Angles(0,math.rad(S.CurveAngle)*side,0):VectorToWorldSpace(direction)
                        curveFlip=-curveFlip
                    end
                    args[10],args[11],args[12]=direction.X,direction.Y,direction.Z
                    args[13],args[14]=false,false
                end
            end
        end
        return original(self,table.unpack(args,1,args.n))
    end) or false
    RR.AimAvailable=hooked
end
local nativeInput,nativeHit,nativeBall= nil,-math.huge,nil
local nativePressedAt,nativeAttempted,nativeSawAway=0,false,false
local nativeOutsideSince,nativeRetryAt=nil,0
local function swingEnabled() return RR.AutoSwingMode()~=nil or S.PerfectRelease or S.AutoCharge or S.AutoSmash end
RR.SwingEnabled=swingEnabled
function RR.ReleaseNative()
    local input=nativeInput
    if input and input.IsPressed and type(input.Release)=='function' then pcall(input.Release,input) end
    if not input or not input.IsPressed then nativeInput=nil end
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
    local sample=mode==1 and RR.CircleSnapshot() or mode==2 and RR.ShadowSnapshot() or mode~=1 and mode~=2 and RR.Snapshot()
    RR.SwingSample=sample
    local root,h=RR.Root()
    if not root or not h or h.Health<=0 then RR.ResetNativeSwing(); return end
    local radius=(S.AutoSwingV1 or S.AutoParry) and math.clamp(tonumber(S.ParryRadius) or 7.5,7.5,24.5) or 7.5
    local distance=sample and (sample.Position-root.Position).Magnitude
    if nativeInput and nativeInput.IsPressed then
        local charge=S.PerfectRelease or S.AutoCharge or S.AutoSmash
        if not sample or not charge and now-nativePressedAt>=.015 or charge and (distance<=radius or now-nativePressedAt>=1.2 or distance>90) then
            RR.ReleaseNative()
            nativeHit=now
        end
        return
    end
    if not sample then nativeBall,nativeAttempted,nativeOutsideSince=nil,false,nil;return end
    local identity=mode==2 and sample.Ball or sample.Id or sample.Ball
    if identity~=nativeBall then nativeBall,nativeAttempted,nativeOutsideSince=identity,false,nil end
    if distance>=radius+(mode==2 and 2 or 8) then
        nativeOutsideSince=nativeOutsideSince or now
        if nativeAttempted and now-nativeOutsideSince>=(mode==2 and .06 or .2) and now-nativeHit>=(mode==2 and .25 or .6) then
            nativeAttempted=false
        end
    else nativeOutsideSince=nil end
    if nativeAttempted or now-nativeHit<(mode==2 and .25 or .6) or now<nativeRetryAt then return end
    local delta=sample.Position-root.Position
    local velocity=sample.Velocity-root.AssemblyLinearVelocity
    local closing=distance>.01 and -delta:Dot(velocity)/distance or 0
    local charge=S.PerfectRelease or S.AutoCharge or S.AutoSmash
    local startRadius=charge and math.min(60,math.max(radius+8,radius+math.max(closing,0)*.4)) or radius
    if distance>startRadius or distance>radius and closing<=1 then return end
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
local function stopDashBody(job)
    local movement=job.Movement
    if movement and movement._dashId~=job.Id then return end
    if movement and movement._dashConn then movement._dashConn:Disconnect();movement._dashConn=nil end
    local body=job.Body
    if body and body.Parent then body.Velocity,body.MaxForce=Vector3.zero,Vector3.zero end
    if job.Root.Parent then
        local velocity=job.Root.AssemblyLinearVelocity
        job.Root.AssemblyLinearVelocity=Vector3.new(0,velocity.Y,0)
    end
end
function RR.StopLandingDash()
    local job=RR.LandingDashJob
    RR.LandingDashJob=nil
    if not job then return end
    if job.Input and job.Input.IsPressed then pcall(job.Input.Release,job.Input) end
    if job.Started then stopDashBody(job) end
    if job.Humanoid.Parent then job.Humanoid:Move(Vector3.zero,false) end
end
local function landingTarget(ground,root,floor)
    if not ground or not floor or not floor.Parent then return end
    local point=floor.CFrame:PointToObjectSpace(ground)
    local here=floor.CFrame:PointToObjectSpace(root.Position)
    local sign=here.Z>=0 and 1 or -1
    if math.abs(point.X)>floor.Size.X*.5 or math.abs(point.Z)>floor.Size.Z*.5 or point.Z*sign<2 then return end
    return Vector3.new(ground.X,root.Position.Y,ground.Z)
end
local function dashBlocked(root,target,movement)
    local params=movement and movement.CharacterParams
    if not params then
        params=RaycastParams.new()
        params.FilterType=Enum.RaycastFilterType.Exclude
        params.FilterDescendantsInstances={LocalPlayer.Character}
        params.RespectCanCollide=true
    end
    local hit=Workspace:Blockcast(root.CFrame,root.Size,target-root.Position,params)
    return hit and hit.Instance and hit.Instance.Anchored and hit.Instance.CanCollide
end
local function updateLandingDash(now)
    if not S.InstantDashToBall or RR.Value('PLAYER_ACTIVE_STATE')==false or RR.Value('PLAYER_SERVE_STATE') or S.Fly then
        RR.StopLandingDash();landingReady,landingMarker=true,nil;return
    end
    if RR.LandingDashJob then return end
    local root,humanoid=RR.Root()
    if not root or not humanoid or humanoid.Health<=0 or UserInputService:GetFocusedTextBox() then return end
    local sample=RR.ShadowSnapshot()
    if not sample then landingReady,landingMarker=true,nil;return end
    if landingMarker~=sample.Marker or sample.Velocity.Y>2 then landingReady=true end
    landingMarker=sample.Marker
    local floor=RR.Floor()
    local target=landingTarget(sample.GroundPosition,root,floor)
    if not target then landingReady=true;return end
    if not landingReady or sample.Velocity.Y>2 or sample.Height<2 or sample.Height>140 or now-landingAttempt<.3 then return end
    local delta=target-root.Position
    local distance=delta.Magnitude
    if distance<=2.5 or distance>160 then return end
    local movement=RR.FindMovement()
    local input=RR.FindDashInput()
    if not input or not input.Enabled or input.IsPressed then return end
    if movement and (movement.DashDirection or not movement:GetCanDash()) then return end
    if dashBlocked(root,target,movement) then return end
    landingAttempt=now
    humanoid:Move(delta.Unit,false)
    root.CFrame=CFrame.lookAt(root.Position,target)
    local body=movement and movement.BodyVel or root:FindFirstChildWhichIsA('BodyVelocity')
    local job={Movement=movement,Root=root,Humanoid=humanoid,Character=LocalPlayer.Character,Floor=floor,
        Marker=sample.Marker,Target=target,BeforeId=movement and movement._dashId,Requested=now,Input=input,Body=body,
        BeforeForce=body and body.MaxForce.Magnitude or 0,BeforeDashing=humanoid:GetAttribute('Dashing')}
    RR.LandingDashJob=job
    local ok,failure=pcall(input._InputBegan,input,nil,nil,true)
    if not ok or not input.IsPressed then
        RR.Faults.LandingDash=not ok and tostring(failure):sub(1,160) or 'Dash input is not ready.'
        RR.StopLandingDash()
    else RR.Faults.LandingDash=nil end
end
local function stepLandingDash(dt)
    local job=RR.LandingDashJob
    if not job then return end
    local now=os.clock()
    local root,humanoid=RR.Root()
    if not S.InstantDashToBall or RR.Value('PLAYER_ACTIVE_STATE')==false or RR.Value('PLAYER_SERVE_STATE') or root~=job.Root or humanoid~=job.Humanoid
        or not root.Parent or humanoid.Health<=0 or LocalPlayer.Character~=job.Character or not job.Marker or not job.Marker.Parent then RR.StopLandingDash();return end
    if job.Input.IsPressed and now-job.Requested>=.035 then pcall(job.Input.Release,job.Input) end
    local movement=job.Movement
    local body=movement and movement.BodyVel or job.Body or root:FindFirstChildWhichIsA('BodyVelocity')
    if not job.Started then
        local started=movement and movement._dashId~=job.BeforeId and movement.DashDirection
            or not movement and body and body.Parent and body.MaxForce.Magnitude>job.BeforeForce
            or not movement and not job.BeforeDashing and humanoid:GetAttribute('Dashing')==true
        if not started then
            if now-job.Requested>.35 then landingAttempt=now;RR.Faults.LandingDash='The game did not start a dash.';RR.StopLandingDash() end
            return
        end
        if not body or not body.Parent then RR.StopLandingDash();return end
        job.Started,job.Id,job.Body,job.StartedAt=true,movement and movement._dashId,body,now
        job.Ends=now+math.clamp((job.Target-root.Position).Magnitude/900,.07,.18)
        if movement and movement._dashConn then movement._dashConn:Disconnect();movement._dashConn=nil end
        lastDash=now;landingReady=false
    end
    if movement and (movement._dashId~=job.Id or not movement.DashDirection) or not body or not body.Parent then RR.StopLandingDash();return end
    local target=landingTarget(job.Marker.Position,root,job.Floor)
    if not target or dashBlocked(root,target,movement) then RR.StopLandingDash();return end
    local delta=target-root.Position
    if job.Arrived or delta.Magnitude<=1.5 or now>job.Ends+.04 then
        if movement then RR.StopLandingDash();return end
        job.Arrived=true
        body.Velocity=Vector3.zero
        local velocity=root.AssemblyLinearVelocity
        root.AssemblyLinearVelocity=Vector3.new(0,velocity.Y,0)
        if now-job.StartedAt>.8 or body.MaxForce.Magnitude==0 then RR.StopLandingDash() end
        return
    end
    local velocity=delta/math.max(job.Ends-now,math.clamp(dt or 1/60,1/240,.04))
    if velocity.Magnitude>1200 then velocity=velocity.Unit*1200 end
    humanoid:Move(delta.Unit,false)
    body.Velocity=Vector3.new(velocity.X,root.AssemblyLinearVelocity.Y,velocity.Z)
end
TrackRuntimeConnection(RunService.PreSimulation:Connect(function(dt)
    local ok,failure=pcall(stepLandingDash,dt)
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
    RR.NeedsRuntime=S.InstantDashToBall or swingEnabled() or S.DirectionalAim or S.AutoCurve or S.CornerAim or S.ReduceCooldowns or S.NoSwingCD or S.NoSetCD or S.NoAbilityCD or S.NoDashCD or active('AutoSave') or active('AutoServe') or active('AutoPosition') or S.AutoAbility or S.Intercept or S.AutoJump or active('AutoPlay') or active('AutoRematch') or S.AutoClaim or S.AutoSmash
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
        if S.DirectionalAim or S.AutoCurve or S.CornerAim or S.AutoSmash or S.AutoFarm then installAim() end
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
    local horizon=math.clamp(S.ParryLead/1000+(LocalPlayer:GetNetworkPing() or 0),0,.2)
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
