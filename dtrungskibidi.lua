-- Đợi game tải xong hoàn toàn dữ liệu người chơi
if not game:IsLoaded() then game.Loaded:Wait() end

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local LocalPlayer = Players.LocalPlayer
local Camera = workspace.CurrentCamera
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")

-- BIẾN CẤU HÌNH HỆ THỐNG
local Config = {
    AimbotEnabled = true,
    TARGET_PART = "Head",
    ESPEnabled = true,
    Telekill = false,
    FOV_RADIUS = 150,    
    FOVVisible = true    
}

local CurrentTarget = nil 
local ESP_Cache = {}

----------------------------------------------------------------
-- KHỞI TẠO GIAO DIỆN ĐIỀU KHIỂN CHUYÊN NGHIỆP "dtrungskibidi"
----------------------------------------------------------------
if PlayerGui:FindFirstChild("MobileAimbotGui") then
    PlayerGui.MobileAimbotGui:Destroy()
end

local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "MobileAimbotGui"
ScreenGui.Parent = PlayerGui
ScreenGui.ResetOnSpawn = false
ScreenGui.IgnoreGuiInset = true 

-- TẠO VÒNG TRÒN FOV BẰNG GUI OBJECT CHUẨN
local FOVFrame = Instance.new("Frame")
local FOVCorner = Instance.new("UICorner")
local FOVStroke = Instance.new("UIStroke")

FOVFrame.Name = "VisualFOV"
FOVFrame.Parent = ScreenGui
FOVFrame.AnchorPoint = Vector2.new(0.5, 0.5) 
FOVFrame.BackgroundTransparency = 1 
FOVFrame.Size = UDim2.new(0, Config.FOV_RADIUS * 2, 0, Config.FOV_RADIUS * 2)
FOVFrame.Visible = Config.FOVVisible

FOVCorner.CornerRadius = UDim.new(1, 0) 
FOVCorner.Parent = FOVFrame

FOVStroke.Color = Color3.fromRGB(0, 255, 100) 
FOVStroke.Thickness = 1.5
FOVStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
FOVStroke.Parent = FOVFrame

-- HÀM QUẢN LÝ KHỞI TẠO ESP BOX BẰNG GUI OBJECT
local function createESP(player)
    if ESP_Cache[player] then return end
    
    local box = Instance.new("Frame")
    local stroke = Instance.new("UIStroke")
    
    box.Name = "ESPBox_" .. player.Name
    box.Parent = ScreenGui
    box.BackgroundTransparency = 1
    box.Size = UDim2.new(0, 0, 0, 0)
    box.Visible = false
    
    stroke.Color = Color3.fromRGB(0, 255, 0)
    stroke.Thickness = 1.5
    stroke.Parent = box
    
    ESP_Cache[player] = box
end

local function removeESP(player)
    if ESP_Cache[player] then
        ESP_Cache[player]:Destroy()
        ESP_Cache[player] = nil
    end
end

for _, p in ipairs(Players:GetPlayers()) do
    if p ~= LocalPlayer then createESP(p) end
end
Players.PlayerAdded:Connect(function(p)
    if p ~= LocalPlayer then createESP(p) end
end)
Players.PlayerRemoving:Connect(removeESP)

-- Hàm kiểm tra tường chắn (Line of Sight)
local function isVisible(targetPart, character)
    local raycastParams = RaycastParams.new()
    raycastParams.FilterType = Enum.RaycastFilterType.Exclude
    raycastParams.FilterDescendantsInstances = {LocalPlayer.Character, character}
    
    local origin = Camera.CFrame.Position
    local direction = targetPart.Position - origin
    local raycastResult = workspace:Raycast(origin, direction, raycastParams)
    
    return raycastResult == nil
end

