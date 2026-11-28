--!strict
-- UIKit: shared client UI building blocks for BUILD A STREAMER.
-- Modal manager (dim backdrop, pop-in, single-modal stack), toast queue, timer bar, and press/hover feedback.

local TweenService = game:GetService("TweenService")

local UIKit = {}

UIKit.Theme = {
	Panel = Color3.fromRGB(15, 19, 30),
	PanelLight = Color3.fromRGB(26, 32, 50),
	Stroke = Color3.fromRGB(70, 86, 128),
	Text = Color3.new(1, 1, 1),
	SubText = Color3.fromRGB(180, 192, 222),
	Gold = Color3.fromRGB(255, 206, 52),
	Green = Color3.fromRGB(46, 204, 96),
	Red = Color3.fromRGB(235, 52, 72),
	Blue = Color3.fromRGB(66, 140, 255),
}

local FAST = TweenInfo.new(0.08, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local BACK = TweenInfo.new(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
local POP = TweenInfo.new(0.26, Enum.EasingStyle.Back, Enum.EasingDirection.Out)

function UIKit.Corner(parent: GuiObject, radius: number): UICorner
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = parent
	return c
end

-- Top-to-bottom shading. UIGradient multiplies the element's colors, so white -> grey darkens the bottom.
function UIKit.Shade(parent: GuiObject, bottomBrightness: number?)
	local b = bottomBrightness or 0.72
	local g = Instance.new("UIGradient")
	g.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.new(b, b, b))
	g.Rotation = 90
	g.Parent = parent
end

-- Hover grow + press squish on any GuiButton. Opt out with the attribute UIKitNoFx = true.
function UIKit.AttachFeedback(btn: GuiButton)
	if btn:GetAttribute("UIKitFx") or btn:GetAttribute("UIKitNoFx") then
		return
	end
	btn:SetAttribute("UIKitFx", true)
	local scale = Instance.new("UIScale")
	scale.Name = "FeedbackScale"
	scale.Parent = btn
	btn.MouseEnter:Connect(function()
		TweenService:Create(scale, BACK, { Scale = 1.04 }):Play()
	end)
	btn.MouseLeave:Connect(function()
		TweenService:Create(scale, BACK, { Scale = 1 }):Play()
	end)
	btn.MouseButton1Down:Connect(function()
		TweenService:Create(scale, FAST, { Scale = 0.93 }):Play()
	end)
	btn.MouseButton1Up:Connect(function()
		TweenService:Create(scale, BACK, { Scale = 1 }):Play()
	end)
end

function UIKit.AutoFeedback(root: Instance)
	for _, d in ipairs(root:GetDescendants()) do
		if d:IsA("GuiButton") then
			UIKit.AttachFeedback(d)
		end
	end
	root.DescendantAdded:Connect(function(d)
		if d:IsA("GuiButton") then
			task.defer(UIKit.AttachFeedback, d)
		end
	end)
end

--------------------------------------------------------------------------------
-- Modal manager: one modal at a time, dim backdrop (click to close), pop-in tween, optional OnClose.
--------------------------------------------------------------------------------
export type ModalManager = {
	Current: GuiObject?,
	Register: (self: ModalManager, frame: GuiObject) -> (),
	SetOnClose: (self: ModalManager, frame: GuiObject, callback: () -> ()) -> (),
	Open: (self: ModalManager, frame: GuiObject) -> (),
	Close: (self: ModalManager) -> (),
	Toggle: (self: ModalManager, frame: GuiObject) -> (),
}

function UIKit.NewModalManager(screenGui: ScreenGui): ModalManager
	local backdrop = Instance.new("TextButton")
	backdrop.Name = "ModalBackdrop"
	backdrop.Text = ""
	backdrop.AutoButtonColor = false
	backdrop:SetAttribute("UIKitNoFx", true)
	backdrop.Size = UDim2.fromScale(1, 1)
	backdrop.BackgroundColor3 = Color3.new(0, 0, 0)
	backdrop.BackgroundTransparency = 1
	backdrop.BorderSizePixel = 0
	backdrop.Visible = false
	backdrop.ZIndex = 24
	backdrop.Parent = screenGui

	local scales: { [GuiObject]: UIScale } = {}
	local closeCallbacks: { [GuiObject]: () -> () } = {}

	local manager = {} :: ModalManager
	manager.Current = nil

	function manager.Register(_self: ModalManager, frame: GuiObject)
		frame.AnchorPoint = Vector2.new(0.5, 0.5)
		frame.Position = UDim2.fromScale(0.5, 0.5)
		frame.Visible = false
		local s = Instance.new("UIScale")
		s.Name = "ModalScale"
		s.Parent = frame
		scales[frame] = s
	end

	function manager.SetOnClose(_self: ModalManager, frame: GuiObject, callback: () -> ())
		closeCallbacks[frame] = callback
	end

	function manager.Close(self: ModalManager)
		local f = self.Current
		if not f then
			return
		end
		self.Current = nil
		f.Visible = false
		TweenService:Create(backdrop, TweenInfo.new(0.15), { BackgroundTransparency = 1 }):Play()
		task.delay(0.16, function()
			if not self.Current then
				backdrop.Visible = false
			end
		end)
		local cb = closeCallbacks[f]
		if cb then
			-- Deferred so a callback that opens another modal never interleaves with the current Open/Close.
			task.defer(cb)
		end
	end

	function manager.Open(self: ModalManager, frame: GuiObject)
		if self.Current == frame then
			return
		end
		if self.Current then
			self:Close()
		end
		self.Current = frame
		backdrop.Visible = true
		TweenService:Create(backdrop, TweenInfo.new(0.18), { BackgroundTransparency = 0.45 }):Play()
		frame.Visible = true
		local s = scales[frame]
		if s then
			s.Scale = 0.85
			TweenService:Create(s, POP, { Scale = 1 }):Play()
		end
	end

	function manager.Toggle(self: ModalManager, frame: GuiObject)
		if self.Current == frame then
			self:Close()
		else
			self:Open(frame)
		end
	end

	backdrop.Activated:Connect(function()
		manager:Close()
	end)

	return manager
end

--------------------------------------------------------------------------------
-- Toast queue: stacked pop-in notifications under the Roblox topbar, max 3 visible.
--------------------------------------------------------------------------------
export type Toaster = {
	Push: (self: Toaster, message: string, accent: Color3?) -> (),
}

function UIKit.NewToaster(screenGui: ScreenGui): Toaster
	local holder = Instance.new("Frame")
	holder.Name = "ToastHolder"
	holder.Size = UDim2.new(0, 500, 0, 140)
	holder.Position = UDim2.new(0.5, -250, 0, 62)
	holder.BackgroundTransparency = 1
	holder.ZIndex = 35
	holder.Parent = screenGui

	local layout = Instance.new("UIListLayout")
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 6)
	layout.Parent = holder

	local live: { Frame } = {}
	local counter = 0

	local toaster = {} :: Toaster

	function toaster.Push(_self: Toaster, message: string, accent: Color3?)
		counter += 1
		local color = accent or UIKit.Theme.Gold

		local toast = Instance.new("Frame")
		toast.Size = UDim2.new(0, 480, 0, 38)
		toast.BackgroundColor3 = Color3.fromRGB(22, 27, 44)
		toast.BackgroundTransparency = 0.05
		toast.LayoutOrder = counter
		toast.ZIndex = 36
		toast.Parent = holder
		UIKit.Corner(toast, 10)

		local st = Instance.new("UIStroke")
		st.Color = color
		st.Thickness = 1.6
		st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		st.Parent = toast

		local accentBar = Instance.new("Frame")
		accentBar.Size = UDim2.new(0, 5, 1, -12)
		accentBar.Position = UDim2.new(0, 7, 0, 6)
		accentBar.BackgroundColor3 = color
		accentBar.BorderSizePixel = 0
		accentBar.ZIndex = 37
		accentBar.Parent = toast
		UIKit.Corner(accentBar, 3)

		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.new(1, -28, 1, 0)
		lbl.Position = UDim2.new(0, 20, 0, 0)
		lbl.BackgroundTransparency = 1
		lbl.TextColor3 = UIKit.Theme.Text
		lbl.Font = Enum.Font.GothamBold
		lbl.TextSize = 14
		lbl.TextWrapped = true
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		lbl.Text = message
		lbl.ZIndex = 37
		lbl.Parent = toast

		local s = Instance.new("UIScale")
		s.Scale = 0.8
		s.Parent = toast
		TweenService:Create(s, POP, { Scale = 1 }):Play()

		table.insert(live, toast)
		if #live > 3 then
			local oldest = table.remove(live, 1)
			if oldest then
				oldest:Destroy()
			end
		end

		task.delay(3.2, function()
			if toast.Parent then
				TweenService:Create(s, TweenInfo.new(0.18), { Scale = 0.85 }):Play()
				TweenService:Create(toast, TweenInfo.new(0.18), { BackgroundTransparency = 1 }):Play()
				TweenService:Create(lbl, TweenInfo.new(0.18), { TextTransparency = 1 }):Play()
				task.wait(0.2)
				local idx = table.find(live, toast)
				if idx then
					table.remove(live, idx)
				end
				toast:Destroy()
			end
		end)
	end

	return toaster
