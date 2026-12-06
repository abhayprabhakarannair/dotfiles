# CI only: a real Testcontainers run (Python) inside the dev container: start a
# container with a published port, reach it, read its logs.
import time
import urllib.request

from testcontainers.core.container import DockerContainer

with DockerContainer("docker.io/library/nginx:alpine").with_exposed_ports(80) as web:
    url = f"http://{web.get_container_host_ip()}:{web.get_exposed_port(80)}"
    for _ in range(60):
        try:
            body = urllib.request.urlopen(url, timeout=5).read()
            break
        except OSError:
            time.sleep(0.5)
    else:
        raise SystemExit(f"nginx never answered at {url}")
    assert b"nginx" in body, body[:200]
    stdout, stderr = web.get_logs()
    assert b"GET / " in stdout + stderr, (stdout + stderr)[-500:]
print("testcontainers: ok")
