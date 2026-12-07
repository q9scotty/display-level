#!/bin/bash
# Exercise a private GNOME Shell (two virtual monitors), never the desktop bus.
set -eu
cd -- "$(dirname -- "$0")"
tmp=$(mktemp -d)
trap 'if mountpoint -q "$tmp/run/doc"; then fusermount3 -uz "$tmp/run/doc"; fi; rm -rf --one-file-system -- "$tmp"' EXIT
export HOME=$tmp XDG_RUNTIME_DIR=$tmp/run XDG_CONFIG_HOME=$tmp/config XDG_CACHE_HOME=$tmp/cache XDG_DATA_HOME=$tmp/data
export GSETTINGS_BACKEND=memory GDK_BACKEND=wayland NO_AT_BRIDGE=1 GIO_USE_VFS=local GTK_USE_PORTAL=0
unset DBUS_SESSION_BUS_ADDRESS WAYLAND_DISPLAY DISPLAY
mkdir -m 700 "$XDG_RUNTIME_DIR"
timeout 35s dbus-run-session -- bash -eu <<'SH'
gnome-shell --headless --no-x11 --wayland-display level-test --virtual-monitor 1280x800 --virtual-monitor 1024x768 >"$HOME/shell.log" 2>&1 &
pid=$!
trap 'kill "$pid" 2>/dev/null || :; wait "$pid" || :' EXIT
export WAYLAND_DISPLAY=level-test
gdbus wait --session --timeout 7 org.gnome.Mutter.DisplayConfig
/usr/bin/python3 - <<'PY'
import runpy, time, os, xml.etree.ElementTree as ET
from pathlib import Path
lib = runpy.run_path("display-level", run_name="display_level")
Gio, GLib, Gtk = (lib[n] for n in ("Gio","GLib","Gtk"))
s = lib["Session"]()
assert len(s.original) == 2 and all(x.outputs[0][0][0].startswith("Meta-") for x in s.original)
win = lib["Level"](s)
win.show_panels()
def pump():
    for _ in range(30):
        while Gtk.events_pending(): Gtk.main_iteration_do(False)
        time.sleep(.01)
pump()
def geometry():
    result = []
    for i,p in win.panels.items():
        g = p.get_display().get_monitor_at_window(p.get_window()).get_geometry()
        result.append((g.x,g.y,*p.get_size()))
        assert (g.x,g.y) == (s.original[i].x,s.original[i].y), (result,s.original)
        assert p.get_mapped() and tuple(p.get_size()) == (g.width,g.height), result
    return result
positions = geometry()
import cairo
def column(grid):
    h = grid.get_allocated_height()
    image = cairo.ImageSurface(cairo.FORMAT_RGB24, 4, h)
    grid.draw(cairo.Context(image))
    return list(memoryview(image.get_data()).cast("I")[2::4])
before = [column(g) for g in win.grids]
assert all(len(set(c)) >= 3 for c in before)
chosen = int(win.selector.get_active_id())
serial = s.read()[0]
next(b for b in win.selector.get_parent().get_children()
     if isinstance(b, Gtk.Button) and b.get_label() == "↓").clicked()
after = [column(g) for g in win.grids]
assert after[chosen][1:] == before[chosen][:-1] and after[chosen] != before[chosen]
assert after[1-chosen] == before[1-chosen]
Gdk = lib["Gdk"]
event = Gdk.Event.new(Gdk.EventType.KEY_PRESS)
event.keyval, event.state = Gdk.KEY_Down, Gdk.ModifierType.SHIFT_MASK
assert win.emit("key-press-event", event)
assert max(x.y for x in win.target) == 11
pump()
assert geometry() == positions and s.read()[:2] == (serial, s.original)
win.reset()
assert win.target == s.original
win.nudge(0, 1)
target = win.target
assert target != s.original
cfg = Path(os.environ["XDG_CONFIG_HOME"], "monitors.xml")
assert not cfg.exists()
win.save()
assert s.read()[1] == target
# Drive the private shell's default Keep Changes button with a virtual key.
iface = "org.gnome.Mutter.RemoteDesktop"
def remote(path, interface, method, args=None):
    return s.bus.call_sync(iface, path, interface, method, args, None, 0, 3000, None).unpack()
path, = remote("/org/gnome/Mutter/RemoteDesktop", iface, "CreateSession")
remote(path, iface+".Session", "Start")
time.sleep(.6)
for state in (True,False):
    remote(path, iface+".Session", "NotifyKeyboardKeysym", GLib.Variant("(ub)", (0xff0d,state)))
remote(path, iface+".Session", "Stop")
for _ in range(30):
    if cfg.exists(): break
    time.sleep(.1)
saved = {n.findtext(".//connector"): (int(n.findtext("x")),int(n.findtext("y")))
         for n in ET.parse(cfg).findall(".//logicalmonitor")}
assert saved == {s.outputs[0][0][0]:(s.x,s.y) for s in target}, saved
print("PASS: full-screen ruler placement, rendered 1-pixel displacement, stationary neighbor, static compositor geometry/serial, reset, native save and persisted coordinates.")
PY
SH
