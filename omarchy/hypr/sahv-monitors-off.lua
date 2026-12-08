-- Keeps the monitors switched off with sahv-monitor-switch (the Display panel's
-- on/off switch) off, across config reloads and logins. Installed as a copy in
-- ~/.local/state/omarchy/toggles/hypr/, which Omarchy loads after
-- hypr/monitors.lua; re-run omarchy/install.sh after editing. Outputs are read
-- as data, one connector name per line, never as Lua.
--
-- Only at login: if no monitor is left on, the switched-off ones come back and
-- are forgotten, so a broken or powered-down monitor never leaves the session
-- without a screen. Later in the session nothing comes back on its own:
-- powering down the one monitor still on leaves every screen dark, as intended.

local STATE = os.getenv("HOME") .. "/.local/state/omarchy/sahv-monitors-off"

local off = {}
local file = io.open(STATE, "r")
if file then
  for line in file:lines() do
    if line:match("^[%w._-]+$") then
      off[#off + 1] = line
    end
  end
  file:close()
end

if #off == 0 then
  return
end

for _, output in ipairs(off) do
  hl.monitor({ output = output, disabled = true })
end

hl.on("hyprland.start", function()
  for _, monitor in ipairs(hl.get_monitors()) do
    local name = monitor.name or ""
    if monitor.enabled and not monitor.is_mirror and name ~= "FALLBACK" and not name:match("^HEADLESS") then
      return
    end
  end

  for _, output in ipairs(off) do
    hl.monitor({ output = output, disabled = false })
  end
  os.remove(STATE)
end)
