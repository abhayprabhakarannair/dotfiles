"""Stands in for mango's IPC socket where mango can't run (it needs a GPU)."""
import json, os, socket, sys, threading

path, log = sys.argv[1:3]
active = 1
watchers = []


def monitors():
    tags = [{"index": i, "is_active": i == active, "is_urgent": False, "client_count": 0} for i in range(1, 10)]
    return {"monitors": [{"name": "HEADLESS-1", "active": True, "layout_symbol": "S", "tags": tags}]}


def send(conn, data):
    conn.sendall((json.dumps(data) + "\n").encode())


def serve(conn):  # like mango, hangs up after answering anything but a watch
    global active
    for line in conn.makefile():
        line = line.strip()
        with open(log, "a") as f:
            f.write(line + "\n")
        if line == "watch all-monitors":
            watchers.append(conn)
            send(conn, monitors())
        elif line == "test drop":  # what mango does to a watcher it can't write to
            for w in watchers:
                w.shutdown(socket.SHUT_RDWR)
            watchers.clear()
            break
        elif line == "watch focusing-client":
            send(conn, {"is_floating": False})
        elif line == "get layouts":
            send(conn, {"layouts": [{"name": "scroller", "symbol": "S"}, {"name": "tile", "symbol": "[]="}]})
            break
        elif line.startswith("dispatch "):
            func, *args = line[9:].split(",")
            if func in ("view", "viewcrossmon"):
                active = int(args[0])
                for w in watchers:
                    send(w, monitors())
            send(conn, {"success": True})
            break
    if conn not in watchers:
        conn.close()


server = socket.socket(socket.AF_UNIX)
server.bind(path)
server.listen()
while True:
    threading.Thread(target=serve, args=(server.accept()[0],), daemon=True).start()