-- HÀM TÌM KIẾM MỤC TIÊU GẦN TÂM NHẤT TRONG KHÔNG GIAN 3D
local function getClosestPlayer360()
    local closestPlayer = nil
    local shortestDistance = math.huge
    local myHrp = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
    if not myHrp then return nil end

    for _, player in ipairs(Players:GetPlayers()) do
        if player ~= LocalPlayer and player.Character and player.Character:FindFirstChild(Config.TARGET_PART) and player.Character:FindFirstChildOfClass("Humanoid") then
            local humanoid = player.Character:FindFirstChildOfClass("Humanoid")
            
            if humanoid.Health > 0 then
                local targetPart = player.Character[Config.TARGET_PART]
                
                if isVisible(targetPart, player.Character) then
                    local distance3D = (targetPart.Position - myHrp.Position).Magnitude
                    
                    if distance3D < shortestDistance then
                        closestPlayer = player
                        shortestDistance = distance3D
                    end
                end
            end
        end
    end
    return closestPlayer
end

-- VÒNG LẶP CHÍNH CẬP NHẬT HỆ THỐNG (RENDER STEPPED)
RunService.RenderStepped:Connect(function()
    local character = LocalPlayer.Character
    local humanoid = character and character:FindFirstChildOfClass("Humanoid")
    local hrp = character and character:FindFirstChild("HumanoidRootPart")

    -- Fix lệch tâm theo ViewportSize thực tế
    local viewportSize = Camera.ViewportSize
    FOVFrame.Position = UDim2.new(0, viewportSize.X / 2, 0, viewportSize.Y / 2)
    
    FOVFrame.Visible = Config.FOVVisible
    FOVFrame.Size = UDim2.new(0, Config.FOV_RADIUS * 2, 0, Config.FOV_RADIUS * 2)

    -- 1. XỬ LÝ VẼ BOX ESP
    for player, box in pairs(ESP_Cache) do
        local char = player.Character
        if Config.ESPEnabled and char and char:FindFirstChild("HumanoidRootPart") and char:FindFirstChildOfClass("Humanoid") and char:FindFirstChildOfClass("Humanoid").Health > 0 then
            local p_hrp = char.HumanoidRootPart
            local hrpPos, onScreen = Camera:WorldToViewportPoint(p_hrp.Position)
            
            if onScreen then
                local scaleFactor = 1 / (hrpPos.Z * math.tan(math.rad(Camera.FieldOfView / 2))) * 1000
                local width, height = scaleFactor * 4, scaleFactor * 5.5
                
                box.Size = UDim2.new(0, width, 0, height)
                box.Position = UDim2.new(0, hrpPos.X - width / 2, 0, hrpPos.Y - height / 2)
                box.Visible = true
            else
                box.Visible = false
            end
        else
            box.Visible = false
        end
    end

    -- Kiểm tra mục tiêu
    if CurrentTarget then
        local tChar = CurrentTarget.Character
        local tHum = tChar and tChar:FindFirstChildOfClass("Humanoid")
        local tPart = tChar and tChar:FindFirstChild(Config.TARGET_PART)
        
        if not tChar or not tHum or tHum.Health <= 0 or not tPart or not isVisible(tPart, tChar) then
            CurrentTarget = nil 
        end
    end

    if not CurrentTarget then
        CurrentTarget = getClosestPlayer360()
    end

    -- 2. THỰC THI KHÓA AIMBOT
    if Config.AimbotEnabled and CurrentTarget and CurrentTarget.Character then
        local targetPart = CurrentTarget.Character:FindFirstChild(Config.TARGET_PART)
        if targetPart then
            pcall(function()
                if character and humanoid and humanoid.CameraOffset.Magnitude > 0 or (Camera.Focus.Position - Camera.CFrame.Position).Magnitude < 1 then
                    UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
                end
                Camera.CFrame = CFrame.lookAt(Camera.CFrame.Position, targetPart.Position)
            end)
        end
    end

    -- 3. THỰC THI CHỨC NĂNG TELEKILL
    if Config.Telekill and CurrentTarget and CurrentTarget.Character and hrp then
        local enemyHrp = CurrentTarget.Character:FindFirstChild("HumanoidRootPart")
        local enemyHum = CurrentTarget.Character:FindFirstChildOfClass("Humanoid")
        
        if enemyHrp and enemyHum and enemyHum.Health > 0 then
            hrp.AssemblyLinearVelocity = Vector3.new(0, 0, 0)
            hrp.CFrame = enemyHrp.CFrame * CFrame.new(0, 0, 2.5)
        end
    end
end)

