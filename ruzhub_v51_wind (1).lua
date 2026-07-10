-- ============================================================
--  RUZHUB HAIR TOOL V5.1
--  ✅ Wind UI tarzı Color Picker
--  ✅ Eyedropper (karaktere tıklayınca Part rengi alır)
--  ✅ HEX giriş | ✅ Preset renkler
--  ✅ Minimize | ✅ RGB Modu | ✅ RGB All
-- ============================================================

local Players           = game:GetService("Players")
local RunService        = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService  = game:GetService("UserInputService")
local TweenService      = game:GetService("TweenService")

local player    = Players.LocalPlayer
local playerGui = player.PlayerGui
local camera    = workspace.CurrentCamera

local Remotes           = ReplicatedStorage:WaitForChild("Remotes", 5)
local SetAccessoryColor = Remotes and Remotes:WaitForChild("SetAccessoryColor", 5)

if not SetAccessoryColor then
    warn("[RuzHub] SetAccessoryColor remote bulunamadı!")
end

-- ── Yardımcı renk fonksiyonları ──────────────────────────────
local function hsvToRgb(h, s, v)
    local i = math.floor(h * 6) % 6
    local f = h * 6 - math.floor(h * 6)
    local p, q, t = v*(1-s), v*(1-f*s), v*(1-(1-f)*s)
    local cases = {
        [0]={v,t,p}, [1]={q,v,p}, [2]={p,v,t},
        [3]={p,q,v}, [4]={t,p,v}, [5]={v,p,q}
    }
    local c = cases[i]
    return c[1], c[2], c[3]
end

local function rgbToHsv(r, g, b)
    local max = math.max(r,g,b)
    local min = math.min(r,g,b)
    local d   = max - min
    local h, s, v = 0, (max == 0 and 0 or d/max), max
    if d ~= 0 then
        if     max == r then h = ((g-b)/d)%6
        elseif max == g then h = (b-r)/d + 2
        else               h = (r-g)/d + 4
        end
        h = h / 6
    end
    return h, s, v
end

local function color3ToHex(c)
    return string.format("#%02X%02X%02X",
        math.clamp(math.floor(c.R*255+.5),0,255),
        math.clamp(math.floor(c.G*255+.5),0,255),
        math.clamp(math.floor(c.B*255+.5),0,255))
end

local function hexToColor3(hex)
    hex = hex:gsub("[^%x]","")
    if #hex == 3 then hex = hex:sub(1,1):rep(2)..hex:sub(2,2):rep(2)..hex:sub(3,3):rep(2) end
    if #hex ~= 6 then return nil end
    return Color3.fromRGB(
        tonumber(hex:sub(1,2),16),
        tonumber(hex:sub(3,4),16),
        tonumber(hex:sub(5,6),16))
end

-- ── State ─────────────────────────────────────────────────────
local allHairs        = {}
local currentHairIds  = ""
local selectedHair    = nil
local H, S, V         = 0, 1, 1
local rgbMode         = false
local rgbAll          = false
local rgbHue          = 0
local lastApply       = 0
local pickerOpen      = false
local isMinimized     = false
local eyedropperActive= false
local MAIN_W, MAIN_H  = 252, 355
local PICK_W, PICK_H  = 262, 408

-- Wind UI renk paleti
local WIND = {
    bg       = Color3.fromRGB(28, 28, 38),
    surface  = Color3.fromRGB(38, 38, 52),
    surface2 = Color3.fromRGB(48, 48, 66),
    accent   = Color3.fromRGB(108, 88, 218),
    border   = Color3.fromRGB(58, 58, 78),
    text     = Color3.fromRGB(228, 228, 238),
    textDim  = Color3.fromRGB(138, 138, 158),
    green    = Color3.fromRGB(78, 198, 118),
    red      = Color3.fromRGB(218, 78, 78),
}

local function playClick()
    local sfx = Instance.new("Sound")
    sfx.SoundId = "rbxassetid://6895079853"
    sfx.Volume  = 0.35
    sfx.Parent  = game:GetService("SoundService")
    sfx:Play()
    game:GetService("Debris"):AddItem(sfx, 1)
end

local function getHairId(acc)
    local id = acc:GetAttribute("AssetId") or acc:GetAttribute("assetId")
    if id then return tonumber(id) end
    local handle = acc:FindFirstChild("Handle")
    if handle then
        local mesh = handle:FindFirstChildOfClass("SpecialMesh") or (handle:IsA("MeshPart") and handle)
        if mesh and mesh.MeshId ~= "" then
            return tonumber(mesh.MeshId:match("%d+"))
        end
    end
