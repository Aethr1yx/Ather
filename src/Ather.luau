--!nonstrict
--[[
	Ather: a dark, clear acrylic UI library with a purple accent for Roblox.
	Usage and the full API are in README.md.
]]

local Players = game:GetService("Players")
local HttpService = game:GetService("HttpService")
local Lighting = game:GetService("Lighting")
local MarketplaceService = game:GetService("MarketplaceService")
local RbxAnalyticsService = game:GetService("RbxAnalyticsService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Ather = { Version = "0.6.0" }

local Theme = {
	Accent = Color3.fromRGB(139, 92, 246),
	Tint = Color3.fromRGB(11, 11, 14),
	TintTransparency = 0.2,
	Surface = Color3.fromRGB(255, 255, 255),
	SurfaceTransparency = 0.955,
	SurfaceHover = 0.925,
	Line = Color3.fromRGB(255, 255, 255),
	LineTransparency = 0.88,
	Text = Color3.fromRGB(242, 242, 246),
	SubText = Color3.fromRGB(168, 168, 180),
	Popup = Color3.fromRGB(16, 16, 20),
	Success = Color3.fromRGB(94, 214, 146),
	Warning = Color3.fromRGB(245, 190, 88),
	Error = Color3.fromRGB(245, 108, 108),
	Corner = 14,
}
Ather.Theme = Theme

local FONT = Enum.Font.BuilderSans
local FONT_MEDIUM = Enum.Font.BuilderSansMedium
local FONT_BOLD = Enum.Font.BuilderSansBold

local FAST = TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local SMOOTH = TweenInfo.new(0.25, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
local OPEN = TweenInfo.new(0.4, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
local CLOSE = TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.In)

---------------------------------------------------------------------------
-- Helpers
---------------------------------------------------------------------------

local function make(class: string, props: { [string]: any }, children: { Instance }?): any
	local object = Instance.new(class) :: any
	if object:IsA("GuiObject") then
		object.BorderSizePixel = 0
	end
	if object:IsA("GuiButton") then
		object.AutoButtonColor = false
	end
	for key, value in props do
		if key ~= "Parent" then
			object[key] = value
		end
	end
	for _, child in children or {} do
		child.Parent = object
	end
	object.Parent = props.Parent
	return object
end

local function corner(radius: number): any
	return make("UICorner", { CornerRadius = UDim.new(0, radius) })
end

local function stroke(transparency: number?): any
	return make("UIStroke", {
		Color = Theme.Line,
		Transparency = transparency or Theme.LineTransparency,
		Thickness = 1,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	})
end

local function padding(x: number, y: number): any
	return make("UIPadding", {
		PaddingLeft = UDim.new(0, x),
		PaddingRight = UDim.new(0, x),
		PaddingTop = UDim.new(0, y),
		PaddingBottom = UDim.new(0, y),
	})
end

local function list(gap: number): any
	return make("UIListLayout", {
		Padding = UDim.new(0, gap),
		SortOrder = Enum.SortOrder.LayoutOrder,
	})
end

local function label(props: { [string]: any }): any
	local merged: { [string]: any } = {
		BackgroundTransparency = 1,
		Font = FONT,
		TextSize = 14,
		TextColor3 = Theme.Text,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
	}
	for key, value in props do
		merged[key] = value
	end
	return make("TextLabel", merged)
end

local function tween(object: Instance, info: TweenInfo, goal: { [string]: any }): Tween
	local running = TweenService:Create(object, info, goal)
	running:Play()
	return running
end

-- User callbacks run in their own thread, so an error in one never breaks the UI.
local function fire(callback: any, ...)
	if callback then
		task.spawn(callback, ...)
	end
end

local function isPress(input: InputObject): boolean
	return input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch
end

local function toHex(color: Color3): string
	return "#" .. color:ToHex():upper()
end

local function fromHex(text: string): Color3?
	local hex = text:match("^%s*#?(%x%x%x%x%x%x)%s*$")
	return if hex then Color3.fromHex(hex) else nil
end

local function resolveParent(): Instance
	if gethui then
		return gethui()
	end
	return Players.LocalPlayer:WaitForChild("PlayerGui")
end

local function textBox(props: { [string]: any }): any
	local merged: { [string]: any } = {
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 0.72,
		Font = FONT,
		TextSize = 14,
		TextColor3 = Theme.Text,
		PlaceholderColor3 = Theme.SubText,
		TextXAlignment = Enum.TextXAlignment.Left,
		ClearTextOnFocus = false,
		ClipsDescendants = true,
	}
	for key, value in props do
		merged[key] = value
	end
	return make("TextBox", merged, { corner(6), stroke(), padding(9, 0) })
end

-- Makes a folder and any missing ones above it. False without file functions.
local function ensureFolder(path: string): boolean
	if not (writefile and isfolder and makefolder) then
		return false
	end
	local current = ""
	for _, part in path:split("/") do
		current = if current == "" then part else `{current}/{part}`
		if not isfolder(current) then
			makefolder(current)
		end
	end
	return true
end

-- How far something of this size must shrink to fit on screen.
local function fitScale(size: Vector2): number
	local camera = workspace.CurrentCamera
	if not camera then
		return 1
	end
	local viewport = camera.ViewportSize
	return math.clamp(math.min((viewport.X - 24) / size.X, (viewport.Y - 24) / size.Y), 0.4, 1)
end

---------------------------------------------------------------------------
-- Acrylic
--
-- "Glass"  A thin Glass part sits right in front of the camera, sized to match
--          the window, and a near-only depth of field blurs what is behind it.
--          It needs a high enough graphics level; below that the window simply
--          stays clear and dark.
-- "Native" Roblox's own UIBlur. It was still a Studio beta in December 2026, so
--          it draws nothing in live games until Roblox ships it to the client.
-- "Off"    No blur, only the dark tint.
---------------------------------------------------------------------------

local GLASS_DEPTH = 0.001

local depthOfField: DepthOfFieldEffect? = nil
local depthOfFieldUsers = 0
local suspended: { [DepthOfFieldEffect]: boolean } = {}

-- A second depth of field fights with ours, so the game's own ones are paused
-- while a glass window is showing and put back afterwards.
local function acquireDepthOfField()
	depthOfFieldUsers += 1
	if depthOfFieldUsers > 1 then
		return
	end
	for _, holder in { Lighting :: Instance, workspace.CurrentCamera :: any } do
		for _, effect in holder:GetChildren() do
			if effect:IsA("DepthOfFieldEffect") and effect.Enabled then
				suspended[effect] = true
				effect.Enabled = false
			end
		end
	end
	depthOfField = make("DepthOfFieldEffect", {
		Name = "AtherBlur",
		FarIntensity = 0,
		NearIntensity = 1,
		FocusDistance = 0.05,
		InFocusRadius = 0.1,
		Parent = Lighting,
	})
end

local function releaseDepthOfField()
	depthOfFieldUsers -= 1
	if depthOfFieldUsers > 0 then
		return
	end
	if depthOfField then
		depthOfField:Destroy()
		depthOfField = nil
	end
	for effect in suspended do
		if effect.Parent then
			effect.Enabled = true
		end
	end
	table.clear(suspended)
end

local function createGlass(target: GuiObject)
	local mesh = make("SpecialMesh", { MeshType = Enum.MeshType.Brick })
	local part = make("Part", {
		Name = "AtherGlass",
		Color = Color3.new(0, 0, 0),
		Material = Enum.Material.Glass,
		Transparency = 0.98,
		Size = Vector3.new(1, 1, 0),
		Anchored = true,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
		Locked = true,
	}, { mesh })

	local function update()
		local camera = workspace.CurrentCamera
		if not camera then
			return
		end
		local position, size = target.AbsolutePosition, target.AbsoluteSize
		-- The glass is square-cornered. Pulling it in by r * (1 - 1/sqrt(2)) keeps
		-- its corners inside the window's rounded ones.
		local inset = math.ceil(Theme.Corner * 0.293)
		local first = position + Vector2.new(inset, inset)
		local last = position + size - Vector2.new(inset, inset)
		if last.X <= first.X or last.Y <= first.Y then
			part.Parent = nil
			return
		end
		-- Everything is worked out relative to the camera and applied as a mesh offset.
		-- World positions are 32-bit, so far from the origin of a big map they are
		-- too coarse to place something 0.001 studs away.
		local frame = camera.CFrame
		local near = math.abs(camera.NearPlaneZ)
		local rayStart = (camera:ScreenPointToRay(first.X, first.Y).Origin - frame.Position):Dot(frame.LookVector)
		local depth = GLASS_DEPTH + (if rayStart > near / 2 then near else 0)
		local function project(point: Vector2): Vector3
			local ray = camera:ScreenPointToRay(point.X, point.Y)
			local direction = frame:VectorToObjectSpace(ray.Direction)
			return direction * (depth / -direction.Z)
		end
		local a, b = project(first), project(last)
		mesh.Scale = Vector3.new(math.abs(b.X - a.X), math.abs(b.Y - a.Y), 0)
		mesh.Offset = (a + b) / 2
		part.CFrame = frame
		part.Parent = camera
	end

	local stepName = "AtherGlass" .. HttpService:GenerateGUID(false)
	acquireDepthOfField()
	RunService:BindToRenderStep(stepName, Enum.RenderPriority.Camera.Value + 1, update)

	return function()
		RunService:UnbindFromRenderStep(stepName)
		part:Destroy()
		releaseDepthOfField()
	end
end

-- Starts the blur behind `target` and returns a function that removes it.
local function createAcrylic(target: GuiObject, mode: string): () -> ()
	if mode == "Native" then
		local ok, blur = pcall(function()
			return make("UIBlur", { Strength = (Enum :: any).UIBlurStrength.Heavy, Parent = target })
		end)
		if ok then
			return function()
				blur:Destroy()
			end
		end
		mode = "Glass"
	end
	if mode == "Glass" then
		return createGlass(target)
	end
	return function() end
end

-- The clear dark sheet that the window, loader and key prompt are all made of.
-- It unfolds from its middle when opened and folds away when closed. The content
-- keeps its full size the whole time and is only uncovered, so nothing reflows.
local function createSurface(name: string, size: Vector2, getAcrylic: () -> string, children: { Instance }): any
	local full, folded = UDim2.new(), UDim2.new()
	local function measure()
		full, folded = UDim2.fromOffset(size.X, size.Y), UDim2.fromOffset(size.X * 0.7, 0)
	end
	measure()
	local outline = stroke(1)
	local shadow = make("UIShadow", {
		Color = Color3.new(0, 0, 0),
		Transparency = 1,
		BlurRadius = UDim.new(0, 36),
		Offset = UDim2.fromOffset(0, 12),
		-- Otherwise the shadow would darken the clear body too.
		ShowBehindParent = false,
	})
	local content = make("Frame", {
		Name = "Content",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = full,
	}, children)
	local scale = make("UIScale", { Scale = fitScale(size) })
	local root = make("Frame", {
		Name = name,
		BackgroundColor3 = Theme.Tint,
		BackgroundTransparency = Theme.TintTransparency,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = folded,
		Active = true,
		Visible = false,
	}, {
		corner(Theme.Corner),
		outline,
		shadow,
		scale,
		-- Light falling across the top-left of the glass.
		make("Frame", {
			Name = "Sheen",
			BackgroundColor3 = Theme.Line,
			Size = UDim2.fromScale(1, 1),
		}, {
			corner(Theme.Corner),
			make("UIGradient", { Rotation = 55, Transparency = NumberSequence.new(0.9, 1) }),
		}),
		make("Frame", {
			Name = "Clip",
			BackgroundTransparency = 1,
			ClipsDescendants = true,
			Size = UDim2.fromScale(1, 1),
			ZIndex = 2,
		}, { content }),
	})

	local surface = { Root = root, Content = content } :: any
	local isOpen = false
	local removeAcrylic: (() -> ())? = nil
	local folding: Tween? = nil
	local function animate(info: TweenInfo)
		folding = tween(root, info, { Size = if isOpen then full else folded })
		tween(outline, info, { Transparency = if isOpen then 0.82 else 1 })
		tween(shadow, info, { Transparency = if isOpen then 0.45 else 1 })
	end
	function surface:Refresh()
		scale.Scale = fitScale(size)
	end
	function surface:Resize(newSize: Vector2)
		size = newSize
		measure()
		content.Size = full
		-- An animation still running would end at the old size.
		if folding then
			folding:Cancel()
		end
		root.Size = if isOpen then full else folded
		self:Refresh()
	end
	function surface:GetSize(): (Vector2, number)
		return size, scale.Scale
	end
	function surface:RefreshAcrylic()
		if removeAcrylic then
			removeAcrylic()
			removeAcrylic = createAcrylic(root, getAcrylic())
		end
	end
	function surface:Open()
		isOpen = true
		self:Refresh()
		root.Visible = true
		removeAcrylic = removeAcrylic or createAcrylic(root, getAcrylic())
		animate(OPEN)
	end
	function surface:Close(done: (() -> ())?)
		isOpen = false
		animate(CLOSE)
		task.delay(CLOSE.Time, function()
			-- Skipped if it was opened again in the meantime.
			if not isOpen and removeAcrylic then
				root.Visible = false
				removeAcrylic()
				removeAcrylic = nil
			end
			if done then
				done()
			end
		end)
	end
	return surface
end

local function createGui(name: string, order: number): any
	return make("ScreenGui", {
		Name = name,
		IgnoreGuiInset = true,
		ResetOnSpawn = false,
		DisplayOrder = order,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	})
end

-- A centred glass panel for the loader and key prompt, and a function that closes it.
local function createPanel(name: string, size: Vector2, options: { [string]: any }, children: { Instance }): () -> ()
	local gui = createGui(name, 110)
	local surface = createSurface("Panel", size, function()
		return options.Acrylic or "Glass"
	end, children)
	surface.Root.Parent = gui
	gui.Parent = options.Parent or resolveParent()
	surface:Open()
	return function()
		surface:Close(function()
			gui:Destroy()
		end)
	end
end

---------------------------------------------------------------------------
-- Notifications
---------------------------------------------------------------------------

local MAX_NOTICES = 5
local notificationGui: any = nil
local notices: { any } = {}

local function notificationHolder(parent: Instance?): any
	if not notificationGui or not notificationGui.Parent then
		notificationGui = createGui("AtherNotifications", 120)
		make("Frame", {
			Name = "Stack",
			BackgroundTransparency = 1,
			AnchorPoint = Vector2.new(1, 1),
			Position = UDim2.new(1, -20, 1, -20),
			Size = UDim2.new(0, 290, 1, -40),
			Parent = notificationGui,
		}, {
			make("UIListLayout", {
				Padding = UDim.new(0, 8),
				SortOrder = Enum.SortOrder.LayoutOrder,
				VerticalAlignment = Enum.VerticalAlignment.Bottom,
			}),
		})
		notificationGui.Parent = parent or resolveParent()
	end
	return notificationGui.Stack
end

local noticeCount = 0

-- Works with or without a window. Returns an object with :Set and :Close.
function Ather:Notify(options: { [string]: any }): any
	local kind = options.Type or "Info"
	assert(kind == "Info" or kind == "Success" or kind == "Warning" or kind == "Error", "Unknown notification Type")
	local color = if kind == "Info" then options.Accent or Theme.Accent else (Theme :: any)[kind]
	local duration = options.Duration or 5
	noticeCount += 1

	local title = label({
		Name = "Title",
		Text = options.Title or kind,
		Font = FONT_BOLD,
		TextSize = 15,
		Position = UDim2.fromOffset(16, 0),
		Size = UDim2.new(1, -16, 1, 0),
	})
	local content = label({
		Name = "Content",
		Text = options.Content or "",
		TextColor3 = Theme.SubText,
		TextTruncate = Enum.TextTruncate.None,
		TextWrapped = true,
		Size = UDim2.fromScale(1, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = 2,
		Visible = options.Content ~= nil,
	})
	local card = make("TextButton", {
		Name = "Card",
		Text = "",
		BackgroundColor3 = Theme.Popup,
		BackgroundTransparency = 0.12,
		Position = UDim2.fromOffset(330, 0),
		Size = UDim2.fromScale(1, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
	}, {
		corner(10),
		stroke(),
		padding(14, 12),
		list(5),
		make("Frame", {
			Name = "Heading",
			BackgroundTransparency = 1,
			Size = UDim2.new(1, 0, 0, 18),
			LayoutOrder = 1,
		}, {
			make("Frame", {
				Name = "Dot",
				BackgroundColor3 = color,
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.fromScale(0, 0.5),
				Size = UDim2.fromOffset(8, 8),
			}, { corner(4) }),
			title,
		}),
		content,
	})
	-- The list positions the slot, which leaves the card inside it free to slide.
	local slot = make("Frame", {
		Name = "Notification",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = noticeCount,
		Parent = notificationHolder(options.Parent),
	}, { card })

	local notice = { _owner = options._owner, _open = true } :: any
	function notice:Close()
		if not self._open then
			return
		end
		self._open = false
		table.remove(notices, table.find(notices, self))
		tween(card, SMOOTH, { Position = UDim2.fromOffset(330, 0) })
		task.delay(SMOOTH.Time, function()
			slot:Destroy()
			if #notices == 0 and notificationGui and #notificationGui.Stack:GetChildren() == 1 then
				notificationGui:Destroy()
				notificationGui = nil
			end
		end)
	end
	function notice:Set(changes: { [string]: any })
		if not self._open then
			return
		end
		title.Text = changes.Title or title.Text
		if changes.Content then
			content.Text = changes.Content
			content.Visible = true
		end
	end
	card.Activated:Connect(function()
		notice:Close()
	end)

	if options.Buttons and #options.Buttons > 0 then
		local count = #options.Buttons
		local row = make("Frame", {
			Name = "Buttons",
			BackgroundTransparency = 1,
			Size = UDim2.new(1, 0, 0, 30),
			LayoutOrder = 3,
			Parent = card,
		})
		for index, choice in options.Buttons do
			local button = make("TextButton", {
				Name = choice.Title,
				Text = choice.Title,
				Font = FONT_MEDIUM,
				TextSize = 14,
				TextColor3 = Theme.Text,
				BackgroundColor3 = if index == 1 then color else Theme.Surface,
				BackgroundTransparency = if index == 1 then 0.65 else 0.9,
				Position = UDim2.new((index - 1) / count, if index > 1 then 3 else 0, 0, 2),
				Size = UDim2.new(1 / count, if count > 1 then -3 else 0, 1, -2),
				Parent = row,
			}, { corner(6) })
			button.Activated:Connect(function()
				notice:Close()
				fire(choice.Callback)
			end)
		end
	end
	if duration > 0 then
		local bar = make("Frame", {
			Name = "Timer",
			BackgroundColor3 = color,
			BackgroundTransparency = 0.3,
			Size = UDim2.new(1, 0, 0, 2),
			LayoutOrder = 4,
			Parent = card,
		}, { corner(1) })
		tween(bar, TweenInfo.new(duration, Enum.EasingStyle.Linear), { Size = UDim2.fromOffset(0, 2) })
		task.delay(duration, function()
			notice:Close()
		end)
	end

	table.insert(notices, notice)
	if #notices > MAX_NOTICES then
		notices[1]:Close()
	end
	tween(card, SMOOTH, { Position = UDim2.new() })
	return notice
end

---------------------------------------------------------------------------
-- Game detection and loading screen
---------------------------------------------------------------------------

-- Looks the game up by its place id. Yields while Roblox answers.
function Ather:GetGame(): any
	local ok, info = pcall(function()
		return MarketplaceService:GetProductInfoAsync(game.PlaceId, Enum.InfoType.Asset)
	end)
	return {
		PlaceId = game.PlaceId,
		-- The same for every place in one game, so use it to pick a script per game.
		UniverseId = game.GameId,
		Name = if ok and info and info.Name then info.Name else "Unknown game",
		Thumbnail = `rbxthumb://type=GameThumbnail&id={game.PlaceId}&w=768&h=432`,
		Icon = `rbxthumb://type=GameIcon&id={game.GameId}&w=150&h=150`,
	}
end

function Ather:CreateLoader(options: { [string]: any }?): any
	local settings: { [string]: any } = options or {}
	local started = os.clock()
	local name = label({
		Name = "GameName",
		Text = "Finding your game",
		Font = FONT_BOLD,
		TextSize = 20,
		Position = UDim2.fromOffset(16, 254),
		Size = UDim2.new(1, -32, 0, 24),
		ZIndex = 2,
	})
	local status = label({
		Name = "Status",
		Text = settings.Status or "Loading",
		TextColor3 = Theme.SubText,
		Position = UDim2.fromOffset(16, 279),
		Size = UDim2.new(1, -150, 0, 18),
		ZIndex = 2,
	})
	local brand = label({
		Name = "Brand",
		Text = settings.Title or "Ather",
		Font = FONT_MEDIUM,
		TextColor3 = Theme.SubText,
		TextXAlignment = Enum.TextXAlignment.Right,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -16, 0, 279),
		Size = UDim2.fromOffset(110, 18),
		ZIndex = 2,
	})
	-- Shows as an empty tile until the picture arrives, or if the game has none.
	local picture = make("ImageLabel", {
		Name = "Thumbnail",
		Image = "",
		BackgroundColor3 = Theme.Surface,
		BackgroundTransparency = 0.94,
		ScaleType = Enum.ScaleType.Crop,
		Position = UDim2.fromOffset(12, 12),
		Size = UDim2.new(1, -24, 0, 230),
		ZIndex = 2,
	}, { corner(9), stroke() })
	local fill = make("Frame", {
		Name = "Fill",
		BackgroundColor3 = settings.Accent or Theme.Accent,
		Size = UDim2.fromScale(0, 1),
	}, { corner(2) })
	local track = make("Frame", {
		Name = "Track",
		BackgroundColor3 = Theme.Surface,
		BackgroundTransparency = 0.86,
		Position = UDim2.fromOffset(16, 309),
		Size = UDim2.new(1, -32, 0, 4),
		ZIndex = 2,
	}, { corner(2), fill })
	local remove = createPanel("AtherLoader", Vector2.new(434, 330), settings, { name, status, brand, picture, track })

	local loader = { _open = true } :: any
	-- progress is 0 to 1. Leave either argument out to keep what is showing.
	function loader:Set(progress: number?, text: string?)
		if not self._open then
			return
		end
		if progress then
			tween(fill, SMOOTH, { Size = UDim2.fromScale(math.clamp(progress, 0, 1), 1) })
		end
		status.Text = text or status.Text
	end
	-- Yields until the screen has been up for MinTime, so it never just flashes.
	function loader:Finish()
		if not self._open then
			return
		end
		self:Set(1)
		task.wait(math.max((settings.MinTime or 1.5) - (os.clock() - started), SMOOTH.Time))
		self:Close()
	end
	function loader:Close()
		if self._open then
			self._open = false
			remove()
		end
	end
	task.spawn(function()
		local found = Ather:GetGame()
		loader.Game = found
		if loader._open then
			name.Text = found.Name
			picture.Image = found.Thumbnail
		end
	end)
	return loader
end

---------------------------------------------------------------------------
-- Key system
---------------------------------------------------------------------------

local SHA_K = {
	0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1, 0x923f82a4, 0xab1c5ed5,
	0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3, 0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174,
	0xe49b69c1, 0xefbe4786, 0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
	0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147, 0x06ca6351, 0x14292967,
	0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13, 0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85,
	0xa2bfe8a1, 0xa81a664b, 0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
	0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a, 0x5b9cca4f, 0x682e6ff3,
	0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208, 0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2,
}

local function sha256(message: string): string
	local length = #message
	local total = math.ceil((length + 9) / 64) * 64
	local data = buffer.create(total)
	buffer.writestring(data, 0, message)
	buffer.writeu8(data, length, 0x80)
	buffer.writeu32(data, total - 4, bit32.byteswap(length * 8))
	local h = {
		0x6a09e667, 0xbb67ae85, 0x3c6ef372, 0xa54ff53a, 0x510e527f, 0x9b05688c, 0x1f83d9ab, 0x5be0cd19,
	}
	local w = table.create(64, 0)
	local rotate, xor, band = bit32.rrotate, bit32.bxor, bit32.band
	for offset = 0, total - 1, 64 do
		for i = 1, 16 do
			w[i] = bit32.byteswap(buffer.readu32(data, offset + (i - 1) * 4))
		end
		for i = 17, 64 do
			local x, y = w[i - 15], w[i - 2]
			local s0 = xor(rotate(x, 7), rotate(x, 18), bit32.rshift(x, 3))
			local s1 = xor(rotate(y, 17), rotate(y, 19), bit32.rshift(y, 10))
			w[i] = (w[i - 16] + s0 + w[i - 7] + s1) % 2 ^ 32
		end
		local a, b, c, d, e, f, g, k = table.unpack(h)
		for i = 1, 64 do
			local s1 = xor(rotate(e, 6), rotate(e, 11), rotate(e, 25))
			local t1 = k + s1 + xor(band(e, f), band(bit32.bnot(e), g)) + SHA_K[i] + w[i]
			local s0 = xor(rotate(a, 2), rotate(a, 13), rotate(a, 22))
			local t2 = s0 + xor(band(a, b), band(a, c), band(b, c))
			k, g, f, e, d, c, b, a = g, f, e, (d + t1) % 2 ^ 32, c, b, a, (t1 + t2) % 2 ^ 32
		end
		for i, value in { a, b, c, d, e, f, g, k } do
			h[i] = (h[i] + value) % 2 ^ 32
		end
	end
	return string.format(string.rep("%08x", 8), table.unpack(h))
end

-- Turns a key into the text to put in `Hashes`, so the key itself never ships.
-- The repeats make guessing slower, but only a long random key is safe.
function Ather.HashKey(key: string, salt: string): string
	local digest = sha256(salt .. ":" .. key)
	for _ = 1, 500 do
		digest = sha256(digest .. salt)
	end
	return digest
end

-- Hashed, so the server never receives the raw id.
local function deviceId(): string
	local ok, id = pcall(function()
		return if gethwid then gethwid() else RbxAnalyticsService:GetClientId()
	end)
	return sha256("ather-device:" .. (if ok and id then tostring(id) else tostring(Players.LocalPlayer.UserId)))
end

-- Returns a function that takes a key and gives back success, then either the
-- script the server sent or a message for the player.
local function createKeyCheck(options: { [string]: any }): (string) -> (boolean, any)
	if options.Endpoint then
		return function(key)
			if not request then
				return false, "This environment can't reach the key server"
			end
			local response = request({
				Url = options.Endpoint,
				Method = "POST",
				Headers = { ["Content-Type"] = "application/json" },
				Body = HttpService:JSONEncode({ key = key, device = deviceId() }),
			})
			local reply = HttpService:JSONDecode(response.Body)
			if response.StatusCode == 200 and type(reply.script) == "string" then
				return true, reply.script
			end
			return false, reply.message
		end
	elseif options.Verify then
		return options.Verify
	end
	assert(options.Hashes and options.Salt, "KeySystem needs Endpoint, Verify, or Hashes with a Salt")
	return function(key)
		return table.find(options.Hashes, Ather.HashKey(key, options.Salt)) ~= nil, nil
	end
end

-- Yields until the player enters a working key or closes the prompt. Returns
-- true and whatever the check gave back, or false.
function Ather:KeySystem(options: { [string]: any }): (boolean, any)
	local check = createKeyCheck(options)
	local folder = options.ConfigFolder or "Ather"
	local path = `{folder}/key.txt`

	local function try(key: string): (boolean, any)
		local ran, accepted, detail = pcall(check, key)
		if not ran then
			warn(`[Ather] Key check failed: {accepted}`)
			return false, "Couldn't check the key. Try again."
		end
		return accepted == true, detail
	end
	local function remember(key: string)
		if options.SaveKey ~= false and ensureFolder(folder) then
			writefile(path, key)
		end
	end

	if options.SaveKey ~= false and readfile and isfile and isfile(path) then
		local accepted, detail = try(readfile(path))
		if accepted then
			return true, detail
		end
	end

	local accent = options.Accent or Theme.Accent
	local box = textBox({
		Name = "Key",
		Text = "",
		PlaceholderText = "Paste your key",
		Position = UDim2.fromOffset(20, 96),
		Size = UDim2.new(1, -40, 0, 36),
		ZIndex = 2,
	})
	local status = label({
		Name = "Status",
		Text = "",
		TextSize = 13,
		TextColor3 = Theme.SubText,
		Position = UDim2.fromOffset(20, 138),
		Size = UDim2.new(1, -40, 0, 18),
		ZIndex = 2,
	})
	local function panelButton(name: string, color: Color3, transparency: number, position: UDim2, size: UDim2): any
		return make("TextButton", {
			Name = name,
			Text = name,
			Font = FONT_BOLD,
			TextSize = 15,
			TextColor3 = Theme.Text,
			BackgroundColor3 = color,
			BackgroundTransparency = transparency,
			Position = position,
			Size = size,
			ZIndex = 2,
		}, { corner(8), stroke() })
	end
	local half = UDim2.new(0.5, -25, 0, 38)
	local submit = panelButton(
		"Continue",
		accent,
		0.45,
		if options.Link then UDim2.new(0.5, 5, 0, 166) else UDim2.fromOffset(20, 166),
		if options.Link then half else UDim2.new(1, -40, 0, 38)
	)
	local close = panelButton("Close", Theme.Surface, 1, UDim2.new(1, -76, 0, 16), UDim2.fromOffset(60, 28))
	close.TextSize = 13
	close.TextColor3 = Theme.SubText
	local children = {
		label({
			Name = "Title",
			Text = options.Title or "Enter your key",
			Font = FONT_BOLD,
			TextSize = 19,
			Position = UDim2.fromOffset(20, 18),
			Size = UDim2.new(1, -110, 0, 24),
			ZIndex = 2,
		}),
		label({
			Name = "Note",
			Text = options.Note or "You need a key to use this script.",
			TextColor3 = Theme.SubText,
			TextWrapped = true,
			TextYAlignment = Enum.TextYAlignment.Top,
			Position = UDim2.fromOffset(20, 48),
			Size = UDim2.new(1, -40, 0, 38),
			ZIndex = 2,
		}),
		box,
		status,
		submit,
		close,
	}
	if options.Link then
		local link = panelButton("Get key", Theme.Surface, 0.9, UDim2.fromOffset(20, 166), half)
		link.Activated:Connect(function()
			status.TextColor3 = Theme.SubText
			if setclipboard then
				setclipboard(options.Link)
				status.Text = "Link copied. Open it in your browser."
			else
				status.Text = options.Link
			end
		end)
		table.insert(children, link)
	end
	local remove = createPanel("AtherKey", Vector2.new(400, 224), options, children)

	local waiting = coroutine.running()
	local done, busy = false, false
	local function finish(accepted: boolean, detail: any)
		if not done then
			done = true
			remove()
			-- Deferred, because this can run before the yield below.
			task.defer(waiting, accepted, detail)
		end
	end
	local function attempt()
		local key = box.Text:match("^%s*(.-)%s*$")
		if busy or key == "" then
			return
		end
		busy = true
		status.TextColor3 = Theme.SubText
		status.Text = "Checking your key"
		local accepted, detail = try(key)
		busy = false
		if done then
			return
		end
		if accepted then
			remember(key)
			finish(true, detail)
		else
			status.TextColor3 = Theme.Error
			status.Text = if type(detail) == "string" then detail else "That key isn't valid"
		end
	end
	submit.Activated:Connect(attempt)
	box.FocusLost:Connect(function(enterPressed)
		if enterPressed then
			attempt()
		end
	end)
	close.Activated:Connect(function()
		finish(false)
	end)
	return coroutine.yield()
end

---------------------------------------------------------------------------
-- Window
---------------------------------------------------------------------------

local Window = {}
Window.__index = Window
local Tab = {}
Tab.__index = Tab
local Section = {}
Section.__index = Section

function Window:_connect(signal: RBXScriptSignal, callback: any)
	table.insert(self._connections, signal:Connect(callback))
end

-- Runs `apply` now and again whenever the accent colour changes.
function Window:_onAccent(apply: (Color3) -> ())
	table.insert(self._accentListeners, apply)
	apply(self.Accent)
end

-- Calls onMove(position) while `button` is held, for sliders, pickers and dragging.
function Window:_bindDrag(button: GuiObject, onMove: (Vector3) -> (), onStart: ((Vector3) -> ())?, onStop: (() -> ())?)
	local active: InputObject? = nil
	self:_connect(button.InputBegan, function(input)
		if isPress(input) and not active then
			active = input
			if onStart then
				onStart(input.Position)
			end
			onMove(input.Position)
		end
	end)
	self:_connect(UserInputService.InputChanged, function(input)
		if not active then
			return
		end
		local mouse = active.UserInputType == Enum.UserInputType.MouseButton1
		if input == active or (mouse and input.UserInputType == Enum.UserInputType.MouseMovement) then
			onMove(input.Position)
		end
	end)
	self:_connect(UserInputService.InputEnded, function(input)
		if active and (input == active or (input.UserInputType == active.UserInputType and isPress(input))) then
			active = nil
			if onStop then
				onStop()
			end
		end
	end)
end

function Window:SetVisible(visible: boolean)
	if self._destroyed or visible == self.Visible then
		return
	end
	self.Visible = visible
	if self._reopen then
		self._reopen.Visible = not visible
	end
	if visible then
		self._surface:Open()
	else
		self._surface:Close()
	end
end

function Window:Toggle()
	self:SetVisible(not self.Visible)
end

-- Keeps the size between the window's minimum and the edges of the screen.
function Window:SetSize(size: Vector2)
	local camera = workspace.CurrentCamera
	local most = if camera then camera.ViewportSize - Vector2.new(24, 24) else size
	self._surface:Resize(Vector2.new(
		math.round(math.max(math.min(size.X, most.X), self._minSize.X)),
		math.round(math.max(math.min(size.Y, most.Y), self._minSize.Y))
	))
end

-- The grip in the bottom right corner.
function Window:_addGrip()
	local grip = make("TextButton", {
		Name = "Resize",
		Text = "",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.fromScale(1, 1),
		Size = UDim2.fromOffset(22, 22),
		ZIndex = 5,
		Parent = self._surface.Content,
	})
	local lines = {}
	for index, length in { 11, 5 } do
		lines[index] = make("Frame", {
			BackgroundColor3 = Theme.SubText,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(1, -7 - length / 2, 1, -7 - length / 2),
			Size = UDim2.fromOffset(length, 2),
			Rotation = -45,
			Parent = grip,
		}, { corner(1) })
	end
	local hovering, dragging = false, false
	local function draw()
		for _, line in lines do
			tween(line, FAST, { BackgroundColor3 = if hovering or dragging then self.Accent else Theme.SubText })
		end
	end
	self:_connect(grip.MouseEnter, function()
		hovering = true
		draw()
	end)
	self:_connect(grip.MouseLeave, function()
		hovering = false
		draw()
	end)

	local from, startSize, startScale, startPosition = Vector3.zero, Vector2.zero, 1, UDim2.new()
	self:_bindDrag(grip, function(position)
		local delta = Vector2.new(position.X - from.X, position.Y - from.Y)
		self:SetSize(startSize + delta / startScale)
		-- The window is placed by its middle, so half the growth keeps the top left still.
		local size, scale = self._surface:GetSize()
		local shift = (size * scale - startSize * startScale) / 2
		self._root.Position = startPosition + UDim2.fromOffset(shift.X, shift.Y)
	end, function(position)
		dragging = true
		draw()
		from, startPosition = position, self._root.Position
		startSize, startScale = self._surface:GetSize()
	end, function()
		dragging = false
		draw()
		self:_changed()
	end)

	-- Saved with the controls, so the menu comes back at the size it was left.
	self.Flags.WindowSize = {
		_encode = function()
			local size = self._surface:GetSize()
			return { size.X, size.Y }
		end,
		_decode = function(_, raw)
			self:SetSize(Vector2.new(raw[1], raw[2]))
		end,
	}
end

function Window:SetAcrylic(mode: string)
	assert(mode == "Glass" or mode == "Native" or mode == "Off", 'Acrylic must be "Glass", "Native" or "Off"')
	self.Acrylic = mode
	self._surface:RefreshAcrylic()
end

function Window:SetAccent(color: Color3)
	self.Accent = color
	for _, apply in self._accentListeners do
		apply(color)
	end
end

function Window:Destroy()
	if self._destroyed then
		return
	end
	self:_flushSave()
	self._destroyed = true
	self.Visible = false
	for _, connection in self._connections do
		connection:Disconnect()
	end
	table.clear(self._connections)
	for _, notice in table.clone(notices) do
		if notice._owner == self then
			notice:Close()
		end
	end
	self._surface:Close(function()
		self._gui:Destroy()
	end)
	for _, callback in self._closeListeners do
		fire(callback)
	end
end

-- Runs when the window is closed for good. Stop loops and undo changes here.
function Window:OnClose(callback: () -> ())
	table.insert(self._closeListeners, callback)
end

-- Ather:Notify in the window's accent colour. Closing the window clears these.
function Window:Notify(options: { [string]: any }): any
	assert(not self._destroyed, "This window was closed; use Ather:Notify instead")
	local merged = table.clone(options)
	merged.Accent = merged.Accent or self.Accent
	merged.Parent = merged.Parent or self._parent
	merged._owner = self
	return Ather:Notify(merged)
end

function Window:SelectTab(tab: any)
	for _, other in self._tabs do
		local selected = other == tab
		other._page.Visible = selected
		other._marker.Visible = selected
		tween(other._button, FAST, { BackgroundTransparency = if selected then 0.84 else 1 })
		tween(other._label, FAST, { TextColor3 = if selected then Theme.Text else Theme.SubText })
	end
	if self._selected ~= tab then
		tab._page.Position = UDim2.fromOffset(0, 18)
		tween(tab._page, SMOOTH, { Position = UDim2.new() })
		tab._marker.Size = UDim2.fromOffset(3, 0)
		tween(tab._marker, SMOOTH, { Size = UDim2.fromOffset(3, 16) })
	end
	self._selected = tab
end

function Window:AddTab(options: any): any
	if type(options) == "string" then
		options = { Title = options }
	end
	local tab = setmetatable({ Title = options.Title, _window = self, _order = 0 }, Tab) :: any

	tab._marker = make("Frame", {
		Name = "Marker",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.fromScale(0, 0.5),
		Size = UDim2.fromOffset(3, 16),
		Visible = false,
	}, { corner(2) })
	local textLeft = if options.Icon then 38 else 14
	tab._label = label({
		Name = "Title",
		Text = options.Title,
		Font = FONT_MEDIUM,
		TextSize = 15,
		TextColor3 = Theme.SubText,
		Position = UDim2.fromOffset(textLeft, 0),
		Size = UDim2.new(1, -textLeft - 8, 1, 0),
	})
	tab._button = make("TextButton", {
		Name = options.Title,
		Text = "",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 34),
		LayoutOrder = #self._tabs + 1,
		Parent = self._sidebar,
	}, { corner(8), tab._marker, tab._label })
	self:_onAccent(function(color)
		tab._marker.BackgroundColor3 = color
		tab._button.BackgroundColor3 = color
	end)
	if options.Icon then
		make("ImageLabel", {
			Name = "Icon",
			Image = options.Icon,
			ImageColor3 = Theme.Text,
			BackgroundTransparency = 1,
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 13, 0.5, 0),
			Size = UDim2.fromOffset(17, 17),
			Parent = tab._button,
		})
	end

	tab._page = make("ScrollingFrame", {
		Name = options.Title,
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ScrollBarThickness = 3,
		ScrollBarImageColor3 = Theme.Line,
		ScrollBarImageTransparency = 0.75,
		Visible = false,
		Parent = self._pages,
	}, {
		list(16),
		-- One pixel at the edges, or the scrolling frame clips the row outlines.
		make("UIPadding", {
			PaddingLeft = UDim.new(0, 1),
			PaddingRight = UDim.new(0, 9),
			PaddingTop = UDim.new(0, 1),
			PaddingBottom = UDim.new(0, 14),
		}),
	})

	self:_connect(tab._button.Activated, function()
		self:SelectTab(tab)
	end)
	table.insert(self._tabs, tab)
	if #self._tabs == 1 then
		self:SelectTab(tab)
	end
	return tab
end

---------------------------------------------------------------------------
-- Config
---------------------------------------------------------------------------

function Window:ExportConfig(): string
	local values = {}
	for flag, element in self.Flags do
		values[flag] = element:_encode()
	end
	return HttpService:JSONEncode(values)
end

function Window:ImportConfig(json: string): boolean
	local ok, values = pcall(HttpService.JSONDecode, HttpService, json)
	if not ok or type(values) ~= "table" then
		return false
	end
	for flag, raw in values do
		local element = self.Flags[flag]
		if element then
			-- A value saved by an older version of a script may no longer fit.
			local loaded, problem = pcall(element._decode, element, raw)
			if not loaded then
				warn(`[Ather] Skipped saved value for "{flag}": {problem}`)
			end
		end
	end
	return true
end

function Window:_configPath(name: string): string
	assert(name:match("^[%w_%- ]+$"), "Config names can only use letters, numbers, spaces, - and _")
	return `{self._folder}/{name}.json`
end

-- Both return false where the environment has no file functions, such as Studio.
function Window:SaveConfig(name: string): boolean
	local path = self:_configPath(name)
	if not ensureFolder(self._folder) then
		return false
	end
	writefile(path, self:ExportConfig())
	return true
end

function Window:LoadConfig(name: string): boolean
	local path = self:_configPath(name)
	if not (readfile and isfile and isfile(path)) then
		return false
	end
	return self:ImportConfig(readfile(path))
end

-- Loads the config with this name, then saves to it shortly after every change.
-- Call it once every control has been added.
function Window:AutoSave(name: string)
	self:LoadConfig(name)
	self._autoSave = name
end

function Window:_changed()
	if not self._autoSave or self._savePending then
		return
	end
	-- Waits a second, so dragging a slider writes one file and not hundreds.
	self._savePending = true
	task.delay(1, function()
		self:_flushSave()
	end)
end

function Window:_flushSave()
	if self._savePending then
		self._savePending = false
		self:SaveConfig(self._autoSave)
	end
end

---------------------------------------------------------------------------
-- Sections and rows
---------------------------------------------------------------------------

function Tab:AddSection(title: string?): any
	self._order += 1
	local frame = make("Frame", {
		Name = title or "Section",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = self._order,
		Parent = self._page,
	}, { list(6) })
	if title then
		label({
			Name = "Heading",
			Text = title,
			Font = FONT_BOLD,
			TextSize = 13,
			TextColor3 = Theme.SubText,
			Size = UDim2.new(1, 0, 0, 20),
			LayoutOrder = 0,
			Parent = frame,
		})
	end
	return setmetatable({ _window = self._window, _page = self._page, _frame = frame, _order = 0 }, Section)
end

-- The shared shell: a clear card with a title, a description and room on the
-- right for a control. `reserve` is how many pixels that control needs.
function Section:_row(options: { [string]: any }, reserve: number)
	self._order += 1
	local described = options.Description ~= nil
	local height = if described then 54 else 40
	local header = make("TextButton", {
		Name = "Header",
		Text = "",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, height),
		LayoutOrder = 1,
	}, {
		label({
			Name = "Title",
			Text = options.Title,
			Font = FONT_MEDIUM,
			TextSize = 15,
			Position = UDim2.fromOffset(14, if described then 9 else 0),
			Size = UDim2.new(1, -28 - reserve, 0, if described then 18 else height),
		}),
	})
	if described then
		label({
			Name = "Description",
			Text = options.Description,
			TextSize = 13,
			TextColor3 = Theme.SubText,
			Position = UDim2.fromOffset(14, 28),
			Size = UDim2.new(1, -28 - reserve, 0, 16),
			Parent = header,
		})
	end
	local row = make("Frame", {
		Name = options.Title,
		BackgroundColor3 = Theme.Surface,
		BackgroundTransparency = Theme.SurfaceTransparency,
		Size = UDim2.fromScale(1, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = self._order,
		Parent = self._frame,
	}, { corner(9), stroke(0.92), list(0), header })

	self._window:_connect(header.MouseEnter, function()
		tween(row, FAST, { BackgroundTransparency = Theme.SurfaceHover })
	end)
	self._window:_connect(header.MouseLeave, function()
		tween(row, FAST, { BackgroundTransparency = Theme.SurfaceTransparency })
	end)
	return row, header
end

-- Gives a row an area underneath that opens and closes when the row is clicked.
-- Returns the area to put things in, and functions to open it and set its height.
function Section:_expandable(row: any, header: any, height: number)
	local chevron = make("Frame", {
		Name = "Chevron",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -14, 0.5, 0),
		Size = UDim2.fromOffset(10, 10),
		Parent = header,
	})
	for side = -1, 1, 2 do
		make("Frame", {
			BackgroundColor3 = Theme.SubText,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, side * 2, 0.5, 0),
			Size = UDim2.fromOffset(7, 2),
			Rotation = side * -45,
			Parent = chevron,
		}, { corner(1) })
	end
	local content = make("Frame", {
		Name = "Content",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, height),
	})
	local body = make("Frame", {
		Name = "Body",
		BackgroundTransparency = 1,
		ClipsDescendants = true,
		Size = UDim2.fromScale(1, 0),
		LayoutOrder = 2,
		Visible = false,
		Parent = row,
	}, { content })
	local isOpen = false
	local function setOpen(open: boolean)
		isOpen = open
		body.Visible = true
		tween(body, SMOOTH, { Size = UDim2.new(1, 0, 0, if open then height else 0) })
		tween(chevron, SMOOTH, { Rotation = if open then 180 else 0 })
		if not open then
			task.delay(SMOOTH.Time, function()
				-- Still closed, unless it was clicked again meanwhile.
				body.Visible = isOpen
			end)
		end
	end
	local function setHeight(newHeight: number)
		height = newHeight
		content.Size = UDim2.new(1, 0, 0, height)
		if isOpen then
			body.Size = content.Size
		end
	end
	self._window:_connect(header.Activated, function()
		setOpen(not isOpen)
	end)
	return content, setOpen, setHeight
