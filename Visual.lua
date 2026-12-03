local S=RR.State
local Lighting=game:GetService('Lighting')
local fx=Instance.new('Folder',Workspace)
fx.Name='RacketRivalsLocalVisuals'
local function part(name,color,shape)
    local p=Instance.new('Part')
    p.Name=name
    p.Anchored=true
    p.CanCollide=false
    p.CanTouch=false
    p.CanQuery=false
    p.CastShadow=false
    p.Material=Enum.Material.Neon
    p.Color=color
    p.Shape=shape or Enum.PartType.Block
    p.Transparency=1
    p.Parent=fx
    return p
end
local white=Color3.fromRGB(235,245,255)
local ballMarker=part('Ball',white,Enum.PartType.Ball)
ballMarker.Size=Vector3.one*1.25
local landing=part('Landing',Color3.fromRGB(70,240,170),Enum.PartType.Cylinder)
landing.Size=Vector3.new(.08,5,5)
local range=part('ParryRange',Color3.fromRGB(120,175,255),Enum.PartType.Ball)
local a0,a1=Instance.new('Attachment',ballMarker),Instance.new('Attachment',ballMarker)
a0.Position,a1.Position=Vector3.new(-.4,0,0),Vector3.new(.4,0,0)
local trail=Instance.new('Trail',ballMarker)
trail.Attachment0,trail.Attachment1=a0,a1
trail.Color=ColorSequence.new(white,Color3.fromRGB(140,90,255))
trail.Lifetime=.45
trail.Enabled=false
trail.FaceCamera=true
trail.Transparency=NumberSequence.new(.15,1)
local opponentLine=part('OpponentShotDirection',Color3.fromRGB(105,190,255))
local opponentPoint=part('OpponentShotLanding',Color3.fromRGB(105,190,255),Enum.PartType.Cylinder)
opponentPoint.Size=Vector3.new(.08,3.5,3.5)
local opponentLabel=Instance.new('BillboardGui',fx)
opponentLabel.Adornee=opponentPoint
opponentLabel.AlwaysOnTop=true
opponentLabel.Enabled=false
opponentLabel.Size=UDim2.fromOffset(190,42)
opponentLabel.StudsOffset=Vector3.new(0,2,0)
local opponentText=Instance.new('TextLabel',opponentLabel)
opponentText.Size=UDim2.fromScale(1,1)
opponentText.BackgroundTransparency=1
opponentText.Font=Enum.Font.GothamMedium
opponentText.TextSize=11
opponentText.TextColor3=white
opponentText.TextStrokeTransparency=.3
local function opponentPreview()
    local preview=S.OpponentPrediction and RR.OpponentShot(RR.ShadowSnapshot())
    opponentLabel.Enabled=preview~=nil and preview~=false
    if not preview then opponentLine.Transparency,opponentPoint.Transparency=1,1;return end
    local floor=RR.Floor()
    local point=preview.Position
    opponentPoint.CFrame=CFrame.new(point.X,floor.Position.Y+floor.Size.Y*.5+.12,point.Z)*CFrame.Angles(0,0,math.pi/2)
    local delta=point-preview.Origin
    if delta.Magnitude>.01 then
        opponentLine.Size=Vector3.new(.07,.07,delta.Magnitude)
        opponentLine.CFrame=CFrame.lookAt((point+preview.Origin)*.5,point)
    end
    local estimated=preview.Kind=='AIM ESTIMATE'
    opponentLine.Transparency=estimated and .65 or .3
    opponentPoint.Transparency=estimated and .7 or .35
    opponentText.Text=preview.Kind..'\n'..preview.Player.DisplayName
