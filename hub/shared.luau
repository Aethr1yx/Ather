-- Added after the game's own tabs, in every game.
return function(Window, Game)
	local Menu = Window:AddTab("Settings"):AddSection("Menu")
	Menu:AddLabel(`Settings save by themselves, separately for each game. This is {Game.Name}.`)
	Menu:AddDropdown({
		Title = "Blur",
		Options = { "Glass", "Native", "Off" },
		Default = Window.Acrylic,
		Flag = "Blur",
		Callback = function(mode)
			if mode then
				Window:SetAcrylic(mode)
			end
		end,
	})
	Menu:AddButton({
		Title = "Close the menu",
		Callback = function()
			Window:Destroy()
		end,
	})
end