end

--------------------------------------------------------------------------------
-- Draining timer bar: green -> gold -> red as it empties. Refills instantly on a new round.
--------------------------------------------------------------------------------
export type ProgressBar = {
	Root: Frame,
	Set: (self: ProgressBar, fraction: number) -> (),
}

function UIKit.NewProgressBar(parent: Instance, size: UDim2, position: UDim2): ProgressBar
	local track = Instance.new("Frame")
	track.Size = size
	track.Position = position
	track.BackgroundColor3 = Color3.fromRGB(12, 14, 22)
	track.BackgroundTransparency = 0.2
	track.BorderSizePixel = 0
	track.Parent = parent
	UIKit.Corner(track, 99)

	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = UIKit.Theme.Green
	fill.BorderSizePixel = 0
	fill.Parent = track
	UIKit.Corner(fill, 99)

	local current = 1
	local bar = {} :: ProgressBar
	bar.Root = track

	function bar.Set(_self: ProgressBar, fraction: number)
		local f = math.clamp(fraction, 0, 1)
		local color = if f > 0.5 then UIKit.Theme.Green elseif f > 0.25 then UIKit.Theme.Gold else UIKit.Theme.Red
		if f > current then
			fill.Size = UDim2.fromScale(f, 1)
			fill.BackgroundColor3 = color
		else
			-- Server ticks once per second, so drain linearly over ~1s for a smooth countdown.
			TweenService:Create(fill, TweenInfo.new(0.95, Enum.EasingStyle.Linear), {
				Size = UDim2.fromScale(f, 1),
				BackgroundColor3 = color,
			}):Play()
		end
		current = f
	end

	return bar
end

