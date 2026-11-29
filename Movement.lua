local S=RR.State
Tabs.Movement:AddSection('Movement','Left')
RR.Toggle(Tabs.Movement,'SpeedBoost','Run Speed')
RR.Slider(Tabs.Movement,'RunSpeed','Run Speed Value',24,8,100)
RR.Toggle(Tabs.Movement,'DashBoost','Dash Distance')
RR.Slider(Tabs.Movement,'DashDistance','Dash Distance Value',35,5,120)
RR.Toggle(Tabs.Movement,'JumpBoost','Jump Height')
RR.Slider(Tabs.Movement,'JumpPower','Jump Power',70,25,180)
RR.Toggle(Tabs.Movement,'InfiniteJump','Infinite Jump')
Tabs.Movement:AddSection('Free Movement','Right')
RR.Toggle(Tabs.Movement,'Fly','Fly')
RR.Slider(Tabs.Movement,'FlySpeed','Fly Speed',45,10,150)
RR.Toggle(Tabs.Movement,'Noclip','Noclip')
RR.Toggle(Tabs.Movement,'AutoSprint','Always Run')
local patches={}
local function patch(id,object,key,value,enabled)
    local record=patches[id]
    if record and (record.Object~=object or not enabled) then
        if record.Object[record.Key]==record.Last then record.Object[record.Key]=record.Old end
        patches[id]=nil
        record=nil
    end
    if not enabled or not object then return end
    if not record then record={Object=object,Key=key,Old=object[key]}; patches[id]=record
    elseif object[key]~=record.Last then record.Old=object[key] end
    object[key]=value
    record.Last=value
end
local collisions=setmetatable({},{__mode='k'})
local flight,attachment,orientation,flyRoot
local controls=Instance.new('ScreenGui')
controls.Name='RacketRivalsFlightControls'
controls.ResetOnSpawn=false
controls.DisplayOrder=999
controls.Enabled=false
controls.Parent=UIEnvironment.GuiParent
local ascent,descent=0,0
local function vertical(text,y,changed)
    local b=Instance.new('TextButton')
    b.Size=UDim2.fromOffset(44,40)
    b.Position=UDim2.new(1,-62,.5,y)
    b.Text=text
    b.TextSize=22
    b.TextColor3=Color3.new(1,1,1)
    b.BackgroundColor3=Color3.fromRGB(20,20,25)
    b.BackgroundTransparency=.35
    b.Parent=controls
    Instance.new('UICorner',b).CornerRadius=UDim.new(0,10)
    TrackRuntimeConnection(b.InputBegan:Connect(function(i) if i.UserInputType==Enum.UserInputType.Touch or i.UserInputType==Enum.UserInputType.MouseButton1 then changed(1) end end))
    TrackRuntimeConnection(b.InputEnded:Connect(function(i) if i.UserInputType==Enum.UserInputType.Touch or i.UserInputType==Enum.UserInputType.MouseButton1 then changed(0) end end))
end
vertical('↑',0,function(v) ascent=v end)
vertical('↓',48,function(v) descent=v end)
local function stopFly()
    if flight and flyRoot and flyRoot.Parent then flyRoot.AssemblyLinearVelocity=Vector3.zero end
    if flight then flight:Destroy(); flight=nil end
    if orientation then orientation:Destroy(); orientation=nil end
    if attachment then attachment:Destroy(); attachment=nil end
    flyRoot=nil
    ascent,descent=0,0
    controls.Enabled=false
end
local function restoreCollision()
    for part,collision in pairs(collisions) do if part.Parent then part.CanCollide=collision end; collisions[part]=nil end
end
local jumpAt=0
TrackRuntimeConnection(UserInputService.JumpRequest:Connect(function()
    if not S.InfiniteJump or S.Fly or PrimeRuntime.IsShuttingDown or os.clock()-jumpAt<.15 or UserInputService:GetFocusedTextBox() then return end
    local root,h=RR.Root()
    if not root or not h or h.Health<=0 then return end
    jumpAt=os.clock()
    h:ChangeState(Enum.HumanoidStateType.Jumping)
    local v=root.AssemblyLinearVelocity
    root.AssemblyLinearVelocity=Vector3.new(v.X,S.JumpBoost and S.JumpPower or math.max(h.JumpPower,50),v.Z)
end))
local function update()
    if PrimeRuntime.IsShuttingDown then return end
    local control=(S.SpeedBoost or S.DashBoost or S.JumpBoost or S.AutoSprint) and RR.Control()
    local movement=control and control.Movement
    patch('Speed',movement,'RunSpeed',S.RunSpeed,S.SpeedBoost)
    patch('Dash',movement,'DashDistance',S.DashDistance,S.DashBoost)
    patch('Jump',movement,'JumpPower',S.JumpPower,S.JumpBoost)
    patch('Walk',movement,'IsWalking',false,S.AutoSprint)
    local root,h=RR.Root()
    patch('AutoRotate',h,'AutoRotate',false,S.Fly and h~=nil and h.Health>0)
    if S.Noclip and LocalPlayer.Character then
        for _,part in ipairs(LocalPlayer.Character:GetDescendants()) do
            if part:IsA('BasePart') then
                if collisions[part]==nil then collisions[part]=part.CanCollide end
                part.CanCollide=false
            end
        end
    else restoreCollision() end
    if not S.Fly or not root or not h or h.Health<=0 then if flight then stopFly() end; return end
    if root~=flyRoot then
        stopFly()
        flyRoot=root
        attachment=Instance.new('Attachment',root)
        attachment.Name='RRFlight'
        flight=Instance.new('LinearVelocity')
        flight.Attachment0=attachment
        flight.RelativeTo=Enum.ActuatorRelativeTo.World
        flight.MaxForce=1e6
        flight.Parent=root
        orientation=Instance.new('AlignOrientation')
        orientation.Attachment0=attachment
        orientation.Mode=Enum.OrientationAlignmentMode.OneAttachment
        orientation.MaxTorque=1e6
        orientation.Responsiveness=15
        orientation.Parent=root
    end
    controls.Enabled=true
    local up=ascent-descent
    if not UserInputService:GetFocusedTextBox() then
        if UserInputService:IsKeyDown(Enum.KeyCode.Space) then up+=1 end
        if UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) then up-=1 end
    end
    local direction=h.MoveDirection+Vector3.yAxis*math.clamp(up,-1,1)
    if direction.Magnitude>1 then direction=direction.Unit end
    flight.VectorVelocity=direction*S.FlySpeed
    local camera=Workspace.CurrentCamera
    if camera then
        local look=camera.CFrame.LookVector*Vector3.new(1,0,1)
        if look.Magnitude>.01 then orientation.CFrame=CFrame.lookAt(Vector3.zero,look) end
    end
end
TrackRuntimeConnection(RunService.PreSimulation:Connect(function()
    local ok,err=pcall(update)
    if not ok then RR.Faults.Movement=tostring(err):sub(1,180) else RR.Faults.Movement=nil end
end))
TrackRuntimeConnection(LocalPlayer.CharacterRemoving:Connect(function() stopFly(); restoreCollision() end))
TrackRuntimeCleanup(function()
    stopFly()
    restoreCollision()
    controls:Destroy()
    for _,record in pairs(patches) do pcall(function() if record.Object[record.Key]==record.Last then record.Object[record.Key]=record.Old end end) end
    table.clear(patches)
end)