end
local segments={}
for i=1,36 do segments[i]=part('Path',Color3.fromRGB(155,105,255)) end
Tabs.Visual:AddSection('Ball Visuals','Left')
RR.Toggle(Tabs.Visual,'BallHighlight','Ball Highlight')
RR.Toggle(Tabs.Visual,'BallTrail','Ball Trail')
RR.Toggle(Tabs.Visual,'BallTrajectory','Ball Trajectory')
RR.Toggle(Tabs.Visual,'LandingMarker','Landing Marker')
RR.Toggle(Tabs.Visual,'OpponentPrediction','Opponent Shot Prediction',false,function(enabled)
    if not enabled then RR.OpponentShotState=nil end
end)
RR.Toggle(Tabs.Visual,'ParryRange','Parry Range')
RR.Slider(Tabs.Visual,'TrajectoryTime','Trajectory Duration',1.8,.3,3,1)
RR.Toggle(Tabs.Visual,'EnemyESP','Opponent Highlight')
RR.Toggle(Tabs.Visual,'PlayerNames','Player Names & Distance')
Tabs.Visual:AddSection('Camera','Right')
local fovs=setmetatable({},{__mode='k'})
local originalZoom=LocalPlayer.CameraMaxZoomDistance
local camera=Workspace.CurrentCamera
RR.Slider(Tabs.Visual,'FOV','FOV',camera and math.clamp(camera.FieldOfView,30,120) or 70,30,120)
RR.Slider(Tabs.Visual,'MaxZoom','Max Zoom',math.clamp(originalZoom,45,200),45,200)
RR.Toggle(Tabs.Visual,'NoShake','No Camera Shake')
Tabs.Visual:AddSection('Racket Skins','Left')
local assets=ReplicatedStorage:FindFirstChild('Assets')
local skinSources={}
local skinNames={'Default'}
local function collectSkins()
    if not assets then return end
    for _,name in ipairs({'RacketSkins','Rackets'}) do
        local folder=assets:FindFirstChild(name)
        if folder then
            for _,model in ipairs(folder:GetChildren()) do
                if model:IsA('Model') and not skinSources[model.Name] then skinSources[model.Name]=model; skinNames[#skinNames+1]=model.Name end
            end
        end
    end
    table.sort(skinNames,function(a,b) if a=='Default' then return true elseif b=='Default' then return false end return a<b end)
end
collectSkins()
RR.Toggle(Tabs.Visual,'Skins','Unlocked Skins (Visual)')
local skinDropdown=RR.Dropdown(Tabs.Visual,'Skin','Racket Skin',skinNames,'Default')
Tabs.Visual:AddButton({Title='Refresh Skins',Callback=function() collectSkins(); skinDropdown:SetValues(skinNames) end})
Tabs.Visual:AddParagraph({Title='Skins',Content='Changes your racket appearance locally. Your real inventory stays the same.'})
Tabs.Visual:AddSection('Emotes','Right')
RR.Toggle(Tabs.Visual,'Emotes','Unlocked Emotes (Visual)')
local emoteNames={'None'}
local emoteData={}
local currentEmote,emoteTrack,emoteAnimation,emoteCharacter
local function stopEmote()
    if emoteTrack then pcall(function() emoteTrack:Stop(.12); emoteTrack:Destroy() end); emoteTrack=nil end
    if emoteAnimation then emoteAnimation:Destroy(); emoteAnimation=nil end
    currentEmote=nil
end
local function playEmote()
    stopEmote()
    if not S.Emotes or S.Emote=='None' then return end
    local data=emoteData[S.Emote]
    local _,h=RR.Root()
    local animator=h and h:FindFirstChildOfClass('Animator')
    if not data or not data.AnimationId or not animator then return end
    emoteAnimation=Instance.new('Animation')
    emoteAnimation.AnimationId='rbxassetid://'..tostring(data.AnimationId):gsub('rbxassetid://','')
    local ok,track=pcall(animator.LoadAnimation,animator,emoteAnimation)
    if not ok then stopEmote(); return end
    emoteTrack,currentEmote,emoteCharacter=track,S.Emote,LocalPlayer.Character
    track.Priority=Enum.AnimationPriority.Action
    track.Looped=data.Looped==true
    track:Play(.12)
end
local emoteDropdown=RR.Dropdown(Tabs.Visual,'Emote','Emote',emoteNames,'None',function() if S.Emotes then playEmote() end end)
RR.Toggle(Tabs.Visual,'StopEmoteMoving','Stop Emote On Move',true)
Tabs.Visual:AddButton({Title='Play Emote',Callback=playEmote})
Tabs.Visual:AddButton({Title='Stop Emote',Callback=stopEmote})
Tabs.Visual:AddSection('World','Left')
RR.Toggle(Tabs.Visual,'Fullbright','Fullbright')
RR.Dropdown(Tabs.Visual,'Atmosphere','Atmosphere',{'Default','Winter','Pink','Emerald','Crimson','Midnight'},'Default')
RR.Toggle(Tabs.Visual,'LowEffects','Reduce Effects')
local palettes={Winter={Color3.fromRGB(190,220,255),.26,14},Pink={Color3.fromRGB(255,155,215),.28,17},Emerald={Color3.fromRGB(120,220,165),.26,13},Crimson={Color3.fromRGB(255,115,110),.28,18},Midnight={Color3.fromRGB(105,110,200),.24,0}}
local lightingOriginal={Brightness=Lighting.Brightness,ClockTime=Lighting.ClockTime,Ambient=Lighting.Ambient,OutdoorAmbient=Lighting.OutdoorAmbient}
local changedLighting={}
local function setLighting(key,value)
    if changedLighting[key] and Lighting[key]~=changedLighting[key] then lightingOriginal[key]=Lighting[key] end
    Lighting[key]=value
    changedLighting[key]=value
end
local function resetLighting()
    for key,value in pairs(changedLighting) do if Lighting[key]==value then Lighting[key]=lightingOriginal[key] end end
    table.clear(changedLighting)
end
local tint=Instance.new('ColorCorrectionEffect')
tint.Name='RacketRivalsTint'
tint.Enabled=false
tint.Parent=Lighting
local atmosphere
local oldAtmosphere={}
local effectStates=setmetatable({},{__mode='k'})
local function restoreEffects()
    for effect,state in pairs(effectStates) do if effect.Parent then effect.Enabled=state end; effectStates[effect]=nil end
end
local function world()
    resetLighting()
    local palette=palettes[S.Atmosphere]
    if palette then
        if not atmosphere then
            for _,a in ipairs(Lighting:GetChildren()) do if a:IsA('Atmosphere') then oldAtmosphere[a]=a.Parent; a.Parent=nil end end
            atmosphere=Instance.new('Atmosphere',Lighting)
            atmosphere.Name='RacketRivalsAtmosphere'
        end
        atmosphere.Color=palette[1]
        atmosphere.Decay=palette[1]:Lerp(Color3.new(.1,.1,.15),.65)
        atmosphere.Density=palette[2]
        atmosphere.Offset=.25
        atmosphere.Haze=1.5
        setLighting('ClockTime',palette[3])
        tint.TintColor=palette[1]:Lerp(Color3.new(1,1,1),.7)
        tint.Enabled=true
    else
        if atmosphere then atmosphere:Destroy(); atmosphere=nil end
        for a,parent in pairs(oldAtmosphere) do if not a.Parent then a.Parent=parent end; oldAtmosphere[a]=nil end
        tint.Enabled=false
    end
    if S.Fullbright then
        setLighting('Brightness',2)
        setLighting('Ambient',Color3.fromRGB(175,175,185))
        setLighting('OutdoorAmbient',Color3.fromRGB(175,175,185))
    end
    if S.LowEffects then
        local folder=Workspace:FindFirstChild('FX')
        if folder then
            for _,e in ipairs(folder:GetDescendants()) do
                if e:IsA('ParticleEmitter') or e:IsA('Trail') or e:IsA('Beam') then
                    if effectStates[e]==nil then effectStates[e]=e.Enabled end
                    e.Enabled=false
                end
            end
        end
    else restoreEffects() end
end
local skinClone,skinAnchor,skinOffset,selectedSkin,originalAnchor
local hidden=setmetatable({},{__mode='k'})
local skinTransparency={}
local function clearSkin()
    if skinClone then skinClone:Destroy(); skinClone=nil end
    for p,value in pairs(hidden) do if p.Parent then p.LocalTransparencyModifier=value end; hidden[p]=nil end
    table.clear(skinTransparency)
    skinAnchor,skinOffset,selectedSkin,originalAnchor=nil,nil,nil,nil
end
local function findRacket()
    local folder=Workspace:FindFirstChild('PlayerWeldsFolder')
    folder=folder and folder:FindFirstChild(LocalPlayer.Name)
    if not folder then return end
    for _,p in ipairs(folder:GetDescendants()) do if p:IsA('BasePart') and p.Name=='Racket' then return p,folder end end
end
local function updateSkin()
    if not S.Skins or S.Skin=='Default' then if skinClone then clearSkin() end; return end
    local anchor,folder=findRacket()
    local source=skinSources[S.Skin]
    if not anchor or not source then if skinClone then clearSkin() end; return end
    if not skinClone or selectedSkin~=S.Skin or originalAnchor~=anchor then
        clearSkin()
        skinClone=source:Clone()
        skinClone.Name='RacketPreview'
        for _,p in ipairs(skinClone:GetDescendants()) do
            if p:IsA('LuaSourceContainer') then p:Destroy()
            elseif p:IsA('BasePart') then
                p.Anchored,p.CanCollide,p.CanQuery,p.CanTouch,p.CastShadow=true,false,false,false,false
                skinTransparency[p]=p.Transparency
                if p.Name=='Racket' then skinAnchor=p end
            end
        end
        skinAnchor=skinAnchor or skinClone.PrimaryPart or skinClone:FindFirstChildWhichIsA('BasePart',true)
        if not skinAnchor then clearSkin(); return end
        skinOffset=skinClone:GetPivot():ToObjectSpace(skinAnchor.CFrame)
        skinClone.Parent=fx
        selectedSkin,originalAnchor=S.Skin,anchor
    end
    skinClone:PivotTo(anchor.CFrame*skinOffset:Inverse())
    for p,alpha in pairs(skinTransparency) do p.Transparency=1-(1-alpha)*(1-anchor.Transparency) end
    for _,p in ipairs(folder:GetDescendants()) do
        if p:IsA('BasePart') then if hidden[p]==nil then hidden[p]=p.LocalTransparencyModifier end; p.LocalTransparencyModifier=1 end
    end
end
local esp={}
local function clearESP(player)
    local item=esp[player]
    if item then item.Highlight:Destroy(); item.Label:Destroy(); esp[player]=nil end
end
local function playersVisual()
    local seen={}
    local root=RR.Root()
    for _,player in ipairs((S.EnemyESP or S.PlayerNames) and RR.Enemies() or {}) do
        local p=RR.Root(player)
        if p and (S.EnemyESP or S.PlayerNames) then
            seen[player]=true
            local item=esp[player]
            if not item or item.Character~=player.Character then
                clearESP(player)
                local highlight=Instance.new('Highlight',fx)
                highlight.FillColor=Color3.fromRGB(255,95,125)
                highlight.FillTransparency=.7
                highlight.OutlineColor=white
                highlight.Adornee=player.Character
                local label=Instance.new('BillboardGui',fx)
                label.AlwaysOnTop=true
                label.Size=UDim2.fromOffset(180,28)
                label.StudsOffset=Vector3.new(0,4,0)
                label.Adornee=p
                local text=Instance.new('TextLabel',label)
                text.Size=UDim2.fromScale(1,1)
                text.BackgroundTransparency=1
                text.Font=Enum.Font.GothamMedium
                text.TextSize=12
                text.TextColor3=white
                text.TextStrokeTransparency=.25
                item={Character=player.Character,Highlight=highlight,Label=label,Text=text}
                esp[player]=item
            end
            item.Highlight.Enabled=S.EnemyESP==true
            item.Label.Enabled=S.PlayerNames==true
            item.Text.Text=player.DisplayName..(root and string.format(' · %d studs',(p.Position-root.Position).Magnitude) or '')
        end
    end
    local removed={}
    for player in pairs(esp) do if not seen[player] then removed[#removed+1]=player end end
    for _,player in ipairs(removed) do clearESP(player) end
end
local elapsed,worldElapsed=0,0
local shakeHook=false
local function update(dt)
    if PrimeRuntime.IsShuttingDown then return end
    local camera=Workspace.CurrentCamera
    if camera then
        if fovs[camera]==nil then fovs[camera]=camera.FieldOfView end
        camera.FieldOfView=S.FOV
    end
    LocalPlayer.CameraMaxZoomDistance=S.MaxZoom
    local sample=RR.Sample
    local p=sample and sample.Position
    local visible=sample and not sample.Ball.Anchored and sample.Ball.Transparency~=1
    ballMarker.Transparency=visible and S.BallHighlight and .2 or 1
    trail.Enabled=visible and S.BallTrail or false
    if visible then ballMarker.CFrame=RR.Field(sample.Ball,'_lastCFrame') or CFrame.new(p) end
    local root=RR.Root()
    range.Transparency=root and S.ParryRange and .92 or 1
    if root and S.ParryRange then range.Position=root.Position; range.Size=Vector3.one*math.min(RR.Reach(),S.ParryRadius)*2 end
    elapsed+=dt
    worldElapsed+=dt
    if elapsed>=.06 then
        elapsed=0
        local predict=visible and (S.BallTrajectory or S.LandingMarker or RR.Enabled('AutoPosition') or S.Intercept)
        local points=predict and RR.Predict(S.TrajectoryTime,36) or {}
        RR.PredictedPoints=points
        for i,segment in ipairs(segments) do
            local a,b=points[i],points[i+1]
            if S.BallTrajectory and a and b and (b-a).Magnitude>.001 then
                segment.Size=Vector3.new(.09,.09,(b-a).Magnitude)
                segment.CFrame=CFrame.lookAt((a+b)*.5,b)
                segment.Transparency=.12+i/100
            else segment.Transparency=1 end
        end
        local floor=#points>0 and RR.Floor()
        local last=points[#points]
        local grounded=floor and last and last.Y<=floor.Position.Y+floor.Size.Y*.5+((sample and RR.Field(sample.Ball,'Radius')) or .5)+.4
        landing.Transparency=S.LandingMarker and visible and grounded and .35 or 1
        if last and floor then landing.CFrame=CFrame.new(last.X,floor.Position.Y+floor.Size.Y*.5+.1,last.Z)*CFrame.Angles(0,0,math.pi/2) end
        opponentPreview()
        playersVisual()
        if not S.Emotes or emoteCharacter~=LocalPlayer.Character then stopEmote()
        elseif currentEmote and S.StopEmoteMoving then local _,h=RR.Root(); if h and h.MoveDirection.Magnitude>.1 then stopEmote() end end
    end
    updateSkin()
    if worldElapsed>=.5 then
        worldElapsed=0
        world()
        local data=S.Emotes and RR.Get('ReplicatedStorage.DataBins.EmoteData')
        if data and not RR.EmotesLoaded then
            RR.EmotesLoaded=true
            for name,item in pairs(data) do if type(item)=='table' and item.AnimationId then emoteData[name]=item; emoteNames[#emoteNames+1]=name end end
            table.sort(emoteNames)
            emoteDropdown:SetValues(emoteNames)
        end
        if S.NoShake and not shakeHook then
            local cam=RR.Get('ReplicatedFirst.Core.Camera')
            if cam then shakeHook=RR.Hook(cam,'Shake',function(original,self,...) if not S.NoShake or PrimeRuntime.IsShuttingDown then return original(self,...) end end) or false end
        end
    end
end
TrackRuntimeConnection(RunService.RenderStepped:Connect(function(dt)
    local ok,err=pcall(update,dt)
    if not ok then RR.Faults.Visual=tostring(err):sub(1,180) else RR.Faults.Visual=nil end
end))
TrackRuntimeConnection(Players.PlayerRemoving:Connect(clearESP))
TrackRuntimeCleanup(function()
    clearSkin()
    stopEmote()
    restoreEffects()
    resetLighting()
    if atmosphere then atmosphere:Destroy() end
    for a,parent in pairs(oldAtmosphere) do pcall(function() if not a.Parent then a.Parent=parent end end) end
    tint:Destroy()
    fx:Destroy()
    for camera,value in pairs(fovs) do pcall(function() camera.FieldOfView=value end) end
    LocalPlayer.CameraMaxZoomDistance=originalZoom
end)
Tabs.Settings:AddSection('Racket Rivals','Right')
local status=Tabs.Settings:AddParagraph({Title='Client Status',Content='Waiting for the game to finish loading.'})
local statusTime=0
TrackRuntimeConnection(RunService.Heartbeat:Connect(function(dt)
    statusTime+=dt
    if statusTime<2 then return end
    statusTime=0
    local messages={}
    messages[#messages+1]=RR.Sample and 'Ball state: ready' or 'Ball state: waiting for an active ball'
    messages[#messages+1]=RR.AimAvailable and 'Shot direction: ready' or 'Shot direction: unavailable'
    if type(getgc)~='function' then messages[#messages+1]='Read-only ball state access is unavailable.' end
    for name,errorText in pairs(RR.Faults) do messages[#messages+1]=name..': '..errorText end
    status:SetDesc(table.concat(messages,'\n'))
end))
Window:SelectTab(1)
task.delay(2,function()
    if PrimeRuntime.IsShuttingDown then return end
    local saved=PRIME_ENV.PRIME_RR_SESSION
    PRIME_ENV.PRIME_RR_SESSION=nil
    if type(saved)~='string' then return end
    local ok,data=pcall(function() return game:GetService('HttpService'):JSONDecode(saved) end)
    if not ok or type(data)~='table' then return end
    local toggles={}
    for id,value in pairs(data) do
        local option=Options[id]
        if option then
            if option.IsToggle then toggles[#toggles+1]={option,value}
            else pcall(option.SetValue,option,value) end
        end
    end
    for _,entry in ipairs(toggles) do pcall(entry[1].SetValue,entry[1],entry[2]==true) end
end)
local screen=UIEnvironment.GuiParent:FindFirstChild('NexusRacketRivalsUI')
if screen then TrackRuntimeConnection(screen.AncestryChanged:Connect(function(_,parent) if not parent and not PrimeRuntime.IsShuttingDown then Shutdown() end end)) end
