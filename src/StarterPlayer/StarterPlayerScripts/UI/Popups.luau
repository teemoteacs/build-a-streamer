--!strict
-- Popups: toast queue (top centre) + big celebratory reward cards (centre, queued, auto-dismiss) +
-- the "X needs an opponent…" invite card (bottom centre, JOIN / DISMISS) + the CLIPPED! cosmetic frame.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Remotes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Remotes"))

local UIFolder = script.Parent
local Theme = require(UIFolder:WaitForChild("Theme"))
local UIKit = require(UIFolder:WaitForChild("UIKit"))

local Popups = {}

export type Api = {
	Toast: (self: Api, message: string, sound: string?) -> (),
	Reward: (self: Api, title: string, lines: { string }, sound: string?) -> (),
	Invite: (self: Api, payload: any) -> (),
	Clipped: (self: Api, by: string) -> (),
	SetInvitesAllowed: (self: Api, allowed: boolean) -> (),
}

local INK = Color3.fromRGB(17, 18, 23)

function Popups.new(playerGui: PlayerGui): Api
	local gui = Instance.new("ScreenGui")
	gui.Name = "IB_Popups"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 60
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = playerGui

	local toaster = UIKit.NewToaster(gui)

	-- Reward card
	local holder = Instance.new("Frame")
	holder.BackgroundTransparency = 1
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Position = UDim2.fromScale(0.5, 0.32)
	holder.Size = UDim2.fromOffset(320, 130) -- resized to fit its lines in pump() (no dead space)
	holder.Visible = false
	holder.ZIndex = 40
	holder.Parent = gui
	local scale = Instance.new("UIScale")
	scale.Parent = holder
	UIKit.Bevel(holder, "Panel", Color3.fromRGB(120, 60, 230), Color3.fromRGB(50, 24, 120), 40, { Stripes = true })
	local rays = Instance.new("ImageLabel")
	rays.BackgroundTransparency = 1
	rays.Image = Theme.Texture.Glow
	rays.ImageColor3 = Color3.fromRGB(255, 220, 80)
	rays.AnchorPoint = Vector2.new(0.5, 0.5)
	rays.Position = UDim2.fromScale(0.5, 0.5)
	rays.Size = UDim2.fromScale(1.6, 2.2)
	rays.ZIndex = 39
	rays.Parent = holder
	local title =
		UIKit.Text(holder, { Text = "", Size = 34, Color = Color3.fromRGB(255, 225, 60), Outline = 4, ZIndex = 45 })
	title.Position = UDim2.fromOffset(10, 10)
	title.Size = UDim2.new(1, -20, 0, 42)
	local body = UIKit.Text(holder, { Text = "", Size = 22, Outline = 3, ZIndex = 45 })
	body.Position = UDim2.fromOffset(14, 54)
	body.Size = UDim2.new(1, -28, 0, 60)
	body.TextWrapped = true
	body.TextYAlignment = Enum.TextYAlignment.Top

	local queue: { { Title: string, Lines: { string }, Sound: string? } } = {}
	local showing = false
	local function pump()
		if showing or #queue == 0 then
			return
		end
		showing = true
		local item = table.remove(queue, 1) :: any
		title.Text = item.Title
		body.Text = table.concat(item.Lines, "\n")
		-- size the card to its content: title + one row per line, no empty space underneath
		local lineCount = math.max(1, #item.Lines)
		body.Size = UDim2.new(1, -28, 0, lineCount * 27)
		holder.Size = UDim2.fromOffset(320, 54 + lineCount * 27 + 18)
		holder.Visible = true
		scale.Scale = 0.4
		TweenService:Create(scale, Theme.Tween(0.35, Enum.EasingStyle.Back), { Scale = 1 }):Play()
		rays.Rotation = 0
		TweenService:Create(rays, TweenInfo.new(2.6, Enum.EasingStyle.Linear), { Rotation = 90 }):Play()
		UIKit.Play(item.Sound or "Daily")
		UIKit.Celebrate(if item.Sound == "LevelUp" then "Big" else "Medium")
		task.delay(2.4, function()
			TweenService:Create(scale, Theme.Tween(0.2), { Scale = 0.6 }):Play()
			task.wait(0.2)
			holder.Visible = false
			showing = false
			pump()
		end)
	end

	-- Invite card ("X needs an opponent…")
	local invite = Instance.new("Frame")
	invite.AnchorPoint = Vector2.new(0.5, 1)
	invite.Position = UDim2.new(0.5, 0, 1, -90)
	invite.Size = UDim2.fromOffset(520, 120)
	invite.BackgroundColor3 = Color3.fromRGB(40, 43, 52)
	invite.Visible = false
	invite.ZIndex = 30
	invite.Parent = gui
	UIKit.Corner(invite, 16)
	local ist = Instance.new("UIStroke")
	ist.Color = INK
	ist.Thickness = 2.5
	ist.Parent = invite
	local inviteLbl = UIKit.Text(invite, { Text = "", Size = 24, Outline = 3, ZIndex = 31 })
	inviteLbl.Position = UDim2.fromOffset(10, 6)
	inviteLbl.Size = UDim2.new(1, -20, 0, 40)
	local pendingTable: string? = nil
	local joinBtn = UIKit.Button({
		Color = "Green",
		Label = "JOIN",
		Width = 230,
		Height = 56,
		Parent = invite,
		ZIndex = 32,
		OnActivated = function()
			if pendingTable then
				Remotes.GetEvent("TableAction"):FireServer({ Action = "JoinTable", TableId = pendingTable })
			end
			invite.Visible = false
		end,
	})
	joinBtn.Root.Position = UDim2.fromOffset(20, 52)
	local dismissBtn = UIKit.Button({
		Color = "Red",
		Label = "DISMISS",
		Width = 230,
		Height = 56,
		Parent = invite,
		ZIndex = 32,
		OnActivated = function()
			invite.Visible = false
		end,
	})
	dismissBtn.Root.Position = UDim2.fromOffset(270, 52)
	local invitesAllowed = true
	local inviteToken = 0

	-- CLIPPED! frame
	local clip = Instance.new("TextLabel")
	clip.AnchorPoint = Vector2.new(0.5, 0.5)
	clip.Position = UDim2.fromScale(0.5, 0.3)
	clip.Size = UDim2.fromOffset(520, 110)
	clip.BackgroundColor3 = Color3.fromRGB(255, 48, 92)
	clip.TextColor3 = Color3.new(1, 1, 1)
	clip.Font = Theme.Font.Display
	clip.TextScaled = true
	clip.Visible = false
	clip.ZIndex = 50
	clip.Parent = gui
	UIKit.Corner(clip, 16)

	local api = {} :: Api
	function api.Toast(_self: Api, message: string, sound: string?)
		toaster:Push(message)
		if sound then
			UIKit.Play(sound)
		end
	end
	function api.Reward(_self: Api, t: string, lines: { string }, sound: string?)
		table.insert(queue, { Title = t, Lines = lines, Sound = sound })
		pump()
	end
	function api.Invite(_self: Api, payload: any)
		if not invitesAllowed then
			return
		end
		inviteToken += 1
		local token = inviteToken
		pendingTable = payload.TableId
		inviteLbl.Text = string.format("%s needs an opponent…", payload.DisplayName or "Someone")
		invite.Visible = true
		UIKit.Play("Open")
		task.delay(8, function()
			if inviteToken == token then
				invite.Visible = false
			end
		end)
	end
	function api.SetInvitesAllowed(_self: Api, allowed: boolean)
		invitesAllowed = allowed
		if not allowed then
			invite.Visible = false
		end
	end
	function api.Clipped(_self: Api, by: string)
		clip.Text = "📸 CLIPPED by " .. by .. "!"
		clip.Visible = true
		local cam = Workspace.CurrentCamera
		local _ = cam
		task.delay(2, function()
			clip.Visible = false
		end)
	end
	return api
end

return Popups
