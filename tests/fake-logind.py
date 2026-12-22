# Stands in for logind on the bus: logs what the shell asks for, emits what a test asks for.
import os
import sys

from gi.repository import Gio, GLib

LOGIN = "org.freedesktop.login1"
ROOT = "/org/freedesktop/login1"
SESSION = ROOT + "/session/_31"
XML = f"""<node>
<interface name="{LOGIN}.Manager">
  <method name="GetSession"><arg type="s" direction="in"/><arg type="o" direction="out"/></method>
  <method name="Inhibit">
    <arg type="s" direction="in"/><arg type="s" direction="in"/><arg type="s" direction="in"/><arg type="s" direction="in"/>
    <arg type="h" direction="out"/>
  </method>
  <method name="TestSleep"><arg type="b" direction="in"/></method>
  <method name="TestSession"><arg type="s" direction="in"/><arg type="s" direction="in"/></method>
  <method name="TestFailHint"/>
</interface>
<interface name="{LOGIN}.Session">
  <method name="SetLockedHint"><arg type="b" direction="in"/></method>
  <property name="LockedHint" type="b" access="read"/>
</interface>
</node>"""
log = open(sys.argv[1], "a", buffering=1)
pending_hint = None
locked_hint = False


def released(fd, _condition):
    os.close(fd)
    print("released", file=log)
    return False


def call(bus, _sender, _path, _interface, method, args, invocation):
    global pending_hint, locked_hint
    args = args.unpack()
    if method == "GetSession":
        invocation.return_value(GLib.Variant("(o)", (SESSION,)))
    elif method == "Inhibit":
        ours, theirs = os.pipe()
        fds = Gio.UnixFDList.new()
        fds.append(theirs)
        os.close(theirs)
        GLib.unix_fd_add_full(GLib.PRIORITY_DEFAULT, ours, GLib.IOCondition.HUP, released)
        print("inhibit", args[0], args[3], file=log)
        invocation.return_value_with_unix_fd_list(GLib.Variant("(h)", (0,)), fds)
    else:
        if method == "SetLockedHint":
            if os.path.exists("/tmp/reject-hint"):
                os.unlink("/tmp/reject-hint")
                print("rejected hint", args[0], file=log)
                invocation.return_dbus_error(LOGIN + ".TestFailure", "temporary failure")
                return
            locked_hint = args[0]
            print("hint", args[0], file=log)
            if os.path.exists("/tmp/defer-hint-reply"):
                os.unlink("/tmp/defer-hint-reply")
                pending_hint = invocation
                print("deferred hint", args[0], file=log)
                return
        elif method == "TestFailHint":
            if pending_hint is None:
                invocation.return_dbus_error(LOGIN + ".TestFailure", "no pending hint")
                return
            pending_hint.return_dbus_error(LOGIN + ".TestFailure", "reply lost after applying hint")
            pending_hint = None
        elif method == "TestSleep":
            bus.emit_signal(None, ROOT, LOGIN + ".Manager", "PrepareForSleep", GLib.Variant("(b)", args))
        elif method == "TestSession":
            bus.emit_signal(None, args[0], LOGIN + ".Session", args[1], None)
        invocation.return_value(None)


def get(_bus, _sender, _path, _interface, _property):
    return GLib.Variant("b", locked_hint)


def serve(bus, _name):
    manager, session = Gio.DBusNodeInfo.new_for_xml(XML).interfaces
    bus.register_object(ROOT, manager, call, None, None)
    bus.register_object(SESSION, session, call, get, None)


Gio.bus_own_name(Gio.BusType.SESSION, LOGIN, Gio.BusNameOwnerFlags.NONE, serve, None, None)
GLib.MainLoop().run()
