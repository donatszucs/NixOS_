-- ~/.config/hypr/hyprland.lua

-- ==========================================
-- VARIABLES
-- ==========================================
local terminal = "kitty"
local fileManager = "doublecmd"
-- Escaping the quotes properly for the bash command
local menu = "quickshell ipc call launcher toggle"
local mainMod = "SUPER"

local home = (os and os.getenv and os.getenv("HOME")) or "/home/doni"
local ok, theme = pcall(require, home .. "/.config/theme/hyprland.lua")
if not ok or type(theme) ~= "table" then
    ok, theme = pcall(dofile, home .. "/.config/theme/hyprland.lua")
end
if not ok or type(theme) ~= "table" then
    theme = {
        active_border = { "rgba(d4b9ffee)", "rgba(33b1ffee)" },
        inactive_border = "rgba(393939aa)",
        shadow = "rgba(0e0e0eee)",
    }
end

-- ==========================================
-- MONITORS
-- ==========================================
-- Monitor 2 (Left, 1080p LG MP59G)
hl.monitor({
    output = "DP-2",
    mode = "1920x1080@75",
    position = "0x400",
    scale = 1
})

-- Monitor 1 (Right, 1440p LG UltraGear)
hl.monitor({
    output = "DP-1",
    mode = "2560x1440@165",
    position = "1920x0",
    scale = 1
})

-- ==========================================
-- ENVIRONMENT VARIABLES
-- ==========================================
hl.env("COLOR_SCHEME", "prefer-dark")
hl.env("QT_SCALE_FACTOR_ROUNDING_POLICY", "Round")
hl.env("QT_QPA_PLATFORMTHEME", "qt5ct")

-- ==========================================
-- AUTOSTART
-- ==========================================
hl.on("hyprland.start", function()
    hl.exec_cmd("kdeconnect-indicator &")
    hl.exec_cmd("blueman-applet &")
    hl.exec_cmd("quickflux &")
    hl.exec_cmd("[workspace 1 silent] zen &")
    hl.exec_cmd("[workspace 3 silent] code &")
    hl.exec_cmd("discord --minimized &")
    hl.exec_cmd("[workspace special:spotify silent] spotify &")
    hl.exec_cmd("[workspace special:messenger silent] caprine &")
    hl.exec_cmd("systemctl --user start sunshine")

    hl.exec_cmd("~/.config/quickshell/scripts/WallpaperSetup/init-hyprpaper.sh &")
    
    -- GTK, KDE and Cursor Theming
    hl.exec_cmd("gsettings set org.gnome.desktop.interface gtk-theme 'adw-gtk3-dark'")
    hl.exec_cmd("gsettings set org.gnome.desktop.interface icon-theme 'Papirus-Dark'")
    hl.exec_cmd("gsettings set org.gnome.desktop.interface color-scheme 'prefer-dark'")
    hl.exec_cmd("hyprctl setcursor Bibata-Modern-Ice 24")
    hl.exec_cmd("dbus-update-activation-environment --systemd WAYLAND_DISPLAY XDG_CURRENT_DESKTOP QT_QPA_PLATFORMTHEME QT_PLUGIN_PATH")
    
    -- Cliphist Daemons
    hl.exec_cmd("wl-paste --type text --watch cliphist store &")
    hl.exec_cmd("wl-paste --type image --watch cliphist store &")
end)

-- ==========================================
-- CORE CONFIGURATION
-- ==========================================
hl.config({
    general = {
        gaps_in = 3,
        gaps_out = 5,
        border_size = 3,
        ["col.active_border"] = {
            colors = theme.active_border,
            angle = 45
        },
        ["col.inactive_border"] = theme.inactive_border,
        resize_on_border = true,
        allow_tearing = false,
        layout = "dwindle"
    },
    decoration = {
        rounding = 13,
        rounding_power = 2,
        active_opacity = 1.0,
        inactive_opacity = 1.0,
        shadow = {
            enabled = true,
            range = 4,
            render_power = 3,
            color = theme.shadow
        },
        blur = {
            enabled = true,
            size = 5,
            passes = 4,
            noise = 0.05,
            contrast = 0.9,
            brightness = 0.9,
            vibrancy = 0.5,
            vibrancy_darkness = 0.6
        }
    },
    animations = {
        enabled = true
    },
    dwindle = {
        preserve_split = true
    },
    master = {
        new_status = "master"
    },
    misc = {
        force_default_wallpaper = -1,
        disable_hyprland_logo = true,
        focus_on_activate = true,
        initial_workspace_tracking = 2,
        initial_workspace_token_timeout = 60
    },
    input = {
        kb_layout = "hu",
        kb_variant = "",
        kb_model = "",
        kb_options = "",
        kb_rules = "",
        follow_mouse = 1,
        follow_mouse_threshold = 0,
        focus_on_close = 2,
        sensitivity = 0,
        scroll_method = "on_button_down",
        scroll_button = 274,
        touchpad = {
            natural_scroll = false
        }
    }
})