--------------------------------------------------------------------------------
-- v4 component kit (mirrors Figma "Build a Streamer UI"). Tokens live in UI/Theme.luau.
-- Everything animates through TweenService (frame-rate independent) and respects Theme.Settings.ReduceMotion.
--------------------------------------------------------------------------------
local SoundService = game:GetService("SoundService")
local TextService = game:GetService("TextService")
local Theme = require(script.Parent:WaitForChild("Theme"))
UIKit.Tokens = Theme

local function kitSound(name: string, id: string, volume: number, speed: number): Sound
	local existing = SoundService:FindFirstChild(name)
	if existing and existing:IsA("Sound") then
		return existing
	end
	local s = Instance.new("Sound")
	s.Name = name
	s.SoundId = id
	s.Volume = volume
	s.PlaybackSpeed = speed
	s.Parent = SoundService
	return s
end
local CLICK_SFX = kitSound("UIKitClick", "rbxasset://sounds/electronicpingshort.wav", 0.4, 1.25)
local HOVER_SFX = kitSound("UIKitHover", "rbxasset://sounds/button.wav", 0.12, 1.8)
local DENY_SFX = kitSound("UIKitDeny", "rbxasset://sounds/button.wav", 0.35, 0.7)

local function scaledSize(base: number): number
	return math.floor(base * Theme.Settings.TextScale + 0.5)
end

export type TextProps = {
	Text: string,
	Font: Enum.Font?,
	Size: number?,
	Color: Color3?,
	Outline: number?, -- UIStroke thickness around glyphs (chunky outlined display text)
	XAlign: Enum.TextXAlignment?,
	ZIndex: number?,
	Name: string?,
}

-- Outlined text label. Records its base size so Settings > Text Size can rescale it later.
function UIKit.Text(parent: Instance, props: TextProps): TextLabel
	local t = Instance.new("TextLabel")
	t.Name = props.Name or "Text"
	t.BackgroundTransparency = 1
	t.Font = props.Font or Theme.Font.Label
	local base = props.Size or Theme.TextSize.LabelM
	t:SetAttribute("BaseTextSize", base)
	t.TextSize = scaledSize(base)
	t.TextColor3 = props.Color or Theme.Color.Text
	t.Text = props.Text
	t.TextXAlignment = props.XAlign or Enum.TextXAlignment.Center
	t.ZIndex = props.ZIndex or 1
	t.Size = UDim2.fromScale(1, 1)
	if props.Outline and props.Outline > 0 then
		local s = Instance.new("UIStroke")
		s.Color = Theme.Color.Outline
		s.Thickness = props.Outline
		s.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
		s.LineJoinMode = Enum.LineJoinMode.Round
		s.Parent = t
	end
	t.Parent = parent
	return t
end

-- Re-applies Theme.Settings.TextScale to every UIKit.Text under root.
function UIKit.ApplyTextScale(root: Instance)
	for _, d in ipairs(root:GetDescendants()) do
		if d:IsA("TextLabel") or d:IsA("TextButton") then
			local base = d:GetAttribute("BaseTextSize")
			if type(base) == "number" then
				d.TextSize = scaledSize(base)
			end
		end
	end
end

local function outline(parent: GuiObject, thickness: number?, color: Color3?): UIStroke
	local s = Instance.new("UIStroke")
	s.Color = color or Theme.Color.Outline
	s.Thickness = thickness or Theme.Stroke.Outline
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.LineJoinMode = Enum.LineJoinMode.Round
	s.Parent = parent
	return s
end
UIKit.Outline = outline

-- Chunky panel: ink outline, rounded, optional hard drop shadow.
function UIKit.Panel(parent: Instance, size: UDim2, position: UDim2?, color: Color3?, strokeColor: Color3?): Frame
	local f = Instance.new("Frame")
	f.Size = size
	f.Position = position or UDim2.new()
	f.BackgroundColor3 = color or Theme.Color.Panel
	f.BorderSizePixel = 0
	f.Parent = parent
	UIKit.Corner(f, Theme.Radius.LG)
	outline(f, Theme.Stroke.Outline + 1, strokeColor)
	return f
end

export type ButtonProps = {
	Color: Theme.ButtonColor,
	Label: string,
	Icon: string?,
	Count: string?,
	Width: number?, -- default: fits content
	Height: number?, -- default 56 (>= 44 touch target)
	TextSize: number?,
	Parent: Instance?,
	LayoutOrder: number?,
	ZIndex: number?,
	OnActivated: (() -> ())?,
}

export type Button = {
	Root: Frame,
	Face: TextButton,
	SetLabel: (self: Button, label: string) -> (),
	SetCount: (self: Button, count: string?) -> (),
	SetEnabled: (self: Button, enabled: boolean) -> (),
	SetColor: (self: Button, color: Theme.ButtonColor) -> (),
	Activated: RBXScriptSignal,
}

