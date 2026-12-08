-- ==========================================================================
--  b1n dark · Hyprland (configuração em Lua, Hyprland 0.57+)
--  Cantos retos, borda âmbar de 1px na janela ativa, vidro (blur) na barra,
--  na dock, no lançador e nas notificações.
--
--  Ajustes pessoais (monitor, teclado, atalhos extras) vão em
--  ~/.config/hypr/b1n-local.lua — ele é carregado no fim e nunca é sobrescrito.
--  Reaplicar o tema: /opt/b1n-dark/scripts/apply-dotfiles.sh
-- ==========================================================================

local HOME = os.getenv("HOME") or ""
local BIN  = HOME .. "/.local/bin"

local terminal = "kitty"
local files    = "nautilus --new-window"
local browser  = "google-chrome-stable"
local launcher = BIN .. "/b1n-menu"   -- fuzzel (ou rofi, se o fuzzel não abrir)
local mod      = "SUPER"

-- paleta b1n dark
local c = {
    bg0    = "121619", bg1 = "181d22", line = "2a323a",
    amber  = "e0a23a", cyan = "2ec4b6",
}
local function rgba(hex, a) return string.format("rgba(%s%02x)", hex, math.floor(a * 255 + 0.5)) end


------------------
---- MONITOR -----
------------------
-- Notebook Full HD de 15,6": escala 1 (nítido também nos apps XWayland).
hl.monitor({ output = "", mode = "preferred", position = "auto", scale = 1 })


-------------------
---- AMBIENTE -----
-------------------
hl.env("XCURSOR_THEME", "Adwaita")
hl.env("XCURSOR_SIZE", "24")
hl.env("HYPRCURSOR_SIZE", "24")
hl.env("QT_QPA_PLATFORM", "wayland;xcb")
hl.env("QT_QPA_PLATFORMTHEME", "qt5ct")          -- qt6ct também atende por "qt5ct"
hl.env("QT_WAYLAND_DISABLE_WINDOWDECORATION", "1")
hl.env("QT_AUTO_SCREEN_SCALE_FACTOR", "1")
hl.env("GDK_BACKEND", "wayland,x11,*")
hl.env("ELECTRON_OZONE_PLATFORM_HINT", "auto")    -- Chrome, VS Code, Discord em Wayland
hl.env("MOZ_ENABLE_WAYLAND", "1")


-------------------
---- AUTOSTART ----
-------------------
local autostart = {
    BIN .. "/b1n-session",                              -- tema GTK (gsettings) + ambiente do systemd
    "swaybg -m fill -i " .. HOME .. "/.local/share/backgrounds/b1n-dark.jpg",
    "waybar",
    "swaync",
    "nwg-dock-hyprland -r -x -p bottom -i 34 -mb 8 -nolauncher -s style.css",
    "nm-applet --indicator",
    -- Bluetooth: painel b1n-quick na barra (o blueman-applet ficava duplicado na bandeja)
    "udiskie --smart-tray",
    "wl-paste --type text --watch cliphist store",
    "wl-paste --type image --watch cliphist store",
    "systemctl --user start hyprpolkitagent",
}
hl.on("hyprland.start", function()
    for _, cmd in ipairs(autostart) do hl.exec_cmd(cmd) end
end)


