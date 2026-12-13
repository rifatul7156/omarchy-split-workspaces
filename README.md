# Split Workspaces

Omarchy 4.5 gives each monitor its own workspaces 1-10, so `Super + 3` goes to
the third workspace on whichever screen you're on. This plugin puts the global
numbering back and splits it between your two screens:

- **Left monitor:** workspaces 1-5
- **Right monitor:** workspaces 6-10
- **Keyboard:** `Super + 1..0` jumps to a workspace, and `Super + Shift + 1..0`
  sends the focused window there.

![Split Workspaces preview](preview.png)

## Requirements

- Omarchy 4.5 or newer (Hyprland with the Lua config, Quickshell shell)
- Exactly two monitors
- `jq`

## Install

Run both commands. The first installs the bar widget, and the second sets up
Hyprland. The plugin does nothing useful without the second one.

    omarchy plugin add https://github.com/rifatul7156/omarchy-split-workspaces.git --enable
    bash ~/.config/omarchy/plugins/io.github.rifatul7156.split-workspaces/install.sh

The first command installs the bar widget. The second one sets up Hyprland: it
detects your monitors (left-most gets 1-5, the next gets 6-10), pins each
workspace to its monitor, rebinds `Super + 1..0`, and swaps this widget in for
the stock one.

Preview what the script would do with `--dry-run`. To choose the monitors
yourself (stacked screens, say):

    bash install.sh --left HDMI-A-1 --right DP-1

Run `hyprctl monitors` to see your monitor names.

## Usage

`Super + 1..0` go to workspaces 1-10, and `Super + Shift + 1..0` move the
focused window there. Each bar shows only its own monitor's workspaces. Click a
workspace to go to it, or click the active one to cycle its layout.

## What the installer changes

- Adds a marked block to `~/.config/hypr/monitors.lua`: pins each workspace to
  its monitor and turns off Omarchy's per-monitor renumbering.
- Adds a marked block to `~/.config/hypr/bindings.lua`: the number-key bindings.
- Backs up both files once, as `*.bak.split-workspaces`.
- Moves windows left on workspaces above 10 down to the matching slot.

Running it again replaces its own blocks and never adds a second.

## Good to know

- If you plug a monitor into a different port, run `install.sh` again.
- The block in `monitors.lua` overrides an Omarchy internal
  (`o.workspaces.reconcile`). Check your workspaces after `omarchy update`.

## Remove

    bash ~/.config/omarchy/plugins/io.github.rifatul7156.split-workspaces/uninstall.sh

This removes the two Hyprland blocks, removes the plugin and brings back
Omarchy's own workspaces widget.

## License

MIT