-- v2 slab button (matches the reference look): rectangular, vertical gradient, thin ink border, top shine,
-- outlined label, inline count ("REROLL x3") and the icon on the right.
-- States: Default / Hover (lighter + 1.05x) / Pressed (face drops onto shadow) / Disabled (slate, no input).
function UIKit.Button(props: ButtonProps): Button
	local height = math.max(props.Height or 56, Theme.TouchMin)
	local textSize = props.TextSize or (if height >= 56 then Theme.TextSize.DisplayS else 20)
	local palette = Theme.Button[props.Color]
	local enabled = true

	local function measure(label: string, count: string?): number
		local w = TextService:GetTextSize(label, scaledSize(textSize), Theme.Font.Display, Vector2.new(1000, 100)).X
		if props.Icon then
			w += scaledSize(textSize) + Theme.Space.SM
		end
		if count and count ~= "" then
			w += TextService:GetTextSize(
				count,
				scaledSize(math.floor(textSize * 0.82)),
				Theme.Font.Display,
				Vector2.new(400, 100)
			).X + Theme.Space.SM
		end
		return math.ceil(w + Theme.Space.XL * 2 + 6)
	end

	local root = Instance.new("Frame")
	root.Name = "UIKitButton_" .. props.Label
	root.BackgroundTransparency = 1
	root.Size = UDim2.new(0, props.Width or measure(props.Label, props.Count), 0, height + Theme.Motion.PressDrop)
	root.LayoutOrder = props.LayoutOrder or 0
	local z = props.ZIndex or 1
	root.ZIndex = z

	local scale = Instance.new("UIScale")
	scale.Parent = root

	local shadow = Instance.new("Frame")
	shadow.Name = "Shadow"
	shadow.BackgroundColor3 = Theme.Color.Outline
	shadow.BorderSizePixel = 0
	shadow.Size = UDim2.new(1, 0, 0, height)
	shadow.Position = UDim2.fromOffset(0, Theme.Motion.PressDrop)
	shadow.BackgroundTransparency = 0.25
	shadow.ZIndex = z
	shadow.Parent = root
	UIKit.Corner(shadow, Theme.Radius.Button)

	local face = Instance.new("TextButton")
	face.Name = "Face"
	face.Text = ""
	face.AutoButtonColor = false
	face:SetAttribute("UIKitNoFx", true) -- this component animates itself
	face.BackgroundColor3 = palette.Base
	face.BorderSizePixel = 0
	face.Size = UDim2.new(1, 0, 0, height)
	face.Position = UDim2.fromOffset(0, 0)
	face.ZIndex = z + 1
	face.Parent = root
	UIKit.Corner(face, Theme.Radius.Button)
	local faceStroke = outline(face, 2.5)
	local faceGrad = Instance.new("UIGradient")
	faceGrad.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(196, 196, 196))
	faceGrad.Rotation = 90
	faceGrad.Parent = face

	local gloss = Instance.new("Frame")
	gloss.Name = "Gloss"
	gloss.BackgroundColor3 = Color3.new(1, 1, 1)
	gloss.BackgroundTransparency = 0.8
	gloss.BorderSizePixel = 0
	gloss.Size = UDim2.new(1, -6, 0.42, 0)
	gloss.Position = UDim2.fromOffset(3, 3)
	gloss.ZIndex = z + 1
	gloss.Parent = face
	UIKit.Corner(gloss, math.max(2, Theme.Radius.Button - 2))

	local content = Instance.new("Frame")
	content.Name = "Content"
	content.BackgroundTransparency = 1
	content.Size = UDim2.fromScale(1, 1)
	content.ZIndex = z + 2
	content.Parent = face
	local list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Horizontal
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	list.VerticalAlignment = Enum.VerticalAlignment.Center
	list.Padding = UDim.new(0, Theme.Space.SM)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = content

	if props.Icon then
		local icon = UIKit.Text(content, {
			Text = props.Icon,
			Font = Theme.Font.Display,
			Size = textSize,
			Outline = 2,
			Name = "Icon",
			ZIndex = z + 3,
		})
		icon.Size = UDim2.fromOffset(scaledSize(textSize) + 4, height)
		icon.LayoutOrder = 3 -- icon sits on the right, like the reference buttons
	end

	local label = UIKit.Text(content, {
		Text = props.Label,
		Font = Theme.Font.Display,
		Size = textSize,
		Outline = 2.5,
		Name = "Label",
		ZIndex = z + 3,
	})
	label.AutomaticSize = Enum.AutomaticSize.X
	label.Size = UDim2.fromOffset(0, height)
	label.LayoutOrder = 1

	local chip = Instance.new("Frame")
	chip.Name = "CountChip"
	chip.BackgroundColor3 = Theme.Color.Outline
	chip.BackgroundTransparency = 1 -- inline count, no pill
	chip.AutomaticSize = Enum.AutomaticSize.X
	chip.Size = UDim2.fromOffset(0, height)
	chip.LayoutOrder = 2
	chip.ZIndex = z + 3
	chip.Parent = content
	UIKit.Corner(chip, 12)
	local chipPad = Instance.new("UIPadding")
	chipPad.PaddingLeft = UDim.new(0, 0)
	chipPad.PaddingRight = UDim.new(0, 0)
	chipPad.Parent = chip
	local countLbl = UIKit.Text(chip, {
		Text = props.Count or "",
		Font = Theme.Font.Display,
		Size = math.floor(textSize * 0.82),
		Color = Theme.Color.Text,
		Outline = 2,
		Name = "Count",
		ZIndex = z + 4,
	})
	countLbl.AutomaticSize = Enum.AutomaticSize.X
	countLbl.Size = UDim2.fromScale(0, 1)
	chip.Visible = props.Count ~= nil and props.Count ~= ""

	local hovering = false
	local function restColor(): Color3
		if not enabled then
			return Theme.Color.Slot
		end
		return if hovering then palette.Base:Lerp(palette.Top, 0.35) else palette.Base
	end

	face.MouseEnter:Connect(function()
		if not enabled then
			return
		end
		hovering = true
		HOVER_SFX:Play()
		TweenService:Create(scale, Theme.Tween(Theme.Motion.HoverSeconds, Enum.EasingStyle.Back), {
			Scale = Theme.Motion.HoverScale,
		}):Play()
		TweenService:Create(face, Theme.Tween(Theme.Motion.HoverSeconds), { BackgroundColor3 = restColor() }):Play()
	end)
	face.MouseLeave:Connect(function()
		hovering = false
		TweenService:Create(scale, Theme.Tween(Theme.Motion.ReleaseSeconds, Enum.EasingStyle.Back), { Scale = 1 })
			:Play()
		TweenService:Create(face, Theme.Tween(Theme.Motion.ReleaseSeconds), {
			BackgroundColor3 = restColor(),
			Position = UDim2.fromOffset(0, 0),
		}):Play()
	end)
	face.MouseButton1Down:Connect(function()
		if not enabled then
			return
		end
		TweenService:Create(face, Theme.Tween(Theme.Motion.PressSeconds), {
			Position = UDim2.fromOffset(0, Theme.Motion.PressDrop),
			BackgroundColor3 = palette.Shade:Lerp(palette.Base, 0.5),
		}):Play()
		TweenService:Create(scale, Theme.Tween(Theme.Motion.PressSeconds), { Scale = Theme.Motion.PressScale }):Play()
	end)
	face.MouseButton1Up:Connect(function()
		TweenService:Create(face, Theme.Tween(Theme.Motion.ReleaseSeconds, Enum.EasingStyle.Back), {
			Position = UDim2.fromOffset(0, 0),
			BackgroundColor3 = restColor(),
		}):Play()
		TweenService:Create(scale, Theme.Tween(Theme.Motion.ReleaseSeconds, Enum.EasingStyle.Back), {
			Scale = if hovering then Theme.Motion.HoverScale else 1,
		}):Play()
	end)
	face.Activated:Connect(function()
		if not enabled then
			DENY_SFX:Play()
			return
		end
		CLICK_SFX:Play()
		if props.OnActivated then
			props.OnActivated()
		end
	end)

	local btn = {} :: Button
	btn.Root = root
	btn.Face = face
	btn.Activated = face.Activated

	function btn.SetLabel(_self: Button, text: string)
		label.Text = text
		if not props.Width then
			root.Size = UDim2.new(0, measure(text, if chip.Visible then countLbl.Text else nil), 0, root.Size.Y.Offset)
		end
	end
	function btn.SetCount(_self: Button, count: string?)
		chip.Visible = count ~= nil and count ~= ""
		countLbl.Text = count or ""
		if not props.Width then
			root.Size = UDim2.new(0, measure(label.Text, count), 0, root.Size.Y.Offset)
		end
	end
	function btn.SetEnabled(_self: Button, on: boolean)
		enabled = on
		face.Active = on
		face.BackgroundColor3 = restColor()
		label.TextColor3 = if on then Theme.Color.Text else Theme.Color.TextMuted
		gloss.BackgroundTransparency = if on then 0.8 else 0.94
		faceStroke.Transparency = if on then 0 else 0.3
	end
	function btn.SetColor(_self: Button, color: Theme.ButtonColor)
		palette = Theme.Button[color]
		face.BackgroundColor3 = restColor()
	end

	if props.Parent then
		root.Parent = props.Parent
	end
	return btn