-- 1. ICON ĐẦU LÂU ☠️ THU GỌN
local MenuIcon = Instance.new("TextButton")
MenuIcon.Name = "MenuIcon"
MenuIcon.Parent = ScreenGui
MenuIcon.BackgroundColor3 = Color3.fromRGB(30, 30, 30)
MenuIcon.Position = UDim2.new(0.05, 0, 0.25, 0)
MenuIcon.Size = UDim2.new(0, 50, 0, 50)
MenuIcon.Font = Enum.Font.SourceSansBold
MenuIcon.Text = "☠️"
MenuIcon.TextColor3 = Color3.fromRGB(255, 255, 255)
MenuIcon.TextSize = 24.0
MenuIcon.Active = true
MenuIcon.Draggable = true 

local IconCorner = Instance.new("UICorner")
IconCorner.CornerRadius = UDim.new(1, 0)
IconCorner.Parent = MenuIcon

local IconStroke = Instance.new("UIStroke")
IconStroke.Color = Color3.fromRGB(0, 255, 150)
IconStroke.Thickness = 2
IconStroke.Parent = MenuIcon

-- 2. KHUNG NỀN BẢNG MENU CHÍNH
local MainMenuFrame = Instance.new("Frame")
local UICornerMain = Instance.new("UICorner")
local MainStroke = Instance.new("UIStroke")
local TitleLabel = Instance.new("TextLabel")
local UIList = Instance.new("UIListLayout")

MainMenuFrame.Name = "MainMenuFrame"
MainMenuFrame.Parent = ScreenGui
MainMenuFrame.BackgroundColor3 = Color3.fromRGB(20, 20, 20)
MainMenuFrame.Position = UDim2.new(0.15, 0, 0.25, 0)
MainMenuFrame.Size = UDim2.new(0, 185, 0, 240)
MainMenuFrame.Visible = false 
MainMenuFrame.Active = true
MainMenuFrame.Draggable = true 

UICornerMain.CornerRadius = UDim.new(0, 10)
UICornerMain.Parent = MainMenuFrame

MainStroke.Color = Color3.fromRGB(0, 255, 150)
MainStroke.Thickness = 1.5
MainStroke.Parent = MainMenuFrame

TitleLabel.Name = "TitleLabel"
TitleLabel.Parent = MainMenuFrame
TitleLabel.BackgroundTransparency = 1.0
TitleLabel.Size = UDim2.new(1, 0, 0, 35)
TitleLabel.Font = Enum.Font.SourceSansBold
TitleLabel.Text = "dtrungskibidi"
TitleLabel.TextColor3 = Color3.fromRGB(0, 255, 150)
TitleLabel.TextSize = 16.0
TitleLabel.LayoutOrder = 1

UIList.Parent = MainMenuFrame
UIList.HorizontalAlignment = Enum.HorizontalAlignment.Center
UIList.SortOrder = Enum.SortOrder.LayoutOrder
UIList.Padding = UDim.new(0, 6)

-- HÀM TẠO NÚT BẬT TẮT CHỨC NĂNG
local function createMenuToggle(text, configKey, layoutOrder, customCallback)
    local button = Instance.new("TextButton")
    button.Size = UDim2.new(0.88, 0, 0, 32)
    button.Font = Enum.Font.SourceSansBold
    button.TextSize = 11
    button.TextColor3 = Color3.fromRGB(255, 255, 255)
    button.LayoutOrder = layoutOrder
    button.Parent = MainMenuFrame
    
    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 6)
    corner.Parent = button
    
    local function refresh()
        button.Text = text .. (Config[configKey] and ": ON" or ": OFF")
        button.BackgroundColor3 = Config[configKey] and Color3.fromRGB(0, 180, 90) or Color3.fromRGB(180, 45, 45)
    end
    
    refresh()
    button.MouseButton1Click:Connect(function()
        Config[configKey] = not Config[configKey]
        if customCallback then customCallback(Config[configKey]) end
        refresh()
    end)
end

