--!nonstrict
-- Shows every control. In Studio, put Ather.luau in ReplicatedStorage as a
-- ModuleScript called "Ather" and run this from a LocalScript.
local Ather = require(game:GetService("ReplicatedStorage"):WaitForChild("Ather"))

local Loader = Ather:CreateLoader({ Title = "Ather", Status = "Building the menu" })

local Window = Ather:CreateWindow({
	Title = "Ather",
	Subtitle = "Demo",
	ToggleKey = Enum.KeyCode.RightShift,
})
Window:SetVisible(false)

local Main = Window:AddTab("Main")
local Settings = Window:AddTab("Settings")

local Player = Main:AddSection("Player")
Player:AddToggle({
	Title = "Show overlay",
	Description = "Turns the example overlay on and off",
	Default = true,
	Flag = "Overlay",
	Callback = function(on)
		print("Overlay", on)
	end,
})
Player:AddSlider({
	Title = "Field of view",
	Min = 40,
	Max = 120,
	Default = 70,
	Suffix = "°",
	Flag = "FieldOfView",
	Callback = function(value)
		workspace.CurrentCamera.FieldOfView = value
	end,
})
Player:AddDropdown({
	Title = "Quality",
	Options = { "Low", "Medium", "High" },
	Default = "High",
	Flag = "Quality",
})
Player:AddKeybind({
	Title = "Say hello",
	Default = Enum.KeyCode.H,
	Flag = "HelloKey",
	Callback = function()
		Window:Notify({ Title = "Hello", Content = "You pressed the keybind." })
	end,
})

local Look = Settings:AddSection("Appearance")
Look:AddColorPicker({
	Title = "Accent",
	Default = Window.Accent,
	Flag = "Accent",
	Callback = function(color)
		Window:SetAccent(color)
	end,
})
Look:AddDropdown({
	Title = "Acrylic",
	Description = "Native needs Roblox's UIBlur",
	Options = { "Glass", "Native", "Off" },
	Default = "Glass",
	Callback = function(mode)
		if mode then
			Window:SetAcrylic(mode)
		end
	end,
})

local Config = Settings:AddSection("Config")
local Name = Config:AddInput({ Title = "Name", Default = "default" })
Config:AddButton({
	Title = "Save",
	Callback = function()
		local saved = Window:SaveConfig(Name.Value)
		Window:Notify({
			Type = if saved then "Success" else "Error",
			Title = if saved then "Config saved" else "Saving files isn't available here",
		})
	end,
})
Config:AddButton({
	Title = "Load",
	Callback = function()
		local loaded = Window:LoadConfig(Name.Value)
		Window:Notify({
			Type = if loaded then "Success" else "Warning",
			Title = if loaded then "Config loaded" else "No config with that name",
		})
	end,
})

Loader:Finish()
Window:SetVisible(true)
Window:Notify({
	Title = "Welcome",
	Content = `Loaded for {if Loader.Game then Loader.Game.Name else "this game"}. RightShift hides the menu.`,
	Buttons = { { Title = "Got it" } },
})