end

export type ChipProps = { Icon: string, Label: string, Color: Color3?, Parent: Instance?, LayoutOrder: number? }
export type Chip = { Root: Frame, SetLabel: (self: Chip, text: string) -> () }

-- Pill chip: colored icon dot + outlined label (cash, luck, timer, trending, friends boost).
function UIKit.Chip(props: ChipProps): Chip
	local root = Instance.new("Frame")
	root.Name = "UIKitChip"
	root.BackgroundColor3 = Theme.Color.Panel
	root.AutomaticSize = Enum.AutomaticSize.X
	root.Size = UDim2.fromOffset(0, 44)
	root.LayoutOrder = props.LayoutOrder or 0
	UIKit.Corner(root, 22)
	outline(root, Theme.Stroke.Outline)
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 7)
	pad.PaddingRight = UDim.new(0, 14)
	pad.Parent = root
	local list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Horizontal
	list.VerticalAlignment = Enum.VerticalAlignment.Center
	list.Padding = UDim.new(0, Theme.Space.SM)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = root

	local dot = Instance.new("Frame")
	dot.Name = "IconDot"
	dot.Size = UDim2.fromOffset(30, 30)
	dot.BackgroundColor3 = props.Color or Theme.Button.Green.Base
	dot.LayoutOrder = 1
	dot.Parent = root
	UIKit.Corner(dot, 15)
	outline(dot, 3)
	UIKit.Text(dot, { Text = props.Icon, Size = Theme.TextSize.LabelM, Name = "Icon" })

	local label = UIKit.Text(root, {
		Text = props.Label,
		Font = Theme.Font.Label,
		Size = Theme.TextSize.LabelL,
		Outline = 2.5,
		Name = "Label",
	})
	label.AutomaticSize = Enum.AutomaticSize.X
	label.Size = UDim2.fromScale(0, 1)
	label.LayoutOrder = 2

	local chip = {} :: Chip
	chip.Root = root
	function chip.SetLabel(_self: Chip, text: string)
		label.Text = text
	end
	if props.Parent then
		root.Parent = props.Parent
	end
	return chip
end

-- Stat icon: rounded square in the stat color with an outlined glyph.
function UIKit.StatIcon(parent: Instance, statKey: string, size: number): Frame
	local meta = (Theme.Stat :: any)[statKey] or { Color = Theme.Color.Slot, Glyph = "?" }
	local f = Instance.new("Frame")
	f.Name = "StatIcon_" .. statKey
	f.Size = UDim2.fromOffset(size, size)
	f.BackgroundColor3 = meta.Color
	f.Parent = parent
	UIKit.Corner(f, math.floor(size * 0.28))
	outline(f, math.max(2, math.floor(size / 14)))
	UIKit.Text(f, { Text = meta.Glyph, Font = Theme.Font.Display, Size = math.floor(size * 0.5), Outline = 2 })
	return f
