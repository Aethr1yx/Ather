-- Shown in games that have no file in games/.
return function(Window, Game)
	local Section = Window:AddTab("Home"):AddSection(Game.Name)
	Section:AddLabel("This game doesn't have its own modules yet.")
	Section:AddLabel(`Universe id: {Game.UniverseId}`)
end
