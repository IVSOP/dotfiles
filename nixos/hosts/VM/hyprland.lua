dofile(os.getenv("HOME") .. "/.config/hypr/hyprland.lua")

hl.monitor({ output = "", mode = "preferred", position = "auto", scale = 1 })

hl.config({
    cursor = {
        enable_hyprcursor = false,
        no_hardware_cursors = 1,
    },
})
