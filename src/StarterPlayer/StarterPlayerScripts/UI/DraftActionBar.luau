--!strict
-- Draft action bar (Figma: Screens / "Draft — 1280x720" ActionBar and "Draft — Mobile" ContextualBar).
-- Desktop: REVEAL ALL · SEE BEST · REROLL · STEAL · SHUFFLE, each showing its free charges ("x2") or price.
-- Touch:   max 3 contextual buttons: HINTS (opens See Best / Reveal All) · REROLL · STEAL (only with a target).
-- Last-chance window (both): SHUFFLE · +1 SPIN · READY.  Queueing: PLAY AI NOW.
-- Lives in its own ScreenGui at 1:1 scale so phone touch targets stay >= 44px. Display + intents only.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local UIFolder = script.Parent
local Theme = require(UIFolder:WaitForChild("Theme"))
local UIKit = require(UIFolder:WaitForChild("UIKit"))
local GameConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GameConfig"))

local DraftActionBar = {}

export type Actions = {
	OnRevealAll: () -> (),
	OnSeeBest: () -> (),
	OnHints: () -> (),
	OnReroll: () -> (),
	OnSteal: () -> (),
	OnShuffle: () -> (),
	OnExtraSpin: () -> (),
	OnReady: () -> (),
	OnPlayAI: () -> (),
}

export type Context = {
	Restricted: boolean, -- PolicyService: paid random items hidden
	Rerolls: number, -- free tokens + paid credits
	Steals: number,
	SeeBest: number,
	RevealAll: number,
	Shuffle: number,
	ExtraSpin: number,
	HasStealTarget: boolean,
}

export type Bar = {
	Gui: ScreenGui,
	Render: (self: Bar, phase: string, ctx: Context) -> (),
	Hide: (self: Bar) -> (),
	IsTouch: (self: Bar) -> boolean,
}

local function priceTag(productKey: string, charges: number): string
	if charges > 0 then
		return "x" .. tostring(charges)
	end
	local prod = (GameConfig.DEV_PRODUCTS :: any)[productKey]
	return if prod then (tostring(prod.PriceRobux) .. " R$") else ""
end

function DraftActionBar.new(playerGui: PlayerGui, actions: Actions): Bar
	local gui = Instance.new("ScreenGui")
	gui.Name = "BuildAStreamerDraftActions"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 12
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	gui.Enabled = false
	gui.Parent = playerGui

	local function isTouch(): boolean
		local cam = Workspace.CurrentCamera
		local short = cam ~= nil and cam.ViewportSize.Y < 520
		return short or (UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled)
	end

	local scale = Instance.new("UIScale")
	scale.Parent = gui
	local function updateScale()
		local cam = Workspace.CurrentCamera
		if not cam then
			return
		end
		local v = cam.ViewportSize
		scale.Scale = if isTouch() then 1 else math.clamp(math.min(v.X / 1280, v.Y / 720), 0.8, 1.0)
	end
	local cam0 = Workspace.CurrentCamera
	if cam0 then
		cam0:GetPropertyChangedSignal("ViewportSize"):Connect(updateScale)
	end
	updateScale()

	local holder = Instance.new("Frame")
	holder.Name = "ActionBar"
	holder.BackgroundTransparency = 1
	holder.AnchorPoint = Vector2.new(0.5, 1)
	holder.Position = UDim2.new(0.5, 0, 1, -12)
	holder.AutomaticSize = Enum.AutomaticSize.XY
	holder.Size = UDim2.new()
	holder.Parent = gui
	local list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Horizontal
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	list.VerticalAlignment = Enum.VerticalAlignment.Bottom
	list.Padding = UDim.new(0, 12)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = holder

	local touch = isTouch()
	local h = if touch then 48 else 54
	local ts = if touch then 19 else 22
	local function mk(order: number, color: Theme.ButtonColor, label: string, icon: string, cb: () -> ()): UIKit.Button
		local b = UIKit.Button({
			Color = color,
			Label = label,
			Icon = icon,
			Height = h,
			TextSize = ts,
			LayoutOrder = order,
			Parent = holder,
			OnActivated = cb,
		})
		b.Root.Visible = false
		return b
	end

	local B = {
		RevealAll = mk(1, "Purple", "REVEAL ALL", "👁", actions.OnRevealAll),
		SeeBest = mk(2, "Gold", "SEE BEST", "👑", actions.OnSeeBest),
		Hints = mk(3, "Gold", "HINTS", "💡", actions.OnHints),
		Reroll = mk(4, "Green", "REROLL", "🎲", actions.OnReroll),
		Steal = mk(5, "Red", "STEAL", "🦹", actions.OnSteal),
		Shuffle = mk(6, "Blue", "SHUFFLE", "🔀", actions.OnShuffle),
		ExtraSpin = mk(7, "Purple", "+1 SPIN", "➕", actions.OnExtraSpin),
		Ready = mk(8, "Green", "READY", "▶", actions.OnReady),
		PlayAI = mk(9, "Green", "PLAY AI NOW", "🤖", actions.OnPlayAI),
	}

	local bar = {} :: Bar
	bar.Gui = gui

	function bar.IsTouch(_self: Bar): boolean
		return touch
	end

	function bar.Hide(_self: Bar)
		gui.Enabled = false
	end

	function bar.Render(_self: Bar, phase: string, ctx: Context)
		touch = isTouch()
		local show: { [string]: boolean } = {}
		if phase == "Queueing" then
			show.PlayAI = true
		elseif phase == "Drafting" then
			if touch then
				show.Hints = true
				show.Reroll = ctx.Rerolls > 0 or not ctx.Restricted
				show.Steal = ctx.HasStealTarget
			else
				show.RevealAll = true
				show.SeeBest = true
				show.Reroll = ctx.Rerolls > 0 or not ctx.Restricted
				show.Steal = true
				show.Shuffle = true
			end
		elseif phase == "LastChance" then
			show.Shuffle = true
			show.ExtraSpin = ctx.ExtraSpin > 0 or not ctx.Restricted
			show.Ready = true
		end

		B.RevealAll:SetCount(priceTag("RevealAll", ctx.RevealAll))
		B.SeeBest:SetCount(priceTag("SeeBest", ctx.SeeBest))
		B.Reroll:SetCount(if ctx.Rerolls > 0 then ("FREE x" .. ctx.Rerolls) else priceTag("Reroll", 0))
		B.Steal:SetCount(if ctx.Steals > 0 then ("FREE x" .. ctx.Steals) else priceTag("Steal", 0))
		B.Shuffle:SetCount(priceTag("Shuffle", ctx.Shuffle))
		B.ExtraSpin:SetCount(priceTag("ExtraSpin", ctx.ExtraSpin))
		B.Hints:SetCount(nil)
		B.Ready:SetCount(nil)
		B.PlayAI:SetCount(nil)
		-- Desktop STEAL is always visible but only active with an unshielded locked card to take.
		B.Steal:SetEnabled(ctx.HasStealTarget)

		local any = false
		for key, btn in pairs(B) do
			local v = show[key] == true
			btn.Root.Visible = v
			any = any or v
		end
		gui.Enabled = any
	end

	return bar
end

return DraftActionBar
