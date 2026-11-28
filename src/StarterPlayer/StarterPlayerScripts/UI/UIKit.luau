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

return UIKit