end

-- Builds the object handed back to the script. `apply` cleans up and draws a new
-- value and returns what was stored.
function Section:_element(options: { [string]: any }, initial: any, apply: (any) -> any): any
	local window = self._window
	local element = { Flag = options.Flag, _listeners = {} } :: any
	function element:Set(value)
		self.Value = apply(value)
		fire(options.Callback, self.Value)
		for _, listener in self._listeners do
			fire(listener, self.Value)
		end
		if options.Flag then
			window:_changed()
		end
	end
	function element:OnChanged(callback)
		table.insert(self._listeners, callback)
	end
	function element:_encode()
		return self.Value
	end
	function element:_decode(raw)
		self:Set(raw)
	end
	element.Value = apply(initial)
	if options.Flag then
		assert(self._window.Flags[options.Flag] == nil, `Flag "{options.Flag}" is already in use`)
		self._window.Flags[options.Flag] = element
	end
	return element
end

---------------------------------------------------------------------------
-- Controls
---------------------------------------------------------------------------

function Section:AddLabel(text: string): any
	self._order += 1
	local object = label({
		Name = "Label",
		Text = text,
		TextColor3 = Theme.SubText,
		TextTruncate = Enum.TextTruncate.None,
		TextWrapped = true,
		Size = UDim2.fromScale(1, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = self._order,
		Parent = self._frame,
	})
	return {
		Set = function(_, value: string)
			object.Text = value
		end,
	}
end

function Section:AddButton(options: { [string]: any })
	local _, header = self:_row(options, 24)
	local arrow = make("Frame", {
		Name = "Arrow",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -14, 0.5, 0),
		Size = UDim2.fromOffset(10, 10),
		Parent = header,
	})
	for side = -1, 1, 2 do
		make("Frame", {
			BackgroundColor3 = Theme.SubText,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, 0, 0.5, side * 2),
			Size = UDim2.fromOffset(7, 2),
			Rotation = side * -45,
			Parent = arrow,
		}, { corner(1) })
	end
	self._window:_connect(header.Activated, function()
		fire(options.Callback)
	end)