-- 3. ĐĂNG KÝ CÁC NÚT TÍNH NĂNG TRÊN BẢNG ĐIỀU KHIỂN
createMenuToggle("FOV ESP AIM 360°", "AimbotEnabled", 2)
createMenuToggle("SHOW FOV CIRCLE", "FOVVisible", 3)
createMenuToggle("PLAYER ESP BOX", "ESPEnabled", 4, function(state)
    if not state then for _, box in pairs(ESP_Cache) do box.Visible = false end end
end)
createMenuToggle("TELEKILL HACK", "Telekill", 5, function(state)
    if not state then CurrentTarget = nil end
end)

-- 4. THANH TRƯỢT TÙY CHỈNH KÍCH THƯỚC VÒNG TRÒN FOV (SLIDER)
local SliderContainer = Instance.new("Frame")
local SliderLabel = Instance.new("TextLabel")
local SliderButton = Instance.new("TextButton")
local SliderTrack = Instance.new("Frame")

SliderContainer.Name = "SliderContainer"
SliderContainer.Parent = MainMenuFrame
SliderContainer.BackgroundTransparency = 1.0
SliderContainer.Size = UDim2.new(0.88, 0, 0, 45)
SliderContainer.LayoutOrder = 6

SliderLabel.Name = "SliderLabel"
SliderLabel.Parent = SliderContainer
SliderLabel.BackgroundTransparency = 1.0
SliderLabel.Size = UDim2.new(1, 0, 0, 15)
SliderLabel.Font = Enum.Font.SourceSansBold
SliderLabel.Text = "FOV SIZE: " .. Config.FOV_RADIUS
SliderLabel.TextColor3 = Color3.fromRGB(220, 220, 220)
SliderLabel.TextSize = 11.0

SliderButton.Name = "SliderButton"
SliderButton.Parent = SliderContainer
SliderButton.BackgroundColor3 = Color3.fromRGB(50, 50, 50)
SliderButton.Position = UDim2.new(0, 0, 0.45, 0)
SliderButton.Size = UDim2.new(1, 0, 0, 10)
SliderButton.Text = ""
SliderButton.AutoButtonColor = false

local UICornerSlider = Instance.new("UICorner")
UICornerSlider.CornerRadius = UDim.new(0, 4)
UICornerSlider.Parent = SliderButton

SliderTrack.Name = "SliderTrack"
SliderTrack.Parent = SliderButton
SliderTrack.BackgroundColor3 = Color3.fromRGB(0, 255, 150)
SliderTrack.Size = UDim2.new((Config.FOV_RADIUS - 50) / 350, 0, 1, 0)
SliderTrack.BorderSizePixel = 0

local UICornerTrack = Instance.new("UICorner")
UICornerTrack.CornerRadius = UDim.new(0, 4)
UICornerTrack.Parent = SliderTrack

local isSliding = false
local function updateSlider(input)
    local relativeX = math.clamp((input.Position.X - SliderButton.AbsolutePosition.X) / SliderButton.AbsoluteSize.X, 0, 1)
    SliderTrack.Size = UDim2.new(relativeX, 0, 1, 0)
    Config.FOV_RADIUS = math.floor(50 + (relativeX * 350))
    SliderLabel.Text = "FOV SIZE: " .. Config.FOV_RADIUS
end

SliderButton.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
        isSliding = true
        updateSlider(input)
    end
end)

UserInputService.InputChanged:Connect(function(input)
    if isSliding and (input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseMovement) then
        updateSlider(input)
    end
end)

UserInputService.InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
        isSliding = false
    end
end)

-- 5. CƠ CHẾ ẨN / HIỆN KHI NHẤN VÀO ICON ĐẦU LÂU ☠️
MenuIcon.MouseButton1Click:Connect(function()
    MainMenuFrame.Visible = not MainMenuFrame.Visible
    if MainMenuFrame.Visible then
        MenuIcon.BackgroundColor3 = Color3.fromRGB(50, 50, 50)
        IconStroke.Color = Color3.fromRGB(255, 75, 75)
    else
        MenuIcon.BackgroundColor3 = Color3.fromRGB(30, 30, 30)
        IconStroke.Color = Color3.fromRGB(0, 255, 150)
    end
end)
