--!strict
-- Short interactive tutorial: one card at a time with a bouncing arrow pointing at the thing to tap.
-- Steps advance on real actions (claiming daily, joining a table, picking a slot, reaching the showdown) or NEXT.
-- Progress is saved on the server (Tutorial.Step / Done) so it only runs once; Settings → REPLAY TUTORIAL.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local Remotes = require(Shared:WaitForChild("Remotes"))

local UIFolder = script.Parent
local Theme = require(UIFolder:WaitForChild("Theme"))
local UIKit = require(UIFolder:WaitForChild("UIKit"))

local Tutorial = {}

export type Api = {
	Start: (self: Api, fromStep: number?) -> (),
	Signal: (self: Api, stepId: string) -> (), -- the player did the thing for this step
	IsRunning: (self: Api) -> boolean,
	SetArrowTarget: (self: Api, stepId: string, target: GuiObject?) -> (),
}

local INK = Color3.fromRGB(17, 18, 23)

function Tutorial.new(playerGui: PlayerGui): Api
	local gui = Instance.new("ScreenGui")
	gui.Name = "IB_Tutorial"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 25 -- above the match screen (20), below menus (30) and popups (60)
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Enabled = false
	gui.Parent = playerGui

	local panel = Instance.new("Frame")
	panel.AnchorPoint = Vector2.new(0.5, 0)
	panel.Position = UDim2.new(0.5, 0, 0, 70)
	panel.Size = UDim2.fromOffset(560, 150)
	panel.BackgroundColor3 = Color3.fromRGB(40, 43, 52)
	panel.ZIndex = 10
	panel.Parent = gui
	UIKit.Corner(panel, 18)
	local ps = Instance.new("UIStroke")
	ps.Color = Color3.fromRGB(255, 210, 60)
	ps.Thickness = 2.5
	ps.Parent = panel
	local scale = Instance.new("UIScale")
	scale.Parent = panel
	local stepLbl = UIKit.Text(panel, { Text = "", Size = 16, Color = Theme.Color.TextGold, Outline = 2, ZIndex = 11 })
	stepLbl.Position = UDim2.fromOffset(16, 8)
	stepLbl.Size = UDim2.new(1, -32, 0, 20)
	stepLbl.TextXAlignment = Enum.TextXAlignment.Left
	local body = UIKit.Text(panel, { Text = "", Size = 22, Outline = 3, ZIndex = 11 })
	body.Position = UDim2.fromOffset(16, 30)
	body.Size = UDim2.new(1, -32, 0, 64)
	body.TextWrapped = true
	body.TextScaled = true -- long steps shrink to fit (the in-match panel is narrower)
	for _, lbl in ipairs({ body, body:FindFirstChild("Main") }) do
		if lbl then
			local c = Instance.new("UITextSizeConstraint")
			c.MaxTextSize = 22
			c.Parent = lbl
		end
	end
	body.TextXAlignment = Enum.TextXAlignment.Left
	local nextBtn = UIKit.Button({
		Color = "Green",
		Label = "NEXT",
		Width = 150,
		Height = 46,
		TextSize = 20,
		Parent = panel,
		ZIndex = 12,
	})
	nextBtn.Root.Position = UDim2.new(1, -166, 0, 98)
	local skipBtn = UIKit.Button({
		Color = "Red",
		Label = "SKIP",
		Width = 110,
		Height = 46,
		TextSize = 18,
		Parent = panel,
		ZIndex = 12,
	})
	skipBtn.Root.Position = UDim2.fromOffset(16, 98)

	local arrow = UIKit.Text(gui, { Text = "👇", Size = 54, Outline = 0, ZIndex = 20 })
	arrow.Size = UDim2.fromOffset(70, 70)
	arrow.AnchorPoint = Vector2.new(0.5, 1)
	arrow.Visible = false

	local steps = GameConfig.TUTORIAL_STEPS
	local index = 0
	local running = false
	local targets: { [string]: GuiObject } = {}
	-- Steps the player completes by doing something (NEXT is hidden until then, SKIP always works).
	local ACTION_STEPS = { Daily = true, Play = true, Slot = true }

	local function save(done: boolean)
		Remotes.GetEvent("ProgressionAction"):FireServer({ Action = "TutorialStep", Step = index, Done = done })
	end

	local function finish()
		running = false
		gui.Enabled = false
		arrow.Visible = false
		save(true)
	end

	local function showStep()
		local step = steps[index]
		if not step then
			finish()
			return
		end
		-- In-match steps sit in the top-right corner so the draft header stays readable.
		local inMatch = step.Id == "Roll" or step.Id == "Slot" or step.Id == "Showdown"
		panel.AnchorPoint = if inMatch then Vector2.new(1, 0) else Vector2.new(0.5, 0)
		panel.Position = if inMatch then UDim2.new(1, -12, 0, 56) else UDim2.new(0.5, 0, 0, 70)
		panel.Size = UDim2.fromOffset(if inMatch then 300 else 560, 150)
		stepLbl.Text = string.format("TUTORIAL %d / %d", index, #steps)
		body.Text = step.Text
		nextBtn.Root.Visible = not ACTION_STEPS[step.Id]
		nextBtn:SetLabel(if index == #steps then "LET'S GO!" else "NEXT")
		-- Fit small screens: the card is authored for ~720px-tall viewports.
		local cam = workspace.CurrentCamera
		local base = if cam then math.clamp(cam.ViewportSize.Y / 720, 0.55, 1) else 1
		scale.Scale = base * 0.85
		TweenService:Create(scale, Theme.Tween(0.25, Enum.EasingStyle.Back), { Scale = base }):Play()
		UIKit.Play("Open")
		save(false)
	end

	local function advance()
		index += 1
		showStep()
	end
	nextBtn.Activated:Connect(advance)
	skipBtn.Activated:Connect(finish)

	-- Arrow follows the current step's target, bobbing.
	task.spawn(function()
		while gui.Parent do
			local step = running and steps[index]
			local target = step and targets[step.Id]
			if target and target.Visible and target.AbsoluteSize.X > 0 then
				local p = target.AbsolutePosition
				local s = target.AbsoluteSize
				arrow.Visible = true
				arrow.Position = UDim2.fromOffset(p.X + s.X / 2, p.Y - 4 + math.sin(os.clock() * 6) * 6)
			else
				arrow.Visible = false
			end
			task.wait()
		end
	end)

	local api = {} :: Api
	function api.Start(_self: Api, fromStep: number?)
		running = true
		gui.Enabled = true
		index = math.clamp(fromStep or 1, 1, #steps)
		showStep()
	end
	function api.Signal(_self: Api, stepId: string)
		if not running then
			return
		end
		-- Doing a step's action completes it AND anything before it (players often act before reading).
		for i, step in ipairs(steps) do
			if step.Id == stepId and i >= index then
				index = i
				advance()
				return
			end
		end
	end
	function api.IsRunning(_self: Api): boolean
		return running
	end
	function api.SetArrowTarget(_self: Api, stepId: string, target: GuiObject?)
		if target then
			targets[stepId] = target
		end
	end
	local _ = INK
	return api
end

return Tutorial