end

function Section:AddToggle(options: { [string]: any }): any
	local window = self._window
	local _, header = self:_row(options, 48)
	local knob = make("Frame", {
		Name = "Knob",
		BackgroundColor3 = Color3.new(1, 1, 1),
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 3, 0.5, 0),
		Size = UDim2.fromOffset(14, 14),
	}, { corner(7) })
	local switch = make("Frame", {
		Name = "Switch",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -14, 0.5, 0),
		Size = UDim2.fromOffset(36, 20),
		Parent = header,
	}, { corner(10), knob })

	local element
	local function draw(on: boolean)
		tween(switch, FAST, {
			BackgroundColor3 = if on then window.Accent else Theme.Surface,
			BackgroundTransparency = if on then 0 else 0.86,
		})
		tween(knob, FAST, {
			Position = if on then UDim2.new(1, -17, 0.5, 0) else UDim2.new(0, 3, 0.5, 0),
			BackgroundTransparency = if on then 0 else 0.25,
		})
	end
	element = self:_element(options, options.Default, function(value)
		local on = value == true
		draw(on)
		return on
	end)
	window:_onAccent(function()
		draw(element.Value)
	end)
	window:_connect(header.Activated, function()
		element:Set(not element.Value)
	end)
	return element
end

function Section:AddSlider(options: { [string]: any }): any
	local window = self._window
	local min, max, step = options.Min or 0, options.Max or 100, options.Step or 1
	assert(max > min and step > 0, "A slider needs Max above Min and a Step above 0")
	-- Decimal places in Step, so 0.1 + 0.2 shows and saves as 0.3.
	local decimals = 0
	while decimals < 6 and math.abs(step * 10 ^ decimals - math.round(step * 10 ^ decimals)) > 1e-6 do
		decimals += 1
	end
	local format = `%.{decimals}f`

	local row, header = self:_row(options, 90)
	local valueLabel = label({
		Name = "Value",
		TextXAlignment = Enum.TextXAlignment.Right,
		TextColor3 = Theme.SubText,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -14, 0.5, 0),
		Size = UDim2.new(0, 84, 0, 18),
		Parent = header,
	})
	local fill = make("Frame", { Name = "Fill", Size = UDim2.fromScale(0, 1) }, { corner(2) })
	local knob = make("Frame", {
		Name = "Knob",
		BackgroundColor3 = Color3.new(1, 1, 1),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(12, 12),
		ZIndex = 2,
	}, { corner(6) })
	local track = make("Frame", {
		Name = "Track",
		BackgroundColor3 = Theme.Surface,
		BackgroundTransparency = 0.86,
		Position = UDim2.fromOffset(14, 4),
		Size = UDim2.new(1, -28, 0, 4),
	}, { corner(2), fill, knob })
	local hitbox = make("TextButton", {
		Name = "Hitbox",
		Text = "",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 20),
		LayoutOrder = 2,
		Parent = row,
	}, { track })
	window:_onAccent(function(color)
		fill.BackgroundColor3 = color
	end)

	local element = self:_element(options, options.Default or min, function(value)
		value = assert(tonumber(value), "Slider values must be numbers")
		local snapped = min + math.round((value - min) / step) * step
		-- Adding 0 turns -0 into 0.
		local clean = tonumber(string.format(format, math.clamp(snapped, min, max))) :: any + 0
		local alpha = (clean - min) / (max - min)
		tween(fill, FAST, { Size = UDim2.fromScale(alpha, 1) })
		tween(knob, FAST, { Position = UDim2.fromScale(alpha, 0.5) })
		valueLabel.Text = string.format(format, clean) .. (options.Suffix or "")
		return clean
	end)
	window:_bindDrag(hitbox, function(position)
		local alpha = math.clamp((position.X - track.AbsolutePosition.X) / track.AbsoluteSize.X, 0, 1)
		local before = element.Value
		local snapped = min + math.round((max - min) * alpha / step) * step
		if math.abs(math.clamp(snapped, min, max) - before) > step * 1e-3 then
			element:Set(snapped)
		end
	end, function()
		self._page.ScrollingEnabled = false
	end, function()
		self._page.ScrollingEnabled = true
	end)
	return element
