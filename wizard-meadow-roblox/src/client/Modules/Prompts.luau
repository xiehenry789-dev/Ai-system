-- Interaction prompts drawn like the original game: a red "[E] Talk to Mara" under the crosshair.
-- Hold prompts fill up while you hold; on a phone you tap (or hold) the button itself.
local ProximityPromptService = game:GetService("ProximityPromptService")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")

local Prompts = {}

function Prompts.start(HUD)
	local current, holdStart = nil, nil
	local button = HUD.prompt
	local function label(p)
		local key = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled and "" or "[" .. (p.KeyboardKeyCode.Name) .. "]  "
		local text = p.ActionText .. (p.ObjectText ~= "" and (" · " .. p.ObjectText) or "")
		return key .. text
	end
	ProximityPromptService.PromptShown:Connect(function(p)
		current = p
		button.Text = label(p)
		button.Size = UDim2.fromOffset(math.max(200, #button.Text * 10 + 40), 36)
		button.Visible = true
		HUD.promptFill.Size = UDim2.fromScale(0, 1)
	end)
	ProximityPromptService.PromptHidden:Connect(function(p)
		if p == current then
			current = nil
			button.Visible = false
		end
	end)
	ProximityPromptService.PromptButtonHoldBegan:Connect(function(p)
		if p == current then
			holdStart = os.clock()
		end
	end)
	ProximityPromptService.PromptButtonHoldEnded:Connect(function(p)
		holdStart = nil
		HUD.promptFill.Size = UDim2.fromScale(0, 1)
	end)
	ProximityPromptService.PromptTriggered:Connect(function(p)
		holdStart = nil
		HUD.promptFill.Size = UDim2.fromScale(0, 1)
		if p == current then
			button.Text = label(p)
		end
	end)
	-- text can change while it is showing (Open / Close)
	RunService.RenderStepped:Connect(function()
		if current then
			local t = label(current)
			if button.Text ~= t then
				button.Text = t
			end
			if holdStart and current.HoldDuration > 0 then
				HUD.promptFill.Size = UDim2.fromScale(math.clamp((os.clock() - holdStart) / current.HoldDuration, 0, 1), 1)
			end
		end
	end)
	button.MouseButton1Down:Connect(function()
		if current then
			current:InputHoldBegin()
		end
	end)
	button.MouseButton1Up:Connect(function()
		if current then
			current:InputHoldEnd()
		end
	end)
end

return Prompts