-----------------------
---- APARÊNCIA --------
-----------------------
hl.config({
    general = {
        gaps_in     = 4,
        gaps_out    = 8,           -- mesmo respiro da barra suspensa e da dock
        border_size = 1,
        col = {
            active_border   = rgba(c.amber, 0.93),
            inactive_border = rgba(c.line, 1),
        },
        resize_on_border = true,
        allow_tearing    = false,
        layout           = "dwindle",
    },

    decoration = {
        rounding         = 0,      -- cantos retos em tudo
        active_opacity   = 1.0,
        inactive_opacity = 1.0,
        shadow = {
            enabled      = true,
            range        = 18,
            render_power = 3,
            offset       = "0 4",
            color        = "rgba(00000047)",
            color_inactive = "rgba(0000002e)",
        },
        blur = {
            enabled           = true,
            size              = 8,
            passes            = 3,
            noise             = 0.012,
            contrast          = 0.9,
            brightness        = 0.82,
            vibrancy          = 0.17,
            new_optimizations = true,
            popups            = true,
        },
    },

    animations = { enabled = true },

    dwindle = { preserve_split = true },
    master  = { new_status = "master" },

    misc = {
        force_default_wallpaper  = 0,
        disable_hyprland_logo    = true,
        disable_splash_rendering = true,
        background_color         = rgba(c.bg0, 1),
        focus_on_activate        = true,
        key_press_enables_dpms   = true,
        mouse_move_enables_dpms  = true,
    },

    xwayland = { force_zero_scaling = true },

    cursor = { hide_on_key_press = false },

    ecosystem = { no_update_news = true },
})

-- animações curtas e discretas
hl.curve("easeOutQuint", { type = "bezier", points = { {0.23, 1},  {0.32, 1} } })
hl.curve("linear",       { type = "bezier", points = { {0, 0},     {1, 1} } })
hl.curve("almostLinear", { type = "bezier", points = { {0.5, 0.5}, {0.75, 1} } })
hl.curve("quick",        { type = "bezier", points = { {0.15, 0},  {0.1, 1} } })

hl.animation({ leaf = "global",        enabled = true, speed = 10,  bezier = "default" })
hl.animation({ leaf = "border",        enabled = true, speed = 5,   bezier = "easeOutQuint" })
hl.animation({ leaf = "windows",       enabled = true, speed = 4,   bezier = "easeOutQuint" })
hl.animation({ leaf = "windowsIn",     enabled = true, speed = 3.5, bezier = "easeOutQuint", style = "popin 94%" })
hl.animation({ leaf = "windowsOut",    enabled = true, speed = 1.5, bezier = "linear",       style = "popin 94%" })
hl.animation({ leaf = "fadeIn",        enabled = true, speed = 1.7, bezier = "almostLinear" })
hl.animation({ leaf = "fadeOut",       enabled = true, speed = 1.5, bezier = "almostLinear" })
hl.animation({ leaf = "fade",          enabled = true, speed = 3,   bezier = "quick" })
hl.animation({ leaf = "layers",        enabled = true, speed = 3.8, bezier = "easeOutQuint" })
hl.animation({ leaf = "layersIn",      enabled = true, speed = 4,   bezier = "easeOutQuint", style = "fade" })
hl.animation({ leaf = "layersOut",     enabled = true, speed = 1.5, bezier = "linear",       style = "fade" })
hl.animation({ leaf = "workspaces",    enabled = true, speed = 2.5, bezier = "easeOutQuint", style = "slide" })
hl.animation({ leaf = "specialWorkspace", enabled = true, speed = 3, bezier = "easeOutQuint", style = "slidevert" })


---------------
---- ENTRADA --
---------------
hl.config({
    input = {
        kb_layout    = "br",       -- trocado pelo b1n-local.lua conforme a instalação
        kb_variant   = "",
        numlock_by_default = true,
        follow_mouse = 1,
        sensitivity  = 0,
        touchpad = {
            natural_scroll       = true,
            tap_to_click         = true,
            disable_while_typing = true,
            clickfinger_behavior = true,   -- clique com 2 dedos = botão direito
            scroll_factor        = 0.6,
        },
    },
})

-- 3 dedos na horizontal: troca de área de trabalho (como no Mac)
hl.gesture({ fingers = 3, direction = "horizontal", action = "workspace" })