-- ==========================================
-- GESTURES
-- ==========================================
hl.gesture({
    fingers = 3,
    direction = "horizontal",
    action = "workspace"
})

-- ==========================================
-- LAYER RULES
-- ==========================================
hl.layer_rule({
    match = { namespace = "^quickshell$" },
    blur = true,
    ignore_alpha = 0.7,
    no_anim = true
})

hl.layer_rule({
    match = { namespace = "^qs-corner$" },
    no_anim = true
})
-- ==========================================
-- WINDOW RULES
-- ==========================================
hl.window_rule({
    match = { class = "^(discord)$" },
    workspace = "2 silent"
})

-- VS Code rules
hl.window_rule({
    match = { class = "^([cC]ode)$" },
    workspace = "3 silent"
})

-- Messenger special workspace rules
hl.window_rule({
    match = { class = "^([cC]aprine)$" },
    workspace = "special:messenger silent",
    float = true
})
hl.workspace_rule({
    workspace = "special:messenger",
    on_created_empty = "caprine"
})

-- Spotify special workspace rules
hl.window_rule({
    match = { class = "^([sS]potify)$" },
    workspace = "special:spotify silent",
    float = true
})
hl.workspace_rule({
    workspace = "special:spotify",
    on_created_empty = "spotify"
})

-- Qalculate special workspace rules
hl.window_rule({
    match = { class = "^([qQ]alculate-gtk)$" },
    workspace = "special:qalculate-gtk silent",
    float = true
})
hl.workspace_rule({
    workspace = "special:qalculate-gtk",
    on_created_empty = "qalculate-gtk"
})
-- ==========================================
-- ANIMATIONS (Lua API)
-- ==========================================
hl.curve("easeOutQuint", { type = "bezier", points = { {0.23, 1}, {0.32, 1} } })
hl.curve("easeInOutCubic", { type = "bezier", points = { {0.65, 0.05}, {0.36, 1} } })
hl.curve("linear", { type = "bezier", points = { {0, 0}, {1, 1} } })
hl.curve("almostLinear", { type = "bezier", points = { {0.5, 0.5}, {0.75, 1} } })
hl.curve("quick", { type = "bezier", points = { {0.15, 0}, {0.1, 1} } })

hl.animation({ leaf = "global", enabled = true, speed = 10, bezier = "default" })
hl.animation({ leaf = "border", enabled = true, speed = 5.39, bezier = "easeOutQuint" })
hl.animation({ leaf = "windows", enabled = true, speed = 4.79, bezier = "easeOutQuint" })
hl.animation({ leaf = "windowsIn", enabled = true, speed = 4.1, bezier = "easeOutQuint", style = "popin 87%" })
hl.animation({ leaf = "windowsOut", enabled = true, speed = 1.49, bezier = "linear", style = "popin 87%" })
hl.animation({ leaf = "fadeIn", enabled = true, speed = 1.73, bezier = "almostLinear" })
hl.animation({ leaf = "fadeOut", enabled = true, speed = 1.46, bezier = "almostLinear" })
hl.animation({ leaf = "fade", enabled = true, speed = 3.03, bezier = "quick" })
hl.animation({ leaf = "layers", enabled = true, speed = 3.81, bezier = "easeOutQuint" })
hl.animation({ leaf = "layersIn", enabled = true, speed = 4, bezier = "easeOutQuint", style = "fade" })
hl.animation({ leaf = "layersOut", enabled = true, speed = 1.5, bezier = "linear", style = "fade" })
hl.animation({ leaf = "fadeLayersIn", enabled = true, speed = 1.79, bezier = "almostLinear" })
hl.animation({ leaf = "fadeLayersOut", enabled = true, speed = 1.39, bezier = "almostLinear" })
hl.animation({ leaf = "zoomFactor", enabled = true, speed = 7, bezier = "quick" })