end

local function tw(obj, t, props)
    TweenService:Create(obj, TweenInfo.new(t, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), props):Play()
end

-- ════════════════════════════════════════════════════════════
--  ANA PANEL
-- ════════════════════════════════════════════════════════════
if playerGui:FindFirstChild("RuzHub_V51") then playerGui.RuzHub_V51:Destroy() end
local sg = Instance.new("ScreenGui")
sg.Name = "RuzHub_V51"; sg.ResetOnSpawn = false; sg.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
sg.Parent = playerGui

local main = Instance.new("Frame", sg)
main.Size             = UDim2.fromOffset(MAIN_W, MAIN_H)
main.Position         = UDim2.new(0.5,-MAIN_W/2, 0.5,-MAIN_H/2)
main.BackgroundColor3 = WIND.bg
main.BorderSizePixel  = 0
main.Active           = true
main.ClipsDescendants = false
Instance.new("UICorner", main).CornerRadius = UDim.new(0,10)
local mainStroke = Instance.new("UIStroke", main)
mainStroke.Thickness = 1.5; mainStroke.Color = WIND.border

-- Gölge
local function addShadow(parent)
    local s = Instance.new("ImageLabel", parent)
    s.Size = UDim2.new(1,40,1,40); s.Position = UDim2.new(0,-20,0,-20)
    s.BackgroundTransparency = 1; s.Image = "rbxassetid://6014261993"
    s.ImageColor3 = Color3.new(0,0,0); s.ImageTransparency = 0.55
    s.ZIndex = 0; s.ScaleType = Enum.ScaleType.Slice; s.SliceCenter = Rect.new(49,49,450,450)
end
addShadow(main)

-- TopBar
local topBar = Instance.new("Frame", main)
topBar.Size = UDim2.new(1,0,0,36); topBar.BackgroundColor3 = WIND.surface
topBar.BorderSizePixel = 0; topBar.ZIndex = 3
Instance.new("UICorner", topBar).CornerRadius = UDim.new(0,10)
local fix1 = Instance.new("Frame",topBar)
fix1.Size = UDim2.new(1,0,0,10); fix1.Position = UDim2.new(0,0,1,-10)
fix1.BackgroundColor3 = WIND.surface; fix1.BorderSizePixel = 0; fix1.ZIndex = 3

local accentLine = Instance.new("Frame",topBar)
accentLine.Size = UDim2.new(0,3,0.6,0); accentLine.Position = UDim2.new(0,10,0.2,0)
accentLine.BackgroundColor3 = WIND.accent; accentLine.BorderSizePixel = 0; accentLine.ZIndex = 4
Instance.new("UICorner",accentLine).CornerRadius = UDim.new(1,0)

local titleLbl = Instance.new("TextLabel",topBar)
titleLbl.Size = UDim2.new(1,-55,1,0); titleLbl.Position = UDim2.fromOffset(20,0)
titleLbl.BackgroundTransparency = 1; titleLbl.Text = "RUZHUB HAIR  v5.1"
titleLbl.Font = Enum.Font.GothamBold; titleLbl.TextColor3 = WIND.text
titleLbl.TextSize = 12; titleLbl.TextXAlignment = Enum.TextXAlignment.Left; titleLbl.ZIndex = 4

local minBtn = Instance.new("TextButton",topBar)
minBtn.Size = UDim2.fromOffset(22,22); minBtn.Position = UDim2.new(1,-28,0.5,-11)
minBtn.BackgroundColor3 = WIND.surface2; minBtn.Text = "—"; minBtn.Font = Enum.Font.GothamBold
minBtn.TextColor3 = WIND.textDim; minBtn.TextSize = 10; minBtn.ZIndex = 5
Instance.new("UICorner",minBtn).CornerRadius = UDim.new(1,0)

-- İçerik kapsayıcı
local content = Instance.new("Frame",main)
content.Size = UDim2.new(1,0,1,-36); content.Position = UDim2.fromOffset(0,36)
content.BackgroundTransparency = 1; content.ClipsDescendants = true; content.ZIndex = 2