---------------------------
---- REGRAS DE CAMADAS ----
---------------------------
-- vidro: barra, dock, lançador e notificações têm fundo translúcido + blur
local glass = { "waybar", "nwg-dock.*", "launcher", "rofi", "swaync-control-center", "swaync-notification-window", "b1n-quick" }
for i, ns in ipairs(glass) do
    hl.layer_rule({
        name  = "b1n-glass-" .. i,
        match = { namespace = "^" .. ns .. "$" },
        blur  = true,
        ignore_alpha = 0.05,
    })
end
hl.layer_rule({ name = "b1n-launcher-anim", match = { namespace = "^(launcher|rofi|b1n-quick)$" }, animation = "fade" })
hl.layer_rule({ name = "b1n-selection-noanim", match = { namespace = "^(selection|hyprpicker)$" }, no_anim = true })


---------------------------
---- REGRAS DE JANELAS ----
---------------------------
hl.window_rule({
    name  = "b1n-suppress-maximize",
    match = { class = ".*" },
    suppress_event = "maximize",
})

hl.window_rule({   -- arrastar no XWayland
    name  = "b1n-fix-xwayland-drags",
    match = { class = "^$", title = "^$", xwayland = true, float = true, fullscreen = false, pin = false },
    no_focus = true,
})

-- utilitários abrem flutuando e centralizados
local floating = {
    "org.pulseaudio.pavucontrol", "blueman-manager", "nm-connection-editor",
    "hyprpolkitagent", "swappy", "qt5ct", "qt6ct", "nwg-look", "xdg-desktop-portal-gtk",
    "org.gnome.FileRoller", "org.gnome.Loupe",
}
for i, cls in ipairs(floating) do
    hl.window_rule({
        name   = "b1n-float-" .. i,
        match  = { class = "^(" .. cls:gsub("%.", "\\.") .. ")$" },
        float  = true,
        center = true,
        size   = "960 640",
    })
end

hl.window_rule({   -- vídeo flutuante (Chrome/Firefox) fixo no canto
    name  = "b1n-pip",
    match = { title = "^(Picture[- ]in[- ][Pp]icture|Imagem em imagem)$" },
    float = true,
    pin   = true,
    size  = "480 270",
    move  = "monitor_w-496 monitor_h-330",
})

hl.window_rule({   -- aviso "compartilhando sua tela" do Meet fica pequeno, embaixo
    name  = "b1n-meet-sharing",
    match = { title = ".*(is sharing (your screen|a window)|está compartilhando).*" },
    float = true,
    move  = "monitor_w/2-200 monitor_h-110",
})


---------------
---- ATALHOS --
---------------
local function sh(cmd) return hl.dsp.exec_cmd(cmd) end
local function bind(keys, dsp, opts) return hl.bind(keys, dsp, opts) end

-- apps
bind(mod .. " + Return",  sh(terminal))
bind(mod .. " + SPACE",   sh(launcher))
bind(mod .. " + D",       sh(launcher))
bind(mod .. " + E",       sh(files))
bind(mod .. " + B",       sh(browser))
bind(mod .. " + N",       sh("swaync-client -t -sw"))
bind(mod .. " + C",       sh(BIN .. "/b1n-clipboard"))
bind(mod .. " + L",       sh("hyprlock"))
bind(mod .. " + Escape",  sh(BIN .. "/b1n-power"))
bind("XF86PowerOff",      sh(BIN .. "/b1n-power"))

-- janelas
bind(mod .. " + Q",         hl.dsp.window.close())
bind(mod .. " + F",         hl.dsp.window.fullscreen())
bind(mod .. " + SHIFT + F", hl.dsp.window.fullscreen({ mode = "maximized" }))
bind(mod .. " + V",         hl.dsp.window.float({ action = "toggle" }))
bind(mod .. " + P",         hl.dsp.window.pseudo())
bind(mod .. " + J",         hl.dsp.layout("togglesplit"))
bind(mod .. " + T",         hl.dsp.window.pin())

bind("ALT + Tab", function()
    hl.dispatch(hl.dsp.window.cycle_next())
    hl.dispatch(hl.dsp.window.bring_to_top())
end)

