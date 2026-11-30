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
	c.CornerRadius = UDim.new(0, math.min(radius, 8)) -- simulator look: slightly rounded, never pill-shaped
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
-- v5 component kit: beveled 9-slice art (tools/blender/make_ui_textures.py), texture stripes, gloss,
-- soft shadows and outlined text with drop shadows. Tokens live in UI/Theme.luau.
-- Everything animates through TweenService (frame-rate independent) and respects Theme.Settings.ReduceMotion.
--------------------------------------------------------------------------------
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TextService = game:GetService("TextService")
local Theme = require(script.Parent:WaitForChild("Theme"))
local GameConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GameConfig"))
UIKit.Tokens = Theme

--------------------------------------------------------------------------------
-- Sounds (GameConfig.AUDIO). Uploaded original SFX win; otherwise a soft fallback; empty = silent.
--------------------------------------------------------------------------------
local soundCache: { [string]: Sound } = {}
local soundGroups: { [string]: SoundGroup } = {}
local function groupFor(category: string?): SoundGroup
	local key = category or "SFX"
	local g = soundGroups[key]
	if not g then
		local created = Instance.new("SoundGroup")
		created.Name = "IB_" .. key
		created.Volume = if key == "Music" then 0.5 else 0.8
		created.Parent = SoundService
		soundGroups[key] = created
		g = created
	end
	return g :: SoundGroup
end
-- Settings sliders: "SFX" | "Music", 0..1
function UIKit.SetVolume(category: string, volume: number)
	groupFor(category).Volume = math.clamp(volume, 0, 1)
end
function UIKit.Sound(key: string): Sound?
	local cached = soundCache[key]
	if cached then
		return cached
	end
	local def = (GameConfig.AUDIO :: any)[key]
	if not def then
		return nil
	end
	local id = if def.Id ~= "" then def.Id else def.Fallback
	if id == "" then
		return nil
	end
	local s = Instance.new("Sound")
	s.Name = "UIKit_" .. key
	s.SoundId = id
	s.Volume = def.Volume
	s.PlaybackSpeed = if def.Id ~= "" then 1 else def.Pitch
	s.SoundGroup = groupFor(def.Category)
	s.Looped = def.Category == "Music"
	s.Parent = SoundService
	soundCache[key] = s
	return s
end
function UIKit.Play(key: string)
	-- Opening a menu: only the page flip is heard. The button's click (played a moment earlier in the same
	-- press) is cut so the two don't stack into a messy "slush".
	if key == "Open" then
		local click = soundCache.Click
		if click and click.IsPlaying then
			click:Stop()
		end
	end
	local s = UIKit.Sound(key)
	if s then
		s.TimePosition = 0
		s:Play()
	end
end

local function scaledSize(base: number): number
	return math.floor(base * Theme.Settings.TextScale + 0.5)
end

--------------------------------------------------------------------------------
-- Text: chunky outlined label with an optional drop shadow (reference look).
--------------------------------------------------------------------------------
export type TextProps = {
	Text: string,
	Font: Enum.Font?,
	Size: number?,
	Color: Color3?,
	Outline: number?,
	Shadow: boolean?, -- hard drop shadow 3px down (default true when Outline >= 2)
	XAlign: Enum.TextXAlignment?,
	ZIndex: number?,
	Name: string?,
}

function UIKit.Text(parent: Instance, props: TextProps): TextLabel
	local t = Instance.new("TextLabel")
	t.Name = props.Name or "Text"
	t.BackgroundTransparency = 1
	t.Font = props.Font or Theme.Font.Display
	if t.Font == Theme.Font.Display then
		t.FontFace = (Theme :: any).FontFace -- UI kit typography
	end
	local base = props.Size or Theme.TextSize.LabelM
	t:SetAttribute("BaseTextSize", base)
	t.TextSize = scaledSize(base)
	t.TextColor3 = props.Color or Theme.Color.Text
	t.Text = props.Text
	t.TextXAlignment = props.XAlign or Enum.TextXAlignment.Center
	t.ZIndex = props.ZIndex or 1
	t.Size = UDim2.fromScale(1, 1)
	local outlineW = props.Outline or 0
	if outlineW > 0 then
		local s = Instance.new("UIStroke")
		s.Color = Theme.Color.Outline
		s.Thickness = outlineW
		s.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
		s.LineJoinMode = Enum.LineJoinMode.Round
		s.Parent = t
	end
	local wantShadow = if props.Shadow ~= nil then props.Shadow else outlineW >= 2
	if wantShadow then
		-- With Sibling ZIndexBehavior a child always draws above its parent, so the RETURNED label becomes the
		-- shadow layer (dark, sitting low) and the visible text is a child "Main" lifted 3px above it.
		-- Callers keep using the returned label: Text / TextColor3 / TextSize / Font / alignment /
		-- TextTransparency changes are mirrored onto Main.
		local off = math.max(2, math.floor(outlineW))
		local main = Instance.new("TextLabel")
		main.Name = "Main"
		main.BackgroundTransparency = 1
		main.Font = t.Font
		main.FontFace = t.FontFace
		main.TextSize = t.TextSize
		main.Text = t.Text
		main.TextColor3 = t.TextColor3
		main.TextXAlignment = t.TextXAlignment
		main.TextYAlignment = t.TextYAlignment
		main.Size = UDim2.fromScale(1, 1)
		main.Position = UDim2.fromOffset(0, -off)
		-- Centre the VISIBLE text: padding the shadow label by 2*off pushes its own text down by off and the Main
		-- child (which is laid out inside the padded box) back up to the exact middle.
		local pad = Instance.new("UIPadding")
		pad.PaddingTop = UDim.new(0, off * 2)
		pad.Parent = t
		main.ZIndex = t.ZIndex
		local ms = Instance.new("UIStroke")
		ms.Color = Theme.Color.Outline
		ms.Thickness = outlineW
		ms.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
		ms.LineJoinMode = Enum.LineJoinMode.Round
		ms.Parent = main
		main.Parent = t

		local shadowStroke = t:FindFirstChildOfClass("UIStroke")
		local syncing = false
		local function applyShadowLook(visibleTransparency: number)
			syncing = true
			t.TextColor3 = Theme.Color.Outline
			t.TextTransparency = 0.3 + 0.7 * visibleTransparency
			if shadowStroke then
				shadowStroke.Transparency = t.TextTransparency
			end
			syncing = false
		end
		applyShadowLook(0)
		local function mirror(prop: string)
			t:GetPropertyChangedSignal(prop):Connect(function()
				(main :: any)[prop] = (t :: any)[prop]
			end)
		end
		mirror("Text")
		mirror("TextSize")
		mirror("Font")
		mirror("FontFace")
		mirror("TextXAlignment")
		mirror("TextYAlignment")
		mirror("TextWrapped")
		mirror("TextScaled")
		mirror("TextTruncate")
		mirror("ZIndex")
		t:GetPropertyChangedSignal("TextColor3"):Connect(function()
			if syncing then
				return
			end
			main.TextColor3 = t.TextColor3
			applyShadowLook(main.TextTransparency)
		end)
		t:GetPropertyChangedSignal("TextTransparency"):Connect(function()
			if syncing then
				return
			end
			main.TextTransparency = t.TextTransparency
			ms.Transparency = t.TextTransparency
			applyShadowLook(t.TextTransparency)
		end)
	end
	t.Parent = parent
	return t