local selAllBtn = Instance.new("TextButton",content)
selAllBtn.Size = UDim2.new(1,-16,0,26); selAllBtn.Position = UDim2.fromOffset(8,6)
selAllBtn.BackgroundColor3 = WIND.surface; selAllBtn.Text = "  ☰  HEPSİNİ SEÇ"
selAllBtn.Font = Enum.Font.GothamBold; selAllBtn.TextColor3 = WIND.text
selAllBtn.TextSize = 10; selAllBtn.TextXAlignment = Enum.TextXAlignment.Left; selAllBtn.ZIndex = 3
Instance.new("UICorner",selAllBtn).CornerRadius = UDim.new(0,6)
Instance.new("UIStroke",selAllBtn).Color = WIND.border

local scroll = Instance.new("ScrollingFrame",content)
scroll.Size = UDim2.new(1,-16,1,-40); scroll.Position = UDim2.fromOffset(8,36)
scroll.BackgroundTransparency = 1; scroll.ScrollBarThickness = 2
scroll.ScrollBarImageColor3 = WIND.accent; scroll.ZIndex = 3
local hairGrid = Instance.new("UIGridLayout",scroll)
hairGrid.CellSize = UDim2.fromOffset(96,96); hairGrid.CellPadding = UDim2.fromOffset(6,6)

-- ════════════════════════════════════════════════════════════
--  COLOR PICKER PANELİ (Wind UI)
-- ════════════════════════════════════════════════════════════
local picker = Instance.new("Frame",main)
picker.Size = UDim2.fromOffset(PICK_W, PICK_H)
picker.Position = UDim2.fromOffset(0,0)
picker.BackgroundColor3 = WIND.bg; picker.BorderSizePixel = 0
picker.ZIndex = 2; picker.Visible = false
Instance.new("UICorner",picker).CornerRadius = UDim.new(0,10)
local pickerStroke = Instance.new("UIStroke",picker)
pickerStroke.Thickness = 1.5; pickerStroke.Color = WIND.border
addShadow(picker)

-- Picker topbar
local pTop = Instance.new("Frame",picker)
pTop.Size = UDim2.new(1,0,0,36); pTop.BackgroundColor3 = WIND.surface
pTop.BorderSizePixel = 0; pTop.ZIndex = 3
Instance.new("UICorner",pTop).CornerRadius = UDim.new(0,10)
local fix2 = Instance.new("Frame",pTop)
fix2.Size = UDim2.new(1,0,0,10); fix2.Position = UDim2.new(0,0,1,-10)
fix2.BackgroundColor3 = WIND.surface; fix2.BorderSizePixel = 0; fix2.ZIndex = 3

local pTitleLbl = Instance.new("TextLabel",pTop)
pTitleLbl.Size = UDim2.new(1,-44,1,0); pTitleLbl.Position = UDim2.fromOffset(12,0)
pTitleLbl.BackgroundTransparency = 1; pTitleLbl.Text = "Renk Seç"
pTitleLbl.Font = Enum.Font.GothamBold; pTitleLbl.TextColor3 = WIND.text
pTitleLbl.TextSize = 12; pTitleLbl.TextXAlignment = Enum.TextXAlignment.Left; pTitleLbl.ZIndex = 4

local closeBtn = Instance.new("TextButton",pTop)
closeBtn.Size = UDim2.fromOffset(22,22); closeBtn.Position = UDim2.new(1,-28,0.5,-11)
closeBtn.BackgroundColor3 = WIND.surface2; closeBtn.Text = "✕"
closeBtn.Font = Enum.Font.GothamBold; closeBtn.TextColor3 = WIND.textDim
closeBtn.TextSize = 9; closeBtn.ZIndex = 5
Instance.new("UICorner",closeBtn).CornerRadius = UDim.new(1,0)

-- ── SV Alanı ─────────────────────────────────────────────────
local svBox = Instance.new("Frame",picker)
svBox.Size = UDim2.new(1,-16,0,148)
svBox.Position = UDim2.fromOffset(8,44)
svBox.BackgroundColor3 = Color3.fromRGB(255,0,0); svBox.ZIndex = 3
Instance.new("UICorner",svBox).CornerRadius = UDim.new(0,8)
Instance.new("UIStroke",svBox).Color = WIND.border

local svW = Instance.new("ImageLabel",svBox)
svW.Size = UDim2.new(1,0,1,0); svW.BackgroundTransparency = 1
svW.Image = "rbxassetid://4155801252"; svW.ZIndex = 4
Instance.new("UICorner",svW).CornerRadius = UDim.new(0,8)

local svB = Instance.new("ImageLabel",svBox)
svB.Size = UDim2.new(1,0,1,0); svB.BackgroundTransparency = 1
svB.Image = "rbxassetid://698052001"; svB.ZIndex = 5
Instance.new("UICorner",svB).CornerRadius = UDim.new(0,8)