end

-- Rarity badge: unique glyph shape + rarity color (colorblind-safe).
function UIKit.RarityBadge(parent: Instance, rarity: string, size: number): TextLabel
	local t = UIKit.Text(parent, {
		Text = (Theme.RarityGlyph :: any)[rarity] or "●",
		Font = Enum.Font.GothamBlack,
		Size = size,
		Color = (Theme.Rarity :: any)[rarity] or Theme.Color.Text,
		Outline = 2,
		Name = "RarityBadge",
	})
	t.Size = UDim2.fromOffset(size + 4, size + 4)
	return t
end

export type ModalProps = { Title: string, Width: number, Height: number, TitleColor: Color3?, ZIndex: number? }
export type Modal = { Frame: Frame, Body: Frame, Title: TextLabel }

-- Modal shell v2 (reference style): orange gradient header bar with a white outlined title and a red square
-- close button, dark body underneath. Registers with the manager.
function UIKit.Modal(manager: ModalManager, screenGui: ScreenGui, props: ModalProps): Modal
	local z = props.ZIndex or 25
	local headerH = 68
	local f = Instance.new("Frame")
	f.Name = "Modal_" .. props.Title
	f.Size = UDim2.fromOffset(props.Width, props.Height)
	f.BackgroundColor3 = Color3.fromRGB(28, 26, 38)
	f.BackgroundTransparency = 0.04
	f.ZIndex = z
	f.Parent = screenGui
	UIKit.Corner(f, Theme.Radius.Button)
	outline(f, 3)

	local header = Instance.new("Frame")
	header.Name = "Header"
	header.Size = UDim2.new(1, 0, 0, headerH)
	header.BackgroundColor3 = Color3.new(1, 1, 1)
	header.ZIndex = z + 1
	header.Parent = f
	UIKit.Corner(header, Theme.Radius.Button)
	local hg = Instance.new("UIGradient")
	hg.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 120, 48)),
		ColorSequenceKeypoint.new(0.55, Color3.fromRGB(255, 92, 40)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 150, 60)),
	})
	hg.Rotation = 0
	hg.Parent = header
	local headerShine = Instance.new("Frame")
	headerShine.BackgroundColor3 = Color3.new(1, 1, 1)
	headerShine.BackgroundTransparency = 0.82
	headerShine.Size = UDim2.new(1, -6, 0.45, 0)
	headerShine.Position = UDim2.fromOffset(3, 3)
	headerShine.ZIndex = z + 1
	headerShine.Parent = header
	UIKit.Corner(headerShine, 4)

	local title = UIKit.Text(header, {
		Text = props.Title,
		Font = Theme.Font.Display,
		Size = 38,
		Color = props.TitleColor or Theme.Color.Text,
		Outline = 3.5,
		XAlign = Enum.TextXAlignment.Left,
		Name = "Title",
		ZIndex = z + 2,
	})
	title.Size = UDim2.new(1, -110, 1, 0)
	title.Position = UDim2.fromOffset(Theme.Space.XL, 0)

	local close = UIKit.Button({
		Color = "Red",
		Label = "X",
		Width = 64,
		Height = 50,
		TextSize = 30,
		ZIndex = z + 3,
		OnActivated = function()
			manager:Close()
		end,
	})
	close.Root.AnchorPoint = Vector2.new(1, 0.5)
	close.Root.Position = UDim2.new(1, -10, 0.5, -1)
	close.Root.Parent = header

	local body = Instance.new("Frame")
	body.Name = "Body"
	body.BackgroundTransparency = 1
	body.Size = UDim2.new(1, -Theme.Space.LG * 2, 1, -(headerH + Theme.Space.LG * 2))
	body.Position = UDim2.fromOffset(Theme.Space.LG, headerH + Theme.Space.LG)
	body.ZIndex = z + 1
	body.Parent = f

	manager:Register(f)
	return { Frame = f, Body = body, Title = title }
end

-- Horizontal tab strip; returns a select(name) function. The active tab is Blue, the rest slate.
function UIKit.Tabs(parent: Instance, names: { string }, onSelect: (name: string) -> ()): (name: string) -> ()
	local row = Instance.new("Frame")
	row.Name = "Tabs"
	row.BackgroundTransparency = 1
	row.AutomaticSize = Enum.AutomaticSize.X
	row.Size = UDim2.fromOffset(0, 52)
	row.Parent = parent
	local list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Horizontal
	list.Padding = UDim.new(0, Theme.Space.SM)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = row
	local buttons: { [string]: Button } = {}
	local function selectTab(name: string)
		for n, b in pairs(buttons) do
			b:SetColor(if n == name then "Blue" else "Purple")
			b.Root:SetAttribute("Selected", n == name)
		end
		onSelect(name)
	end
	for i, n in ipairs(names) do
		buttons[n] = UIKit.Button({
			Color = "Purple",
			Label = n,
			Height = 44,
			TextSize = 20,
			LayoutOrder = i,
			Parent = row,
			OnActivated = function()
				selectTab(n)
			end,
		})
	end
	return selectTab
end