end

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

--------------------------------------------------------------------------------
-- Bevel: the shared "not flat" surface. Layers: soft shadow → tinted 9-slice bevel → stripes → gloss.
--------------------------------------------------------------------------------
export type Bevel = {
	Base: GuiObject,
	Gradient: UIGradient,
	SetColors: (self: Bevel, top: Color3, bottom: Color3) -> (),
}

function UIKit.Bevel(
	parent: GuiObject,
	kind: "Button" | "Tile" | "Panel",
	top: Color3,
	bottom: Color3,
	z: number,
	opts: {
		Stripes: boolean?,
		Gloss: boolean?,
		Shadow: boolean?,
		Corner: number?,
	}?
): Bevel
	-- 3D BLOCK (UI-kit spec): every block = face + inner light line + a darker copy 5px lower,
	-- each with a black 3px outline. Square corners. Buttons/tiles also get two slanted shine bars.
	-- Built from plain frames (no images), so it tints and scales cleanly.
	local o = opts or {}
	local outlineW = Theme.Stroke.Outline
	local depthPx = if kind == "Panel" then 4 else 3
	-- Front-page simulator look: slightly rounded corners on every layer.
	local cornerPx = o.Corner or (if kind == "Panel" then 8 else 6)
	local function round(g: GuiObject)
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0, cornerPx)
		c.Parent = g
	end

	local function blackStroke(g: GuiObject)
		local s = Instance.new("UIStroke")
		s.Color = Color3.new(0, 0, 0)
		s.Thickness = outlineW
		s.LineJoinMode = Enum.LineJoinMode.Round
		s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		s.Parent = g
		round(g)
	end

	local depth: Frame? = nil
	if o.Shadow ~= false then
		local d = Instance.new("Frame")
		d.Name = "Depth"
		d.BorderSizePixel = 0
		d.BackgroundColor3 = bottom:Lerp(Color3.new(0, 0, 0), 0.45)
		d.Size = UDim2.fromScale(1, 1)
		d.Position = UDim2.fromOffset(0, depthPx)
		d.ZIndex = z
		d.Parent = parent
		blackStroke(d)
		depth = d
	end

	local base = Instance.new("Frame")
	base.Name = "Face"
	base.BorderSizePixel = 0
	base.BackgroundColor3 = Color3.new(1, 1, 1)
	base.Size = UDim2.fromScale(1, 1)
	base.ZIndex = z
	base.Parent = parent
	blackStroke(base)
	local grad = Instance.new("UIGradient")
	grad.Color = ColorSequence.new(top, bottom)
	grad.Rotation = 90
	grad.Parent = base

	if kind ~= "Panel" and o.Gloss ~= false then
		-- Two slanted shine bars, clipped to the face (CanvasGroup clips rotated children).
		local clip = Instance.new("CanvasGroup")
		clip.Name = "Shine"
		clip.BackgroundTransparency = 1
		clip.Size = UDim2.fromScale(1, 1)
		clip.ZIndex = z
		clip.Parent = parent
		round(clip)
		-- Diagonal stripe texture over the gradient (the "printed" button surface of the reference games)
		local stripes = Instance.new("ImageLabel")
		stripes.Name = "Stripes"
		stripes.BackgroundTransparency = 1
		stripes.Image = Theme.Texture.Stripes
		stripes.ScaleType = Enum.ScaleType.Tile
		stripes.TileSize = UDim2.fromOffset(28, 28)
		stripes.ImageTransparency = 0.7
		stripes.Size = UDim2.fromScale(1, 1)
		stripes.ZIndex = z
		stripes.Parent = clip
		for i, spec in ipairs({ { 0.65, 0.07 }, { 0.755, 0.038 } }) do
			local bar = Instance.new("Frame")
			bar.Name = "Bar" .. i
			bar.BorderSizePixel = 0
			bar.BackgroundColor3 = Color3.new(1, 1, 1)
			bar.BackgroundTransparency = 0.78
			bar.AnchorPoint = Vector2.new(0.5, 0.5)
			bar.Position = UDim2.fromScale(spec[1], 0.42)
			bar.Size = UDim2.new(spec[2], 0, 3, 0)
			bar.Rotation = 22
			bar.ZIndex = z
			bar.Parent = clip
		end
	end

	-- Inner light line just inside the outline ("makes the colour pop")
	local inner = Instance.new("Frame")
	inner.Name = "InnerLine"
	inner.BackgroundTransparency = 1
	inner.Size = UDim2.new(1, -4, 1, -4)
	inner.Position = UDim2.fromOffset(2, 2)
	inner.ZIndex = z
	inner.Parent = parent
	local ils = Instance.new("UIStroke")
	ils.Color = Color3.new(1, 1, 1)
	ils.Thickness = 1
	ils.Transparency = if kind == "Panel" then 0.8 else 0.55
	ils.LineJoinMode = Enum.LineJoinMode.Round
	local ic = Instance.new("UICorner")
	ic.CornerRadius = UDim.new(0, math.max(0, cornerPx - 2))
	ic.Parent = inner
	ils.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	ils.Parent = inner

	local b = {} :: Bevel
	b.Base = base :: any
	b.Gradient = grad
	function b.SetColors(_self: Bevel, t: Color3, bt: Color3)
		grad.Color = ColorSequence.new(t, bt)
		if depth then
			depth.BackgroundColor3 = bt:Lerp(Color3.new(0, 0, 0), 0.45)
		end
	end
	return b