local svCur = Instance.new("Frame",svBox)
svCur.Size = UDim2.fromOffset(14,14); svCur.AnchorPoint = Vector2.new(0.5,0.5)
svCur.Position = UDim2.new(S,0,1-V,0); svCur.BackgroundColor3 = Color3.new(1,1,1); svCur.ZIndex = 6
Instance.new("UICorner",svCur).CornerRadius = UDim.new(1,0)
local svCurStroke = Instance.new("UIStroke",svCur); svCurStroke.Thickness = 2; svCurStroke.Color = Color3.fromRGB(30,30,30)

-- ── Hue çubuğu ───────────────────────────────────────────────
local hueBar = Instance.new("ImageLabel",picker)
hueBar.Size = UDim2.new(1,-16,0,14)
hueBar.Position = UDim2.fromOffset(8,200)
hueBar.BackgroundTransparency = 1
hueBar.Image = "rbxassetid://3641079629"; hueBar.ZIndex = 3
Instance.new("UICorner",hueBar).CornerRadius = UDim.new(1,0)
Instance.new("UIStroke",hueBar).Color = WIND.border

local hueCur = Instance.new("Frame",hueBar)
hueCur.Size = UDim2.fromOffset(16,16); hueCur.AnchorPoint = Vector2.new(0.5,0.5)
hueCur.Position = UDim2.new(H,0,0.5,0); hueCur.BackgroundColor3 = Color3.new(1,1,1); hueCur.ZIndex = 4
Instance.new("UICorner",hueCur).CornerRadius = UDim.new(1,0)
local hueCurStroke = Instance.new("UIStroke",hueCur); hueCurStroke.Thickness = 2; hueCurStroke.Color = Color3.fromRGB(30,30,30)

-- ── Swatch + HEX + 💧 Eyedropper satırı ─────────────────────
local row = Instance.new("Frame",picker)
row.Size = UDim2.new(1,-16,0,36); row.Position = UDim2.fromOffset(8,222)
row.BackgroundTransparency = 1; row.ZIndex = 3

local swatchBox = Instance.new("Frame",row)
swatchBox.Size = UDim2.fromOffset(36,36); swatchBox.BackgroundColor3 = Color3.fromRGB(255,0,0); swatchBox.ZIndex = 4
Instance.new("UICorner",swatchBox).CornerRadius = UDim.new(0,6)
Instance.new("UIStroke",swatchBox).Color = WIND.border

local hexOuter = Instance.new("Frame",row)
hexOuter.Size = UDim2.new(1,-82,1,0); hexOuter.Position = UDim2.fromOffset(44,0)
hexOuter.BackgroundColor3 = WIND.surface; hexOuter.ZIndex = 4
Instance.new("UICorner",hexOuter).CornerRadius = UDim.new(0,6)
Instance.new("UIStroke",hexOuter).Color = WIND.border

local hexInput = Instance.new("TextBox",hexOuter)
hexInput.Size = UDim2.new(1,-10,1,0); hexInput.Position = UDim2.fromOffset(8,0)
hexInput.BackgroundTransparency = 1; hexInput.Text = "#FF0000"
hexInput.Font = Enum.Font.GothamBold; hexInput.TextColor3 = WIND.text
hexInput.TextSize = 12; hexInput.ClearTextOnFocus = false; hexInput.ZIndex = 5
hexInput.PlaceholderText = "#RRGGBB"; hexInput.PlaceholderColor3 = WIND.textDim

-- 💧 Eyedropper butonu
local eyeBtn = Instance.new("TextButton",row)
eyeBtn.Size = UDim2.fromOffset(34,34); eyeBtn.Position = UDim2.new(1,-34,0,1)
eyeBtn.BackgroundColor3 = WIND.surface; eyeBtn.Text = "💧"; eyeBtn.TextSize = 16; eyeBtn.ZIndex = 4
Instance.new("UICorner",eyeBtn).CornerRadius = UDim.new(0,6)
local eyeStroke = Instance.new("UIStroke",eyeBtn); eyeStroke.Color = WIND.border; eyeStroke.Thickness = 1.5

