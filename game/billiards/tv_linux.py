"""The bar TV's player on Linux: the system's WebKitGTK showing the project's
YouTube page, as a child of the game's own X11 window (tv_linux.gd starts it).

argv: the game's window id, the page, x, y, width, height (window pixels).
stdin, one JSON per line: {"js": code} {"place": [x, y, w, h]} {"shown": bool};
it ends when the game closes the pipe. stdout: what the page says.
Nothing is kept on disk.
"""
import ctypes
import json
import os
import sys

os.environ.update(GDK_BACKEND="x11", GDK_SCALE="1", GDK_DPI_SCALE="1", WEBKIT_DISABLE_DMABUF_RENDERER="1")
# Nobody reads WebKit's warnings: a full pipe would stop it.
os.dup2(os.open(os.devnull, os.O_WRONLY), 2)

import gi  # noqa: E402

gi.require_version("Gdk", "3.0")
gi.require_version("Gtk", "3.0")
gi.require_version("GdkX11", "3.0")
gi.require_version("WebKit2", "4.1")
from gi.repository import Gdk, GdkX11, Gio, GLib, Gtk, WebKit2  # noqa: E402

parent, page = int(sys.argv[1]), sys.argv[2]
spot = [int(value) for value in sys.argv[3:7]]

manager = WebKit2.UserContentManager()
manager.register_script_message_handler("ipc")
manager.connect("script-message-received::ipc", lambda _m, result: print(result.get_js_value().to_string().replace("\n", " "), flush=True))
manager.add_script(WebKit2.UserScript(
    "window.ipc={postMessage:function(x){webkit.messageHandlers.ipc.postMessage(x)}}",
    WebKit2.UserContentInjectedFrames.TOP_FRAME, WebKit2.UserScriptInjectionTime.START, None, None))
view = WebKit2.WebView(
    web_context=WebKit2.WebContext.new_ephemeral(), user_content_manager=manager,
    website_policies=WebKit2.WebsitePolicies(autoplay=WebKit2.AutoplayPolicy.ALLOW))


def open_outside(_view, action):
    """A link of the player (its logo, the channel): in the person's browser."""
    address = action.get_request().get_uri()
    if address.startswith("https://"):
        Gio.AppInfo.launch_default_for_uri(address, None)


view.connect("create", open_outside)
window = Gtk.Window()
window.set_decorated(False)
window.set_default_size(spot[2], spot[3])
window.add(view)
window.realize()
# Inside another window the window manager never confirms a drawn frame: waiting
# for it, as GTK does, leaves the player blank while the sound goes on.
window.get_window().set_frame_sync_enabled(False)
window.get_window().set_override_redirect(True)


class Attributes(ctypes.Structure):
    """XSetWindowAttributes."""
    _fields_ = [(name, kind) for kind, names in (
        (ctypes.c_ulong, "back_pixmap back_pixel border_pixmap border_pixel"),
        (ctypes.c_int, "bit_gravity win_gravity backing_store"),
        (ctypes.c_ulong, "backing_planes backing_pixel"), (ctypes.c_int, "save_under"),
        (ctypes.c_long, "event_mask do_not_propagate"), (ctypes.c_int, "override_redirect"),
        (ctypes.c_ulong, "colormap cursor")) for name in names.split()]


OVERRIDE_REDIRECT = 1 << 9
x11 = ctypes.CDLL("libX11.so.6")
x11.XOpenDisplay.restype = ctypes.c_void_p
x11.XOpenDisplay.argtypes = [ctypes.c_char_p]
x11.XCreateSimpleWindow.restype = ctypes.c_ulong
x11.XCreateSimpleWindow.argtypes = [ctypes.c_void_p, ctypes.c_ulong, ctypes.c_int, ctypes.c_int,
                                    ctypes.c_uint, ctypes.c_uint, ctypes.c_uint, ctypes.c_ulong, ctypes.c_ulong]
for name in ("XMapRaised", "XUnmapWindow", "XDestroyWindow"):
    getattr(x11, name).argtypes = [ctypes.c_void_p, ctypes.c_ulong]
x11.XReparentWindow.argtypes = [ctypes.c_void_p, ctypes.c_ulong, ctypes.c_ulong, ctypes.c_int, ctypes.c_int]
x11.XChangeWindowAttributes.argtypes = [ctypes.c_void_p, ctypes.c_ulong, ctypes.c_ulong, ctypes.POINTER(Attributes)]
x11.XSync.argtypes = [ctypes.c_void_p, ctypes.c_int]
link = x11.XOpenDisplay(None)
frame = 0
framed = []
waiting = 0
on_screen = True


def show_frame():
    (x11.XMapRaised if on_screen else x11.XUnmapWindow)(link, frame)
    x11.XSync(link, 0)


def place():
    """Puts the player at the spot, in a new frame.

    Godot takes the size change of any direct child for its own window's, so a
    frame never changes: each new spot gets a new one.
    """
    global frame, waiting
    waiting = 0
    if framed == spot:
        return False
    framed[:] = spot
    old, frame = frame, x11.XCreateSimpleWindow(link, parent, *spot, 0, 0, 0)
    # Godot keeps to itself the showing of its window's children, except these.
    x11.XChangeWindowAttributes(link, frame, OVERRIDE_REDIRECT, ctypes.byref(Attributes(override_redirect=1)))
    x11.XSync(link, 0)
    x11.XReparentWindow(link, window.get_window().get_xid(), frame, 0, 0)
    x11.XSync(link, 0)
    window.resize(spot[2], spot[3])
    window.show_all()
    window.get_display().sync()
    show_frame()
    if old:
        x11.XDestroyWindow(link, old)
        x11.XSync(link, 0)
    return False


def hear(channel, condition):
    global on_screen, waiting
    line = channel.readline() if condition & GLib.IO_IN else ""
    if not line:
        Gtk.main_quit()
        return False
    order = json.loads(line)
    if "js" in order:
        view.evaluate_javascript(order["js"], -1, None, None, None, None, None)
    if "place" in order:
        spot[:] = order["place"]
        # While the window is being resized, only the last spot matters.
        if waiting:
            GLib.source_remove(waiting)
        waiting = GLib.timeout_add(60, place)
    if "shown" in order:
        on_screen = order["shown"]
        show_frame()
    return True


GLib.io_add_watch(sys.stdin.buffer.raw, GLib.IO_IN | GLib.IO_HUP, hear)
place()
view.load_uri(page)
Gtk.main()