end

function Section:AddDropdown(options: { [string]: any }): any
	local window = self._window
	local multi = options.Multi == true
	local choices: { string } = {}
	local buttons: { [string]: any } = {}

	local row, header = self:_row(options, 190)
	local valueLabel = label({
		Name = "Value",
		TextXAlignment = Enum.TextXAlignment.Right,
		TextColor3 = Theme.SubText,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -34, 0.5, 0),
		Size = UDim2.new(0, 164, 0, 18),
		Parent = header,
	})
	local body, setOpen, setHeight = self:_expandable(row, header, 0)
	local scroller = make("ScrollingFrame", {
		Name = "Options",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(8, 0),
		Size = UDim2.new(1, -16, 1, -8),
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ScrollBarThickness = 3,
		ScrollBarImageColor3 = Theme.Line,
		ScrollBarImageTransparency = 0.75,
		Parent = body,
	}, { list(2) })

	local element
	local function isChosen(value: any, choice: string): boolean
		if multi then
			return table.find(value, choice) ~= nil
		end
		return value == choice
	end
	local function draw(value: any)
		if multi then
			valueLabel.Text = if #value > 0 then table.concat(value, ", ") else "None"
		else
			valueLabel.Text = value or "None"
		end
		for choice, button in buttons do
			local chosen = isChosen(value, choice)
			button.BackgroundTransparency = if chosen then 0.8 else 1
			button.Title.TextColor3 = if chosen then Theme.Text else Theme.SubText
		end
	end
	-- Keeps only real options. Multi values follow the order of the list.
	local function clean(value: any): any
		if multi then
			local wanted, kept = if type(value) == "table" then value else {}, {}
			for _, choice in choices do
				if table.find(wanted, choice) then
					table.insert(kept, choice)
				end
			end
			return kept
		end
		return if table.find(choices, value) then value else nil
	end
	local function build(newChoices: { string })
		for _, button in buttons do
			button:Destroy()
		end
		table.clear(buttons)
		choices = table.clone(newChoices)
		for index, choice in choices do
			assert(type(choice) == "string" and not buttons[choice], "Dropdown options must be unique strings")
			local button = make("TextButton", {
				Name = "Option",
				Text = "",
				BackgroundColor3 = window.Accent,
				BackgroundTransparency = 1,
				Size = UDim2.new(1, 0, 0, 28),
				LayoutOrder = index,
				Parent = scroller,
			}, {
				corner(6),
				label({
					Name = "Title",
					Text = choice,
					Position = UDim2.fromOffset(8, 0),
					Size = UDim2.new(1, -16, 1, 0),
				}),
			})
			buttons[choice] = button
			-- Not tracked by the window: destroying the button disconnects it.
			button.Activated:Connect(function()
				if not multi then
					element:Set(choice)
					setOpen(false)
					return
				end
				local value = table.clone(element.Value)
				local at = table.find(value, choice)
				if at then
					table.remove(value, at)
				else
					table.insert(value, choice)
				end
				element:Set(value)
			end)
		end
		setHeight(math.min(#choices, 6) * 30 + 6)
	end

	build(options.Options or {})
	element = self:_element(options, options.Default, function(value)
		local result = clean(value)
		draw(result)
		return result
	end)
	function element:SetOptions(newChoices)
		build(newChoices)
		self:Set(self.Value)
	end
	window:_onAccent(function(color)
		for _, button in buttons do
			button.BackgroundColor3 = color
		end
	end)
	return element
end

function Section:AddInput(options: { [string]: any }): any
	local _, header = self:_row(options, 172)
	local box = textBox({
		Name = "Box",
		Text = "",
		PlaceholderText = options.Placeholder or "",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -14, 0.5, 0),
		Size = UDim2.fromOffset(160, 26),
		Parent = header,
	})
	local element
	element = self:_element(options, options.Default or "", function(value)
		local text = tostring(value)
		if options.Numeric and text ~= "" and not tonumber(text) then
			text = if element then element.Value else ""
		end
		box.Text = text
		return text
	end)
	self._window:_connect(box.FocusLost, function()
		if box.Text ~= element.Value then
			element:Set(box.Text)
		end
	end)
	return element
end

-- Callback runs each time the key is pressed; OnChanged runs when it is rebound.
function Section:AddKeybind(options: { [string]: any }): any
	local window = self._window
	local _, header = self:_row(options, 112)
	local keyLabel = label({
		Name = "Key",
		Font = FONT_MEDIUM,
		TextSize = 13,
		TextXAlignment = Enum.TextXAlignment.Center,
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 0.72,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -14, 0.5, 0),
		Size = UDim2.fromOffset(100, 26),
		Parent = header,
	})
	corner(6).Parent = keyLabel
	stroke().Parent = keyLabel

	local element = self:_element({ Flag = options.Flag }, options.Default, function(key)
		keyLabel.Text = if key then key.Name else "None"
		return key
	end)
	function element:_encode()
		return if self.Value then self.Value.Name else ""
	end
	function element:_decode(raw)
		self:Set(if raw == "" then nil else (Enum.KeyCode :: any)[raw])
	end

	local listening = false
	window:_connect(header.Activated, function()
		listening = true
		window._capturing = true
		keyLabel.Text = "Press a key"
	end)
	window:_connect(UserInputService.InputBegan, function(input, processed)
		if listening then
			if input.UserInputType == Enum.UserInputType.Keyboard then
				listening = false
				-- Released a moment later, so the same press can't also hide the window.
				task.defer(function()
					window._capturing = false
				end)
				local clear = input.KeyCode == Enum.KeyCode.Escape or input.KeyCode == Enum.KeyCode.Backspace
				element:Set(if clear then nil else input.KeyCode)
			end
		elseif not processed and not window._capturing and element.Value and input.KeyCode == element.Value then
			fire(options.Callback)
		end
	end)
	return element
