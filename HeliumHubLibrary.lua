local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")

local HeliumHub = {}
HeliumHub.__index = HeliumHub

local BRAND_NAME = "Helium Hub"
local ICON_MARK = "H"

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

local function createDraggable(target, handle, connections)
    local dragging = false
    local dragInput
    local dragStart
    local startPosition

    table.insert(connections, handle.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1
            or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            dragStart = input.Position
            startPosition = target.Position
        end
    end))

    table.insert(connections, handle.InputChanged:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseMovement
            or input.UserInputType == Enum.UserInputType.Touch then
            dragInput = input
        end
    end))

    table.insert(connections, UserInputService.InputChanged:Connect(function(input)
        if dragging and input == dragInput then
            local delta = input.Position - dragStart
            target.Position = UDim2.new(
                startPosition.X.Scale,
                startPosition.X.Offset + delta.X,
                startPosition.Y.Scale,
                startPosition.Y.Offset + delta.Y
            )
        end
    end))

    table.insert(connections, UserInputService.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1
            or input.UserInputType == Enum.UserInputType.Touch then
            dragging = false
        end
    end))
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

    local screenGui = make("ScreenGui", {
        Name = "HeliumHubGui",
        ResetOnSpawn = false,
        IgnoreGuiInset = true,
        DisplayOrder = 1000,
        ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
    }, playerGui)

    local window = make("Frame", {
        Name = "MainWindow",
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.fromScale(0.5, 0.5),
        Size = UDim2.fromOffset(640, 360),
        BackgroundColor3 = COLORS.Background,
        BorderSizePixel = 0,
        ClipsDescendants = true,
    }, screenGui)
    addCorner(window, 3)
    addStroke(window, COLORS.Border, 1, 0.18)

    local scale = make("UIScale", { Scale = 1 }, window)
    local function updateScale()
        local camera = workspace.CurrentCamera
        if not camera then
            return
        end
        local viewport = camera.ViewportSize
        scale.Scale = math.clamp(math.min(viewport.X / 680, viewport.Y / 400), 0.42, 1)
    end
    updateScale()

    if workspace.CurrentCamera then
        table.insert(connections, workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(updateScale))
    end

    local header = make("Frame", {
        Name = "Header",
        Size = UDim2.new(1, 0, 0, 48),
        BackgroundColor3 = COLORS.Background,
        BorderSizePixel = 0,
        Active = true,
        ZIndex = 2,
    }, window)

    local title = createText(
        header,
        BRAND_NAME .. " - " .. gameName,
        18,
        UDim2.fromOffset(16, 0),
        UDim2.new(1, -126, 1, 0),
        { Font = Enum.Font.GothamBold, ZIndex = 3 }
    )

    local minimizeButton = make("TextButton", {
        Name = "MinimizeButton",
        AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.new(1, -54, 0.5, 0),
        Size = UDim2.fromOffset(34, 32),
        BackgroundTransparency = 1,
        AutoButtonColor = false,
        Font = Enum.Font.GothamBold,
        Text = "—",
        TextColor3 = COLORS.Text,
        TextSize = 20,
        ZIndex = 4,
    }, header)

    local closeButton = make("TextButton", {
        Name = "CloseButton",
        AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.new(1, -8, 0.5, 0),
        Size = UDim2.fromOffset(32, 32),
        BackgroundTransparency = 1,
        AutoButtonColor = false,
        Font = Enum.Font.GothamBold,
        Text = "X",
        TextColor3 = COLORS.Text,
        TextSize = 18,
        ZIndex = 4,
    }, header)

    local function addHeaderButtonHover(button, hoverColor, hoverTextColor)
        table.insert(connections, button.MouseEnter:Connect(function()
            TweenService:Create(button, TweenInfo.new(0.12, Enum.EasingStyle.Quad), {
                BackgroundTransparency = 0,
                BackgroundColor3 = hoverColor or COLORS.SurfaceHover,
                TextColor3 = hoverTextColor or COLORS.Text,
            }):Play()
        end))
        table.insert(connections, button.MouseLeave:Connect(function()
            TweenService:Create(button, TweenInfo.new(0.14, Enum.EasingStyle.Quad), {
                BackgroundTransparency = 1,
                TextColor3 = COLORS.Text,
            }):Play()
        end))
    end

    addHeaderButtonHover(minimizeButton)
    addHeaderButtonHover(closeButton, Color3.fromRGB(48, 25, 25), Color3.fromRGB(255, 190, 190))

    local headerLine = make("Frame", {
        Name = "HeaderDivider",
        Position = UDim2.new(0, 0, 0, 47),
        Size = UDim2.new(1, 0, 0, 1),
        BackgroundColor3 = COLORS.Border,
        BackgroundTransparency = 0.12,
        BorderSizePixel = 0,
        ZIndex = 3,
    }, window)

    local sidebar = make("Frame", {
        Name = "Sidebar",
        Position = UDim2.fromOffset(0, 48),
        Size = UDim2.new(0, 140, 1, -48),
        BackgroundColor3 = COLORS.Background,
        BorderSizePixel = 0,
    }, window)

    local sidebarLine = make("Frame", {
        Name = "SidebarDivider",
        Position = UDim2.new(0, 140, 0, 48),
        Size = UDim2.new(0, 1, 1, -48),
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
        Padding = UDim.new(0, 6),
        SortOrder = Enum.SortOrder.LayoutOrder,
    }, tabList)

    local content = make("Frame", {
        Name = "Content",
        Position = UDim2.fromOffset(141, 48),
        Size = UDim2.new(1, -141, 1, -48),
        BackgroundColor3 = COLORS.Background,
        BorderSizePixel = 0,
        ClipsDescendants = true,
    }, window)

    local floatingIcon = make("ImageButton", {
        Name = "HeliumFloatingIcon",
        AnchorPoint = Vector2.new(0, 0.5),
        Position = UDim2.new(0, 22, 0.5, 0),
        Size = UDim2.fromOffset(52, 52),
        BackgroundColor3 = COLORS.Background,
        BorderSizePixel = 0,
        Image = "",
        AutoButtonColor = false,
        Active = true,
        ZIndex = 20,
    }, screenGui)
    addCorner(floatingIcon, 9)
    addStroke(floatingIcon, COLORS.Border, 1, 0.22)

    createText(
        floatingIcon,
        ICON_MARK,
        27,
        UDim2.fromScale(0, 0),
        UDim2.fromScale(1, 1),
        {
            Font = Enum.Font.GothamBlack,
            TextXAlignment = Enum.TextXAlignment.Center,
            TextYAlignment = Enum.TextYAlignment.Center,
            ZIndex = 21,
        }
    )

    createDraggable(window, header, connections)
    createDraggable(floatingIcon, floatingIcon, connections)

    -- Extra transparent drag zones let users move the window from its lower
    -- edge and either side, without changing the size or covering the controls.
    local leftDragZone = make("Frame", {
        Name = "LeftDragZone",
        Position = UDim2.new(0, 0, 0, 48),
        Size = UDim2.new(0, 8, 1, -48),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        Active = true,
        ZIndex = 8,
    }, window)

    local rightDragZone = make("Frame", {
        Name = "RightDragZone",
        AnchorPoint = Vector2.new(1, 0),
        Position = UDim2.new(1, 0, 0, 48),
        Size = UDim2.new(0, 8, 1, -48),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        Active = true,
        ZIndex = 8,
    }, window)

    local bottomDragZone = make("Frame", {
        Name = "BottomDragZone",
        AnchorPoint = Vector2.new(0, 1),
        Position = UDim2.new(0, 0, 1, 0),
        Size = UDim2.new(1, 0, 0, 10),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        Active = true,
        ZIndex = 8,
    }, window)

    createDraggable(window, leftDragZone, connections)
    createDraggable(window, rightDragZone, connections)
    createDraggable(window, bottomDragZone, connections)

    local windowObject = {}
    windowObject.Gui = screenGui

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

    local expandedSize = UDim2.fromOffset(640, 360)
    local minimizedSize = UDim2.fromOffset(640, 48)
    local isMinimized = false
    local isAnimating = false

    local function playWindowTween(targetSize, duration, direction)
        local tween = TweenService:Create(
            window,
            TweenInfo.new(duration, Enum.EasingStyle.Quart, direction or Enum.EasingDirection.Out),
            { Size = targetSize }
        )
        tween:Play()
        tween.Completed:Wait()
    end

    local function setMinimized(minimized)
        if destroyed or isAnimating or isMinimized == minimized then
            return
        end

        isAnimating = true
        isMinimized = minimized
        minimizeButton.Text = minimized and "+" or "—"
        playWindowTween(minimized and minimizedSize or expandedSize, 0.22)
        isAnimating = false
    end

    local function hideWindow()
        if destroyed or not window.Visible or isAnimating then
            return
        end

        isAnimating = true
        isMinimized = false
        minimizeButton.Text = "—"
        local currentHeight = window.AbsoluteSize.Y / math.max(scale.Scale, 0.01)
        local closeSize = UDim2.fromOffset(700, math.max(36, currentHeight - 12))
        playWindowTween(closeSize, 0.15, Enum.EasingDirection.In)
        window.Visible = false
        window.Size = expandedSize
        isAnimating = false
    end

    local function showWindow()
        if destroyed or window.Visible or isAnimating then
            return
        end

        isAnimating = true
        isMinimized = false
        minimizeButton.Text = "—"
        window.Size = UDim2.fromOffset(620, 348)
        window.Visible = true
        playWindowTween(expandedSize, 0.22)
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
        TweenService:Create(floatingScale, TweenInfo.new(0.12, Enum.EasingStyle.Quad), {
            Scale = 1.045,
        }):Play()
        TweenService:Create(floatingIcon, TweenInfo.new(0.12, Enum.EasingStyle.Quad), {
            BackgroundColor3 = COLORS.SurfaceHover,
        }):Play()
    end))
    table.insert(connections, floatingIcon.MouseLeave:Connect(function()
        TweenService:Create(floatingScale, TweenInfo.new(0.14, Enum.EasingStyle.Quad), {
            Scale = 1,
        }):Play()
        TweenService:Create(floatingIcon, TweenInfo.new(0.14, Enum.EasingStyle.Quad), {
            BackgroundColor3 = COLORS.Background,
        }):Play()
    end))

    local function styleTabButton(button, active)
        button.BackgroundColor3 = active and COLORS.SurfaceHover or COLORS.Background
        button.TextColor3 = active and COLORS.Text or COLORS.MutedText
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
            end
        end
    end

    function windowObject:CreateTab(tabName)
        assert(type(tabName) == "string" and tabName:gsub("%s", "") ~= "", "Tab name must be a non-empty string")
        assert(not destroyed, "This Helium Hub window has been destroyed")

        tabCount += 1
        local tabButton = make("TextButton", {
            Name = "TabButton_" .. tabCount,
            Size = UDim2.new(1, 0, 0, 39),
            BackgroundColor3 = COLORS.Background,
            BorderSizePixel = 0,
            AutoButtonColor = false,
            Font = Enum.Font.GothamSemibold,
            Text = "  " .. tabName,
            TextSize = 14,
            TextColor3 = COLORS.MutedText,
            TextXAlignment = Enum.TextXAlignment.Left,
            LayoutOrder = tabCount,
        }, tabList)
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
        }, content)

        make("UIPadding", {
            PaddingTop = UDim.new(0, 16),
            PaddingBottom = UDim.new(0, 18),
            PaddingLeft = UDim.new(0, 17),
            PaddingRight = UDim.new(0, 17),
        }, tabPage)

        local pageLayout = make("UIListLayout", {
            Padding = UDim.new(0, 9),
            SortOrder = Enum.SortOrder.LayoutOrder,
        }, tabPage)

        local tab = {
            Name = tabName,
            Button = tabButton,
            Page = tabPage,
        }

        table.insert(connections, tabButton.Activated:Connect(function()
            selectTab(tab)
        end))

        local function makeRow(parent, height, name)
            local row = make("Frame", {
                Name = name or "Control",
                Size = UDim2.new(1, -5, 0, height),
                BackgroundColor3 = COLORS.Surface,
                BorderSizePixel = 0,
            }, parent)
            addCorner(row, 3)
            addStroke(row, COLORS.MutedBorder, 1, 0.25)
            return row
        end

        local function createLabel(parent, labelText)
            local row = makeRow(parent, 38, "Label")
            local label = createText(row, labelText, 13, UDim2.fromOffset(12, 0), UDim2.new(1, -24, 1, 0), {
                TextColor3 = COLORS.MutedText,
            })

            return {
                SetText = function(_, newText)
                    label.Text = tostring(newText)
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
            addCorner(row, 3)
            addStroke(row, COLORS.MutedBorder, 1, 0.25)
            make("UIPadding", {
                PaddingTop = UDim.new(0, 10),
                PaddingBottom = UDim.new(0, 10),
                PaddingLeft = UDim.new(0, 12),
                PaddingRight = UDim.new(0, 12),
            }, row)
            local layout = make("UIListLayout", {
                FillDirection = Enum.FillDirection.Vertical,
                SortOrder = Enum.SortOrder.LayoutOrder,
                Padding = UDim.new(0, 4),
            }, row)

            local titleLabel = createText(row, titleText, 13, UDim2.new(), UDim2.new(1, 0, 0, 18), {
                Name = "ParagraphTitle",
                Font = Enum.Font.GothamSemibold,
                TextColor3 = COLORS.Text,
                Visible = titleText ~= "",
                LayoutOrder = 1,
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
            local row = makeRow(parent, 56, "Textbox")
            createText(row, options.Name or "Textbox", 13, UDim2.fromOffset(12, 0), UDim2.new(0, 126, 1, 0), {
                TextColor3 = COLORS.Text,
            })

            local input = make("TextBox", {
                Name = "TextInput",
                AnchorPoint = Vector2.new(1, 0.5),
                Position = UDim2.new(1, -10, 0.5, 0),
                Size = UDim2.new(1, -150, 0, 34),
                BackgroundColor3 = COLORS.SurfaceHover,
                BorderSizePixel = 0,
                ClearTextOnFocus = options.ClearOnFocus == true,
                Font = Enum.Font.Gotham,
                Text = value,
                PlaceholderText = tostring(options.Placeholder or "Enter text..."),
                PlaceholderColor3 = COLORS.MutedText,
                TextColor3 = COLORS.Text,
                TextSize = 12,
                TextXAlignment = Enum.TextXAlignment.Left,
                TextYAlignment = Enum.TextYAlignment.Center,
            }, row)
            addCorner(input, 3)
            addStroke(input, COLORS.MutedBorder, 1, 0.35)
            make("UIPadding", {
                PaddingLeft = UDim.new(0, 9),
                PaddingRight = UDim.new(0, 7),
            }, input)

            table.insert(connections, input.Focused:Connect(function()
                TweenService:Create(input, TweenInfo.new(0.12, Enum.EasingStyle.Quad), {
                    BackgroundColor3 = Color3.fromRGB(32, 32, 32),
                }):Play()
            end))
            table.insert(connections, input.FocusLost:Connect(function(enterPressed)
                value = input.Text
                TweenService:Create(input, TweenInfo.new(0.12, Enum.EasingStyle.Quad), {
                    BackgroundColor3 = COLORS.SurfaceHover,
                }):Play()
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
                SetVisible = function(_, visible)
                    row.Visible = visible == true
                end,
                Instance = row,
                TextBox = input,
            }
        end

        local function createButton(parent, options)
            options = options or {}
            local row = makeRow(parent, 43, "Button")
            local button = make("TextButton", {
                Name = "ButtonAction",
                Size = UDim2.fromScale(1, 1),
                BackgroundTransparency = 1,
                AutoButtonColor = false,
                Font = Enum.Font.GothamSemibold,
                Text = tostring(options.Name or "Button"),
                TextColor3 = COLORS.Text,
                TextSize = 13,
                TextXAlignment = Enum.TextXAlignment.Left,
                ZIndex = 2,
            }, row)
            make("UIPadding", { PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12) }, button)

            table.insert(connections, button.Activated:Connect(function()
                safeCallback(options.Callback)
            end))
            table.insert(connections, button.MouseEnter:Connect(function()
                TweenService:Create(row, TweenInfo.new(0.12, Enum.EasingStyle.Quad), {
                    BackgroundColor3 = COLORS.SurfaceHover,
                }):Play()
            end))
            table.insert(connections, button.MouseLeave:Connect(function()
                TweenService:Create(row, TweenInfo.new(0.14, Enum.EasingStyle.Quad), {
                    BackgroundColor3 = COLORS.Surface,
                }):Play()
            end))
            return {
                SetText = function(_, newText)
                    button.Text = tostring(newText)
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
            local row = makeRow(parent, 43, "Toggle")
            createText(row, options.Name or "Toggle", 13, UDim2.fromOffset(12, 0), UDim2.new(1, -72, 1, 0))

            local toggleButton = make("TextButton", {
                Name = "ToggleSwitch",
                AnchorPoint = Vector2.new(1, 0.5),
                Position = UDim2.new(1, -12, 0.5, 0),
                Size = UDim2.fromOffset(38, 20),
                BackgroundColor3 = value and COLORS.Text or Color3.fromRGB(45, 45, 45),
                BorderSizePixel = 0,
                Text = "",
                AutoButtonColor = false,
            }, row)
            addCorner(toggleButton, 10)

            local knob = make("Frame", {
                AnchorPoint = Vector2.new(0, 0.5),
                Position = value and UDim2.new(1, -18, 0.5, 0) or UDim2.new(0, 3, 0.5, 0),
                Size = UDim2.fromOffset(14, 14),
                BackgroundColor3 = value and COLORS.Background or COLORS.Text,
                BorderSizePixel = 0,
            }, toggleButton)
            addCorner(knob, 10)

            local function setValue(newValue, callCallback)
                value = newValue == true
                TweenService:Create(toggleButton, TweenInfo.new(0.13), {
                    BackgroundColor3 = value and COLORS.Text or Color3.fromRGB(45, 45, 45),
                }):Play()
                TweenService:Create(knob, TweenInfo.new(0.13), {
                    Position = value and UDim2.new(1, -18, 0.5, 0) or UDim2.new(0, 3, 0.5, 0),
                    BackgroundColor3 = value and COLORS.Background or COLORS.Text,
                }):Play()
                if callCallback then
                    safeCallback(options.Callback, value)
                end
            end

            table.insert(connections, toggleButton.Activated:Connect(function()
                setValue(not value, true)
            end))

            return {
                Set = function(_, newValue)
                    setValue(newValue, true)
                end,
                Get = function()
                    return value
                end,
                SetVisible = function(_, visible)
                    row.Visible = visible == true
                end,
                Instance = row,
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
            local row = makeRow(parent, 62, "Slider")

            createText(row, options.Name or "Slider", 13, UDim2.fromOffset(12, 4), UDim2.new(0.7, -12, 0, 24))
            local valueLabel = createText(row, tostring(value), 12, UDim2.new(1, -84, 0, 4), UDim2.fromOffset(70, 24), {
                TextXAlignment = Enum.TextXAlignment.Right,
                TextColor3 = COLORS.MutedText,
            })

            local bar = make("TextButton", {
                Name = "SliderBar",
                Position = UDim2.fromOffset(12, 38),
                Size = UDim2.new(1, -24, 0, 5),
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

            local draggingSlider = false
            local function updateFromX(x)
                local width = math.max(bar.AbsoluteSize.X, 1)
                local alpha = math.clamp((x - bar.AbsolutePosition.X) / width, 0, 1)
                local raw = minimum + (maximum - minimum) * alpha
                value = math.clamp(minimum + math.floor(((raw - minimum) / increment) + 0.5) * increment, minimum, maximum)
                local newFraction = maximum == minimum and 0 or (value - minimum) / (maximum - minimum)
                fill.Size = UDim2.new(newFraction, 0, 1, 0)
                valueLabel.Text = tostring(value)
                safeCallback(options.Callback, value)
            end

            table.insert(connections, bar.InputBegan:Connect(function(input)
                if input.UserInputType == Enum.UserInputType.MouseButton1
                    or input.UserInputType == Enum.UserInputType.Touch then
                    draggingSlider = true
                    updateFromX(input.Position.X)
                end
            end))
            table.insert(connections, UserInputService.InputChanged:Connect(function(input)
                if draggingSlider and (input.UserInputType == Enum.UserInputType.MouseMovement
                    or input.UserInputType == Enum.UserInputType.Touch) then
                    updateFromX(input.Position.X)
                end
            end))
            table.insert(connections, UserInputService.InputEnded:Connect(function(input)
                if input.UserInputType == Enum.UserInputType.MouseButton1
                    or input.UserInputType == Enum.UserInputType.Touch then
                    draggingSlider = false
                end
            end))

            return {
                Set = function(_, newValue)
                    value = math.clamp(tonumber(newValue) or minimum, minimum, maximum)
                    local newFraction = maximum == minimum and 0 or (value - minimum) / (maximum - minimum)
                    fill.Size = UDim2.new(newFraction, 0, 1, 0)
                    valueLabel.Text = tostring(value)
                    safeCallback(options.Callback, value)
                end,
                Get = function()
                    return value
                end,
                SetVisible = function(_, visible)
                    row.Visible = visible == true
                end,
                Instance = row,
            }
        end

        local function createSection(sectionName)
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
                Padding = UDim.new(0, 7),
            }, sectionFrame)

            local headerFrame = make("Frame", {
                Name = "SectionHeader",
                Size = UDim2.new(1, 0, 0, 25),
                BackgroundTransparency = 1,
                BorderSizePixel = 0,
                LayoutOrder = 1,
            }, sectionFrame)
            createText(headerFrame, sectionName, 14, UDim2.fromOffset(1, 0), UDim2.new(1, -2, 1, -1), {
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
                Padding = UDim.new(0, 8),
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
            function section:SetVisible(visible)
                sectionFrame.Visible = visible == true
            end
            return section
        end

        function tab:CreateSection(sectionName)
            assert(type(sectionName) == "string" and sectionName:gsub("%s", "") ~= "", "Section name must be a non-empty string")
            return createSection(sectionName)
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

        if not selectedTab then
            selectTab(tab)
        end

        return tab
    end

    function windowObject:SetVisible(visible)
        setWindowVisible(visible == true)
    end

    function windowObject:Destroy()
        destroyWindow()
    end

    return windowObject
end

return setmetatable({}, HeliumHub)
