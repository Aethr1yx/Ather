# Ather

A dark, clear acrylic UI library with a purple accent for Roblox, in one file: [`src/Ather.luau`](src/Ather.luau).

![Preview](docs/preview.png)

![Loading screen, key prompt and notifications](docs/preview-start.png)

*The previews are a browser render of the library's real UI tree, not in-game screenshots.*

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
| `Size` | `Vector2.new(620, 420)` | Starting size. Shrinks to fit small screens |
| `Resizable` | `true` | Drag the bottom right corner. The size is saved with the config, as `WindowSize` |
| `MinSize` | `Vector2.new(480, 300)` | Smallest it can be dragged to |
| `ToggleKey` | `RightShift` | Shows and hides the window. Touch devices get a button |
| `Accent` | purple | Set by your script. The menu gives players no way to change it |
| `Acrylic` | `"Glass"` | See below |
| `Visible` | `true` | `false` keeps it closed until `SetVisible(true)` |
| `ConfigFolder` | `"Ather"` | |
| `Parent` | `gethui()`, else `PlayerGui` | |
| `OnDestroy` | none | Runs when the window is closed; stop your loops here |

Methods: `AddTab(title or { Title, Icon })`, `SelectTab(tab)`, `Notify({ Title, Content, Duration })`,
`SetVisible(bool)`, `Toggle()`, `SetSize(size)`, `SetAccent(color)`, `SetAcrylic(mode)`, `OnClose(callback)`, `Destroy()`.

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

## A menu for each game

[`hub/`](hub) is a hub that gives every game its own modules and saved settings:

| File | What it is |
|---|---|
| `hub/games/<universe id> <any name>.luau` | One game's tabs and modules |
| `hub/default.luau` | Shown in games without a file. It displays the universe id |
| `hub/shared.luau` | Added in every game, after the game's own tabs |
| `hub/config.luau` | Title, toggle key and other window options |

To add a game, join it, run the hub and note the universe id. Then make a file that starts with
that number:

```lua
return function(Window, Game)
	local Main = Window:AddTab("Main"):AddSection("Player")
	Main:AddToggle({ Title = "My module", Flag = "MyModule", Callback = function(on) end })

	Window:OnClose(function()
		-- stop loops and undo changes
	end)
end
```

Run `node hub/build.mjs` to join everything into `dist/hub.luau`. That one file is the whole
script: run it directly, or upload it to the key server.

Controls with a `Flag` save by themselves to `Ather/games/<universe id>/settings.json`, so two
games can use the same flag without clashing. Only the current game's module runs, but the file
contains all of them. A file can start with a place id instead, and wins over the universe id.
Running the hub again replaces the open menu.

Without the `hub/` folder, call `Ather:LoadGame({ Games = { [id] = build }, Default = build,
Shared = build })` yourself, with any `CreateWindow` options.

## Loading screen

```lua
local Loader = Ather:CreateLoader({ Title = "My hub", Status = "Loading" })
Loader:Set(0.5, "Building the menu") -- progress from 0 to 1
Loader:Finish() -- waits until it has been up for MinTime (1.5 seconds), then closes
```

It looks the game up from its place id and shows the name and thumbnail. `Loader.Game` holds
the result once found. `Ather:GetGame()` gives the same thing without a loading screen:
`PlaceId`, `UniverseId`, `Name`, `Thumbnail` and `Icon`. Use `UniverseId` to choose a script
per game, because it is the same in every place of that game.

## Notifications

```lua
local Notice = Ather:Notify({
	Type = "Success", -- Info, Success, Warning or Error
	Title = "Config saved",
	Content = "Everything is stored.",
	Duration = 5, -- 0 stays until closed
	Buttons = { { Title = "Undo", Callback = undo }, { Title = "OK" } },
})
Notice:Set({ Content = "Updated text" })
Notice:Close()
```

`Window:Notify` does the same in the window's accent colour. Clicking one closes it, and at
most five show at once.

## Key system

`Ather:KeySystem(options)` waits for a working key and returns `true`, or `false` if the player
closes the prompt. Options: `Title`, `Note`, `Link` (adds a "Get key" button that copies it),
`SaveKey` (default `true`, remembers the key), `ConfigFolder`, and one of these checks:

| Check | How hard it is to bypass |
|---|---|
| `Endpoint` | **Use this one.** Your server holds the script and sends it only for a working key, so there is no check in the client worth removing |
| `Hashes` + `Salt` | Keeps the keys secret, but anyone can edit the check out of the script. Obfuscating the file only slows that down |
| `Verify = function(key)` | Your own check. Return `true`, or `false` and a message |

No check stops someone with a valid key from copying the script after it reaches them.
Limiting each key to one device, and revoking leaked keys, keeps that in hand. The device id
comes from the player's computer, so a determined person can fake it.

### With a server

The public part is only a small loader:

```lua
local Ather = loadstring(game:HttpGet("<raw link to Ather.luau>"))()
local ok, source = Ather:KeySystem({
	Title = "My hub",
	Link = "https://example.com/get-key",
	Endpoint = "https://ather-keys.<your-subdomain>.workers.dev/script",
})
if ok then
	loadstring(source)()
end
```

[`server/`](server) is a ready-made key server for Cloudflare Workers. To set it up, in that folder:

1. `npx wrangler kv namespace create STORE`, then paste the id it prints into `wrangler.jsonc`.
2. `npx wrangler deploy`
3. `npx wrangler secret put ADMIN_TOKEN` and enter a long random password. Never put it in a script.

Then manage it with that password (`$URL` is your worker's address):

```sh
# Upload the real script
curl -X PUT "$URL/admin/script" -H "Authorization: Bearer $ADMIN_TOKEN" --data-binary @dist/hub.luau
# Make a key. Leave out days for one that never expires
curl -X POST "$URL/admin/keys" -H "Authorization: Bearer $ADMIN_TOKEN" -d '{"days":30}'
# Turn a key off, or free it from its device
curl -X POST "$URL/admin/revoke" -H "Authorization: Bearer $ADMIN_TOKEN" -d '{"key":"ATHER-..."}'
curl -X POST "$URL/admin/reset-device" -H "Authorization: Bearer $ADMIN_TOKEN" -d '{"key":"ATHER-..."}'
```

A key belongs to the first device that uses it. The server stores only hashes of keys and
device ids. Changes can take about a minute to reach everywhere.

### Without a server

Run `print(Ather.HashKey("the key", "any salt"))` once, then ship only the result:

```lua
local ok = Ather:KeySystem({ Salt = "any salt", Hashes = { "<the printed hash>" } })
```

Use long random keys. Short ones can be guessed from the hash.

## Configs

Give a control a `Flag` and it is saved. `Window:SaveConfig(name)` and `Window:LoadConfig(name)`
use files and return `false` where there are no file functions. `Window:ExportConfig()` and
`Window:ImportConfig(json)` use a string and work anywhere. Loading runs the callbacks.
`Window:AutoSave(name)` loads that config and then saves every change to it. Call it after adding
your controls.

## Acrylic modes

- `"Glass"` blurs the game with a glass part and depth of field. It needs a higher graphics
  level; on lower ones the window stays clear and dark without blur. The game's own depth of
  field is paused while the window is open.
- `"Native"` uses Roblox's `UIBlur`. In December 2026 that was a Studio beta and drew nothing
  in live games.
- `"Off"` is only the dark tint.

Colours, transparency and corner radius are in `Ather.Theme`; change them before `CreateWindow`.