end

function Section:AddColorPicker(options: { [string]: any }): any
	local window = self._window
	local row, header = self:_row(options, 60)
	local swatch = make("Frame", {
		Name = "Swatch",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -36, 0.5, 0),
		Size = UDim2.fromOffset(30, 18),
		Parent = header,
	}, { corner(5), stroke(0.8) })
	local body = self:_expandable(row, header, 140)

	local function handle(): any
		return make("Frame", {
			Name = "Handle",
			BackgroundColor3 = Color3.new(1, 1, 1),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Size = UDim2.fromOffset(10, 10),
			ZIndex = 5,
		}, { corner(5), make("UIStroke", { Color = Color3.new(0, 0, 0), Transparency = 0.5 }) })
	end
	local fieldHandle, hueHandle = handle(), handle()
	local field = make("TextButton", {
		Name = "Field",
		Text = "",
		Position = UDim2.fromOffset(14, 6),
		Size = UDim2.new(1, -150, 1, -20),
		Parent = body,
	}, {
		corner(6),
		make("Frame", { Name = "White", BackgroundColor3 = Color3.new(1, 1, 1), Size = UDim2.fromScale(1, 1) }, {
			corner(6),
			make("UIGradient", { Transparency = NumberSequence.new(0, 1) }),
		}),
		make("Frame", {
			Name = "Black",
			BackgroundColor3 = Color3.new(0, 0, 0),
			Size = UDim2.fromScale(1, 1),
			ZIndex = 2,
		}, {
			corner(6),
			make("UIGradient", { Transparency = NumberSequence.new(1, 0), Rotation = 90 }),
		}),
		fieldHandle,
	})
	local rainbow = {}
	for index = 0, 6 do
		table.insert(rainbow, ColorSequenceKeypoint.new(index / 6, Color3.fromHSV(index / 6 % 1, 1, 1)))
	end
	local hueBar = make("TextButton", {
		Name = "Hue",
		Text = "",
		BackgroundColor3 = Color3.new(1, 1, 1),
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -14, 0, 10),
		Size = UDim2.fromOffset(110, 12),
		Parent = body,
	}, { corner(6), make("UIGradient", { Color = ColorSequence.new(rainbow) }), hueHandle })
	local hexBox = textBox({
		Name = "Hex",
		Text = "",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -14, 0, 36),
		Size = UDim2.fromOffset(110, 26),
		Parent = body,
	})

	-- Kept apart from the colour: greys have no hue, and black has no saturation.
	local hue, saturation, brightness = 0, 0, 1
	local picking = false
	local element = self:_element(options, options.Default or Color3.new(1, 1, 1), function(color)
		assert(typeof(color) == "Color3", "Colour values must be a Color3")
		if not picking then
			local h, s, v = color:ToHSV()
			hue = if s > 0 and v > 0 then h else hue
			saturation = if v > 0 then s else saturation
			brightness = v
		end
		swatch.BackgroundColor3 = color
		field.BackgroundColor3 = Color3.fromHSV(hue, 1, 1)
		fieldHandle.Position = UDim2.fromScale(saturation, 1 - brightness)
		hueHandle.Position = UDim2.fromScale(hue, 0.5)
		hexBox.Text = toHex(color)
		return color
	end)
	function element:_encode()
		return toHex(self.Value)
	end
	function element:_decode(raw)
		self:Set(assert(fromHex(raw), "not a hex colour"))
	end

	local function pick()
		picking = true
		element:Set(Color3.fromHSV(hue, saturation, brightness))
		picking = false
	end
	local function ratio(object: GuiObject, position: Vector3): (number, number)
		local offset = Vector2.new(position.X, position.Y) - object.AbsolutePosition
		return math.clamp(offset.X / object.AbsoluteSize.X, 0, 1), math.clamp(offset.Y / object.AbsoluteSize.Y, 0, 1)
	end
	local function lock()
		self._page.ScrollingEnabled = false
	end
	local function unlock()
		self._page.ScrollingEnabled = true
	end
	window:_bindDrag(field, function(position)
		local x, y = ratio(field, position)
		saturation, brightness = x, 1 - y
		pick()
	end, lock, unlock)
	window:_bindDrag(hueBar, function(position)
		hue = (ratio(hueBar, position))
		pick()
	end, lock, unlock)
	window:_connect(hexBox.FocusLost, function()
		local color = fromHex(hexBox.Text)
		if color then
			element:Set(color)
		else
			hexBox.Text = toHex(element.Value)
		end
	end)
	return element
