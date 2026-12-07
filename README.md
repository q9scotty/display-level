# Display Level

Align a window across two physical monitors without repeatedly dragging monitor icons and clicking Apply in GNOME Settings. Display Level shows a ruler on each screen: nudge one until the stripes meet across the bezel, then save the layout once. No shell extension, daemon, or administrator privileges are needed to run it.

## Install

Tested on GNOME 46 with Wayland. You'll need at least two displays in **Join Displays** (extended desktop) mode. Monitor positioning and saving use Mutter's DisplayConfig API; this is not a tool for KDE or other compositors.

On Ubuntu 24.04, if the GTK/Python bindings are missing:

```sh
sudo apt install python3-gi python3-gi-cairo gir1.2-gtk-3.0
```

```sh
git clone https://github.com/q9scotty/display-level.git
cd display-level
install -Dm755 display-level "$HOME/.local/bin/display-level"
install -Dm644 display-level.desktop "${XDG_DATA_HOME:-$HOME/.local/share}/applications/display-level.desktop"
```

Or try it directly from the checkout with `./display-level`.

## Align your screens

Press **Super**, search for **Display Level**, and open it. A fullscreen chart appears on each monitor. Click the screen to adjust, or use the selector on the primary screen. Look at a gold stripe where two screens meet. Tap or hold **↑/↓** until the two halves line up; the arrow moves the selected **stripe** in that direction. Each step is one desktop pixel; **Shift + arrow** moves ten. Buttons move one pixel. For stacked screens use **←/→** on a vertical stripe.

Each display shows its own slice of one virtual chart. A nudge updates the selected slice, compensating for the desktop origin change; the other charts stay put. Mutter validates the proposed arrangement but the desktop does not move during calibration. You can adjust multiple screens before saving. **Revert Preview** resets the rulers; **Esc** cancels. **Save Layout** applies the combined change once. Choose **Keep Changes** in GNOME’s dialog to persist it, or let it time out to return to the starting layout.

If GNOME rejects a move, check the direction: displays must still touch along an edge and cannot overlap. A side-by-side pair generally allows vertical nudges; a stacked pair generally allows horizontal nudges. If two monitors have different physical pixel sizes, choose the height at which alignment matters most; a position change alone cannot match them at every height.

## Verify or uninstall

`./display-level --check` asks Mutter to validate a one-pixel vertical move on each active screen without applying it. A topology that doesn't permit that move can fail this check. For development, `bash test-headless.sh` exercises rendering, keyboard nudging, and confirmed saving with two virtual monitors in a separate GNOME Shell, session bus, and temporary home.

To uninstall, remove the two user-local files. Your saved layout remains accessible in GNOME Settings → Displays.

```sh
rm -- "$HOME/.local/bin/display-level" "${XDG_DATA_HOME:-$HOME/.local/share}/applications/display-level.desktop"
```
