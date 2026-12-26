--!strict
local vide = require(game:GetService("ReplicatedStorage").Packages.vide)

local function mountHealthText(dummy: MeshPart, readHealth: () -> number): () -> ()
	return vide.mount(function(): BillboardGui
		return vide.create("BillboardGui")({
			Name = "Health",
			Adornee = dummy,
			Size = UDim2.fromOffset(120, 32),
			StudsOffsetWorldSpace = Vector3.new(0, dummy.Size.Y / 2 + 0.8, 0),
			MaxDistance = 125,
			LightInfluence = 0,
			vide.create("TextLabel")({
				Name = "Value",
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				Font = Enum.Font.GothamBold,
				TextSize = 19,
				TextColor3 = Color3.fromRGB(86, 255, 116),
				TextStrokeColor3 = Color3.fromRGB(9, 38, 17),
				TextStrokeTransparency = 0.15,
				Text = function(): string
					return `{readHealth()} HP`
				end,
			}),
		})
	end, dummy)
end

return mountHealthText