end

---------------------------------------------------------------------------
-- Entry point
---------------------------------------------------------------------------

function Ather:CreateWindow(options: { [string]: any }?): any
	local settings: { [string]: any } = options or {}
	local size: Vector2 = settings.Size or Vector2.new(620, 420)
	local window = setmetatable({
		Accent = settings.Accent or Theme.Accent,
		Acrylic = settings.Acrylic or "Glass",
		ToggleKey = settings.ToggleKey or Enum.KeyCode.RightShift,
		Visible = false,
		Flags = {},
		_minSize = (settings.MinSize or Vector2.new(480, 300)):Min(size),
		_parent = settings.Parent,
		_folder = settings.ConfigFolder or "Ather",
		_closeListeners = { settings.OnDestroy },
		_tabs = {},
		_connections = {},
		_accentListeners = {},
	}, Window) :: any
	window._gui = createGui("Ather", 100)

	local function topButton(name: string, offset: number, bars: { number }): any
		local button = make("TextButton", {
			Name = name,
			Text = "",
			BackgroundColor3 = Theme.Surface,
			BackgroundTransparency = 1,
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, offset, 0.5, 0),
			Size = UDim2.fromOffset(28, 28),
		}, { corner(7) })
		for _, rotation in bars do
			make("Frame", {
				BackgroundColor3 = Theme.SubText,
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromOffset(12, 2),
				Rotation = rotation,
				Parent = button,
			}, { corner(1) })
		end
		window:_connect(button.MouseEnter, function()
			tween(button, FAST, { BackgroundTransparency = 0.9 })
		end)
		window:_connect(button.MouseLeave, function()
			tween(button, FAST, { BackgroundTransparency = 1 })
		end)
		return button
	end
	local hideButton = topButton("Hide", -46, { 0 })
	local closeButton = topButton("Close", -14, { 45, -45 })

	local topbar = make("Frame", {
		Name = "Topbar",
		BackgroundTransparency = 1,
		Active = true,
		Size = UDim2.new(1, 0, 0, 52),
		ZIndex = 2,
	}, {
		label({
			Name = "Title",
			Text = settings.Title or "Ather",
			Font = FONT_BOLD,
			TextSize = 17,
			Position = UDim2.fromOffset(20, 0),
			Size = UDim2.new(0, 148, 1, 0),
		}),
		label({
			Name = "Subtitle",
			Text = settings.Subtitle or "",
			TextColor3 = Theme.SubText,
			Position = UDim2.fromOffset(176, 0),
			Size = UDim2.new(1, -270, 1, 0),
		}),
		hideButton,
		closeButton,
	})

	window._sidebar = make("ScrollingFrame", {
		Name = "Sidebar",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(12, 52),
		Size = UDim2.new(0, 148, 1, -66),
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ScrollBarThickness = 0,
		ZIndex = 2,
	}, { list(4) })
	window._pages = make("Frame", {
		Name = "Pages",
		BackgroundTransparency = 1,
		ClipsDescendants = true,
		Position = UDim2.fromOffset(175, 52),
		Size = UDim2.new(1, -183, 1, -53),
		ZIndex = 2,
	})
	window._surface = createSurface("Window", size, function()
		return window.Acrylic
	end, {
		make("Frame", {
			Name = "Divider",
			BackgroundColor3 = Theme.Line,
			BackgroundTransparency = 0.92,
			Position = UDim2.fromOffset(167, 52),
			Size = UDim2.new(0, 1, 1, -66),
			ZIndex = 2,
		}),
		topbar,
		window._sidebar,
		window._pages,
	})
	window._root = window._surface.Root
	window._root.Parent = window._gui
	if settings.Resizable ~= false then
		window:_addGrip()
	end

	-- Phones have no toggle key, so they get a small button while the window is hidden.
	if UserInputService.TouchEnabled then
		window._reopen = make("TextButton", {
			Name = "Reopen",
			Text = settings.Title or "Ather",
			Font = FONT_BOLD,
			TextSize = 14,
			TextColor3 = Theme.Text,
			BackgroundColor3 = Theme.Popup,
			BackgroundTransparency = 0.2,
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, 12),
			Size = UDim2.fromOffset(120, 34),
			Visible = false,
			Parent = window._gui,
		}, { corner(17), stroke() })
		window:_connect(window._reopen.Activated, function()
			window:SetVisible(true)
		end)
	end

	local dragFrom, positionFrom = Vector3.zero, UDim2.new()
	window:_bindDrag(topbar, function(position)
		local delta = position - dragFrom
		local bounds = window._gui.AbsoluteSize / 2
		-- The centre stays on screen, so the window can't be lost.
		window._root.Position = UDim2.new(
			0.5,
			math.clamp(positionFrom.X.Offset + delta.X, -bounds.X, bounds.X),
			0.5,
			math.clamp(positionFrom.Y.Offset + delta.Y, -bounds.Y, bounds.Y)
		)
	end, function(position)
		dragFrom, positionFrom = position, window._root.Position
	end)

	window:_connect(hideButton.Activated, function()
		window:SetVisible(false)
	end)
	window:_connect(closeButton.Activated, function()
		window:Destroy()
	end)
	window:_connect(UserInputService.InputBegan, function(input, processed)
		if not processed and not window._capturing and input.KeyCode == window.ToggleKey then
			window:Toggle()
		end
	end)
	window:_connect(window._gui:GetPropertyChangedSignal("AbsoluteSize"), function()
		window._surface:Refresh()
	end)

	window._gui.Parent = settings.Parent or resolveParent()
	if settings.Visible ~= false then
		window:SetVisible(true)
	end
	return window
