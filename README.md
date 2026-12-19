# Split Workspaces

**A simple way to organize workspaces across two monitors in Omarchy.**

Omarchy 4.5+ gives each monitor its own workspaces numbered 1–10. This plugin brings back global workspace numbering and divides the workspaces between your two monitors.

- **Left monitor:** Workspaces 1–5
- **Right monitor:** Workspaces 6–10

![Split Workspaces preview](preview.png)

## Features

- Global workspace numbering across two monitors.
- Workspaces 1–5 on the left monitor and 6–10 on the right.
- Automatic monitor detection with optional manual selection.
- Safe installation and clean uninstallation.

## Requirements

- Omarchy 4.5 or newer
- Two connected monitors
- `jq`

## Installation

Install the plugin using Omarchy's plugin manager:

```bash
omarchy plugin add https://github.com/rifatul7156/omarchy-split-workspaces.git --enable
```

Each bar then shows a **Finish setup** button. Click it: a terminal opens, lists
exactly what will change, and asks `Proceed? [y/N]`. Nothing in your Hyprland
config is touched until you answer `y`, and `n` leaves everything as it was.

## How it works

Each bar shows only its own monitor's workspaces. `Super + 1..0` jumps to
workspaces 1–10 (`Super + 0` is workspace 10), and `Super + Shift + 1..0` sends
the focused window there. The active workspace on each bar shows its layout
(square, circle or triangle); click it to cycle the layout.

## Advanced options

Most people can skip this section. If you'd rather not use the button, you can
run the installer yourself:

```bash
bash ~/.config/omarchy/plugins/io.github.rifatul7156.split-workspaces/install.sh
```

The installer supports these options:

| Option | Description |
|---|---|
| `--dry-run` | Preview the changes without modifying anything. |
| `--yes` | Skip the confirmation prompt. |
| `--left NAME` | Manually specify the left monitor. |
| `--right NAME` | Manually specify the right monitor. |

To see your monitor names, run:

```bash
hyprctl monitors
```

For example, to select your monitors manually (example names, use your own):

```bash
bash ~/.config/omarchy/plugins/io.github.rifatul7156.split-workspaces/install.sh --left HDMI-A-1 --right DP-1
```

By default, the left-most monitor receives workspaces 1–5, and the next monitor receives workspaces 6–10.

## Uninstallation

To remove the plugin, run:

```bash
bash ~/.config/omarchy/plugins/io.github.rifatul7156.split-workspaces/uninstall.sh
```

The uninstaller:

- Removes the plugin's configuration blocks from Hyprland.
- Removes the plugin.
- Restores Omarchy's own workspaces widget.
- Leaves your other custom configuration untouched.

## What does the installer change?

The installer makes only the changes needed for the plugin to work.

**1. `~/.config/hypr/monitors.lua`**

Adds a marked configuration block to assign workspaces 1–5 and 6–10 to their respective monitors and disable Omarchy's per-monitor workspace renumbering.

**2. `~/.config/hypr/bindings.lua`**

Adds a marked configuration block for the global workspace keyboard shortcuts.

**3. Configuration backups**

Before making changes, the installer creates a backup of each configuration file:

```text
monitors.lua.bak.split-workspaces
bindings.lua.bak.split-workspaces
```

Existing backups are not overwritten. The uninstaller doesn't restore them: it only removes its own blocks.

**4. Existing windows**

Windows left on workspaces above 10 (from Omarchy's per-monitor numbering) are moved to the matching workspace between 1 and 10.

**5. Safe reinstallation**

Running the installer again replaces the plugin's existing configuration blocks instead of creating duplicates.

If a configuration marker is missing or duplicated, the installer and uninstaller stop without making changes.

## Good to know

- If you connect a monitor to a different port or change your monitor arrangement, run the installer again.
- The plugin overrides part of Omarchy's internal workspace reconciliation behavior (`o.workspaces.reconcile`).
- After an Omarchy update, check that workspace assignments are still working as expected.

## License

This project is licensed under the [MIT License](LICENSE).
