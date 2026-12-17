-- Using things, like the browser game: look at something you can use and it lights up with an
-- outline, and a red "[E] Open · Chest" appears under the crosshair. Press E (or X on a gamepad,
-- or tap the button) to use it; hold prompts fill up while you hold. It is always the thing you
-- are looking at that you use, never something behind you that happens to be closer.
local ProximityPromptService = game:GetService("ProximityPromptService")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")

local Prompts = {}
local camera = workspace.CurrentCamera

local function wherePrompt(p)
	local host = p.Parent
	if not host then
		return nil
	end
	if host:IsA("Attachment") then
		return host.WorldPosition, nil
	elseif host:IsA("BasePart") then
		return host.Position, host
	elseif host:IsA("Model") then
		return host:GetPivot().Position, host
	end
	return nil
end

-- every prompt is chosen here, not by Roblox: no key of its own, always reported when in range
local function adopt(p)
	if p:IsA("ProximityPrompt") then
		p.Exclusivity = Enum.ProximityPromptExclusivity.AlwaysShow
		p.KeyboardKeyCode = Enum.KeyCode.Unknown
		p.GamepadKeyCode = Enum.KeyCode.Unknown
	end
end

function Prompts.start(HUD, canAct)
	local shown = {}
	local current, holding, holdStart = nil, false, nil
	local button = HUD.prompt
	local outline = Instance.new("Highlight")
	outline.FillTransparency = 1
	outline.OutlineColor = Color3.fromRGB(255, 236, 190)
	outline.OutlineTransparency = 0.1
	outline.DepthMode = Enum.HighlightDepthMode.Occluded
	outline.Enabled = false
	outline.Parent = workspace

	for _, d in ipairs(workspace:GetDescendants()) do
		adopt(d)
	end
	workspace.DescendantAdded:Connect(adopt)

	local function label(p)
		local key = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled and "" or (UserInputService.GamepadEnabled and not UserInputService.KeyboardEnabled and "[X]  " or "[E]  ")
		return key .. p.ActionText .. (p.ObjectText ~= "" and (" · " .. p.ObjectText) or "")
	end
	ProximityPromptService.PromptShown:Connect(function(p)
		shown[p] = true
	end)
	ProximityPromptService.PromptHidden:Connect(function(p)
		shown[p] = nil
	end)
	ProximityPromptService.PromptTriggered:Connect(function(p)
		if p == current then
			holding, holdStart = false, nil
			HUD.promptFill.Size = UDim2.fromScale(0, 1)
		end
	end)

	local function release()
		if current and holding then
			current:InputHoldEnd()
		end
		holding, holdStart = false, nil
		HUD.promptFill.Size = UDim2.fromScale(0, 1)
	end
	local function press()
		if canAct() and current and not holding then
			holding, holdStart = true, os.clock()
			current:InputHoldBegin()
			if current.HoldDuration <= 0 then
				task.delay(0.05, release)
			end
		end
	end

	RunService.RenderStepped:Connect(function()
		-- the prompt nearest the middle of the screen (and not too far off to the side) wins
		local camCF = camera.CFrame
		local look = camCF.LookVector
		local best, bestScore, bestHost = nil, math.huge, nil
		for p in pairs(shown) do
			if p.Parent and p.Enabled then
				local pos, host = wherePrompt(p)
				if pos then
					local to = pos - camCF.Position
					local dist = to.Magnitude
					local angle = math.deg(math.acos(math.clamp(to.Unit:Dot(look), -1, 1)))
					local limit = dist < 6 and 70 or 34
					if angle < limit then
						local score = angle + dist * 0.6
						if score < bestScore then
							best, bestScore, bestHost = p, score, host
						end
					end
				else
					shown[p] = nil
				end
			else
				shown[p] = nil
			end
		end
		if not canAct() then best = nil end
		if best ~= current then
			release()
			current = best
		end
		if current then
			local t = label(current)
			if button.Text ~= t then
				button.Text = t
				button.TextWrapped = true
				button.Size = UDim2.fromOffset(math.clamp(#t * 9 + 44, 195, math.max(195, camera.ViewportSize.X * 0.88)), 42)
			end
			button.Visible = true
			-- outline what you are about to use (not whole houses)
			local adornee = bestHost
			if adornee and adornee:IsA("BasePart") and adornee.Size.Magnitude > 40 then
				adornee = nil
			elseif adornee and adornee:IsA("Model") then
				local _, size = adornee:GetBoundingBox()
				if size.Magnitude > 40 then
					adornee = nil
				end
			end
			outline.Adornee = adornee
			outline.Enabled = adornee ~= nil
			if holding and holdStart and current.HoldDuration > 0 then
				local f = math.clamp((os.clock() - holdStart) / current.HoldDuration, 0, 1)
				HUD.promptFill.Size = UDim2.fromScale(f, 1)
			end
		else
			button.Visible = false
			outline.Enabled = false
		end
	end)

	UserInputService.InputBegan:Connect(function(input, processed)
		if processed then
			return
		end
		if input.KeyCode == Enum.KeyCode.E or input.KeyCode == Enum.KeyCode.ButtonX then
			press()
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input.KeyCode == Enum.KeyCode.E or input.KeyCode == Enum.KeyCode.ButtonX then
			release()
		end
	end)
	button.MouseButton1Down:Connect(press)
	button.MouseButton1Up:Connect(release)
end

return Prompts