end

-- Opens one menu whose contents depend on the game being played. `Games` maps a
-- universe id or place id to a function(Window, Game) that adds that game's tabs.
-- Each game keeps its own saved settings. Yields until the menu is ready.
function Ather:LoadGame(options: { [string]: any }): any
	-- Running the script again replaces the menu instead of stacking a second one.
	local shared: any = if getgenv then getgenv() else {}
	if shared.AtherHub then
		shared.AtherHub:Destroy()
		shared.AtherHub = nil
		task.wait(CLOSE.Time + 0.05)
	end

	local loader = self:CreateLoader(options)
	while not loader.Game do
		task.wait()
	end
	local current = loader.Game
	local games = options.Games or {}
	-- A place id wins, so one place inside a game can have its own module.
	local module = games[current.PlaceId] or games[current.UniverseId]
	current.Supported = module ~= nil
	loader:Set(0.4, if module then `Loading {current.Name}` else "Loading the default menu")

	local settings = table.clone(options)
	settings.Subtitle = options.Subtitle or current.Name
	settings.ConfigFolder = `{options.ConfigFolder or "Ather"}/games/{current.UniverseId}`
	settings.Visible = false
	local window = self:CreateWindow(settings)
	shared.AtherHub = window

	-- One broken module shouldn't take the rest of the menu down with it.
	local failed = false
	for _, build in { module or options.Default or false, options.Shared or false } do
		if build then
			local ok, problem = pcall(build, window, current)
			if not ok then
				failed = true
				warn(`[Ather] A module for {current.Name} failed: {problem}`)
			end
		end
	end
	if failed then
		-- Saving now would drop the settings of whatever didn't load.
		window:LoadConfig("settings")
	else
		window:AutoSave("settings")
	end

	loader:Finish()
	window:SetVisible(true)
	if failed then
		window:Notify({ Type = "Error", Title = "Part of the menu didn't load", Content = "The console has the details." })
	end
	return window
end

return Ather
