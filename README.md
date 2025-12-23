# ox_qb_radialmenu

A lightweight QB-style radial menu rebuilt on **ox_lib radial**.

## What this resource does
- Converts your `Config.MenuItems` and `Config.JobInteractions` into **ox_lib radial** submenus.
- Adds **Vehicle** and **Job** menus dynamically.
- Includes basic replacements for common qb-radialmenu helper events:
  - `qb-radialmenu:client:openDoor`
  - `qb-radialmenu:client:setExtra`
  - `qb-radialmenu:client:ChangeSeat`
  - `qb-radialmenu:client:TakeStretcher` / `qb-radialmenu:client:RemoveStretcher`
  - `qb-radialmenu:ToggleClothing` / `qb-radialmenu:ToggleProps` (simple toggles – expand as needed)

## Requirements
- `ox_lib`

Optional (recommended):
- `qb-core` (for job detection / job menu)

## Install
1. Drop `ox_qb_radialmenu` into your resources folder.
2. Ensure it **after** `ox_lib` (and after `qb-core` if you use it):
   ```cfg
   ensure ox_lib
   ensure qb-core
   ensure ox_qb_radialmenu
   ```
3. Open `config.lua` and edit `Config.MenuItems`, `Config.JobInteractions`, etc.

## Keybind note (important)
ox_lib radial has a **global radial** that is usually opened with a keybind (docs commonly show `z` as default, but players can change it in FiveM settings).

This resource also includes an *optional* keybind helper using `Config.Keybind`:
- If your installed ox_lib exposes `lib.showRadial()`, pressing/holding `Config.Keybind` can open/hide the radial.
- If not, you'll see a one-time notification telling you to rebind the ox_lib radial key in FiveM settings:
  **Settings → Key Bindings → FiveM → ox_lib → Open Radial Menu** (wording may vary).

## Expanding it
- Add/remove top-level categories in `Config.MenuItems`.
- Add nested submenus by using an `items = { ... }` table on any item.
- For actions, set:
  - `type = 'client'` and `event = 'some:client:event'`
  - `type = 'server'` and `event = 'some:server:event'`
  - `type = 'command'` and `event = 'yourcommand'`

## Known limitations (by design for “basic” version)
- `shouldClose` is ignored (ox_lib radial closes after selecting an item).
- Clothing toggles are intentionally minimal; if you want the full qb-radialmenu clothing wheel behavior, expand the mappings and state handling in `client/main.lua`.