for _, d in ipairs({ "left", "right", "up", "down" }) do
    bind(mod .. " + " .. d,             hl.dsp.focus({ direction = d }))
    bind(mod .. " + SHIFT + " .. d,     hl.dsp.window.move({ direction = d }))
end
bind(mod .. " + CTRL + right", hl.dsp.window.resize({ x =  40, y =   0, relative = true }), { repeating = true })
bind(mod .. " + CTRL + left",  hl.dsp.window.resize({ x = -40, y =   0, relative = true }), { repeating = true })
bind(mod .. " + CTRL + down",  hl.dsp.window.resize({ x =   0, y =  40, relative = true }), { repeating = true })
bind(mod .. " + CTRL + up",    hl.dsp.window.resize({ x =   0, y = -40, relative = true }), { repeating = true })

-- áreas de trabalho 1–10
for i = 1, 10 do
    local key = i % 10
    bind(mod .. " + " .. key,         hl.dsp.focus({ workspace = i }))
    bind(mod .. " + SHIFT + " .. key, hl.dsp.window.move({ workspace = i }))
end
bind(mod .. " + Tab",         hl.dsp.focus({ workspace = "e+1" }))
bind(mod .. " + SHIFT + Tab", hl.dsp.focus({ workspace = "e-1" }))
bind(mod .. " + mouse_down",  hl.dsp.focus({ workspace = "e+1" }))
bind(mod .. " + mouse_up",    hl.dsp.focus({ workspace = "e-1" }))

-- rascunho (área especial)
bind(mod .. " + S",         hl.dsp.workspace.toggle_special("rascunho"))
bind(mod .. " + SHIFT + S", hl.dsp.window.move({ workspace = "special:rascunho" }))

-- mouse: Super + arrastar move, Super + botão direito redimensiona
bind(mod .. " + mouse:272", hl.dsp.window.drag(),   { mouse = true })
bind(mod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true })

-- captura de tela (grim + slurp + swappy)
bind("Print",          sh(BIN .. "/b1n-shot area"))     -- área → editor (swappy)
bind("SHIFT + Print",  sh(BIN .. "/b1n-shot full"))     -- tela inteira → arquivo + clipboard
bind("CTRL + Print",   sh(BIN .. "/b1n-shot copy"))     -- área → clipboard direto

-- teclas de mídia, volume e brilho (funcionam com a tela bloqueada)
local lr = { locked = true, repeating = true }
bind("XF86AudioRaiseVolume",  sh("wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 5%+"), lr)
bind("XF86AudioLowerVolume",  sh("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"), lr)
bind("XF86AudioMute",         sh("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"), { locked = true })
bind("XF86AudioMicMute",      sh("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"), { locked = true })
bind("XF86MonBrightnessUp",   sh("brightnessctl -e4 -n2 set 5%+"), lr)
bind("XF86MonBrightnessDown", sh("brightnessctl -e4 -n2 set 5%-"), lr)
bind("XF86AudioNext",  sh("playerctl next"),       { locked = true })
bind("XF86AudioPrev",  sh("playerctl previous"),   { locked = true })
bind("XF86AudioPlay",  sh("playerctl play-pause"), { locked = true })
bind("XF86AudioPause", sh("playerctl play-pause"), { locked = true })

-- barra/dock travaram? Super+Shift+W reinicia as duas
bind(mod .. " + SHIFT + W", sh("pkill -x waybar; pkill -f nwg-dock-hyprland; sleep 0.3; waybar & "
    .. "nwg-dock-hyprland -r -x -p bottom -i 34 -mb 8 -nolauncher -s style.css &"))


------------------------
---- AJUSTES LOCAIS ----
------------------------
-- ~/.config/hypr/b1n-local.lua (opcional): teclado, monitores, atalhos próprios.
local ok, err = pcall(require, "b1n-local")
if not ok and not tostring(err):find("module 'b1n%-local' not found", 1) then
    error(err)
end
