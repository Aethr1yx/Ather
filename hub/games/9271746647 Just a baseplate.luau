-- The number that starts the file name is the game's universe id.
return function(Window, Game)
	local Lighting = game:GetService("Lighting")
	local camera = workspace.CurrentCamera
	local startFov, startTime = camera.FieldOfView, Lighting.ClockTime

	local View = Window:AddTab("View"):AddSection("Camera")
	View:AddSlider({
		Title = "Field of view",
		Min = 40,
		Max = 120,
		Default = math.round(startFov),
		Suffix = "°",
		Flag = "FieldOfView",
		Callback = function(value)
			camera.FieldOfView = value
		end,
	})

	local World = Window:AddTab("World"):AddSection("Lighting")
	World:AddSlider({
		Title = "Time of day",
		Description = "Only you see this",
		Min = 0,
		Max = 24,
		Step = 0.5,
		Default = startTime,
		Flag = "TimeOfDay",
		Callback = function(value)
			Lighting.ClockTime = value
		end,
	})

	-- Put things back when the menu is closed.
	Window:OnClose(function()
		camera.FieldOfView = startFov
		Lighting.ClockTime = startTime
	end)
end