-- Eyedropper durum yazısı
local eyeLbl = Instance.new("TextLabel",picker)
eyeLbl.Size = UDim2.new(1,-16,0,18); eyeLbl.Position = UDim2.fromOffset(8,262)
eyeLbl.BackgroundTransparency = 1; eyeLbl.Text = ""
eyeLbl.Font = Enum.Font.Gotham; eyeLbl.TextColor3 = WIND.accent
eyeLbl.TextSize = 9; eyeLbl.ZIndex = 4; eyeLbl.TextXAlignment = Enum.TextXAlignment.Left

-- ── Preset renkler ────────────────────────────────────────────
local presetLbl = Instance.new("TextLabel",picker)
presetLbl.Size = UDim2.new(1,-16,0,14); presetLbl.Position = UDim2.fromOffset(8,284)
presetLbl.BackgroundTransparency = 1; presetLbl.Text = "Hazır Saç Renkleri"
presetLbl.Font = Enum.Font.Gotham; presetLbl.TextColor3 = WIND.textDim
presetLbl.TextSize = 9; presetLbl.ZIndex = 3; presetLbl.TextXAlignment = Enum.TextXAlignment.Left

local pGrid = Instance.new("Frame",picker)
pGrid.Size = UDim2.new(1,-16,0,66); pGrid.Position = UDim2.fromOffset(8,300)
pGrid.BackgroundTransparency = 1; pGrid.ZIndex = 3
local pgLayout = Instance.new("UIGridLayout",pGrid)
pgLayout.CellSize = UDim2.fromOffset(28,28); pgLayout.CellPadding = UDim2.fromOffset(6,6)

local PRESETS = {
    {Color3.fromRGB(18,12,8),   "Siyah"},
    {Color3.fromRGB(75,45,20),  "Kahve"},
    {Color3.fromRGB(155,85,30), "Kestane"},
    {Color3.fromRGB(205,145,65),"Sarışın"},
    {Color3.fromRGB(240,200,100),"Altın"},
    {Color3.fromRGB(215,90,25), "Kızıl"},
    {Color3.fromRGB(220,50,50), "Kırmızı"},
    {Color3.fromRGB(225,75,195),"Pembe"},
    {Color3.fromRGB(70,95,235), "Mavi"},
    {Color3.fromRGB(75,195,110),"Yeşil"},
    {Color3.fromRGB(150,150,165),"Gri"},
    {Color3.fromRGB(248,248,252),"Beyaz"},
}

-- ── Alt butonlar ──────────────────────────────────────────────
local function mkB(txt, x, y, w, col)
    local b = Instance.new("TextButton",picker)
    b.Size = UDim2.fromOffset(w,26); b.Position = UDim2.fromOffset(x,y)
    b.BackgroundColor3 = col or WIND.accent; b.Text = txt
    b.Font = Enum.Font.GothamBold; b.TextColor3 = WIND.text; b.TextSize = 10; b.ZIndex = 3
    Instance.new("UICorner",b).CornerRadius = UDim.new(0,6)
    return b
end

local applyBtn  = mkB("▶  SEÇİLİYE UYGULA", 8, 374, PICK_W-16, WIND.accent)
local rgbBtn    = mkB("◎  RGB MODU: KAPALI", 8, 904, 118, WIND.surface2)  -- y değerleri aşağıda düzeltildi
local rgbAllBtn = mkB("◎  RGB ALL: KAPALI", 8, 904, 118, WIND.surface2)

applyBtn.Size   = UDim2.fromOffset(PICK_W-16, 26); applyBtn.Position   = UDim2.fromOffset(8,372)
rgbBtn.Size     = UDim2.fromOffset(118,24);         rgbBtn.Position     = UDim2.fromOffset(8,402)
rgbAllBtn.Size  = UDim2.fromOffset(118,24);         rgbAllBtn.Position  = UDim2.fromOffset(132,402)

-- ════════════════════════════════════════════════════════════
--  RENK GÜNCELLEME
-- ════════════════════════════════════════════════════════════
local suppress = false

local function updateUI()
    svCur.Position          = UDim2.new(S,0,1-V,0)
    hueCur.Position         = UDim2.new(H,0,0.5,0)
    hueCur.BackgroundColor3 = Color3.fromHSV(H,1,1)
    svBox.BackgroundColor3  = Color3.fromHSV(H,1,1)
    local r,g,b = hsvToRgb(H,S,V)
    local col = Color3.new(r,g,b)
    swatchBox.BackgroundColor3 = col
    mainStroke.Color   = col
    pickerStroke.Color = col
    accentLine.BackgroundColor3 = col
    if suppress then return end
    suppress = true; hexInput.Text = color3ToHex(col); suppress = false
