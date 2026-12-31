# Ather

A dark, clear acrylic UI library for Roblox, in one file: [`src/Ather.luau`](src/Ather.luau).

![Preview](docs/preview.png)

*The preview is a browser render of the library's real UI tree, not an in-game screenshot.*

## Use it

```lua
-- As a ModuleScript
local Ather = require(game:GetService("ReplicatedStorage").Ather)
-- Or from a URL, if your environment supports loadstring
local Ather = loadstring(game:HttpGet("<raw link to Ather.luau>"))()

local Window = Ather:CreateWindow({ Title = "My script", ToggleKey = Enum.KeyCode.RightShift })
local Section = Window:AddTab("Main"):AddSection("Player")

local Toggle = Section:AddToggle({
	Title = "Enabled",
	Flag = "Enabled",
	Callback = function(on) print(on) end,
})
Toggle:Set(true)
```

[`examples/demo.luau`](examples/demo.luau) shows nearly every control.

## Window

`Ather:CreateWindow(options)`; every option can be left out.

| Option | Default | |
|---|---|---|
| `Title`, `Subtitle` | `"Ather"`, none | |
| `Size` | `Vector2.new(620, 420)` | Shrinks to fit small screens |
| `ToggleKey` | `RightShift` | Shows and hides the window. Touch devices get a button |
| `Accent` | soft blue | |
| `Acrylic` | `"Glass"` | See below |
| `ConfigFolder` | `"Ather"` | |
| `Parent` | `gethui()`, else `PlayerGui` | |
| `OnDestroy` | none | Runs when the window is closed; stop your loops here |

Methods: `AddTab(title or { Title, Icon })`, `SelectTab(tab)`, `Notify({ Title, Content, Duration })`,
`SetVisible(bool)`, `Toggle()`, `SetAccent(color)`, `SetAcrylic(mode)`, `Destroy()`.

## Controls

Call these on `Tab:AddSection(title)`. All except labels take `Title`, `Description` and `Callback`.

| Method | Extra options | Value |
|---|---|---|
| `AddToggle` | `Default` | boolean |
| `AddSlider` | `Min`, `Max`, `Step`, `Suffix`, `Default` | number |
| `AddDropdown` | `Options`, `Multi`, `Default` | string or nil; a list with `Multi` |
| `AddInput` | `Placeholder`, `Numeric`, `Default` | string |
| `AddKeybind` | `Default` | KeyCode or nil |
| `AddColorPicker` | `Default` | Color3 |
| `AddButton` | | |
| `AddLabel(text)` | | |

Controls with a value return an object with `.Value`, `:Set(value)` and `:OnChanged(callback)`.
Dropdowns also have `:SetOptions(list)`. `Default` does not run the callback. A keybind's
`Callback` runs when the key is pressed, and `OnChanged` when it is rebound.

## Configs

Give a control a `Flag` and it is saved. `Window:SaveConfig(name)` and `Window:LoadConfig(name)`
use files and return `false` where there are no file functions. `Window:ExportConfig()` and
`Window:ImportConfig(json)` use a string and work anywhere. Loading runs the callbacks.

## Acrylic modes

- `"Glass"` blurs the game with a glass part and depth of field. It needs a higher graphics
  level; on lower ones the window stays clear and dark without blur. The game's own depth of
  field is paused while the window is open.
- `"Native"` uses Roblox's `UIBlur`. In December 2026 that was a Studio beta and drew nothing
  in live games.
- `"Off"` is only the dark tint.

Colours, transparency and corner radius are in `Ather.Theme`; change them before `CreateWindow`.