--------------------------------------------------------------------------------
-- v2 lobby pieces (reference style): square icon Tile, floating FloatIcon with a price chip, SlimChip.
--------------------------------------------------------------------------------
local function pressFx(button: GuiButton, scale: UIScale)
	local hovering = false
	button.MouseEnter:Connect(function()
		hovering = true
		HOVER_SFX:Play()
		TweenService:Create(scale, Theme.Tween(Theme.Motion.HoverSeconds, Enum.EasingStyle.Back), { Scale = 1.06 })
			:Play()
	end)
	button.MouseLeave:Connect(function()
		hovering = false
		TweenService:Create(scale, Theme.Tween(Theme.Motion.ReleaseSeconds, Enum.EasingStyle.Back), { Scale = 1 })
			:Play()
	end)
	button.MouseButton1Down:Connect(function()
		TweenService:Create(scale, Theme.Tween(Theme.Motion.PressSeconds), { Scale = 0.92 }):Play()
	end)
	button.MouseButton1Up:Connect(function()
		TweenService:Create(scale, Theme.Tween(Theme.Motion.ReleaseSeconds, Enum.EasingStyle.Back), {
			Scale = if hovering then 1.06 else 1,
		}):Play()
	end)
end

local function notifBadge(parent: GuiObject, size: number, z: number): (Frame, TextLabel)
	local b = Instance.new("Frame")
	b.Name = "Badge"
	b.AnchorPoint = Vector2.new(0.5, 0.5)
	b.Position = UDim2.new(1, -4, 0, 4)
	b.Size = UDim2.fromOffset(size, size)
	b.BackgroundColor3 = Color3.fromRGB(255, 45, 85)
	b.ZIndex = z
	b.Visible = false
	b.Parent = parent
	UIKit.Corner(b, size)
	outline(b, 2.5, Color3.new(1, 1, 1))
	local t = UIKit.Text(b, { Text = "0", Size = math.floor(size * 0.6), Outline = 1.5, ZIndex = z + 1 })
	return b, t
end

export type TileProps = {
	Label: string,
	Image: string,
	Top: Color3,
	Bottom: Color3,
	Size: number,
	LayoutOrder: number?,
	Parent: Instance?,
	OnActivated: (() -> ())?,
}
export type Tile = { Root: Frame, SetBadge: (self: Tile, count: number) -> () }

-- Square icon tile: bright gradient, illustrated icon, big outlined label overlapping the bottom edge.
function UIKit.Tile(props: TileProps): Tile
	local s = props.Size
	local root = Instance.new("Frame")
	root.Name = "Tile_" .. props.Label
	root.BackgroundTransparency = 1
	root.Size = UDim2.fromOffset(s, s + 4)
	root.LayoutOrder = props.LayoutOrder or 0
	local scale = Instance.new("UIScale")
	scale.Parent = root

	local shadow = Instance.new("Frame")
	shadow.BackgroundColor3 = Theme.Color.Outline
	shadow.BackgroundTransparency = 0.35
	shadow.Size = UDim2.fromOffset(s, s)
	shadow.Position = UDim2.fromOffset(0, 4)
	shadow.Parent = root
	UIKit.Corner(shadow, Theme.Radius.Tile)

	local face = Instance.new("TextButton")
	face.Name = "Face"
	face.Text = ""
	face.AutoButtonColor = false
	face:SetAttribute("UIKitNoFx", true)
	face.BackgroundColor3 = Color3.new(1, 1, 1)
	face.Size = UDim2.fromOffset(s, s)
	face.ZIndex = 2
	face.Parent = root
	UIKit.Corner(face, Theme.Radius.Tile)
	outline(face, 3)
	local g = Instance.new("UIGradient")
	g.Color = ColorSequence.new(props.Top, props.Bottom)
	g.Rotation = 90
	g.Parent = face

	local shine = Instance.new("Frame")
	shine.BackgroundColor3 = Color3.new(1, 1, 1)
	shine.BackgroundTransparency = 0.82
	shine.Size = UDim2.new(1, -8, 0.42, 0)
	shine.Position = UDim2.fromOffset(4, 4)
	shine.ZIndex = 2
	shine.Parent = face
	UIKit.Corner(shine, Theme.Radius.Tile - 3)

	local icon = Instance.new("ImageLabel")
	icon.Name = "Icon"
	icon.BackgroundTransparency = 1
	icon.Image = props.Image
	icon.ScaleType = Enum.ScaleType.Fit
	icon.AnchorPoint = Vector2.new(0.5, 0)
	icon.Size = UDim2.fromScale(0.84, 0.84)
	icon.Position = UDim2.new(0.5, 0, 0, 1)
	icon.ZIndex = 3
	icon.Parent = face

	local label = UIKit.Text(face, {
		Text = props.Label,
		Font = Theme.Font.Display,
		Size = math.floor(s * 0.22),
		Outline = 3,
		Name = "Label",
		ZIndex = 4,
	})
	label.AnchorPoint = Vector2.new(0.5, 1)
	label.Size = UDim2.new(1, 8, 0, math.floor(s * 0.28))
	label.Position = UDim2.new(0.5, 0, 1, 3)

	local badge, badgeLbl = notifBadge(face, math.max(22, math.floor(s * 0.3)), 6)

	pressFx(face, scale)
	face.Activated:Connect(function()
		CLICK_SFX:Play()
		if props.OnActivated then
			props.OnActivated()
		end
	end)

	local tile = {} :: Tile
	tile.Root = root
	function tile.SetBadge(_self: Tile, count: number)
		badge.Visible = count > 0
		badgeLbl.Text = tostring(count)
	end
	if props.Parent then
		root.Parent = props.Parent
	end
	return tile
end

export type FloatIconProps = {
	Label: string,
	Image: string,
	Size: number,
	Price: string?,
	LayoutOrder: number?,
	Parent: Instance?,
	OnActivated: (() -> ())?,
}
export type FloatIcon = { Root: Frame, SetLabel: (self: FloatIcon, text: string) -> () }

