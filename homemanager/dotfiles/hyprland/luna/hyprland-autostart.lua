-- This is an example Hyprland Lua config file.
-- Refer to the wiki for more information.
-- https://wiki.hypr.land/Configuring/Start/

-- Please note not all available settings / options are set here.
-- For a full list, see the wiki

-- You can (and should!!) split this configuration into multiple files
-- Create your files separately and then require them like this:
-- require("myColors")


-------------------
---- AUTOSTART ----
-------------------

-- See https://wiki.hypr.land/Configuring/Basics/Autostart/

-- Autostart necessary processes (like notifications daemons, status bars, etc.)
-- Or execute your favorite apps at launch like this:
--
-- hl.on("hyprland.start", function () 
--   hl.exec_cmd(terminal)
--   hl.exec_cmd("nm-applet")
--   hl.exec_cmd("qs -n & hyprpaper & firefox")
-- end)

hl.on("hyprland.start", function ()
	hl.exec_cmd("qs -n")
	hl.exec_cmd("bash ~/.config/quickshell/scripts/wallpaper.sh start")
	hl.exec_cmd("dunst")
	hl.exec_cmd("wl-paste --watch cliphist store")
	hl.exec_cmd("XDG_SESSION_TYPE=x11 discordcanary")
end)