end

local function applyColor3(c3)
    H,S,V = rgbToHsv(c3.R,c3.G,c3.B); updateUI()
end

-- ── SV ve Hue sürükleme ──────────────────────────────────────
local svDrag, hueDrag = false, false

svBox.InputBegan:Connect(function(i)
    if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
        svDrag = true
        local ap,as = svBox.AbsolutePosition, svBox.AbsoluteSize
        S = math.clamp((i.Position.X-ap.X)/as.X,0,1)
        V = 1-math.clamp((i.Position.Y-ap.Y)/as.Y,0,1)
        updateUI()
    end
end)

hueBar.InputBegan:Connect(function(i)
    if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
        hueDrag = true
        local ap,as = hueBar.AbsolutePosition, hueBar.AbsoluteSize
        H = math.clamp((i.Position.X-ap.X)/as.X,0,1); updateUI()
    end
end)

UserInputService.InputChanged:Connect(function(i)
    local t = i.UserInputType
    if t ~= Enum.UserInputType.MouseMovement and t ~= Enum.UserInputType.Touch then return end
    if svDrag then
        local ap,as = svBox.AbsolutePosition, svBox.AbsoluteSize
        S = math.clamp((i.Position.X-ap.X)/as.X,0,1)
        V = 1-math.clamp((i.Position.Y-ap.Y)/as.Y,0,1)
        updateUI()
    elseif hueDrag then
        local ap,as = hueBar.AbsolutePosition, hueBar.AbsoluteSize
        H = math.clamp((i.Position.X-ap.X)/as.X,0,1); updateUI()
    end
end)

UserInputService.InputEnded:Connect(function(i)
    if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
        svDrag = false; hueDrag = false
    end
end)

hexInput.FocusLost:Connect(function()
    if suppress then return end
    local col = hexToColor3(hexInput.Text)
    if col then applyColor3(col) end
end)

-- ── Preset oluştur ───────────────────────────────────────────
for i, p in ipairs(PRESETS) do
    local col, name = p[1], p[2]
    local b = Instance.new("TextButton",pGrid)
    b.Size = UDim2.fromOffset(28,28); b.BackgroundColor3 = col
    b.Text = ""; b.LayoutOrder = i; b.ZIndex = 4
    Instance.new("UICorner",b).CornerRadius = UDim.new(0,5)
    local bst = Instance.new("UIStroke",b); bst.Color = Color3.fromRGB(68,68,88); bst.Thickness = 1
    local tt = Instance.new("TextLabel",b)
    tt.Size = UDim2.fromOffset(55,16); tt.AnchorPoint = Vector2.new(0.5,1)
    tt.Position = UDim2.new(0.5,0,0,-2)
    tt.BackgroundColor3 = WIND.surface; tt.Text = name
    tt.Font = Enum.Font.Gotham; tt.TextColor3 = WIND.text; tt.TextSize = 8
    tt.ZIndex = 10; tt.Visible = false
    Instance.new("UICorner",tt).CornerRadius = UDim.new(0,3)
    Instance.new("UIStroke",tt).Color = WIND.border
    b.MouseEnter:Connect(function() tt.Visible = true end)
    b.MouseLeave:Connect(function() tt.Visible = false end)
    b.MouseButton1Click:Connect(function()
        playClick(); applyColor3(col)
        bst.Color = WIND.accent; task.delay(0.3, function() bst.Color = Color3.fromRGB(68,68,88) end)
    end)
end

-- ════════════════════════════════════════════════════════════
--  💧 EYEDROPPER
-- ════════════════════════════════════════════════════════════
local eyeConn
local function stopEyedropper()
    eyedropperActive = false
    eyeBtn.BackgroundColor3 = WIND.surface
    eyeStroke.Color = WIND.border
    if eyeConn then eyeConn:Disconnect(); eyeConn = nil end
end