-- Floating illustrated icon (no tile): label under it, optional green price chip above it.
function UIKit.FloatIcon(props: FloatIconProps): FloatIcon
	local s = props.Size
	local labelH = math.floor(s * 0.26)
	local root = Instance.new("Frame")
	root.Name = "Float_" .. props.Label
	root.BackgroundTransparency = 1
	root.Size = UDim2.fromOffset(s + 24, s + labelH)
	root.LayoutOrder = props.LayoutOrder or 0
	local scale = Instance.new("UIScale")
	scale.Parent = root

	local btn = Instance.new("ImageButton")
	btn.Name = "Icon"
	btn.BackgroundTransparency = 1
	btn.Image = props.Image
	btn.ScaleType = Enum.ScaleType.Fit
	btn.AnchorPoint = Vector2.new(0.5, 0)
	btn.Size = UDim2.fromOffset(s, s)
	btn.Position = UDim2.new(0.5, 0, 0, 0)
	btn:SetAttribute("UIKitNoFx", true)
	btn.Parent = root

	local label = UIKit.Text(root, {
		Text = props.Label,
		Font = Theme.Font.Display,
		Size = math.floor(s * 0.2),
		Outline = 3,
		Name = "Label",
		ZIndex = 3,
	})
	label.AnchorPoint = Vector2.new(0.5, 1)
	label.Size = UDim2.new(1, 30, 0, labelH)
	label.Position = UDim2.new(0.5, 0, 1, 0)

	if props.Price then
		local chip = Instance.new("Frame")
		chip.Name = "PriceChip"
		chip.AnchorPoint = Vector2.new(0.5, 1)
		chip.Position = UDim2.new(0.5, 10, 0, 6)
		chip.AutomaticSize = Enum.AutomaticSize.X
		chip.Size = UDim2.fromOffset(0, 26)
		chip.BackgroundColor3 = Color3.fromRGB(34, 150, 62)
		chip.ZIndex = 4
		chip.Parent = root
		UIKit.Corner(chip, 13)
		outline(chip, 2.5)
		local pad = Instance.new("UIPadding")
		pad.PaddingLeft = UDim.new(0, 10)
		pad.PaddingRight = UDim.new(0, 10)
		pad.Parent = chip
		local pt =
			UIKit.Text(chip, { Text = props.Price, Font = Theme.Font.Display, Size = 18, Outline = 2, ZIndex = 5 })
		pt.AutomaticSize = Enum.AutomaticSize.X
		pt.Size = UDim2.fromScale(0, 1)
	end

	pressFx(btn, scale)
	btn.Activated:Connect(function()
		CLICK_SFX:Play()
		if props.OnActivated then
			props.OnActivated()
		end
	end)

	local fi = {} :: FloatIcon
	fi.Root = root
	function fi.SetLabel(_self: FloatIcon, text: string)
		label.Text = text
	end
	if props.Parent then
		root.Parent = props.Parent
	end
	return fi
end

export type SlimChipProps = {
	Label: string,
	Top: Color3,
	Bottom: Color3,
	Width: number,
	Height: number?,
	LayoutOrder: number?,
	Parent: Instance?,
	OnActivated: (() -> ())?,
}
export type SlimChip = {
	Root: TextButton,
	SetLabel: (self: SlimChip, text: string) -> (),
	SetBadge: (self: SlimChip, count: number) -> (),
}

-- Small gradient chip button (top-right timer / Premium / Quests).
function UIKit.SlimChip(props: SlimChipProps): SlimChip
	local h = props.Height or 34
	local b = Instance.new("TextButton")
	b.Name = "Chip_" .. props.Label
	b.Text = ""
	b.AutoButtonColor = false
	b:SetAttribute("UIKitNoFx", true)
	b.BackgroundColor3 = Color3.new(1, 1, 1)
	b.Size = UDim2.fromOffset(props.Width, h)
	b.LayoutOrder = props.LayoutOrder or 0
	UIKit.Corner(b, 4)
	outline(b, 2.5)
	local g = Instance.new("UIGradient")
	g.Color = ColorSequence.new(props.Top, props.Bottom)
	g.Rotation = 90
	g.Parent = b
	local lbl =
		UIKit.Text(b, { Text = props.Label, Font = Theme.Font.Display, Size = math.floor(h * 0.5), Outline = 2 })
	local scale = Instance.new("UIScale")
	scale.Parent = b
	pressFx(b, scale)
	local badge, badgeLbl = notifBadge(b, 20, 3)
	b.Activated:Connect(function()
		CLICK_SFX:Play()
		if props.OnActivated then
			props.OnActivated()
		end
	end)
	local chip = {} :: SlimChip
	chip.Root = b
	function chip.SetLabel(_self: SlimChip, text: string)
		lbl.Text = text
	end
	function chip.SetBadge(_self: SlimChip, count: number)
		badge.Visible = count > 0
		badgeLbl.Text = tostring(count)
	end
	if props.Parent then
		b.Parent = props.Parent
	end
	return chip
end

-- Animated number count-up (results screen). Tween-driven, so frame-rate independent.
function UIKit.CountUp(label: TextLabel, from: number, to: number, seconds: number, format: string?)
	local value = Instance.new("NumberValue")
	value.Value = from
	local fmt = format or "%d"
	local conn = value.Changed:Connect(function(v)
		label.Text = string.format(fmt, math.floor(v + 0.5))
	end)
	local tween = TweenService:Create(value, Theme.Tween(seconds, Enum.EasingStyle.Quad), { Value = to })
	tween.Completed:Connect(function()
		label.Text = string.format(fmt, to)
		conn:Disconnect()
		value:Destroy()
	end)
	tween:Play()
end

return UIKit
