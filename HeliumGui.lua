local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local HttpService = game:GetService("HttpService")
local MarketplaceService = game:GetService("MarketplaceService")

local HeliumHub = {}
HeliumHub.__index = HeliumHub

local BRAND_NAME = "Helium Hub"

-- floating icon image. put your decal id here (rbxassetid://ID, or just the number).
-- upload the png in Roblox Creator Dashboard > Decals, copy the id.
local FLOATING_ICON_IMAGE = "rbxassetid://115786681421385"

-- Fixed Helium Hub community details. These are intentionally not window options.
local DISCORD_INVITE_URL = "https://discord.gg/C6s8UySU85"
local DISCORD_INVITE_CODE = "C6s8UySU85"
local DISCORD_ACCENT = Color3.fromRGB(88, 101, 242)

local COLORS = {
    -- Original black dark theme; only layout outlines/dividers use charcoal gray.
    Background = Color3.fromRGB(0, 0, 0),
    Surface = Color3.fromRGB(10, 10, 10),
    SurfaceHover = Color3.fromRGB(28, 28, 28),
    Border = Color3.fromRGB(55, 55, 55),
    MutedBorder = Color3.fromRGB(65, 65, 65),
    Text = Color3.fromRGB(245, 245, 245),
    MutedText = Color3.fromRGB(165, 165, 165),
}

local function make(className, properties, parent)
    local object = Instance.new(className)
    for property, value in pairs(properties or {}) do
        object[property] = value
    end
    object.Parent = parent
    return object
end

local activeTweens = setmetatable({}, { __mode = "k" })

local function animate(instance, duration, properties, style, direction)
    if not instance then
        return nil
    end

    local previous = activeTweens[instance]
    if previous then
        pcall(function()
            previous:Cancel()
        end)
    end

    local success, tween = pcall(function()
        return TweenService:Create(
            instance,
            TweenInfo.new(
                duration or 0.16,
                style or Enum.EasingStyle.Quart,
                direction or Enum.EasingDirection.Out
            ),
            properties
        )
    end)
    if not success then
        return nil
    end

    activeTweens[instance] = tween
    tween.Completed:Connect(function()
        if activeTweens[instance] == tween then
            activeTweens[instance] = nil
        end
    end)
    tween:Play()
    return tween
end

local function resolveIcon(icon)
    if icon == nil or icon == false then
        return nil
    end

    -- Supports sprite metadata returned by Icons.Get(name).
    if type(icon) == "table" then
        local image = icon.Image
        if type(image) == "string" and image ~= "" then
            return {
                Kind = "Image",
                Value = image,
                RectSize = icon.RectSize,
                RectOffset = icon.RectOffset,
            }
        end
        return nil
    end

    if type(icon) == "number" then
        if icon <= 0 then return nil end
        return { Kind = "Image", Value = "rbxassetid://" .. tostring(math.floor(icon)) }
    end

    if type(icon) ~= "string" then
        return nil
    end

    local value = icon:gsub("^%s+", ""):gsub("%s+$", "")
    if value:match("^%d+$") and tonumber(value) and tonumber(value) > 0 then
        return { Kind = "Image", Value = "rbxassetid://" .. value }
    end
    if value:match("^rbxassetid://%d+$") or value:match("^rbxthumb://") then
        return { Kind = "Image", Value = value }
    end

    return nil
end

local function createIcon(parent, icon, size, position, registry, options)
    options = options or {}
    local current
    local controller = {}

    function controller:Set(newIcon)
        if current then
            current:Destroy()
            current = nil
        end
        controller.Instance = nil

        local resolved = resolveIcon(newIcon)
        if not resolved then
            return nil
        end

        local common = {
            Name = options.Name or "Icon",
            AnchorPoint = options.AnchorPoint or Vector2.new(0, 0.5),
            Position = position or UDim2.fromOffset(8, 0),
            Size = size or UDim2.fromOffset(16, 16),
            BackgroundTransparency = 1,
            BorderSizePixel = 0,
            ZIndex = options.ZIndex or 3,
        }

        common.Image = resolved.Value
        if typeof(resolved.RectSize) == "Vector2" then
            common.ImageRectSize = resolved.RectSize
        end
        if typeof(resolved.RectOffset) == "Vector2" then
            common.ImageRectOffset = resolved.RectOffset
        end
        common.ImageColor3 = resolved.Color or options.Color or COLORS.Text
        local targetTransparency = resolved.Transparency or options.Transparency or 0
        common.ImageTransparency = 1
        common.ScaleType = Enum.ScaleType.Fit
        current = make("ImageLabel", common, parent)
        controller.Instance = current
        animate(current, 0.16, { ImageTransparency = targetTransparency }, Enum.EasingStyle.Quad)
        return current
    end

    function controller:Get()
        return current
    end

    function controller:Destroy()
        if current then
            current:Destroy()
            current = nil
            controller.Instance = nil
        end
    end

    controller:Set(icon)
    return controller
end

local function addCorner(parent, radius)
    make("UICorner", {
        CornerRadius = UDim.new(0, radius or 3),
    }, parent)
end

local function addStroke(parent, color, thickness, transparency)
    return make("UIStroke", {
        Color = color or COLORS.Border,
        Thickness = thickness or 1,
        Transparency = transparency or 0,
        ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
    }, parent)
end

local function safeCallback(callback, ...)
    if type(callback) ~= "function" then
        return
    end

    local success, message = pcall(callback, ...)
    if not success then
        warn("[Helium Hub] Callback error: " .. tostring(message))
    end
end

local DRAG_THRESHOLD = 6

-- allowTouch=false: only mouse drags this handle (window edges), so scrolling
-- a page near an edge never moves the window.
-- returns { Moved = fn } so a click can ignore the release after a real drag.
local function createDraggable(target, handle, connections, allowTouch)
    if allowTouch == nil then
        allowTouch = true
    end
    local state = { active = false, moved = false }
    local dragInput
    local dragStart
    local startPosition

    table.insert(connections, handle.InputBegan:Connect(function(input)
        if state.active then
            return
        end
        local isMouse = input.UserInputType == Enum.UserInputType.MouseButton1
        local isTouch = allowTouch and input.UserInputType == Enum.UserInputType.Touch
        if isMouse or isTouch then
            state.active = true
            state.moved = false
            dragInput = input
            dragStart = input.Position
            startPosition = target.Position
        end
    end))

    table.insert(connections, UserInputService.InputChanged:Connect(function(input)
        if not state.active then
            return
        end
        local tracked
        if dragInput.UserInputType == Enum.UserInputType.Touch then
            tracked = input == dragInput
        else
            tracked = input.UserInputType == Enum.UserInputType.MouseMovement
        end
        if not tracked then
            return
        end

        local delta = input.Position - dragStart
        if not state.moved then
            if delta.Magnitude < DRAG_THRESHOLD then
                return
            end
            state.moved = true
        end
        target.Position = UDim2.new(
            startPosition.X.Scale,
            startPosition.X.Offset + delta.X,
            startPosition.Y.Scale,
            startPosition.Y.Offset + delta.Y
        )
    end))

    table.insert(connections, UserInputService.InputEnded:Connect(function(input)
        if not state.active then
            return
        end
        if input == dragInput
            or (dragInput.UserInputType == Enum.UserInputType.MouseButton1
                and input.UserInputType == Enum.UserInputType.MouseButton1) then
            state.active = false
        end
    end))

    return {
        Moved = function()
            return state.moved
        end,
    }
end

local function createText(parent, text, size, position, dimensions, properties)
    local settings = {
        BackgroundTransparency = 1,
        Position = position,
        Size = dimensions,
        Font = Enum.Font.Gotham,
        Text = tostring(text or ""),
        TextColor3 = COLORS.Text,
        TextSize = size or 14,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextYAlignment = Enum.TextYAlignment.Center,
        TextTruncate = Enum.TextTruncate.AtEnd,
    }

    for key, value in pairs(properties or {}) do
        settings[key] = value
    end

    return make("TextLabel", settings, parent)
end

-- picks a parent that actually renders: gethui() > CoreGui (if writable) > PlayerGui
local function resolveGuiParent(playerGui)
    local okHidden, hidden = pcall(function()
        return gethui and gethui()
    end)
    if okHidden and typeof(hidden) == "Instance" then
        return hidden
    end

    local okCore, core = pcall(function()
        return game:GetService("CoreGui")
    end)
    if okCore and core then
        local probe = Instance.new("ScreenGui")
        local okParent = pcall(function()
            probe.Parent = core
        end)
        local writable = okParent and probe.Parent == core
        probe:Destroy()
        if writable then
            return core
        end
    end

    return playerGui
end

function HeliumHub:CreateWindow(configuration)
    configuration = configuration or {}

    assert(type(configuration) == "table", "CreateWindow expects a configuration table")

    local gameName = configuration.GameName
    if type(gameName) ~= "string" or gameName:gsub("%s", "") == "" then
        gameName = "Game"
    end
    gameName = gameName:gsub("[\r\n]", " ")

    local player = Players.LocalPlayer
    assert(player, "Helium Hub must be initialized from a client LocalScript")

    local playerGui = player:WaitForChild("PlayerGui")
    local connections = {}
    local destroyed = false
    local selectedTab
    local tabCount = 0
    local homeTab
    local creatingHomeTab = false

    local screenGui = make("ScreenGui", {
        Name = "HeliumHubGui",
        ResetOnSpawn = false,
        IgnoreGuiInset = true,
        DisplayOrder = 1000,
        ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
        Enabled = true,
    }, resolveGuiParent(playerGui))

    local window = make("Frame", {
        Name = "MainWindow",
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.fromScale(0.5, 0.5),
        Size = UDim2.fromOffset(560, 320),
        BackgroundColor3 = COLORS.Background,
        BorderSizePixel = 0,
        ClipsDescendants = true,
    }, screenGui)
    -- ClipsDescendants on the window clips the header and content to this rounded shape
    addCorner(window, 14)
    addStroke(window, COLORS.Border, 1, 0.18)

    -- one UIScale only (Roblox honours a single one per object).
    -- baseScale = viewport fit, motion = open/close animation multiplier.
    local scale = make("UIScale", { Scale = 1 }, window)
    local baseScale = 1
    local motion = make("NumberValue", { Value = 1 }, window)
    local function applyScale()
        scale.Scale = baseScale * motion.Value
    end
    motion.Changed:Connect(applyScale)

    local function updateScale()
        local camera = workspace.CurrentCamera
        if not camera then
            return
        end
        local viewport = camera.ViewportSize
        baseScale = math.clamp(math.min(viewport.X / 600, viewport.Y / 360), 0.42, 1)
        applyScale()
    end
    updateScale()

    local viewportConnection
    local function hookCamera()
        if viewportConnection then
            viewportConnection:Disconnect()
            viewportConnection = nil
        end
        local camera = workspace.CurrentCamera
        if camera then
            viewportConnection = camera:GetPropertyChangedSignal("ViewportSize"):Connect(updateScale)
            updateScale()
        end
    end
    hookCamera()
    table.insert(connections, workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(hookCamera))

    local header = make("Frame", {
        Name = "Header",
        Size = UDim2.new(1, 0, 0, 42),
        BackgroundColor3 = COLORS.Background,
        BorderSizePixel = 0,
        Active = true,
        ZIndex = 2,
    }, window)
    addCorner(header, 14)

    local title = createText(
        header,
        BRAND_NAME .. " - " .. gameName,
        16,
        UDim2.fromOffset(12, 0),
        UDim2.new(1, -112, 1, 0),
        { Font = Enum.Font.GothamBold, ZIndex = 3 }
    )

    local minimizeButton = make("TextButton", {
        Name = "MinimizeButton",
        AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.new(1, -40, 0.5, 0),
        Size = UDim2.fromOffset(28, 28),
        BackgroundTransparency = 1,
        AutoButtonColor = false,
        Font = Enum.Font.GothamBold,
        Text = "—",
        TextColor3 = COLORS.Text,
        TextSize = 16,
        ZIndex = 4,
    }, header)

    local closeButton = make("TextButton", {
        Name = "CloseButton",
        AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.new(1, -6, 0.5, 0),
        Size = UDim2.fromOffset(28, 28),
        BackgroundTransparency = 1,
        AutoButtonColor = false,
        Font = Enum.Font.GothamBold,
        Text = "X",
        TextColor3 = COLORS.Text,
        TextSize = 16,
        ZIndex = 4,
    }, header)

    local function addHeaderButtonHover(button, hoverColor, hoverTextColor)
        local buttonScale = make("UIScale", { Scale = 1 }, button)
        table.insert(connections, button.Activated:Connect(function()
            animate(buttonScale, 0.06, { Scale = 0.92 }, Enum.EasingStyle.Quad)
            task.delay(0.07, function()
                if buttonScale.Parent then
                    animate(buttonScale, 0.13, { Scale = 1 }, Enum.EasingStyle.Back)
                end
            end)
        end))
        table.insert(connections, button.MouseEnter:Connect(function()
            animate(button, 0.13, {
                BackgroundTransparency = 0,
                BackgroundColor3 = hoverColor or COLORS.SurfaceHover,
                TextColor3 = hoverTextColor or COLORS.Text,
            }, Enum.EasingStyle.Quad)
        end))
        table.insert(connections, button.MouseLeave:Connect(function()
            animate(button, 0.16, {
                BackgroundTransparency = 1,
                TextColor3 = COLORS.Text,
            }, Enum.EasingStyle.Quad)
        end))
    end

    addHeaderButtonHover(minimizeButton)
    addHeaderButtonHover(closeButton, Color3.fromRGB(48, 25, 25), Color3.fromRGB(255, 190, 190))

    local headerLine = make("Frame", {
        Name = "HeaderDivider",
        Position = UDim2.new(0, 0, 0, 41),
        Size = UDim2.new(1, 0, 0, 1),
        BackgroundColor3 = COLORS.Border,
        BackgroundTransparency = 0.12,
        BorderSizePixel = 0,
        ZIndex = 3,
    }, window)

    local sidebar = make("Frame", {
        Name = "Sidebar",
        Position = UDim2.fromOffset(0, 42),
        Size = UDim2.new(0, 124, 1, -42),
        BackgroundColor3 = COLORS.Background,
        BorderSizePixel = 0,
    }, window)
    addCorner(sidebar, 14)

    local sidebarLine = make("Frame", {
        Name = "SidebarDivider",
        Position = UDim2.new(0, 124, 0, 42),
        Size = UDim2.new(0, 1, 1, -42),
        BackgroundColor3 = COLORS.Border,
        BackgroundTransparency = 0.12,
        BorderSizePixel = 0,
        ZIndex = 3,
    }, window)

    local tabList = make("ScrollingFrame", {
        Name = "TabList",
        Position = UDim2.fromOffset(0, 8),
        Size = UDim2.new(1, 0, 1, -16),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        ScrollBarThickness = 2,
        ScrollBarImageColor3 = COLORS.MutedText,
        CanvasSize = UDim2.new(),
        AutomaticCanvasSize = Enum.AutomaticSize.Y,
    }, sidebar)
    make("UIPadding", {
        PaddingTop = UDim.new(0, 8),
        PaddingBottom = UDim.new(0, 8),
        PaddingLeft = UDim.new(0, 10),
        PaddingRight = UDim.new(0, 10),
    }, tabList)
    make("UIListLayout", {
        Padding = UDim.new(0, 5),
        SortOrder = Enum.SortOrder.LayoutOrder,
    }, tabList)

    local content = make("Frame", {
        Name = "Content",
        Position = UDim2.fromOffset(125, 42),
        Size = UDim2.new(1, -125, 1, -42),
        BackgroundColor3 = COLORS.Background,
        BorderSizePixel = 0,
        ClipsDescendants = true,
    }, window)
    addCorner(content, 14)

    local floatingIcon = make("ImageButton", {
        Name = "HeliumFloatingIcon",
        AnchorPoint = Vector2.new(0, 0.5),
        Position = UDim2.new(0, 18, 0.5, 0),
        Size = UDim2.fromOffset(56, 56),
        BackgroundColor3 = Color3.fromRGB(22, 22, 22),
        BackgroundTransparency = 0,
        BorderSizePixel = 0,
        Image = "",
        AutoButtonColor = false,
        Active = true,
        Visible = true,
        ClipsDescendants = true,
        ZIndex = 20,
    }, screenGui)
    addCorner(floatingIcon, 9)

    -- fallback glyph: stays visible if the image asset fails to load
    make("TextLabel", {
        Name = "FallbackGlyph",
        Size = UDim2.fromScale(1, 1),
        BackgroundTransparency = 1,
        Font = Enum.Font.GothamBold,
        Text = "H",
        TextColor3 = COLORS.Text,
        TextSize = 20,
        ZIndex = 20,
    }, floatingIcon)

    local floatingIconImage = make("ImageLabel", {
        Name = "FloatingIconImage",
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.fromScale(0.5, 0.5),
        Size = UDim2.new(1, -6, 1, -6),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        Image = FLOATING_ICON_IMAGE,
        ImageColor3 = Color3.fromRGB(255, 255, 255),
        ImageTransparency = 0,
        ScaleType = Enum.ScaleType.Fit,
        Visible = true,
        ZIndex = 21,
    }, floatingIcon)
    animate(floatingIconImage, 0.2, { ImageTransparency = 0 }, Enum.EasingStyle.Quad)
    addStroke(floatingIcon, COLORS.MutedBorder, 1, 0)

    local notificationContainer = make("Frame", {
        Name = "NotificationContainer",
        AnchorPoint = Vector2.new(1, 0),
        Position = UDim2.new(1, -14, 0, 14),
        Size = UDim2.fromOffset(278, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        ZIndex = 100,
    }, screenGui)
    make("UIListLayout", {
        FillDirection = Enum.FillDirection.Vertical,
        HorizontalAlignment = Enum.HorizontalAlignment.Right,
        SortOrder = Enum.SortOrder.LayoutOrder,
        Padding = UDim.new(0, 7),
    }, notificationContainer)

    createDraggable(window, header, connections)
    local floatingDrag = createDraggable(floatingIcon, floatingIcon, connections)

    -- Extra transparent drag zones let users move the window from its lower
    -- edge and either side, without changing the size or covering the controls.
    local leftDragZone = make("Frame", {
        Name = "LeftDragZone",
        Position = UDim2.new(0, 0, 0, 42),
        Size = UDim2.new(0, 7, 1, -42),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        Active = true,
        ZIndex = 8,
    }, window)

    local rightDragZone = make("Frame", {
        Name = "RightDragZone",
        AnchorPoint = Vector2.new(1, 0),
        Position = UDim2.new(1, 0, 0, 42),
        Size = UDim2.new(0, 7, 1, -42),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        Active = true,
        ZIndex = 8,
    }, window)

    createDraggable(window, leftDragZone, connections, false)
    createDraggable(window, rightDragZone, connections, false)

    -- This handle is a ScreenGui sibling of the window, not a child of it.
    -- It therefore remains visible below the shortened window while minimized.
    local bottomDragBar = make("Frame", {
        Name = "BottomFloatingDragBar",
        AnchorPoint = Vector2.new(0, 0),
        Position = UDim2.fromOffset(0, 0),
        Size = UDim2.fromOffset(100, 20),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        Active = true,
        Visible = true,
        ZIndex = 200,
    }, screenGui)
    local bottomDragBarVisual = make("Frame", {
        Name = "DragBarVisual",
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.fromScale(0.5, 0.5),
        Size = UDim2.fromOffset(82, 7),
        BackgroundColor3 = Color3.fromRGB(155, 155, 155),
        BackgroundTransparency = 0.32,
        BorderSizePixel = 0,
        ZIndex = 201,
    }, bottomDragBar)
    addCorner(bottomDragBarVisual, 6)
    addStroke(bottomDragBarVisual, Color3.fromRGB(205, 205, 205), 1, 0.72)

    -- Positions the handle from the window's own Position/Size values instead of
    -- AbsolutePosition/AbsoluteSize, which lag behind tweens and UIScale changes.
    local function updateBottomDragBar()
        if not bottomDragBar.Parent then
            return
        end

        local camera = workspace.CurrentCamera
        local viewport = camera and camera.ViewportSize or Vector2.new(1280, 720)

        local hitboxWidth = math.clamp(100 * baseScale, 82, 100)
        local hitboxHeight = math.clamp(20 * baseScale, 16, 20)
        local visualWidth = math.clamp(82 * baseScale, 64, 82)
        local visualHeight = math.clamp(7 * baseScale, 5, 7)
        local verticalGap = math.max(4, 5 * baseScale)

        local pos = window.Position
        local centerX = viewport.X * pos.X.Scale + pos.X.Offset
        local centerY = viewport.Y * pos.Y.Scale + pos.Y.Offset
        local scaleNow = baseScale * motion.Value
        local halfHeight = (window.Size.Y.Offset * scaleNow) / 2

        local barX = centerX - hitboxWidth / 2
        local barY = centerY + halfHeight + verticalGap

        -- no room below the window: place it above instead, never inside
        if barY + hitboxHeight > viewport.Y - 2 then
            barY = centerY - halfHeight - verticalGap - hitboxHeight
        end
        barX = math.clamp(barX, 2, math.max(2, viewport.X - hitboxWidth - 2))
        barY = math.clamp(barY, 2, math.max(2, viewport.Y - hitboxHeight - 2))

        bottomDragBar.Size = UDim2.fromOffset(hitboxWidth, hitboxHeight)
        bottomDragBarVisual.Size = UDim2.fromOffset(visualWidth, visualHeight)
        bottomDragBar.Position = UDim2.fromOffset(barX, barY)
        bottomDragBar.Visible = window.Visible
    end

    createDraggable(window, bottomDragBar, connections, true)
    table.insert(connections, window:GetPropertyChangedSignal("AbsolutePosition"):Connect(updateBottomDragBar))
    table.insert(connections, window:GetPropertyChangedSignal("AbsoluteSize"):Connect(updateBottomDragBar))
    table.insert(connections, window:GetPropertyChangedSignal("Visible"):Connect(updateBottomDragBar))
    table.insert(connections, window:GetPropertyChangedSignal("Position"):Connect(updateBottomDragBar))
    table.insert(connections, window:GetPropertyChangedSignal("Size"):Connect(updateBottomDragBar))

    -- AbsolutePosition/AbsoluteSize can settle one frame after a tween or
    -- UIScale change. Reposition the sibling handle after each rendered layout
    -- so it stays directly beneath the window instead of drifting into content.
    local RunService = game:GetService("RunService")
    table.insert(connections, RunService.RenderStepped:Connect(function()
        if not destroyed and window.Visible then
            updateBottomDragBar()
        end
    end))
    updateBottomDragBar()

    local windowObject = {}
    windowObject.Gui = screenGui

    function windowObject:CreateIcon(parent, icon, options)
        assert(typeof(parent) == "Instance", "CreateIcon expects a Roblox Instance parent")
        options = options or {}
        local size = options.Size or UDim2.fromOffset(18, 18)
        local position = options.Position or UDim2.fromOffset(0, 0)
        return createIcon(parent, icon, size, position, nil, options)
    end

    local notificationOrder = 0
    function windowObject:Notify(options, message, duration)
        if destroyed then
            return nil
        end

        if type(options) == "string" then
            if message ~= nil then
                options = { Title = options, Content = message, Duration = duration }
            else
                options = { Content = options }
            end
        elseif type(options) ~= "table" then
            options = {}
        end

        local titleText = tostring(options.Title or "Notification")
        local contentText = tostring(options.Content or options.Message or options.Text or "")
        local notificationType = string.lower(tostring(options.Type or "info"))
        local lifetime = tonumber(options.Duration)
        if lifetime == nil then
            lifetime = 4
        end

        local accents = {
            info = Color3.fromRGB(145, 185, 255),
            success = Color3.fromRGB(145, 220, 165),
            warning = Color3.fromRGB(245, 195, 115),
            error = Color3.fromRGB(245, 135, 135),
        }
        local accentColor = accents[notificationType] or accents.info

        notificationOrder += 1
        local card = make("Frame", {
            Name = "Notification_" .. notificationOrder,
            Size = UDim2.new(1, 0, 0, 0),
            BackgroundColor3 = COLORS.Surface,
            BorderSizePixel = 0,
            ClipsDescendants = true,
            LayoutOrder = notificationOrder,
            ZIndex = 101,
        }, notificationContainer)
        addCorner(card, 5)
        addStroke(card, COLORS.Border, 1, 0.12)

        make("Frame", {
            Name = "Accent",
            Size = UDim2.new(0, 3, 1, -14),
            Position = UDim2.fromOffset(0, 7),
            BackgroundColor3 = accentColor,
            BorderSizePixel = 0,
            ZIndex = 102,
        }, card)

        local notificationIcon = createIcon(card, options.Icon,
            UDim2.fromOffset(18, 18), UDim2.fromOffset(11, 16), nil, {
                Name = "NotificationIcon",
                Color = accentColor,
                TextSize = 14,
                ZIndex = 103,
            })
        local titleLabel = createText(card, titleText, 12,
            UDim2.fromOffset(34, 6), UDim2.new(1, -70, 0, 20), {
                Font = Enum.Font.GothamSemibold,
                TextColor3 = COLORS.Text,
                TextTransparency = 1,
                ZIndex = 103,
            })
        local contentLabel = createText(card, contentText, 11,
            UDim2.fromOffset(12, 29), UDim2.new(1, -24, 0, 32), {
                TextColor3 = COLORS.MutedText,
                TextWrapped = true,
                TextTruncate = Enum.TextTruncate.AtEnd,
                TextYAlignment = Enum.TextYAlignment.Top,
                TextTransparency = 1,
                ZIndex = 103,
            })
        local close = make("TextButton", {
            Name = "Dismiss",
            AnchorPoint = Vector2.new(1, 0),
            Position = UDim2.new(1, -6, 0, 5),
            Size = UDim2.fromOffset(22, 22),
            BackgroundTransparency = 1,
            AutoButtonColor = false,
            Font = Enum.Font.Gotham,
            Text = "x",
            TextColor3 = COLORS.MutedText,
            TextSize = 13,
            ZIndex = 104,
        }, card)

        local notificationScale = make("UIScale", { Scale = 0.96 }, card)
        animate(card, 0.22, { Size = UDim2.new(1, 0, 0, 70) }, Enum.EasingStyle.Back)
        animate(notificationScale, 0.22, { Scale = 1 }, Enum.EasingStyle.Back)
        animate(titleLabel, 0.18, { TextTransparency = 0 }, Enum.EasingStyle.Quad)
        animate(contentLabel, 0.2, { TextTransparency = 0 }, Enum.EasingStyle.Quad)

        local notification = { Instance = card }
        local closeConnection
        local closing = false
        function notification:Close()
            if closing or not card.Parent then
                return
            end
            closing = true
            if closeConnection then
                closeConnection:Disconnect()
                closeConnection = nil
            end
            animate(card, 0.17, {
                Size = UDim2.new(1, 0, 0, 0),
                BackgroundTransparency = 1,
            }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
            animate(notificationScale, 0.17, { Scale = 0.96 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
            animate(titleLabel, 0.14, { TextTransparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
            animate(contentLabel, 0.14, { TextTransparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
            local activeIcon = notificationIcon:Get()
            if activeIcon and activeIcon.Parent then
                local fadeProperty = activeIcon:IsA("ImageLabel") and "ImageTransparency" or "TextTransparency"
                animate(activeIcon, 0.14, { [fadeProperty] = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
            end
            task.delay(0.2, function()
                if card.Parent then
                    card:Destroy()
                end
            end)
        end
        function notification:SetTitle(value)
            titleLabel.Text = tostring(value or "")
        end
        function notification:SetContent(value)
            contentLabel.Text = tostring(value or "")
        end
        function notification:SetIcon(value)
            notificationIcon:Set(value)
        end

        closeConnection = close.Activated:Connect(function()
            notification:Close()
        end)

        if lifetime > 0 then
            task.delay(lifetime, function()
                if not destroyed then
                    notification:Close()
                end
            end)
        end

        return notification
    end
    windowObject.Notification = windowObject.Notify

    local function destroyWindow()
        if destroyed then
            return
        end
        destroyed = true
        for _, connection in ipairs(connections) do
            connection:Disconnect()
        end
        table.clear(connections)
        screenGui:Destroy()
    end

    local expandedSize = UDim2.fromOffset(560, 320)
    local minimizedSize = UDim2.fromOffset(560, 42)
    local isMinimized = false
    local isAnimating = false

    local function playWindowTween(targetSize, duration, direction)
        local tween = animate(window, duration, { Size = targetSize }, Enum.EasingStyle.Quart, direction)
        if tween then
            tween.Completed:Wait()
        end
    end

    local function setMinimized(minimized)
        if destroyed or isAnimating or isMinimized == minimized then
            return
        end

        isAnimating = true
        isMinimized = minimized
        minimizeButton.Text = minimized and "+" or "—"
        playWindowTween(minimized and minimizedSize or expandedSize, 0.22)
        updateBottomDragBar()
        isAnimating = false
    end

    local function hideWindow()
        if destroyed or not window.Visible or isAnimating then
            return
        end

        isAnimating = true
        isMinimized = false
        minimizeButton.Text = "—"
        local currentHeight = window.AbsoluteSize.Y / math.max(baseScale * motion.Value, 0.01)
        local closeSize = UDim2.fromOffset(560, math.max(32, currentHeight - 10))
        animate(motion, 0.15, { Value = 0.96 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
        playWindowTween(closeSize, 0.15, Enum.EasingDirection.In)
        window.Visible = false
        bottomDragBar.Visible = false
        window.Size = expandedSize
        motion.Value = 1
        isAnimating = false
    end

    local function showWindow()
        if destroyed or window.Visible or isAnimating then
            return
        end

        isAnimating = true
        isMinimized = false
        minimizeButton.Text = "—"
        window.Size = UDim2.fromOffset(532, 302)
        motion.Value = 0.955
        window.Visible = true
        bottomDragBar.Visible = true
        updateBottomDragBar()
        animate(motion, 0.24, { Value = 1 }, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
        playWindowTween(expandedSize, 0.22)
        updateBottomDragBar()
        isAnimating = false
    end

    local function setWindowVisible(visible)
        if visible then
            showWindow()
        else
            hideWindow()
        end
    end

    table.insert(connections, minimizeButton.Activated:Connect(function()
        setMinimized(not isMinimized)
    end))

    -- X hides the window but deliberately keeps the floating icon alive.
    table.insert(connections, closeButton.Activated:Connect(hideWindow))

    table.insert(connections, floatingIcon.Activated:Connect(function()
        if floatingDrag.Moved() then
            return
        end
        if not window.Visible then
            showWindow()
        elseif isMinimized then
            setMinimized(false)
        else
            hideWindow()
        end
    end))

    local floatingScale = make("UIScale", { Scale = 1 }, floatingIcon)
    table.insert(connections, floatingIcon.MouseEnter:Connect(function()
        animate(floatingScale, 0.14, { Scale = 1.055 }, Enum.EasingStyle.Quad)
        animate(floatingIcon, 0.14, { BackgroundColor3 = COLORS.SurfaceHover }, Enum.EasingStyle.Quad)
    end))
    table.insert(connections, floatingIcon.MouseLeave:Connect(function()
        animate(floatingScale, 0.17, { Scale = 1 }, Enum.EasingStyle.Quad)
        animate(floatingIcon, 0.17, { BackgroundColor3 = COLORS.Background }, Enum.EasingStyle.Quad)
    end))

    local function styleTabButton(button, active)
        animate(button, 0.16, {
            BackgroundColor3 = active and COLORS.SurfaceHover or COLORS.Background,
            TextColor3 = active and COLORS.Text or COLORS.MutedText,
        }, Enum.EasingStyle.Quad)
        local icon = button:FindFirstChild("TabIcon")
        if icon then
            if icon:IsA("ImageLabel") then
                icon.ImageColor3 = active and COLORS.Text or COLORS.MutedText
            elseif icon:IsA("TextLabel") then
                icon.TextColor3 = active and COLORS.Text or COLORS.MutedText
            end
        end
    end

    local function selectTab(tab)
        if destroyed then
            return
        end
        selectedTab = tab
        for _, entry in ipairs(tabList:GetChildren()) do
            if entry:IsA("TextButton") then
                styleTabButton(entry, entry == tab.Button)
            end
        end
        for _, page in ipairs(content:GetChildren()) do
            if page:IsA("ScrollingFrame") then
                page.Visible = page == tab.Page
                if page == tab.Page then
                    page.Position = UDim2.fromOffset(7, 0)
                    animate(page, 0.2, { Position = UDim2.fromOffset(0, 0) }, Enum.EasingStyle.Quart)
                end
            end
        end
    end

    function windowObject:CreateTab(tabName, tabIcon)
        if type(tabName) == "table" then
            tabIcon = tabName.Icon or tabIcon
            tabName = tabName.Name or tabName.Title
        end
        assert(type(tabName) == "string" and tabName:gsub("%s", "") ~= "", "Tab name must be a non-empty string")
        assert(not destroyed, "This Helium Hub window has been destroyed")

        if string.lower(tabName) == "home" and homeTab and not creatingHomeTab then
            warn("[Helium Hub] Home is built in and cannot be recreated.")
            return nil
        end

        tabCount += 1
        local tabButton = make("TextButton", {
            Name = "TabButton_" .. tabCount,
            Size = UDim2.new(1, 0, 0, 34),
            BackgroundColor3 = COLORS.Background,
            BorderSizePixel = 0,
            AutoButtonColor = false,
            Font = Enum.Font.GothamSemibold,
            Text = tabName,
            TextSize = 12,
            TextColor3 = COLORS.MutedText,
            TextXAlignment = Enum.TextXAlignment.Left,
            LayoutOrder = tabCount,
        }, tabList)
        local tabIconController = createIcon(tabButton, tabIcon,
            UDim2.fromOffset(16, 16), UDim2.new(0, 8, 0.5, 0), nil, {
                Name = "TabIcon",
                Color = COLORS.MutedText,
                TextSize = 13,
                ZIndex = 3,
            })
        local hasTabIcon = resolveIcon(tabIcon) ~= nil
        make("UIPadding", {
            PaddingLeft = UDim.new(0, hasTabIcon and 29 or 10),
            PaddingRight = UDim.new(0, 5),
        }, tabButton)
        addCorner(tabButton, 3)

        local tabPage = make("ScrollingFrame", {
            Name = "Page_" .. tabCount,
            Size = UDim2.fromScale(1, 1),
            BackgroundTransparency = 1,
            BorderSizePixel = 0,
            ScrollBarThickness = 3,
            ScrollBarImageColor3 = COLORS.MutedText,
            CanvasSize = UDim2.new(),
            AutomaticCanvasSize = Enum.AutomaticSize.Y,
            Visible = false,
            ElasticBehavior = Enum.ElasticBehavior.Never,
            ScrollingDirection = Enum.ScrollingDirection.Y,
        }, content)

        make("UIPadding", {
            PaddingTop = UDim.new(0, 12),
            PaddingBottom = UDim.new(0, 14),
            PaddingLeft = UDim.new(0, 13),
            PaddingRight = UDim.new(0, 13),
        }, tabPage)

        local pageLayout = make("UIListLayout", {
            Padding = UDim.new(0, 7),
            SortOrder = Enum.SortOrder.LayoutOrder,
        }, tabPage)

        local tab = {
            Name = tabName,
            Button = tabButton,
            Page = tabPage,
            Icon = tabIconController,
        }
        if string.lower(tabName) == "home" then
            homeTab = tab
        end
        function tab:SetIcon(icon)
            tabIconController:Set(icon)
            local padding = tabButton:FindFirstChildOfClass("UIPadding")
            if padding then
                padding.PaddingLeft = UDim.new(0, resolveIcon(icon) and 29 or 10)
            end
        end

        table.insert(connections, tabButton.MouseEnter:Connect(function()
            if selectedTab ~= tab then
                animate(tabButton, 0.12, { BackgroundColor3 = Color3.fromRGB(17, 17, 17) }, Enum.EasingStyle.Quad)
            end
        end))
        table.insert(connections, tabButton.MouseLeave:Connect(function()
            if selectedTab ~= tab then
                animate(tabButton, 0.16, { BackgroundColor3 = COLORS.Background }, Enum.EasingStyle.Quad)
            end
        end))
        local tabButtonScale = make("UIScale", { Scale = 1 }, tabButton)
        table.insert(connections, tabButton.Activated:Connect(function()
            animate(tabButtonScale, 0.06, { Scale = 0.975 }, Enum.EasingStyle.Quad)
            task.delay(0.07, function()
                if tabButtonScale.Parent then
                    animate(tabButtonScale, 0.13, { Scale = 1 }, Enum.EasingStyle.Back)
                end
            end)
            selectTab(tab)
        end))

        local function makeRow(parent, height, name)
            local row = make("Frame", {
                Name = name or "Control",
                Size = UDim2.new(1, -5, 0, height),
                BackgroundColor3 = COLORS.Surface,
                BorderSizePixel = 0,
                Active = true,
            }, parent)
            addCorner(row, 4)
            addStroke(row, COLORS.MutedBorder, 1, 0.25)
            table.insert(connections, row.MouseEnter:Connect(function()
                animate(row, 0.14, { BackgroundColor3 = Color3.fromRGB(19, 19, 19) }, Enum.EasingStyle.Quad)
            end))
            table.insert(connections, row.MouseLeave:Connect(function()
                animate(row, 0.18, { BackgroundColor3 = COLORS.Surface }, Enum.EasingStyle.Quad)
            end))
            return row
        end

        local function createLabel(parent, labelText)
            local options = type(labelText) == "table" and labelText or { Text = labelText }
            local textValue = options.Text or options.Name or ""
            local row = makeRow(parent, 34, "Label")
            local icon = createIcon(row, options.Icon, UDim2.fromOffset(16, 16), UDim2.new(0, 9, 0.5, 0), nil, {
                Name = "LabelIcon", Color = options.IconColor or COLORS.MutedText, TextSize = 13,
            })
            local label = createText(row, textValue, 12, UDim2.fromOffset(resolveIcon(options.Icon) and 31 or 10, 0), UDim2.new(1, resolveIcon(options.Icon) and -41 or -24, 1, 0), {
                TextColor3 = COLORS.MutedText,
            })

            return {
                SetText = function(_, newText)
                    label.Text = tostring(newText)
                end,
                SetIcon = function(_, newIcon)
                    icon:Set(newIcon)
                    label.Position = UDim2.fromOffset(resolveIcon(newIcon) and 31 or 10, 0)
                    label.Size = UDim2.new(1, resolveIcon(newIcon) and -41 or -24, 1, 0)
                end,
                SetVisible = function(_, visible)
                    row.Visible = visible == true
                end,
                Instance = row,
            }
        end

        local function createParagraph(parent, options)
            options = options or {}
            local titleText = tostring(options.Title or "")
            local contentText = tostring(options.Content or "")

            local row = make("Frame", {
                Name = "Paragraph",
                Size = UDim2.new(1, -5, 0, 0),
                AutomaticSize = Enum.AutomaticSize.Y,
                BackgroundColor3 = COLORS.Surface,
                BorderSizePixel = 0,
            }, parent)
            addCorner(row, 4)
            addStroke(row, COLORS.MutedBorder, 1, 0.25)
            row.Active = true
            table.insert(connections, row.MouseEnter:Connect(function()
                animate(row, 0.14, { BackgroundColor3 = Color3.fromRGB(18, 18, 18) }, Enum.EasingStyle.Quad)
            end))
            table.insert(connections, row.MouseLeave:Connect(function()
                animate(row, 0.17, { BackgroundColor3 = COLORS.Surface }, Enum.EasingStyle.Quad)
            end))
            make("UIPadding", {
                PaddingTop = UDim.new(0, 8),
                PaddingBottom = UDim.new(0, 8),
                PaddingLeft = UDim.new(0, 10),
                PaddingRight = UDim.new(0, 10),
            }, row)
            local layout = make("UIListLayout", {
                FillDirection = Enum.FillDirection.Vertical,
                SortOrder = Enum.SortOrder.LayoutOrder,
                Padding = UDim.new(0, 3),
            }, row)

            local titleLabel = createText(row, titleText, 13, UDim2.new(), UDim2.new(1, 0, 0, 18), {
                Name = "ParagraphTitle",
                Font = Enum.Font.GothamSemibold,
                TextColor3 = COLORS.Text,
                Visible = titleText ~= "",
                LayoutOrder = 1,
            })
            local titlePadding = make("UIPadding", {
                PaddingLeft = UDim.new(0, resolveIcon(options.Icon) and 22 or 0),
            }, titleLabel)
            local titleIcon = createIcon(titleLabel, options.Icon, UDim2.fromOffset(16, 16), UDim2.new(0, 0, 0.5, 0), nil, {
                Name = "ParagraphIcon", Color = options.IconColor or COLORS.Text, TextSize = 13,
            })
            local contentLabel = createText(row, contentText, 12, UDim2.new(), UDim2.new(1, 0, 0, 0), {
                Name = "ParagraphContent",
                Font = Enum.Font.Gotham,
                TextColor3 = COLORS.MutedText,
                TextWrapped = true,
                TextTruncate = Enum.TextTruncate.None,
                TextYAlignment = Enum.TextYAlignment.Top,
                TextXAlignment = Enum.TextXAlignment.Left,
                AutomaticSize = Enum.AutomaticSize.Y,
                LayoutOrder = 2,
            })

            return {
                SetTitle = function(_, newTitle)
                    titleText = tostring(newTitle or "")
                    titleLabel.Text = titleText
                    titleLabel.Visible = titleText ~= ""
                end,
                SetContent = function(_, newContent)
                    contentText = tostring(newContent or "")
                    contentLabel.Text = contentText
                end,
                SetIcon = function(_, newIcon)
                    titleIcon:Set(newIcon)
                    titlePadding.PaddingLeft = UDim.new(0, resolveIcon(newIcon) and 22 or 0)
                end,
                SetText = function(_, newContent)
                    contentText = tostring(newContent or "")
                    contentLabel.Text = contentText
                end,
                SetVisible = function(_, visible)
                    row.Visible = visible == true
                end,
                GetContent = function()
                    return contentText
                end,
                Instance = row,
            }
        end

        local function createTextbox(parent, options)
            options = options or {}
            local value = tostring(options.Default or options.DefaultValue or "")
            local row = makeRow(parent, 50, "Textbox")
            local textboxIcon = createIcon(row, options.Icon, UDim2.fromOffset(15, 15), UDim2.new(0, 9, 0.5, 0), nil, {
                Name = "TextboxIcon", Color = options.IconColor or COLORS.Text, TextSize = 12,
            })
            local labelOffset = resolveIcon(options.Icon) and 29 or 10
            local textboxLabel = createText(row, options.Name or "Textbox", 12, UDim2.fromOffset(labelOffset, 0), UDim2.new(0, 112 - (labelOffset - 10), 1, 0), {
                TextColor3 = COLORS.Text,
            })

            local input = make("TextBox", {
                Name = "TextInput",
                AnchorPoint = Vector2.new(1, 0.5),
                Position = UDim2.new(1, -8, 0.5, 0),
                Size = UDim2.new(1, -132, 0, 30),
                BackgroundColor3 = COLORS.SurfaceHover,
                BorderSizePixel = 0,
                ClearTextOnFocus = options.ClearOnFocus == true,
                Font = Enum.Font.Gotham,
                Text = value,
                PlaceholderText = tostring(options.Placeholder or "Enter text..."),
                PlaceholderColor3 = COLORS.MutedText,
                TextColor3 = COLORS.Text,
                TextSize = 11,
                TextXAlignment = Enum.TextXAlignment.Left,
                TextYAlignment = Enum.TextYAlignment.Center,
            }, row)
            addCorner(input, 3)
            addStroke(input, COLORS.MutedBorder, 1, 0.35)
            make("UIPadding", {
                PaddingLeft = UDim.new(0, 8),
                PaddingRight = UDim.new(0, 6),
            }, input)

            table.insert(connections, input.Focused:Connect(function()
                animate(input, 0.13, {
                    BackgroundColor3 = Color3.fromRGB(32, 32, 32),
                }, Enum.EasingStyle.Quad)
            end))
            table.insert(connections, input.FocusLost:Connect(function(enterPressed)
                value = input.Text
                animate(input, 0.15, {
                    BackgroundColor3 = COLORS.SurfaceHover,
                }, Enum.EasingStyle.Quad)
                safeCallback(options.Callback, value, enterPressed)
            end))
            if type(options.LiveCallback) == "function" then
                table.insert(connections, input:GetPropertyChangedSignal("Text"):Connect(function()
                    value = input.Text
                    safeCallback(options.LiveCallback, value)
                end))
            end

            return {
                Set = function(_, newValue, callCallback)
                    value = tostring(newValue or "")
                    input.Text = value
                    if callCallback then
                        safeCallback(options.Callback, value, false)
                    end
                end,
                Get = function()
                    return input.Text
                end,
                Clear = function()
                    value = ""
                    input.Text = ""
                end,
                SetPlaceholder = function(_, placeholder)
                    input.PlaceholderText = tostring(placeholder or "")
                end,
                SetIcon = function(_, newIcon)
                    textboxIcon:Set(newIcon)
                    local offset = resolveIcon(newIcon) and 29 or 10
                    textboxLabel.Position = UDim2.fromOffset(offset, 0)
                    textboxLabel.Size = UDim2.new(0, 112 - (offset - 10), 1, 0)
                end,
                SetVisible = function(_, visible)
                    row.Visible = visible == true
                end,
                Instance = row,
                TextBox = input,
            }
        end

        local function createButton(parent, options)
            options = options or {}
            local row = makeRow(parent, 38, "Button")
            local button = make("TextButton", {
                Name = "ButtonAction",
                Size = UDim2.fromScale(1, 1),
                BackgroundTransparency = 1,
                AutoButtonColor = false,
                Text = "",
                ZIndex = 2,
            }, row)
            local buttonIcon = createIcon(button, options.Icon, UDim2.fromOffset(16, 16), UDim2.new(0, 10, 0.5, 0), nil, {
                Name = "ButtonIcon", Color = options.IconColor or COLORS.Text, TextSize = 13,
                ZIndex = 3,
            })
            local buttonLabel = createText(button, options.Name or "Button", 12,
                UDim2.new(0, resolveIcon(options.Icon) and 34 or 10, 0, 0),
                UDim2.new(1, resolveIcon(options.Icon) and -44 or -20, 1, 0), {
                    Font = Enum.Font.GothamSemibold,
                    TextColor3 = COLORS.Text,
                    ZIndex = 3,
                })

            local buttonScale = make("UIScale", { Scale = 1 }, button)
            table.insert(connections, button.Activated:Connect(function()
                animate(buttonScale, 0.07, { Scale = 0.975 }, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
                task.delay(0.075, function()
                    if buttonScale.Parent then
                        animate(buttonScale, 0.13, { Scale = 1 }, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
                    end
                end)
                safeCallback(options.Callback)
            end))
            return {
                SetText = function(_, newText)
                    buttonLabel.Text = tostring(newText)
                end,
                SetIcon = function(_, newIcon)
                    buttonIcon:Set(newIcon)
                    buttonLabel.Position = UDim2.new(0, resolveIcon(newIcon) and 34 or 10, 0, 0)
                    buttonLabel.Size = UDim2.new(1, resolveIcon(newIcon) and -44 or -20, 1, 0)
                end,
                SetVisible = function(_, visible)
                    row.Visible = visible == true
                end,
                Instance = row,
                Button = button,
            }
        end

        local function createToggle(parent, options)
            options = options or {}
            local value = options.Default == true
            local row = makeRow(parent, 42, "Toggle")
            local toggleIcon = createIcon(row, options.Icon, UDim2.fromOffset(15, 15), UDim2.new(0, 9, 0.5, 0), nil, {
                Name = "ToggleIcon", Color = options.IconColor or COLORS.Text, TextSize = 12,
            })
            local toggleLabelOffset = resolveIcon(options.Icon) and 29 or 10
            local toggleLabel = createText(row, options.Name or "Toggle", 12, UDim2.fromOffset(toggleLabelOffset, 0), UDim2.new(1, -72 - (toggleLabelOffset - 10), 1, 0))

            local toggleButton = make("TextButton", {
                Name = "ToggleSwitch",
                AnchorPoint = Vector2.new(1, 0.5),
                Position = UDim2.new(1, -10, 0.5, 0),
                Size = UDim2.fromOffset(40, 22),
                BackgroundColor3 = value and COLORS.Text or Color3.fromRGB(45, 45, 45),
                BorderSizePixel = 0,
                Text = "",
                AutoButtonColor = false,
            }, row)
            addCorner(toggleButton, 10)

            local knob = make("Frame", {
                AnchorPoint = Vector2.new(0, 0.5),
                Position = value and UDim2.new(1, -19, 0.5, 0) or UDim2.new(0, 3, 0.5, 0),
                Size = UDim2.fromOffset(16, 16),
                BackgroundColor3 = value and COLORS.Background or COLORS.Text,
                BorderSizePixel = 0,
            }, toggleButton)
            addCorner(knob, 10)

            local function setValue(newValue, callCallback)
                value = newValue == true
                animate(toggleButton, 0.19, {
                    BackgroundColor3 = value and COLORS.Text or Color3.fromRGB(45, 45, 45),
                }, Enum.EasingStyle.Quart)
                animate(knob, 0.22, {
                    Position = value and UDim2.new(1, -19, 0.5, 0) or UDim2.new(0, 3, 0.5, 0),
                    BackgroundColor3 = value and COLORS.Background or COLORS.Text,
                }, Enum.EasingStyle.Quart)
                if callCallback then
                    safeCallback(options.Callback, value)
                end
            end

            local toggleScale = make("UIScale", { Scale = 1 }, toggleButton)
            table.insert(connections, toggleButton.Activated:Connect(function()
                animate(toggleScale, 0.07, { Scale = 0.94 }, Enum.EasingStyle.Quad)
                task.delay(0.07, function()
                    if toggleScale.Parent then
                        animate(toggleScale, 0.16, { Scale = 1 }, Enum.EasingStyle.Back)
                    end
                end)
                setValue(not value, true)
            end))

            return {
                Set = function(_, newValue)
                    setValue(newValue, true)
                end,
                Get = function()
                    return value
                end,
                SetIcon = function(_, newIcon)
                    toggleIcon:Set(newIcon)
                    local offset = resolveIcon(newIcon) and 29 or 10
                    toggleLabel.Position = UDim2.fromOffset(offset, 0)
                    toggleLabel.Size = UDim2.new(1, -72 - (offset - 10), 1, 0)
                end,
                SetVisible = function(_, visible)
                    row.Visible = visible == true
                end,
                Instance = row,
            }
        end

        local function createDropdown(parent, options)
            options = options or {}
            local dropdownName = tostring(options.Name or "Dropdown")
            local multi = options.Multi == true
            local values = {}
            local selectedValue = nil
            local selectedSet = {}
            local isOpen = false
            local optionButtons = {}
            local optionConnections = {}

            local function readOption(option)
                if type(option) == "table" then
                    local value = option.Value
                    if value == nil then
                        value = option.Name or option.Label or option.Text
                    end
                    local label = option.Name or option.Label or option.Text or value
                    return tostring(label or ""), value, option.Icon
                end
                return tostring(option), option, nil
            end

            local function containsValue(target)
                for _, entry in ipairs(values) do
                    if entry.Value == target then
                        return true
                    end
                end
                return false
            end

            local function labelFor(target)
                for _, entry in ipairs(values) do
                    if entry.Value == target then
                        return entry.Label
                    end
                end
                return tostring(target)
            end

            local function selectedList()
                local out = {}
                for _, entry in ipairs(values) do
                    if selectedSet[entry.Value] then
                        table.insert(out, entry.Value)
                    end
                end
                return out
            end

            local function applyDefault(default)
                if multi then
                    selectedSet = {}
                    if type(default) == "table" then
                        for _, v in ipairs(default) do
                            selectedSet[v] = true
                        end
                    elseif default ~= nil then
                        selectedSet[default] = true
                    end
                else
                    selectedValue = default
                end
            end

            for _, option in ipairs(options.Options or {}) do
                local label, value, icon = readOption(option)
                table.insert(values, { Label = label, Value = value, Icon = icon })
            end
            applyDefault(options.Default)
            if not multi and selectedValue == nil and values[1] then
                selectedValue = values[1].Value
            end

            local row = make("Frame", {
                Name = "Dropdown",
                Size = UDim2.new(1, -5, 0, 0),
                AutomaticSize = Enum.AutomaticSize.Y,
                BackgroundColor3 = COLORS.Surface,
                BorderSizePixel = 0,
            }, parent)
            addCorner(row, 3)
            addStroke(row, COLORS.MutedBorder, 1, 0.25)
            make("UIPadding", {
                PaddingTop = UDim.new(0, 5),
                PaddingBottom = UDim.new(0, 5),
                PaddingLeft = UDim.new(0, 6),
                PaddingRight = UDim.new(0, 6),
            }, row)
            make("UIListLayout", {
                FillDirection = Enum.FillDirection.Vertical,
                SortOrder = Enum.SortOrder.LayoutOrder,
                Padding = UDim.new(0, 4),
            }, row)

            local header = make("TextButton", {
                Name = "DropdownButton",
                Size = UDim2.new(1, 0, 0, 30),
                BackgroundColor3 = COLORS.SurfaceHover,
                BorderSizePixel = 0,
                AutoButtonColor = false,
                Text = "",
                LayoutOrder = 1,
            }, row)
            addCorner(header, 3)

            local dropdownIcon = createIcon(header, options.Icon, UDim2.fromOffset(15, 15), UDim2.new(0, 8, 0.5, 0), nil, {
                Name = "DropdownIcon", Color = options.IconColor or COLORS.Text, TextSize = 12,
                ZIndex = 3,
            })
            local dropdownLabelOffset = resolveIcon(options.Icon) and 28 or 8
            local dropdownTitleLabel = createText(header, dropdownName, 12, UDim2.fromOffset(dropdownLabelOffset, 0), UDim2.new(0.48, -dropdownLabelOffset, 1, 0), {
                Font = Enum.Font.GothamSemibold,
                TextColor3 = COLORS.Text,
                ZIndex = 2,
            })
            local valueLabel = createText(header, "", 11, UDim2.new(0.48, 0, 0, 0), UDim2.new(0.42, -8, 1, 0), {
                TextColor3 = COLORS.MutedText,
                TextXAlignment = Enum.TextXAlignment.Right,
                ZIndex = 2,
            })
            local arrowLabel = createText(header, "v", 12, UDim2.new(1, -22, 0, 0), UDim2.fromOffset(16, 30), {
                Font = Enum.Font.GothamBold,
                TextColor3 = COLORS.MutedText,
                TextXAlignment = Enum.TextXAlignment.Center,
                ZIndex = 2,
            })

            local optionList = make("ScrollingFrame", {
                Name = "DropdownOptions",
                Size = UDim2.new(1, 0, 0, 0),
                BackgroundColor3 = COLORS.Background,
                BorderSizePixel = 0,
                ScrollBarThickness = 2,
                ScrollBarImageColor3 = COLORS.MutedText,
                CanvasSize = UDim2.new(),
                AutomaticCanvasSize = Enum.AutomaticSize.Y,
                ElasticBehavior = Enum.ElasticBehavior.Never,
                ScrollingDirection = Enum.ScrollingDirection.Y,
                Visible = false,
                LayoutOrder = 2,
            }, row)
            addCorner(optionList, 3)
            addStroke(optionList, COLORS.MutedBorder, 1, 0.35)
            make("UIListLayout", {
                FillDirection = Enum.FillDirection.Vertical,
                SortOrder = Enum.SortOrder.LayoutOrder,
                Padding = UDim.new(0, 2),
            }, optionList)
            make("UIPadding", {
                PaddingTop = UDim.new(0, 3),
                PaddingBottom = UDim.new(0, 3),
                PaddingLeft = UDim.new(0, 3),
                PaddingRight = UDim.new(0, 3),
            }, optionList)

            local function refreshValueLabel()
                if multi then
                    local list = selectedList()
                    if #list == 0 then
                        valueLabel.Text = "None"
                    elseif #list <= 2 then
                        local names = {}
                        for _, v in ipairs(list) do
                            table.insert(names, labelFor(v))
                        end
                        valueLabel.Text = table.concat(names, ", ")
                    else
                        valueLabel.Text = tostring(#list) .. " selected"
                    end
                    return
                end
                valueLabel.Text = selectedValue ~= nil and labelFor(selectedValue) or "Select..."
            end

            local function setOpen(open)
                local shouldOpen = open == true and #values > 0
                local visibleCount = math.min(#values, 5)
                local targetHeight = visibleCount * 28 + 6
                if isOpen == shouldOpen then
                    if isOpen then
                        animate(optionList, 0.16, {
                            Size = UDim2.new(1, 0, 0, targetHeight),
                        }, Enum.EasingStyle.Quad)
                    end
                    return
                end
                isOpen = shouldOpen
                if isOpen then
                    optionList.Visible = true
                    optionList.Size = UDim2.new(1, 0, 0, 0)
                    animate(optionList, 0.22, {
                        Size = UDim2.new(1, 0, 0, targetHeight),
                    }, Enum.EasingStyle.Quart, Enum.EasingDirection.Out)
                else
                    animate(optionList, 0.17, {
                        Size = UDim2.new(1, 0, 0, 0),
                    }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
                    task.delay(0.18, function()
                        if optionList.Parent and not isOpen then
                            optionList.Visible = false
                        end
                    end)
                end
                animate(arrowLabel, 0.2, {
                    Rotation = isOpen and 180 or 0,
                    TextColor3 = isOpen and COLORS.Text or COLORS.MutedText,
                }, Enum.EasingStyle.Quart)
            end

            local function setValue(newValue, callCallback)
                selectedValue = newValue
                refreshValueLabel()
                if callCallback then
                    safeCallback(options.Callback, selectedValue)
                end
            end

            local function toggleMulti(target)
                if selectedSet[target] then
                    selectedSet[target] = nil
                else
                    selectedSet[target] = true
                end
                refreshValueLabel()
                safeCallback(options.Callback, selectedList())
            end

            local renderOptions
            renderOptions = function()
                for _, connection in ipairs(optionConnections) do
                    connection:Disconnect()
                end
                table.clear(optionConnections)

                for _, button in ipairs(optionButtons) do
                    if button.Parent then
                        button:Destroy()
                    end
                end
                table.clear(optionButtons)

                for index, entry in ipairs(values) do
                    local selected
                    if multi then
                        selected = selectedSet[entry.Value] == true
                    else
                        selected = entry.Value == selectedValue
                    end
                    local optionButton = make("TextButton", {
                        Name = "Option_" .. index,
                        Size = UDim2.new(1, -2, 0, 26),
                        BackgroundColor3 = selected and COLORS.SurfaceHover or COLORS.Surface,
                        BorderSizePixel = 0,
                        AutoButtonColor = false,
                        Text = "",
                        LayoutOrder = index,
                    }, optionList)
                    addCorner(optionButton, 3)

                    if multi then
                        -- checkbox square on the left
                        local box = make("Frame", {
                            Name = "Checkbox",
                            AnchorPoint = Vector2.new(0, 0.5),
                            Position = UDim2.new(0, 6, 0.5, 0),
                            Size = UDim2.fromOffset(12, 12),
                            BackgroundColor3 = selected and COLORS.Text or COLORS.Background,
                            BorderSizePixel = 0,
                            ZIndex = 2,
                        }, optionButton)
                        addCorner(box, 2)
                        addStroke(box, COLORS.MutedBorder, 1, 0.1)
                    end

                    local iconOffset = multi and 24 or 7
                    createIcon(optionButton, entry.Icon, UDim2.fromOffset(14, 14), UDim2.new(0, iconOffset, 0.5, 0), nil, {
                        Name = "OptionIcon", Color = selected and COLORS.Text or COLORS.MutedText,
                        TextSize = 11, ZIndex = 3,
                    })
                    local textOffset = iconOffset + (resolveIcon(entry.Icon) and 20 or 0)
                    createText(optionButton, entry.Label, 11,
                        UDim2.new(0, textOffset, 0, 0),
                        UDim2.new(1, -(textOffset + 6), 1, 0), {
                            TextColor3 = selected and COLORS.Text or COLORS.MutedText,
                            ZIndex = 2,
                        })
                    table.insert(optionButtons, optionButton)

                    table.insert(optionConnections, optionButton.MouseEnter:Connect(function()
                        animate(optionButton, 0.11, {
                            BackgroundColor3 = Color3.fromRGB(31, 31, 31),
                        }, Enum.EasingStyle.Quad)
                    end))
                    table.insert(optionConnections, optionButton.MouseLeave:Connect(function()
                        local nowSelected = multi and selectedSet[entry.Value] == true or (not multi and entry.Value == selectedValue)
                        animate(optionButton, 0.14, {
                            BackgroundColor3 = nowSelected and COLORS.SurfaceHover or COLORS.Surface,
                        }, Enum.EasingStyle.Quad)
                    end))
                    table.insert(optionConnections, optionButton.Activated:Connect(function()
                        if multi then
                            toggleMulti(entry.Value)
                            renderOptions()
                        else
                            setValue(entry.Value, true)
                            setOpen(false)
                            renderOptions()
                        end
                    end))
                end
                if isOpen then
                    setOpen(true)
                end
            end

            refreshValueLabel()
            renderOptions()
            local dropdownHeaderScale = make("UIScale", { Scale = 1 }, header)
            table.insert(connections, header.Activated:Connect(function()
                animate(dropdownHeaderScale, 0.07, { Scale = 0.985 }, Enum.EasingStyle.Quad)
                task.delay(0.07, function()
                    if dropdownHeaderScale.Parent then
                        animate(dropdownHeaderScale, 0.14, { Scale = 1 }, Enum.EasingStyle.Back)
                    end
                end)
                setOpen(not isOpen)
            end))
            table.insert(connections, header.MouseEnter:Connect(function()
                animate(header, 0.13, {
                    BackgroundColor3 = Color3.fromRGB(35, 35, 35),
                }, Enum.EasingStyle.Quad)
            end))
            table.insert(connections, header.MouseLeave:Connect(function()
                animate(header, 0.16, {
                    BackgroundColor3 = COLORS.SurfaceHover,
                }, Enum.EasingStyle.Quad)
            end))

            return {
                Set = function(_, newValue, callCallback)
                    if multi then
                        applyDefault(newValue)
                        refreshValueLabel()
                        if callCallback ~= false then
                            safeCallback(options.Callback, selectedList())
                        end
                    else
                        setValue(newValue, callCallback ~= false)
                    end
                    renderOptions()
                end,
                Get = function()
                    if multi then
                        return selectedList()
                    end
                    return selectedValue
                end,
                SetOptions = function(_, newOptions)
                    values = {}
                    for _, option in ipairs(newOptions or {}) do
                        local label, value, icon = readOption(option)
                        table.insert(values, { Label = label, Value = value, Icon = icon })
                    end
                    if multi then
                        for target in pairs(selectedSet) do
                            if not containsValue(target) then
                                selectedSet[target] = nil
                            end
                        end
                    elseif not containsValue(selectedValue) then
                        selectedValue = values[1] and values[1].Value or nil
                    end
                    refreshValueLabel()
                    renderOptions()
                    setOpen(isOpen and #values > 0)
                end,
                SetIcon = function(_, newIcon)
                    dropdownIcon:Set(newIcon)
                    local offset = resolveIcon(newIcon) and 28 or 8
                    dropdownTitleLabel.Position = UDim2.fromOffset(offset, 0)
                    dropdownTitleLabel.Size = UDim2.new(0.48, -offset, 1, 0)
                end,
                SetVisible = function(_, visible)
                    row.Visible = visible == true
                end,
                Open = function()
                    setOpen(true)
                end,
                Close = function()
                    setOpen(false)
                end,
                Instance = row,
                Button = header,
            }
        end

        local function createSlider(parent, options)
            options = options or {}
            local minimum = tonumber(options.Min) or 0
            local maximum = tonumber(options.Max) or 100
            if maximum < minimum then
                minimum, maximum = maximum, minimum
            end
            local increment = math.max(tonumber(options.Increment) or 1, 0.000001)
            local value = math.clamp(tonumber(options.Default) or minimum, minimum, maximum)
            local row = makeRow(parent, 54, "Slider")

            local sliderIcon = createIcon(row, options.Icon, UDim2.fromOffset(15, 15), UDim2.new(0, 9, 0, 14), nil, {
                Name = "SliderIcon", Color = options.IconColor or COLORS.Text, TextSize = 12,
            })
            local sliderLabelOffset = resolveIcon(options.Icon) and 29 or 10
            local sliderLabel = createText(row, options.Name or "Slider", 12, UDim2.fromOffset(sliderLabelOffset, 3), UDim2.new(0.7, -sliderLabelOffset, 0, 22))
            local valueLabel = createText(row, tostring(value), 12, UDim2.new(1, -78, 0, 3), UDim2.fromOffset(68, 22), {
                TextXAlignment = Enum.TextXAlignment.Right,
                TextColor3 = COLORS.MutedText,
            })

            local bar = make("TextButton", {
                Name = "SliderBar",
                Position = UDim2.fromOffset(10, 34),
                Size = UDim2.new(1, -20, 0, 8),
                BackgroundColor3 = Color3.fromRGB(48, 48, 48),
                BorderSizePixel = 0,
                Text = "",
                AutoButtonColor = false,
            }, row)
            addCorner(bar, 5)

            local fraction = maximum == minimum and 0 or (value - minimum) / (maximum - minimum)
            local fill = make("Frame", {
                Size = UDim2.new(fraction, 0, 1, 0),
                BackgroundColor3 = COLORS.Text,
                BorderSizePixel = 0,
            }, bar)
            addCorner(fill, 5)
            fill.ZIndex = 2
            local sliderThumb = make("Frame", {
                Name = "SliderThumb",
                AnchorPoint = Vector2.new(0.5, 0.5),
                Position = UDim2.new(fraction, 0, 0.5, 0),
                Size = UDim2.fromOffset(12, 12),
                BackgroundColor3 = COLORS.Text,
                BorderSizePixel = 0,
                ZIndex = 3,
            }, bar)
            addCorner(sliderThumb, 6)

            local draggingInput = nil
            local function updateFromX(x)
                local width = math.max(bar.AbsoluteSize.X, 1)
                local alpha = math.clamp((x - bar.AbsolutePosition.X) / width, 0, 1)
                local raw = minimum + (maximum - minimum) * alpha
                value = math.clamp(minimum + math.floor(((raw - minimum) / increment) + 0.5) * increment, minimum, maximum)
                local newFraction = maximum == minimum and 0 or (value - minimum) / (maximum - minimum)
                fill.Size = UDim2.new(newFraction, 0, 1, 0)
                sliderThumb.Position = UDim2.new(newFraction, 0, 0.5, 0)
                valueLabel.Text = tostring(value)
                safeCallback(options.Callback, value)
            end

            table.insert(connections, bar.InputBegan:Connect(function(input)
                if draggingInput then
                    return
                end
                if input.UserInputType == Enum.UserInputType.MouseButton1
                    or input.UserInputType == Enum.UserInputType.Touch then
                    draggingInput = input
                    updateFromX(input.Position.X)
                end
            end))
            table.insert(connections, UserInputService.InputChanged:Connect(function(input)
                if not draggingInput then
                    return
                end
                if draggingInput.UserInputType == Enum.UserInputType.Touch then
                    if input ~= draggingInput then
                        return
                    end
                elseif input.UserInputType ~= Enum.UserInputType.MouseMovement then
                    return
                end
                updateFromX(input.Position.X)
            end))
            table.insert(connections, UserInputService.InputEnded:Connect(function(input)
                if not draggingInput then
                    return
                end
                if input == draggingInput
                    or (draggingInput.UserInputType == Enum.UserInputType.MouseButton1
                        and input.UserInputType == Enum.UserInputType.MouseButton1) then
                    draggingInput = nil
                end
            end))
            return {
                Set = function(_, newValue)
                    value = math.clamp(tonumber(newValue) or minimum, minimum, maximum)
                    local newFraction = maximum == minimum and 0 or (value - minimum) / (maximum - minimum)
                    animate(fill, 0.16, { Size = UDim2.new(newFraction, 0, 1, 0) }, Enum.EasingStyle.Quart)
                    animate(sliderThumb, 0.16, { Position = UDim2.new(newFraction, 0, 0.5, 0) }, Enum.EasingStyle.Quart)
                    valueLabel.Text = tostring(value)
                    safeCallback(options.Callback, value)
                end,
                Get = function()
                    return value
                end,
                SetIcon = function(_, newIcon)
                    sliderIcon:Set(newIcon)
                    local offset = resolveIcon(newIcon) and 29 or 10
                    sliderLabel.Position = UDim2.fromOffset(offset, 3)
                    sliderLabel.Size = UDim2.new(0.7, -offset, 0, 22)
                end,
                SetVisible = function(_, visible)
                    row.Visible = visible == true
                end,
                Instance = row,
            }
        end

        local function createSection(sectionName, sectionIcon)
            if type(sectionName) == "table" then
                sectionIcon = sectionName.Icon or sectionIcon
                sectionName = sectionName.Name or sectionName.Title
            end
            sectionName = tostring(sectionName or "Section")
            local sectionFrame = make("Frame", {
                Name = "Section",
                Size = UDim2.new(1, -5, 0, 0),
                AutomaticSize = Enum.AutomaticSize.Y,
                BackgroundTransparency = 1,
                BorderSizePixel = 0,
            }, tabPage)
            make("UIListLayout", {
                FillDirection = Enum.FillDirection.Vertical,
                SortOrder = Enum.SortOrder.LayoutOrder,
                Padding = UDim.new(0, 6),
            }, sectionFrame)

            local headerFrame = make("Frame", {
                Name = "SectionHeader",
                Size = UDim2.new(1, 0, 0, 22),
                BackgroundTransparency = 1,
                BorderSizePixel = 0,
                LayoutOrder = 1,
            }, sectionFrame)
            local sectionIconController = createIcon(headerFrame, sectionIcon, UDim2.fromOffset(16, 16), UDim2.new(0, 0, 0.5, 0), nil, {
                Name = "SectionIcon", Color = COLORS.Text, TextSize = 13,
            })
            local sectionTitle = createText(headerFrame, sectionName, 13, UDim2.fromOffset(sectionIcon and 22 or 1, 0), UDim2.new(1, sectionIcon and -24 or -2, 1, -1), {
                Font = Enum.Font.GothamBold,
                TextColor3 = COLORS.Text,
            })
            make("Frame", {
                Name = "SectionDivider",
                Position = UDim2.new(0, 0, 1, -1),
                Size = UDim2.new(1, -5, 0, 1),
                BackgroundColor3 = COLORS.MutedBorder,
                BorderSizePixel = 0,
            }, headerFrame)

            local sectionContent = make("Frame", {
                Name = "SectionContent",
                Size = UDim2.new(1, 0, 0, 0),
                AutomaticSize = Enum.AutomaticSize.Y,
                BackgroundTransparency = 1,
                BorderSizePixel = 0,
                LayoutOrder = 2,
            }, sectionFrame)
            make("UIListLayout", {
                FillDirection = Enum.FillDirection.Vertical,
                SortOrder = Enum.SortOrder.LayoutOrder,
                Padding = UDim.new(0, 6),
            }, sectionContent)

            local section = {
                Name = sectionName,
                Instance = sectionFrame,
            }
            function section:CreateLabel(text)
                return createLabel(sectionContent, text)
            end
            function section:CreateParagraph(options)
                return createParagraph(sectionContent, options)
            end
            function section:CreateTextbox(options)
                return createTextbox(sectionContent, options)
            end
            function section:CreateButton(options)
                return createButton(sectionContent, options)
            end
            function section:CreateToggle(options)
                return createToggle(sectionContent, options)
            end
            function section:CreateSlider(options)
                return createSlider(sectionContent, options)
            end
            function section:CreateDropdown(options)
                return createDropdown(sectionContent, options)
            end
            function section:SetVisible(visible)
                sectionFrame.Visible = visible == true
            end
            function section:SetIcon(newIcon)
                sectionIconController:Set(newIcon)
                sectionTitle.Position = UDim2.fromOffset(resolveIcon(newIcon) and 22 or 1, 0)
                sectionTitle.Size = UDim2.new(1, resolveIcon(newIcon) and -24 or -2, 1, -1)
            end
            return section
        end

        function tab:CreateSection(sectionName, sectionIcon)
            if type(sectionName) == "table" then
                assert(type(sectionName.Name or sectionName.Title) == "string", "Section config requires Name or Title")
            else
                assert(type(sectionName) == "string" and sectionName:gsub("%s", "") ~= "", "Section name must be a non-empty string")
            end
            return createSection(sectionName, sectionIcon)
        end

        function tab:CreateLabel(labelText)
            return createLabel(tabPage, labelText)
        end

        function tab:CreateParagraph(options)
            return createParagraph(tabPage, options)
        end

        function tab:CreateTextbox(options)
            return createTextbox(tabPage, options)
        end

        function tab:CreateButton(options)
            return createButton(tabPage, options)
        end

        function tab:CreateToggle(options)
            return createToggle(tabPage, options)
        end

        function tab:CreateSlider(options)
            return createSlider(tabPage, options)
        end

        function tab:CreateDropdown(options)
            return createDropdown(tabPage, options)
        end

        if not selectedTab then
            selectTab(tab)
        end

        return tab
    end

    local function buildBuiltInHome()
        creatingHomeTab = true
        local tab = windowObject:CreateTab("Home")
        creatingHomeTab = false
        if not tab then
            return
        end

        local discordCard = make("Frame", {
            Name = "HeliumDiscordCard",
            Size = UDim2.new(1, -5, 0, 156),
            BackgroundColor3 = COLORS.Surface,
            BorderSizePixel = 0,
            LayoutOrder = 1,
        }, tab.Page)
        addCorner(discordCard, 5)
        addStroke(discordCard, COLORS.MutedBorder, 1, 0.25)

        local logoFrame = make("Frame", {
            Name = "ServerLogoFrame",
            Position = UDim2.fromOffset(11, 11),
            Size = UDim2.fromOffset(54, 54),
            BackgroundColor3 = COLORS.SurfaceHover,
            BorderSizePixel = 0,
            ClipsDescendants = true,
        }, discordCard)
        addCorner(logoFrame, 9)
        make("TextLabel", {
            Name = "LogoFallback",
            Size = UDim2.fromScale(1, 1),
            BackgroundTransparency = 1,
            Font = Enum.Font.GothamBold,
            Text = "H",
            TextColor3 = COLORS.Text,
            TextSize = 22,
        }, logoFrame)
        make("ImageLabel", {
            Name = "ServerLogo",
            Size = UDim2.fromScale(1, 1),
            BackgroundTransparency = 1,
            BorderSizePixel = 0,
            Image = FLOATING_ICON_IMAGE,
            ScaleType = Enum.ScaleType.Crop,
        }, logoFrame)

        createText(discordCard, "Helium Hub", 16,
            UDim2.fromOffset(76, 12), UDim2.new(1, -88, 0, 23), {
                Font = Enum.Font.GothamBold,
                TextColor3 = COLORS.Text,
                TextTruncate = Enum.TextTruncate.AtEnd,
            })
        createText(discordCard, "Official Discord Community", 11,
            UDim2.fromOffset(77, 36), UDim2.new(1, -89, 0, 18), {
                TextColor3 = COLORS.MutedText,
                TextTruncate = Enum.TextTruncate.AtEnd,
            })

        local statsRow = make("Frame", {
            Name = "DiscordStats",
            Position = UDim2.fromOffset(11, 76),
            Size = UDim2.new(1, -22, 0, 35),
            BackgroundTransparency = 1,
            BorderSizePixel = 0,
        }, discordCard)

        local onlineCard = make("Frame", {
            Name = "OnlineCountCard",
            Position = UDim2.new(0, 0, 0, 0),
            Size = UDim2.new(0.5, -4, 1, 0),
            BackgroundColor3 = Color3.fromRGB(17, 17, 17),
            BorderSizePixel = 0,
        }, statsRow)
        addCorner(onlineCard, 4)
        local onlineDot = make("Frame", {
            Size = UDim2.fromOffset(7, 7),
            Position = UDim2.fromOffset(8, 14),
            BackgroundColor3 = Color3.fromRGB(53, 208, 127),
            BorderSizePixel = 0,
        }, onlineCard)
        addCorner(onlineDot, 5)
        createText(onlineCard, "Online", 10,
            UDim2.fromOffset(21, 0), UDim2.new(0.48, -18, 1, 0), {
                TextColor3 = COLORS.MutedText,
                TextTruncate = Enum.TextTruncate.AtEnd,
            })
        local onlineValue = createText(onlineCard, "Unavailable", 10,
            UDim2.new(0.48, 0, 0, 0), UDim2.new(0.52, -8, 1, 0), {
                Font = Enum.Font.GothamSemibold,
                TextColor3 = COLORS.Text,
                TextXAlignment = Enum.TextXAlignment.Right,
                TextTruncate = Enum.TextTruncate.AtEnd,
            })

        local membersCard = make("Frame", {
            Name = "TotalMembersCard",
            Position = UDim2.new(0.5, 4, 0, 0),
            Size = UDim2.new(0.5, -4, 1, 0),
            BackgroundColor3 = Color3.fromRGB(17, 17, 17),
            BorderSizePixel = 0,
        }, statsRow)
        addCorner(membersCard, 4)
        local membersDot = make("Frame", {
            Size = UDim2.fromOffset(7, 7),
            Position = UDim2.fromOffset(8, 14),
            BackgroundColor3 = Color3.fromRGB(145, 145, 145),
            BorderSizePixel = 0,
        }, membersCard)
        addCorner(membersDot, 5)
        createText(membersCard, "Members", 10,
            UDim2.fromOffset(21, 0), UDim2.new(0.54, -18, 1, 0), {
                TextColor3 = COLORS.MutedText,
                TextTruncate = Enum.TextTruncate.AtEnd,
            })
        local membersValue = createText(membersCard, "Unavailable", 10,
            UDim2.new(0.54, 0, 0, 0), UDim2.new(0.46, -8, 1, 0), {
                Font = Enum.Font.GothamSemibold,
                TextColor3 = COLORS.Text,
                TextXAlignment = Enum.TextXAlignment.Right,
                TextTruncate = Enum.TextTruncate.AtEnd,
            })

        local joinButton = make("TextButton", {
            Name = "JoinDiscordButton",
            Position = UDim2.new(0, 11, 1, -35),
            Size = UDim2.new(1, -22, 0, 26),
            BackgroundColor3 = DISCORD_ACCENT,
            BorderSizePixel = 0,
            AutoButtonColor = false,
            Font = Enum.Font.GothamSemibold,
            Text = "Join Discord Server",
            TextColor3 = Color3.fromRGB(255, 255, 255),
            TextSize = 11,
        }, discordCard)
        addCorner(joinButton, 4)
        table.insert(connections, joinButton.MouseEnter:Connect(function()
            animate(joinButton, 0.12, {
                BackgroundColor3 = Color3.fromRGB(103, 116, 243),
            })
        end))
        table.insert(connections, joinButton.MouseLeave:Connect(function()
            animate(joinButton, 0.14, { BackgroundColor3 = DISCORD_ACCENT })
        end))
        table.insert(connections, joinButton.Activated:Connect(function()
            local clipboard = setclipboard or toclipboard
            if type(clipboard) == "function" then
                local copied = pcall(clipboard, DISCORD_INVITE_URL)
                if copied then
                    windowObject:Notify({
                        Title = "Discord Invite",
                        Content = "Invite link copied to clipboard.",
                        Type = "success",
                        Duration = 3,
                    })
                    return
                end
            end
            windowObject:Notify({
                Title = "Discord Invite",
                Content = "Clipboard is unavailable in this executor.",
                Type = "warning",
                Duration = 4,
            })
        end))

        local gameCard = make("Frame", {
            Name = "GameInformationCard",
            Size = UDim2.new(1, -5, 0, 94),
            BackgroundColor3 = COLORS.Surface,
            BorderSizePixel = 0,
            LayoutOrder = 2,
        }, tab.Page)
        addCorner(gameCard, 5)
        addStroke(gameCard, COLORS.MutedBorder, 1, 0.25)

        local gameImageFrame = make("Frame", {
            Name = "GameThumbnailFrame",
            Position = UDim2.fromOffset(11, 12),
            Size = UDim2.fromOffset(70, 70),
            BackgroundColor3 = COLORS.SurfaceHover,
            BorderSizePixel = 0,
            ClipsDescendants = true,
        }, gameCard)
        addCorner(gameImageFrame, 6)
        local gameImage = make("ImageLabel", {
            Name = "GameThumbnail",
            Size = UDim2.fromScale(1, 1),
            BackgroundTransparency = 1,
            BorderSizePixel = 0,
            Image = "rbxthumb://type=GameThumbnail&id=" .. tostring(game.PlaceId) .. "&w=150&h=150",
            ScaleType = Enum.ScaleType.Crop,
        }, gameImageFrame)

        createText(gameCard, "GAME INFORMATION", 9,
            UDim2.fromOffset(93, 11), UDim2.new(1, -105, 0, 13), {
                Font = Enum.Font.GothamBold,
                TextColor3 = COLORS.MutedText,
                TextTruncate = Enum.TextTruncate.AtEnd,
            })
        local gameNameLabel = createText(gameCard, tostring(game.Name or "Current Game"), 13,
            UDim2.fromOffset(93, 26), UDim2.new(1, -105, 0, 20), {
                Font = Enum.Font.GothamSemibold,
                TextColor3 = COLORS.Text,
                TextTruncate = Enum.TextTruncate.AtEnd,
            })
        task.spawn(function()
            local infoOk, productInfo = pcall(function()
                return MarketplaceService:GetProductInfo(game.PlaceId)
            end)
            if infoOk and type(productInfo) == "table"
                and type(productInfo.Name) == "string" and productInfo.Name ~= ""
                and gameNameLabel.Parent then
                gameNameLabel.Text = productInfo.Name
            end
        end)
        createText(gameCard, "Place ID: " .. tostring(game.PlaceId), 10,
            UDim2.fromOffset(93, 48), UDim2.new(1, -105, 0, 15), {
                TextColor3 = COLORS.MutedText,
                TextTruncate = Enum.TextTruncate.AtEnd,
            })
        local gamePlayersLabel = createText(gameCard, "Players: -- / --", 10,
            UDim2.fromOffset(93, 65), UDim2.new(1, -105, 0, 15), {
                TextColor3 = Color3.fromRGB(110, 205, 145),
                Font = Enum.Font.GothamSemibold,
                TextTruncate = Enum.TextTruncate.AtEnd,
            })

        local function updateGamePlayerCount()
            local currentCount = #Players:GetPlayers()
            local maximumCount = tonumber(Players.MaxPlayers) or 0
            local maximumText = maximumCount > 0 and tostring(maximumCount) or "?"
            gamePlayersLabel.Text = "Players: " .. tostring(currentCount) .. " / " .. maximumText
        end
        updateGamePlayerCount()
        table.insert(connections, Players.PlayerAdded:Connect(updateGamePlayerCount))
        table.insert(connections, Players.PlayerRemoving:Connect(function()
            task.defer(updateGamePlayerCount)
        end))

        local about = tab:CreateParagraph({
            Title = "ABOUT",
            Content = "Join the Discord Server for updates and support.",
        })
        if about and about.Instance then
            about.Instance.LayoutOrder = 3
        end

        local function updateDiscordCounts()
            local endpoint = "https://discord.com/api/v10/invites/" .. DISCORD_INVITE_CODE .. "?with_counts=true"
            local requestOk, responseBody = pcall(function()
                return game:HttpGet(endpoint)
            end)
            if not requestOk then
                requestOk, responseBody = pcall(function()
                    return HttpService:GetAsync(endpoint)
                end)
            end
            if not requestOk or type(responseBody) ~= "string" then
                onlineValue.Text = "Unavailable"
                membersValue.Text = "Unavailable"
                return
            end

            local decodeOk, responseData = pcall(function()
                return HttpService:JSONDecode(responseBody)
            end)
            if not decodeOk or type(responseData) ~= "table" then
                onlineValue.Text = "Unavailable"
                membersValue.Text = "Unavailable"
                return
            end

            local onlineCount = tonumber(responseData.approximate_presence_count)
            local memberCount = tonumber(responseData.approximate_member_count)
            onlineValue.Text = onlineCount and tostring(onlineCount) or "Unavailable"
            membersValue.Text = memberCount and tostring(memberCount) or "Unavailable"
        end

        task.spawn(function()
            while not destroyed and discordCard.Parent do
                updateDiscordCounts()
                for _ = 1, 120 do
                    if destroyed or not discordCard.Parent then
                        return
                    end
                    task.wait(1)
                end
            end
        end)
    end

    buildBuiltInHome()

    function windowObject:SetVisible(visible)
        setWindowVisible(visible == true)
    end

    function windowObject:Destroy()
        destroyWindow()
    end

    return windowObject
end

return setmetatable({}, HeliumHub)