eyeBtn.MouseButton1Click:Connect(function()
    playClick()
    if eyedropperActive then stopEyedropper(); eyeLbl.Text = ""; return end
    eyedropperActive = true
    eyeBtn.BackgroundColor3 = WIND.accent
    eyeStroke.Color = Color3.fromRGB(255,255,255)
    eyeLbl.Text = "💧 Bir Part'a tıkla — rengi alıyoruz..."

    eyeConn = UserInputService.InputBegan:Connect(function(input, gpe)
        if gpe then return end
        if input.UserInputType ~= Enum.UserInputType.MouseButton1
        and input.UserInputType ~= Enum.UserInputType.Touch then return end

        local unitRay = camera:ScreenPointToRay(input.Position.X, input.Position.Y)
        local params = RaycastParams.new()
        params.FilterType = Enum.RaycastFilterType.Exclude
        params.FilterDescendantsInstances = {}
        local result = workspace:Raycast(unitRay.Origin, unitRay.Direction * 500, params)

        stopEyedropper()

        if result and result.Instance then
            local part = result.Instance
            local col = part.Color
            applyColor3(col)
            playClick()
            eyeLbl.Text = "✓ " .. part.Name .. " → " .. color3ToHex(col)
            task.delay(2.5, function() eyeLbl.Text = "" end)
        else
            eyeLbl.Text = "⚠ Part bulunamadı"
            task.delay(1.5, function() eyeLbl.Text = "" end)
        end
    end)
end)

-- ════════════════════════════════════════════════════════════
--  PICKER AÇ/KAPAT
-- ════════════════════════════════════════════════════════════
local function togglePicker(show)
    if show and isMinimized then return end
    pickerOpen = show
    if show then
        picker.Visible = true
        tw(picker, 0.32, {Position = UDim2.fromOffset(-(PICK_W+10), 0)})
    else
        stopEyedropper(); eyeLbl.Text = ""
        local t2 = TweenService:Create(picker,
            TweenInfo.new(0.28, Enum.EasingStyle.Quart, Enum.EasingDirection.In),
            {Position = UDim2.fromOffset(0,0)})
        t2:Play()
        t2.Completed:Connect(function() if not pickerOpen then picker.Visible = false end end)
    end
end

closeBtn.MouseButton1Click:Connect(function() playClick(); togglePicker(false) end)

applyBtn.MouseButton1Click:Connect(function()
    if not SetAccessoryColor then return end
    playClick()
    local r,g,b = hsvToRgb(H,S,V)
    local col = {color={r=r,g=g,b=b}}
    if selectedHair == "all" then
        for _,hd in ipairs(allHairs) do SetAccessoryColor:InvokeServer(hd.id,col) end
    elseif selectedHair then
        SetAccessoryColor:InvokeServer(selectedHair.id,col)
    end
end)

rgbBtn.MouseButton1Click:Connect(function()
    playClick(); rgbMode = not rgbMode
    rgbBtn.Text = rgbMode and "◉  RGB MODU: AÇIK" or "◎  RGB MODU: KAPALI"
    rgbBtn.BackgroundColor3 = rgbMode and Color3.fromRGB(50,138,65) or WIND.surface2
end)

rgbAllBtn.MouseButton1Click:Connect(function()
    playClick(); rgbAll = not rgbAll
    rgbAllBtn.Text = rgbAll and "◉  RGB ALL: AÇIK" or "◎  RGB ALL: KAPALI"
    rgbAllBtn.BackgroundColor3 = rgbAll and Color3.fromRGB(118,50,138) or WIND.surface2
end)

-- ════════════════════════════════════════════════════════════
--  SÜRÜKLEME
-- ════════════════════════════════════════════════════════════
local drag, dragStart, startPos
topBar.InputBegan:Connect(function(i)
    if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
        drag = true; dragStart = i.Position; startPos = main.Position
    end
end)
UserInputService.InputChanged:Connect(function(i)
    if drag and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
        local d = i.Position - dragStart
        main.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset+d.X, startPos.Y.Scale, startPos.Y.Offset+d.Y)
    end
end)
UserInputService.InputEnded:Connect(function() drag = false end)

-- Minimize
local function toggleMinimize()
    isMinimized = not isMinimized; playClick()
    minBtn.Text = isMinimized and "+" or "—"
    content.Visible = not isMinimized
    tw(main, 0.3, {Size = isMinimized and UDim2.fromOffset(MAIN_W,36) or UDim2.fromOffset(MAIN_W,MAIN_H)})
    if isMinimized and pickerOpen then togglePicker(false) end
end
minBtn.MouseButton1Click:Connect(toggleMinimize)

