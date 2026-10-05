-- Disables the monitors switched off with omarchy-monitor-toggle.
-- Installed as a copy in ~/.local/state/omarchy/toggles/hypr/, which Omarchy
-- loads after hypr/monitors.lua; the loader skips symlinks, so re-run
-- omarchy/install.sh after editing. Outputs are stored as data, not Lua,
-- since monitor descriptions come from EDID. `omarchy-monitor-toggle --watch`
-- clears the list if it ever leaves every connected monitor disabled.

local file = io.open(os.getenv("HOME") .. "/.local/state/omarchy/sahv-monitors-disabled", "r")
if not file then
  return
end

for output in file:lines() do
  if output ~= "" then
    hl.monitor({ output = output, disabled = true })
  end
end
file:close()