end

-- Plain panel (kept for older callers): beveled dark surface.
function UIKit.Panel(parent: Instance, size: UDim2, position: UDim2?, color: Color3?, strokeColor: Color3?): Frame
	local f = Instance.new("Frame")
	f.Size = size
	f.Position = position or UDim2.new()
	f.BackgroundTransparency = 1
	f.Parent = parent
	local c = color or Theme.Color.Panel
	UIKit.Bevel(f, "Panel", c:Lerp(Color3.new(1, 1, 1), 0.06), c, 1, { Stripes = false, Gloss = false })
	if strokeColor then
		local ring = Instance.new("Frame")
		ring.BackgroundTransparency = 1
		ring.Size = UDim2.new(1, -4, 1, -4)
		ring.Position = UDim2.fromOffset(2, 2)
		ring.Parent = f
		UIKit.Corner(ring, 10)
		outline(ring, 3, strokeColor)
	end
	return f
end

local function pressFx(button: GuiButton, scale: UIScale, onHover: ((boolean) -> ())?)
	local hovering = false
	button.MouseEnter:Connect(function()
		hovering = true
		UIKit.Play("Hover")
		if onHover then
			onHover(true)
		end
		TweenService:Create(scale, Theme.Tween(Theme.Motion.HoverSeconds, Enum.EasingStyle.Back), { Scale = 1.05 })
			:Play()
	end)
	button.MouseLeave:Connect(function()
		hovering = false
		if onHover then
			onHover(false)
		end
		TweenService:Create(scale, Theme.Tween(Theme.Motion.ReleaseSeconds, Enum.EasingStyle.Back), { Scale = 1 })
			:Play()
	end)
	button.MouseButton1Down:Connect(function()
		TweenService:Create(scale, Theme.Tween(Theme.Motion.PressSeconds), { Scale = 0.93 }):Play()
	end)
	button.MouseButton1Up:Connect(function()
		TweenService:Create(scale, Theme.Tween(Theme.Motion.ReleaseSeconds, Enum.EasingStyle.Back), {
			Scale = if hovering then 1.05 else 1,
		}):Play()
	end)
end