-- ════════════════════════════════════════════════════════════
--  SAÇ TARAMA
-- ════════════════════════════════════════════════════════════
local function buildHairBtn(hd)
    local b = Instance.new("TextButton",scroll)
    b.BackgroundColor3 = WIND.surface; b.Text = ""; b.ZIndex = 3
    Instance.new("UICorner",b).CornerRadius = UDim.new(0,8)
    local bst = Instance.new("UIStroke",b); bst.Thickness = 1.5; bst.Color = WIND.border

    local chk = Instance.new("TextLabel",b)
    chk.Size = UDim2.fromOffset(16,16); chk.Position = UDim2.new(1,-18,0,2)
    chk.BackgroundTransparency = 1; chk.Text = "✓"
    chk.Font = Enum.Font.GothamBold; chk.TextColor3 = WIND.green; chk.TextSize = 11
    chk.ZIndex = 5; chk.Visible = false

    local vp = Instance.new("ViewportFrame",b)
    vp.Size = UDim2.new(1,0,1,0); vp.BackgroundTransparency = 1; vp.ZIndex = 4
    local cl = hd.accessory:Clone()
    if cl:FindFirstChild("Handle") then cl.Handle.CFrame = CFrame.new(); cl.Handle.Anchored = true end
    cl.Parent = vp
    local cam = Instance.new("Camera")
    cam.CFrame = CFrame.new(Vector3.new(0,0.4,-2), Vector3.new(0,0.4,0))
    vp.CurrentCamera = cam; cam.Parent = vp

    b.MouseButton1Click:Connect(function()
        if isMinimized then return end
        playClick(); selectedHair = hd
        for _,v2 in ipairs(scroll:GetChildren()) do
            if v2:IsA("TextButton") then
                v2.UIStroke.Color = WIND.border; v2.BackgroundColor3 = WIND.surface
                local c2 = v2:FindFirstChildOfClass("TextLabel"); if c2 then c2.Visible = false end
            end
        end
        bst.Color = WIND.accent; b.BackgroundColor3 = Color3.fromRGB(26,26,46); chk.Visible = true
        togglePicker(true)
    end)

    if selectedHair and selectedHair ~= "all" and selectedHair.id == hd.id then
        bst.Color = WIND.accent; b.BackgroundColor3 = Color3.fromRGB(26,26,46); chk.Visible = true
    end
end

local function autoScan()
    local char = player.Character; if not char then return end
    local ids, temp = "", {}
    for _,c in ipairs(char:GetChildren()) do
        if c:IsA("Accessory") and (c.AccessoryType == Enum.AccessoryType.Hair or c.Name:lower():find("hair")) then
            local id = getHairId(c)
            if id then ids = ids..id.."-"; table.insert(temp,{accessory=c,id=id}) end
        end
    end
    if ids ~= currentHairIds then
        currentHairIds = ids; allHairs = temp
        for _,ch in ipairs(scroll:GetChildren()) do if ch:IsA("TextButton") then ch:Destroy() end end
        for _,hd in ipairs(allHairs) do buildHairBtn(hd) end
    end
end

selAllBtn.MouseButton1Click:Connect(function()
    if isMinimized then return end
    playClick(); selectedHair = "all"; togglePicker(true)
    for _,v2 in ipairs(scroll:GetChildren()) do
        if v2:IsA("TextButton") then
            v2.UIStroke.Color = WIND.green; v2.BackgroundColor3 = Color3.fromRGB(18,38,22)
            local c2 = v2:FindFirstChildOfClass("TextLabel"); if c2 then c2.Visible = true end
        end
    end
end)

-- ════════════════════════════════════════════════════════════
--  HEARTBEAT
-- ════════════════════════════════════════════════════════════
RunService.Heartbeat:Connect(function(dt)
    rgbHue = (rgbHue + dt * 0.25) % 1
    local rc = Color3.fromHSV(rgbHue,1,1)
    if rgbMode or rgbAll then
        mainStroke.Color = rc; pickerStroke.Color = rc; accentLine.BackgroundColor3 = rc
    end
    if tick()-lastApply > 0.25 and SetAccessoryColor then
        lastApply = tick()
        if rgbAll then
            for _,hd in ipairs(allHairs) do
                SetAccessoryColor:InvokeServer(hd.id,{color={r=rc.R,g=rc.G,b=rc.B}})
            end
        elseif rgbMode and selectedHair then
            if selectedHair == "all" then
                for _,hd in ipairs(allHairs) do
                    SetAccessoryColor:InvokeServer(hd.id,{color={r=rc.R,g=rc.G,b=rc.B}})
                end
            else
                SetAccessoryColor:InvokeServer(selectedHair.id,{color={r=rc.R,g=rc.G,b=rc.B}})
            end
        end
    end
end)

-- ── Başlat ───────────────────────────────────────────────────
updateUI()
task.spawn(function() while task.wait(1) do autoScan() end end)
autoScan()
