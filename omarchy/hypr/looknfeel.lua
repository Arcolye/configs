-- Change the default Omarchy look'n'feel.

-- https://wiki.hypr.land/Configuring/Basics/Variables/#general
 hl.config({
   general = {
--     -- No gaps between windows or borders.
     gaps_in = 3,
     gaps_out = 6,
--     border_size = 6,
--
     -- One fullscreen-tiled window at a time on every workspace.
     layout = "monocle",
   },
 })

-- SUPER+L flips the workspace between monocle and dwindle (was Omarchy's
-- dwindle/scrolling toggle, which had no way back to monocle).
hl.unbind("SUPER + L")
o.bind("SUPER + L", "Toggle workspace layout", "omarchy-workspace-layout-toggle")

-- https://wiki.hypr.land/Configuring/Basics/Variables/#decoration
 hl.config({
   decoration = {
--     -- Use round window corners.
     rounding = 6,
--
--     -- Dim unfocused windows (0.0 = no dim, 1.0 = fully dimmed).
--     dim_inactive = true,
--     dim_strength = 0.15,
   },
 })

-- https://wiki.hypr.land/Configuring/Basics/Variables/#animations
 hl.config({
   animations = {
--     -- Disable all animations.
     enabled = false,
   },
 })

-- https://wiki.hypr.land/Configuring/Basics/Variables/#layout
-- hl.config({
--   layout = {
--     -- Avoid overly wide single-window layouts on wide screens.
--     single_window_aspect_ratio = { 1, 1 },
--   },
-- })

-- https://wiki.hypr.land/Configuring/Layouts/Scrolling-Layout/
-- hl.config({
--   scrolling = {
--     -- See only one column per screen instead of two.
--     column_width = 0.97,
--   },
-- })

-- Opt another application in to Omarchy's standard transparency.
-- Find its class with: hyprctl clients
-- o.transparent_window("my-app")
-- o.transparent_window("my-app", "0.9 0.85") -- Custom active/inactive opacity.