-- Workspaces configuration (linear curve so it doesn't drag at the end)
hl.animation({ leaf = "workspaces", enabled = true, speed = 1.94, bezier = "linear", style = "fade" })
hl.animation({ leaf = "workspacesIn", enabled = true, speed = 1.21, bezier = "linear", style = "slide" })
hl.animation({ leaf = "workspacesOut", enabled = true, speed = 1.94, bezier = "linear", style = "slide" })

-- ==========================================
-- KEYBINDINGS
-- ==========================================

-- Core Execution Binds
hl.bind(mainMod .. " + T", hl.dsp.exec_cmd(terminal))
hl.bind(mainMod .. " + Q", hl.dsp.exec_cmd("bash -c 'kill $(ps -C .quickshell-wrapped -o pid=) 2>/dev/null || true; sleep 0.2; exec quickflux'"))
hl.bind(mainMod .. " + K", hl.dsp.window.close()) -- Replaces killactive
hl.bind(mainMod .. " + D", hl.dsp.exec_cmd("[workspace 2] discord"))
hl.bind(mainMod .. " + E", hl.dsp.exec_cmd(fileManager))
-- Core Window Dispatchers
hl.bind(mainMod .. " + F", hl.dsp.window.float({ action = "toggle" }))
hl.bind(mainMod .. " + R", hl.dsp.exec_cmd(menu))
hl.bind(mainMod .. " + M", hl.dsp.workspace.toggle_special("messenger"))
hl.bind(mainMod .. " + S", hl.dsp.workspace.toggle_special("spotify"))
hl.bind(mainMod .. " + C", hl.dsp.workspace.toggle_special("qalculate-gtk"))
hl.bind(mainMod .. " + SHIFT + F", hl.dsp.window.fullscreen())
hl.bind(mainMod .. " + SHIFT + N", hl.dsp.exec_cmd("pkill wlsunset || wlsunset -l 47.5 -L 19.0 -t 3500 -T 6500"))

-- Move Focus (Now uses the hl.dsp.focus module)
hl.bind(mainMod .. " + left", hl.dsp.focus({direction = "left"}))
hl.bind(mainMod .. " + right", hl.dsp.focus({direction = "right"}))
hl.bind(mainMod .. " + up", hl.dsp.focus({direction = "up"}))
hl.bind(mainMod .. " + down", hl.dsp.focus({direction = "down"}))

-- Switch Workspaces & Move Windows to Workspaces
for i = 1, 9 do
    -- Switch workspace
    hl.bind(mainMod .. " + " .. tostring(i), hl.dsp.focus({ workspace = i }))
    -- Move active window to workspace
    hl.bind(mainMod .. " + SHIFT + " .. tostring(i), hl.dsp.window.move({ workspace = i }))
end

hl.bind(mainMod .. " + 0", hl.dsp.focus({ workspace = "empty" }))
hl.bind(mainMod .. " + SHIFT + 0", hl.dsp.window.move({ workspace = "empty" }))

-- Scroll through existing workspaces
hl.bind(mainMod .. " + mouse_down", hl.dsp.focus({ workspace = "+1" }))
hl.bind(mainMod .. " + mouse_up", hl.dsp.focus({ workspace = "-1" }))

-- Move between existing workspaces on the active monitor
hl.bind(mainMod .. " + TAB", hl.dsp.focus({ workspace = "m+1" }))
hl.bind("XF86Tools", hl.dsp.focus({ workspace = "m-1" }))

-- Mouse Binds (Now handled via window.move and window.resize)
hl.bind(mainMod .. " + mouse:272", hl.dsp.window.drag(), { mouse = true })
hl.bind(mainMod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true })
hl.bind(mainMod .. " + mouse:274", hl.dsp.window.close(), { mouse = true })
-- Multimedia & Brightness (Includes repeating and locked flags)
local media_opts = { repeating = true, locked = true }

hl.bind("XF86AudioRaiseVolume", hl.dsp.exec_cmd("wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 5%+"), media_opts)
hl.bind("XF86AudioLowerVolume", hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"), media_opts)
hl.bind("XF86AudioMute", hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"), media_opts)
hl.bind("XF86AudioMicMute", hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"), media_opts)
hl.bind("XF86MonBrightnessUp", hl.dsp.exec_cmd("brightnessctl -e4 -n2 set 5%+"), media_opts)
hl.bind("XF86MonBrightnessDown", hl.dsp.exec_cmd("brightnessctl -e4 -n2 set 5%-"), media_opts)

-- Playerctl
local locked_opts = { locked = true }
hl.bind("XF86AudioNext", hl.dsp.exec_cmd("playerctl next"), locked_opts)
hl.bind("XF86AudioPause", hl.dsp.exec_cmd("playerctl play-pause"), locked_opts)
hl.bind("XF86AudioPlay", hl.dsp.exec_cmd("playerctl play-pause"), locked_opts)
hl.bind("XF86AudioPrev", hl.dsp.exec_cmd("playerctl previous"), locked_opts)

-- Screenshot
hl.bind("Print", hl.dsp.exec_cmd("grim -g \"$(slurp)\" - | wl-copy"))
hl.bind(mainMod .. " + SHIFT + S", hl.dsp.exec_cmd("grim -g \"$(slurp)\" - | wl-copy"))

-- Utilities (Lock, Calc, Cliphist, RBW, SavedMenu, Quickshell VRAM Saving Mode)
hl.bind(mainMod .. " + L", hl.dsp.exec_cmd("hyprlock"))
hl.bind(mainMod .. " + V", hl.dsp.exec_cmd("quickshell ipc call cliphist toggle"))
hl.bind(mainMod .. " + P", hl.dsp.exec_cmd("quickshell ipc call rbw toggle"))
hl.bind(mainMod .. " + H", hl.dsp.exec_cmd("quickshell ipc call sysmon toggle"))
hl.bind(mainMod .. " + B", hl.dsp.exec_cmd("quickshell ipc call savedmenu toggle"))
hl.bind(mainMod .. " + SHIFT + V", hl.dsp.exec_cmd("quickshell ipc call vram toggle"))

-- Sunshine Remote Streaming Emergency Restore
hl.bind(mainMod .. " + SHIFT + F12", hl.dsp.exec_cmd("/home/doni/nixos-config/scripts/sunshine-virtual-display.sh disconnect"))