--------------------------------------------------------------------------------
-- Button: beveled, textured, glossy slab. Label + inline count + icon on the right.
--------------------------------------------------------------------------------
export type ButtonProps = {
	Color: Theme.ButtonColor,
	Label: string,
	Icon: string?,
	Count: string?,
	Width: number?,
	Height: number?,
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

function UIKit.Button(props: ButtonProps): Button
	-- Global button scale: every button in the game is drawn 12% smaller than its requested size.
	local BUTTON_SCALE = 0.88
	local height = math.max(math.floor((props.Height or 56) * BUTTON_SCALE + 0.5), Theme.TouchMin)
	local textSize = math.floor((props.TextSize or (if (props.Height or 56) >= 56 then 26 else 21)) * 0.92 + 0.5)
	local countSize = math.floor(textSize * 0.82)
	local palette = Theme.Button[props.Color]
	local enabled = true
	local z = props.ZIndex or 1

	local function measure(label: string, count: string?): number
		local w = TextService:GetTextSize(label, scaledSize(textSize), Enum.Font.FredokaOne, Vector2.new(1000, 100)).X
		if props.Icon then
			w += scaledSize(textSize) + 10
		end
		if count and count ~= "" then
			w += TextService:GetTextSize(count, scaledSize(countSize), Enum.Font.FredokaOne, Vector2.new(400, 100)).X + 8
		end
		return math.ceil(w + 40)
	end

	local root = Instance.new("Frame")
	root.Name = "UIKitButton_" .. props.Label
	root.BackgroundTransparency = 1
	root.Size = UDim2.new(
		0,
		if props.Width then math.floor(props.Width * BUTTON_SCALE + 0.5) else measure(props.Label, props.Count),
		0,
		height
	)
	root.LayoutOrder = props.LayoutOrder or 0
	root.ZIndex = z
	local scale = Instance.new("UIScale")
	scale.Parent = root

	local face = Instance.new("TextButton")
	face.Name = "Face"
	face.Text = ""
	face.AutoButtonColor = false
	face:SetAttribute("UIKitNoFx", true)
	face.BackgroundTransparency = 1
	face.Size = UDim2.fromScale(1, 1)
	face.ZIndex = z + 1
	face.Parent = root

	local bevel = UIKit.Bevel(face, "Button", palette.Top, palette.Base, z + 1, { Stripes = false })

	-- Content row: label · count · icon, centred. It sits in a padded box and shrinks (UIScale) when it would
	-- overflow, so long labels in fixed-width buttons stay centred and inside the button.
	local box = Instance.new("Frame")
	box.Name = "ContentBox"
	box.BackgroundTransparency = 1
	box.Position = UDim2.fromOffset(7, 0)
	box.Size = UDim2.new(1, -14, 1, 0)
	box.ZIndex = z + 3
	box.Parent = face
	local content = Instance.new("Frame")
	content.Name = "Content"
	content.BackgroundTransparency = 1
	content.AnchorPoint = Vector2.new(0.5, 0.5)
	content.Position = UDim2.fromScale(0.5, 0.5)
	content.AutomaticSize = Enum.AutomaticSize.XY
	content.Size = UDim2.fromOffset(0, 0)
	content.ZIndex = z + 3
	content.Parent = box
	local fitScale = Instance.new("UIScale")
	fitScale.Parent = content
	local function fit()
		local s = fitScale.Scale
		local natural = content.AbsoluteSize.X / math.max(s, 0.01)
		local target = box.AbsoluteSize.X
		if natural <= 0 or target <= 0 then
			return
		end
		local want = math.clamp(target / natural, 0.55, 1)
		if math.abs(want - s) > 0.01 then
			fitScale.Scale = want
		end
	end
	content:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	box:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	local list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Horizontal
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	list.VerticalAlignment = Enum.VerticalAlignment.Center
	list.Padding = UDim.new(0, 5)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = content

	local label = UIKit.Text(content, {
		Text = props.Label,
		Size = textSize,
		Outline = 3,
		Name = "Label",
		ZIndex = z + 5,
	})
	label.AutomaticSize = Enum.AutomaticSize.X
	label.Size = UDim2.fromOffset(0, height)
	label.LayoutOrder = 1

	local countLbl = UIKit.Text(content, {
		Text = props.Count or "",
		Size = countSize,
		Outline = 2.5,
		Name = "Count",
		ZIndex = z + 5,
	})
	countLbl.AutomaticSize = Enum.AutomaticSize.X
	countLbl.Size = UDim2.fromOffset(0, height)
	countLbl.LayoutOrder = 2
	countLbl.Visible = props.Count ~= nil and props.Count ~= ""

	if props.Icon then
		local icon = UIKit.Text(content, {
			Text = props.Icon,
			Size = textSize,
			Outline = 2,
			Shadow = false,
			Name = "Icon",
			ZIndex = z + 5,
		})
		icon.Size = UDim2.fromOffset(scaledSize(textSize) + 4, height)
		icon.LayoutOrder = 3
	end

	local function restTop(): Color3
		if not enabled then
			return Theme.Button.Grey.Top
		end
		return palette.Top
	end
	local function restBase(): Color3
		if not enabled then
			return Theme.Button.Grey.Base
		end
		return palette.Base
	end

	pressFx(face, scale, function(on: boolean)
		if not enabled then
			return
		end
		local brighten = if on then 0.18 else 0
		bevel:SetColors(
			restTop():Lerp(Color3.new(1, 1, 1), brighten),
			restBase():Lerp(Color3.new(1, 1, 1), brighten * 0.6)
		)
	end)
	face.Activated:Connect(function()
		if not enabled then
			UIKit.Play("Deny")
			return
		end
		UIKit.Play("Click")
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
			root.Size = UDim2.new(0, measure(text, if countLbl.Visible then countLbl.Text else nil), 0, height)
		end
	end
	function btn.SetCount(_self: Button, count: string?)
		countLbl.Visible = count ~= nil and count ~= ""
		countLbl.Text = count or ""
		if not props.Width then
			root.Size = UDim2.new(0, measure(label.Text, count), 0, height)
		end
	end
	function btn.SetEnabled(_self: Button, on: boolean)
		enabled = on
		face.Active = on
		bevel:SetColors(restTop(), restBase())
		label.TextColor3 = if on then Theme.Color.Text else Color3.fromRGB(220, 216, 236)
	end
	function btn.SetColor(_self: Button, color: Theme.ButtonColor)
		palette = Theme.Button[color]
		bevel:SetColors(restTop(), restBase())
	end
	if props.Parent then
		root.Parent = props.Parent
	end
	return btn
end

--------------------------------------------------------------------------------
-- Chip (older callers): beveled dark pill with a colored dot + outlined label.
--------------------------------------------------------------------------------
export type ChipProps = { Icon: string, Label: string, Color: Color3?, Parent: Instance?, LayoutOrder: number? }
export type Chip = { Root: Frame, SetLabel: (self: Chip, text: string) -> () }

function UIKit.Chip(props: ChipProps): Chip
	local root = Instance.new("Frame")
	root.Name = "UIKitChip"
	root.BackgroundTransparency = 1
	root.AutomaticSize = Enum.AutomaticSize.X
	root.Size = UDim2.fromOffset(0, 44)
	root.LayoutOrder = props.LayoutOrder or 0
	UIKit.Bevel(root, "Button", Color3.fromRGB(72, 76, 90), Color3.fromRGB(44, 47, 57), 1, { Stripes = false })
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 7)
	pad.PaddingRight = UDim.new(0, 14)
	pad.Parent = root
	local list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Horizontal
	list.VerticalAlignment = Enum.VerticalAlignment.Center
	list.Padding = UDim.new(0, 8)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = root
	local dot = Instance.new("Frame")
	dot.Name = "IconDot"
	dot.Size = UDim2.fromOffset(30, 30)
	dot.BackgroundColor3 = props.Color or Theme.Button.Green.Base
	dot.LayoutOrder = 1
	dot.ZIndex = 3
	dot.Parent = root
	UIKit.Corner(dot, 15)
	outline(dot, 2.5)
	UIKit.Text(dot, { Text = props.Icon, Size = 18, Shadow = false, Name = "Icon", ZIndex = 4 })
	local label = UIKit.Text(root, { Text = props.Label, Size = 22, Outline = 2.5, Name = "Label", ZIndex = 3 })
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

-- Stat icon: beveled rounded square in the stat color with an outlined glyph.
function UIKit.StatIcon(parent: Instance, statKey: string, size: number): Frame
	local meta = (Theme.Stat :: any)[statKey] or { Color = Theme.Color.Slot, Glyph = "?" }
	local f = Instance.new("Frame")
	f.Name = "StatIcon_" .. statKey
	f.Size = UDim2.fromOffset(size, size)
	f.BackgroundTransparency = 1
	f.Parent = parent
	UIKit.Bevel(
		f,
		"Button",
		meta.Color:Lerp(Color3.new(1, 1, 1), 0.25),
		meta.Color,
		1,
		{ Stripes = false, Shadow = false }
	)
	UIKit.Text(f, { Text = meta.Glyph, Size = math.floor(size * 0.5), Outline = 2, ZIndex = 3 })
	return f
end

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

--------------------------------------------------------------------------------
-- Modal: textured orange header bar + beveled dark body (reference Daily Rewards look).
--------------------------------------------------------------------------------
export type ModalProps = {
	Title: string,
	Width: number,
	Height: number,
	TitleColor: Color3?,
	ZIndex: number?,
	HeaderTop: Color3?, -- per-screen header colour (Studs style: red shop, green upgrades, ...)
	HeaderBottom: Color3?,
	Icon: string?, -- header icon image on the left
}
export type Modal = { Frame: Frame, Body: Frame, Title: TextLabel }

function UIKit.Modal(manager: ModalManager, screenGui: ScreenGui, props: ModalProps): Modal
	local z = props.ZIndex or 25
	local headerH = 70
	local f = Instance.new("Frame")
	f.Name = "Modal_" .. props.Title
	f.Size = UDim2.fromOffset(props.Width, props.Height)
	f.BackgroundTransparency = 1
	f.ZIndex = z
	f.Parent = screenGui
	UIKit.Bevel(f, "Panel", Color3.fromRGB(60, 64, 76), Color3.fromRGB(40, 43, 52), z, { Stripes = false })

	local header = Instance.new("Frame")
	header.Name = "Header"
	header.BackgroundTransparency = 1
	header.Size = UDim2.new(1, 0, 0, headerH)
	header.ZIndex = z + 1
	header.Parent = f
	UIKit.Bevel(
		header,
		"Button",
		props.HeaderTop or Color3.fromRGB(255, 160, 70),
		props.HeaderBottom or Color3.fromRGB(240, 82, 34),
		z + 1,
		{ Shadow = false, Stripes = false, Corner = 8 }
	)
	-- Diagonal shine band across the header (Studs look)
	local shine = Instance.new("Frame")
	shine.Name = "Shine"
	shine.BackgroundColor3 = Color3.new(1, 1, 1)
	shine.Size = UDim2.new(1, -8, 1, -8)
	shine.Position = UDim2.fromOffset(4, 4)
	shine.ZIndex = z + 2
	shine.Parent = header
	UIKit.Corner(shine, 6)
	local sg = Instance.new("UIGradient")
	sg.Rotation = 20
	sg.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.42, 1),
		NumberSequenceKeypoint.new(0.45, 0.72),
		NumberSequenceKeypoint.new(0.55, 0.72),
		NumberSequenceKeypoint.new(0.58, 1),
		NumberSequenceKeypoint.new(0.66, 1),
		NumberSequenceKeypoint.new(0.68, 0.82),
		NumberSequenceKeypoint.new(0.72, 0.82),
		NumberSequenceKeypoint.new(0.74, 1),
		NumberSequenceKeypoint.new(1, 1),
	})
	sg.Parent = shine
	local titleX = 26
	if props.Icon then
		local icon = Instance.new("ImageLabel")
		icon.Name = "Icon"
		icon.BackgroundTransparency = 1
		icon.Image = props.Icon
		icon.ScaleType = Enum.ScaleType.Fit
		icon.Size = UDim2.fromOffset(headerH + 6, headerH + 6)
		icon.Position = UDim2.fromOffset(-14, -12)
		icon.ZIndex = z + 5
		icon.Parent = header
		titleX = headerH + 2
	end

	local title = UIKit.Text(header, {
		Text = props.Title,
		Size = 40,
		Color = props.TitleColor or Theme.Color.Text,
		Outline = 4,
		XAlign = Enum.TextXAlignment.Left,
		Name = "Title",
		ZIndex = z + 4,
	})
	title.Size = UDim2.new(1, -(titleX + 90), 1, -4)
	title.Position = UDim2.fromOffset(titleX, 0)

	local close = UIKit.Button({
		Color = "Red",
		Label = "X",
		Width = 66,
		Height = 54,
		TextSize = 32,
		ZIndex = z + 5,
		OnActivated = function()
			manager:Close()
		end,
	})
	close.Root.AnchorPoint = Vector2.new(1, 0.5)
	close.Root.Position = UDim2.new(1, -8, 0.5, 0)
	close.Root.Parent = header

	local body = Instance.new("Frame")
	body.Name = "Body"
	body.BackgroundTransparency = 1
	body.Size = UDim2.new(1, -32, 1, -(headerH + 32))
	body.Position = UDim2.fromOffset(16, headerH + 16)
	body.ZIndex = z + 1
	body.Parent = f

	manager:Register(f)
	f:GetPropertyChangedSignal("Visible"):Connect(function()
		if f.Visible then
			UIKit.Play("Open")
		end
	end)
	return { Frame = f, Body = body, Title = title }
end

-- Tab strip; the active tab is Green (reference), the rest slate purple.
function UIKit.Tabs(parent: Instance, names: { string }, onSelect: (name: string) -> ()): (name: string) -> ()
	local row = Instance.new("Frame")
	row.Name = "Tabs"
	row.BackgroundTransparency = 1
	row.AutomaticSize = Enum.AutomaticSize.X
	row.Size = UDim2.fromOffset(0, 52)
	row.Parent = parent
	local list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Horizontal
	list.Padding = UDim.new(0, 10)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = row
	local buttons: { [string]: Button } = {}
	local function selectTab(name: string)
		for n, b in pairs(buttons) do
			b:SetColor(if n == name then "Gold" else "Grey")
		end
		onSelect(name)
	end
	for i, n in ipairs(names) do
		buttons[n] = UIKit.Button({
			Color = "Grey",
			Label = n,
			Height = 48,
			TextSize = 22,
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
-- Lobby pieces: square icon Tile, floating FloatIcon (glow + price chip), SlimChip.
--------------------------------------------------------------------------------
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
	local t =
		UIKit.Text(b, { Text = "0", Size = math.floor(size * 0.62), Outline = 1.5, Shadow = false, ZIndex = z + 1 })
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

function UIKit.Tile(props: TileProps): Tile
	local s = props.Size
	local root = Instance.new("Frame")
	root.Name = "Tile_" .. props.Label
	root.BackgroundTransparency = 1
	root.Size = UDim2.fromOffset(s, s)
	root.LayoutOrder = props.LayoutOrder or 0
	local scale = Instance.new("UIScale")
	scale.Parent = root

	local face = Instance.new("TextButton")
	face.Name = "Face"
	face.Text = ""
	face.AutoButtonColor = false
	face:SetAttribute("UIKitNoFx", true)
	face.BackgroundTransparency = 1
	face.Size = UDim2.fromScale(1, 1)
	face.ZIndex = 2
	face.Parent = root
	local bevel = UIKit.Bevel(face, "Tile", props.Top, props.Bottom, 2, { Corner = 14, Stripes = false })

	local glow = Instance.new("ImageLabel")
	glow.Name = "IconGlow"
	glow.BackgroundTransparency = 1
	glow.Image = Theme.Texture.Glow
	glow.ImageTransparency = 0.45
	glow.AnchorPoint = Vector2.new(0.5, 0.5)
	glow.Size = UDim2.fromScale(0.95, 0.95)
	glow.Position = UDim2.fromScale(0.5, 0.42)
	glow.ZIndex = 3
	glow.Parent = face

	local icon = Instance.new("ImageLabel")
	icon.Name = "Icon"
	icon.BackgroundTransparency = 1
	icon.Image = props.Image
	icon.ScaleType = Enum.ScaleType.Fit
	icon.AnchorPoint = Vector2.new(0.5, 0)
	icon.Size = UDim2.fromScale(0.86, 0.86)
	icon.Position = UDim2.new(0.5, 0, 0, 0)
	icon.ZIndex = 4
	icon.Parent = face

	local label = UIKit.Text(face, {
		Text = props.Label,
		Size = math.floor(s * 0.235),
		Outline = 3.5,
		Name = "Label",
		ZIndex = 6,
	})
	label.AnchorPoint = Vector2.new(0.5, 1)
	label.Size = UDim2.new(1, 10, 0, math.floor(s * 0.3))
	label.Position = UDim2.new(0.5, 0, 1, 2)

	local badge, badgeLbl = notifBadge(face, math.max(24, math.floor(s * 0.32)), 8)

	pressFx(face, scale, function(on: boolean)
		local k = if on then 0.15 else 0
		bevel:SetColors(props.Top:Lerp(Color3.new(1, 1, 1), k), props.Bottom:Lerp(Color3.new(1, 1, 1), k * 0.6))
	end)
	face.Activated:Connect(function()
		UIKit.Play("Click")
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

function UIKit.FloatIcon(props: FloatIconProps): FloatIcon
	local s = props.Size
	local labelH = math.floor(s * 0.28)
	local root = Instance.new("Frame")
	root.Name = "Float_" .. props.Label
	root.BackgroundTransparency = 1
	root.Size = UDim2.fromOffset(s + 30, s + labelH)
	root.LayoutOrder = props.LayoutOrder or 0
	local scale = Instance.new("UIScale")
	scale.Parent = root

	local glow = Instance.new("ImageLabel")
	glow.BackgroundTransparency = 1
	glow.Image = Theme.Texture.Glow
	glow.ImageColor3 = Color3.fromRGB(255, 240, 160)
	glow.ImageTransparency = 0.55
	glow.AnchorPoint = Vector2.new(0.5, 0.5)
	glow.Size = UDim2.fromOffset(s * 1.25, s * 1.25)
	glow.Position = UDim2.new(0.5, 0, 0, s / 2)
	glow.Parent = root

	local btn = Instance.new("ImageButton")
	btn.Name = "Icon"
	btn.BackgroundTransparency = 1
	btn.Image = props.Image
	btn.ScaleType = Enum.ScaleType.Fit
	btn.AnchorPoint = Vector2.new(0.5, 0)
	btn.Size = UDim2.fromOffset(s, s)
	btn.Position = UDim2.new(0.5, 0, 0, 0)
	btn.ZIndex = 2
	btn:SetAttribute("UIKitNoFx", true)
	btn.Parent = root

	local label = UIKit.Text(root, {
		Text = props.Label,
		Size = math.floor(s * 0.22),
		Outline = 3.5,
		Name = "Label",
		ZIndex = 4,
	})
	label.AnchorPoint = Vector2.new(0.5, 1)
	label.Size = UDim2.new(1, 40, 0, labelH)
	label.Position = UDim2.new(0.5, 0, 1, 0)

	if props.Price then
		local chip = Instance.new("Frame")
		chip.Name = "PriceChip"
		chip.BackgroundTransparency = 1
		chip.AnchorPoint = Vector2.new(0.5, 1)
		chip.Position = UDim2.new(0.5, 12, 0, 8)
		chip.Size = UDim2.fromOffset(70, 28)
		chip.ZIndex = 5
		chip.Parent = root
		UIKit.Bevel(
			chip,
			"Button",
			Theme.Button.Green.Top,
			Color3.fromRGB(30, 150, 60),
			5,
			{ Shadow = false, Stripes = false }
		)
		UIKit.Text(chip, { Text = props.Price, Size = 18, Outline = 2, ZIndex = 7 })
	end

	pressFx(btn, scale)
	btn.Activated:Connect(function()
		UIKit.Play("Click")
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

function UIKit.SlimChip(props: SlimChipProps): SlimChip
	local h = props.Height or 36
	local b = Instance.new("TextButton")
	b.Name = "Chip_" .. props.Label
	b.Text = ""
	b.AutoButtonColor = false
	b:SetAttribute("UIKitNoFx", true)
	b.BackgroundTransparency = 1
	b.Size = UDim2.fromOffset(props.Width, h)
	b.LayoutOrder = props.LayoutOrder or 0
	UIKit.Bevel(b, "Button", props.Top, props.Bottom, 1, { Shadow = false, Corner = 8 })
	local lbl = UIKit.Text(b, { Text = props.Label, Size = math.floor(h * 0.52), Outline = 2.5, ZIndex = 3 })
	lbl.Size = UDim2.new(1, 0, 1, -2)
	local scale = Instance.new("UIScale")
	scale.Parent = b
	pressFx(b, scale)
	local badge, badgeLbl = notifBadge(b, 20, 5)
	b.Activated:Connect(function()
		UIKit.Play("Click")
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

-- Reskin legacy UI built before the kit: Gotham text -> Fredoka One with a thicker ink outline.
-- Safe to call on any subtree; elements tagged with the attribute UIKitSkinned are skipped next time.
function UIKit.Reskin(root: Instance, strokeBoost: number?)
	local boost = strokeBoost or 1.45
	local function skin(d: Instance)
		if (d:IsA("TextLabel") or d:IsA("TextButton") or d:IsA("TextBox")) and not d:GetAttribute("UIKitSkinned") then
			d:SetAttribute("UIKitSkinned", true)
			local f = d.Font
			if
				f == Enum.Font.GothamBlack
				or f == Enum.Font.GothamBold
				or f == Enum.Font.GothamMedium
				or f == Enum.Font.Gotham
				or f == Enum.Font.SourceSansBold
			then
				d.Font = Theme.Font.Display
			end
			local st = d:FindFirstChildOfClass("UIStroke")
			if st and st.ApplyStrokeMode == Enum.ApplyStrokeMode.Contextual then
				st.Color = Theme.Color.Outline
				st.Thickness = math.max(st.Thickness * boost, 2.2)
				st.LineJoinMode = Enum.LineJoinMode.Round
			end
		end
	end
	for _, d in ipairs(root:GetDescendants()) do
		skin(d)
	end
	root.DescendantAdded:Connect(function(d)
		task.defer(skin, d)
	end)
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

---------------------------------------------------------------------------------------------------- confetti
-- 2D celebration bursts: paper confetti that flips and flutters down, sparkle stars and a flash ring.
-- Drawn on its own top-most ScreenGui so it plays over any screen. Sizes: "Small" (Epic reveal, 2nd place),
-- "Medium" (reward popups, Legendary reveal), "Big" (victory, level up, Mythic/Secret reveal).
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

export type CelebrateSize = "Small" | "Medium" | "Big"

local CONFETTI_COLORS = {
	Color3.fromRGB(255, 214, 40),
	Color3.fromRGB(255, 80, 120),
	Color3.fromRGB(60, 200, 255),
	Color3.fromRGB(120, 230, 60),
	Color3.fromRGB(180, 90, 255),
	Color3.fromRGB(255, 140, 30),
	Color3.new(1, 1, 1),
}
local MAX_BITS = 260

type Bit = {
	Gui: GuiObject,
	X: number,
	Y: number,
	VX: number,
	VY: number,
	R: number,
	VR: number,
	W: number,
	H: number,
	Flip: number,
	Phase: number,
	Age: number,
	Life: number,
}
local bits: { Bit } = {}
local fxGui: ScreenGui? = nil
local stepConn: RBXScriptConnection? = nil

local function fxLayer(): ScreenGui?
	if fxGui and fxGui.Parent then
		return fxGui
	end
	local lp = Players.LocalPlayer
	local pg = lp and lp:FindFirstChildOfClass("PlayerGui")
	if not pg then
		return nil
	end
	local g = Instance.new("ScreenGui")
	g.Name = "IB_Confetti"
	g.IgnoreGuiInset = true
	g.ResetOnSpawn = false
	g.DisplayOrder = 1000
	g.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	g.Parent = pg
	fxGui = g
	return g
end

local function stepBits(dt: number)
	local g = fxGui
	local height = if g then g.AbsoluteSize.Y else 1000
	for i = #bits, 1, -1 do
		local b = bits[i]
		b.Age += dt
		-- Air drag first (fast burst slows quickly), then gravity up to a slow paper terminal speed with sway.
		local drag = math.exp(-2.4 * dt)
		b.VX *= drag
		b.VY = b.VY * drag + 1100 * dt
		if b.VY > 210 then
			b.VY = 210
		end
		b.X += (b.VX + math.sin(b.Age * 3.2 + b.Phase) * 55) * dt
		b.Y += b.VY * dt
		b.R += b.VR * dt
		local flip = math.abs(math.cos(b.Age * b.Flip + b.Phase))
		local gui = b.Gui
		gui.Position = UDim2.fromOffset(b.X, b.Y)
		gui.Size = UDim2.fromOffset(b.W, math.max(1, b.H * flip))
		gui.Rotation = b.R
		local fade = math.clamp((b.Life - b.Age) / 0.5, 0, 1)
		gui.BackgroundTransparency = 1 - fade
		if b.Age >= b.Life or b.Y > height + 40 then
			gui:Destroy()
			table.remove(bits, i)
		end
	end
	if #bits == 0 and stepConn then
		stepConn:Disconnect()
		stepConn = nil
	end
end

-- Fires `count` confetti bits from (x, y) at `angle` degrees (screen space: -90 = straight up) +/- spread.
local function burst(
	g: ScreenGui,
	x: number,
	y: number,
	count: number,
	angle: number,
	spread: number,
	speed: NumberRange,
	k: number,
	tint: Color3?
)
	for _ = 1, count do
		if #bits >= MAX_BITS then
			break
		end
		local a = math.rad(angle + (math.random() * 2 - 1) * spread)
		local v = (speed.Min + math.random() * (speed.Max - speed.Min)) * k
		local round = math.random() < 0.22
		local w = (if round then 9 else 7 + math.random() * 6) * k
		local h = (if round then 9 else 13 + math.random() * 9) * k
		local f = Instance.new("Frame")
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		f.BorderSizePixel = 0
		f.BackgroundColor3 = if tint and math.random() < 0.35
			then tint
			else CONFETTI_COLORS[math.random(#CONFETTI_COLORS)]
		f.Size = UDim2.fromOffset(w, h)
		f.ZIndex = 5
		if round then
			local c = Instance.new("UICorner")
			c.CornerRadius = UDim.new(0.5, 0)
			c.Parent = f
		end
		f.Parent = g
		table.insert(bits, {
			Gui = f,
			X = x,
			Y = y,
			VX = math.cos(a) * v,
			VY = math.sin(a) * v,
			R = math.random(0, 360),
			VR = (math.random() * 2 - 1) * 420,
			W = w,
			H = h,
			Flip = 5 + math.random() * 7,
			Phase = math.random() * 6.28,
			Age = 0,
			Life = 2.6 + math.random() * 1.6,
		})
	end
	if not stepConn then
		stepConn = RunService.RenderStepped:Connect(stepBits)
	end
end

-- A star that pops in, spins a little and fades (graphic sparkle).
local function sparkle(g: ScreenGui, x: number, y: number, size: number, color: Color3, delay: number)
	task.delay(delay, function()
		local s = Instance.new("TextLabel")
		s.AnchorPoint = Vector2.new(0.5, 0.5)
		s.BackgroundTransparency = 1
		s.Position = UDim2.fromOffset(x, y)
		s.Size = UDim2.fromOffset(0, 0)
		s.Text = "★"
		s.TextScaled = true
		s.Font = Enum.Font.GothamBlack
		s.TextColor3 = color
		s.ZIndex = 6
		s.Parent = g
		local st = Instance.new("UIStroke")
		st.Color = Color3.new(1, 1, 1)
		st.Thickness = 2
		st.Parent = s
		TweenService:Create(s, TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
			Size = UDim2.fromOffset(size, size),
			Rotation = math.random(-25, 25),
		}):Play()
		task.delay(0.45, function()
			TweenService
				:Create(
					s,
					TweenInfo.new(0.35),
					{ Size = UDim2.fromOffset(size * 0.3, size * 0.3), TextTransparency = 1 }
				)
				:Play()
			TweenService:Create(st, TweenInfo.new(0.35), { Transparency = 1 }):Play()
			task.delay(0.4, function()
				s:Destroy()
			end)
		end)
	end)
end

-- An expanding light ring from the centre (the "pop" before the confetti lands).
local function ring(g: ScreenGui, x: number, y: number, size: number, color: Color3)
	local r = Instance.new("Frame")
	r.AnchorPoint = Vector2.new(0.5, 0.5)
	r.BackgroundTransparency = 1
	r.Position = UDim2.fromOffset(x, y)
	r.Size = UDim2.fromOffset(size * 0.15, size * 0.15)
	r.ZIndex = 4
	r.Parent = g
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0.5, 0)
	c.Parent = r
	local st = Instance.new("UIStroke")
	st.Color = color
	st.Thickness = 14
	st.Parent = r
	local info = TweenInfo.new(0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(r, info, { Size = UDim2.fromOffset(size, size) }):Play()
	TweenService:Create(st, info, { Thickness = 1, Transparency = 1 }):Play()
	task.delay(0.6, function()
		r:Destroy()
	end)
end

function UIKit.Celebrate(size: CelebrateSize, tint: Color3?)
	local g = fxLayer()
	if not g then
		return
	end
	local vs = g.AbsoluteSize
	local k = math.clamp(vs.Y / 760, 0.6, 1.4)
	local cx, cy = vs.X / 2, vs.Y * 0.42
	local gold = Color3.fromRGB(255, 220, 60)
	if size == "Big" then
		ring(g, cx, cy, 520 * k, tint or gold)
		-- Two cannons from the bottom corners, then a second wave a beat later
		burst(g, 0, vs.Y, 55, -58, 14, NumberRange.new(1100, 1700), k, tint)
		burst(g, vs.X, vs.Y, 55, -122, 14, NumberRange.new(1100, 1700), k, tint)
		task.delay(0.35, function()
			burst(g, cx, cy, 50, -90, 75, NumberRange.new(500, 950), k, tint)
		end)
		for i = 1, 8 do
			sparkle(
				g,
				cx + (math.random() * 2 - 1) * vs.X * 0.35,
				cy + (math.random() * 2 - 1) * vs.Y * 0.25,
				(34 + math.random() * 26) * k,
				if i % 2 == 0 then gold else (tint or Color3.new(1, 1, 1)),
				i * 0.07
			)
		end
	elseif size == "Medium" then
		ring(g, cx, cy, 380 * k, tint or gold)
		burst(g, cx, cy, 60, -90, 80, NumberRange.new(500, 1000), k, tint)
		for i = 1, 5 do
			sparkle(
				g,
				cx + (math.random() * 2 - 1) * 240 * k,
				cy + (math.random() * 2 - 1) * 150 * k,
				(28 + math.random() * 20) * k,
				if i % 2 == 0 then gold else (tint or Color3.new(1, 1, 1)),
				i * 0.08
			)
		end
	else
		burst(g, cx, cy, 26, -90, 65, NumberRange.new(400, 750), k, tint)
		for i = 1, 3 do
			sparkle(
				g,
				cx + (math.random() * 2 - 1) * 180 * k,
				cy + (math.random() * 2 - 1) * 110 * k,
				26 * k,
				tint or gold,
				i * 0.08
			)
		end
	end
end

return UIKit
