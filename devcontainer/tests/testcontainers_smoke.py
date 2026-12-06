# CI only: a real Testcontainers run (Python) inside the dev container.
import urllib.request

from testcontainers.core.container import DockerContainer
from testcontainers.core.waiting_utils import wait_for_logs

with DockerContainer("docker.io/library/nginx:alpine").with_exposed_ports(80) as web:
    wait_for_logs(web, "start worker process", timeout=60)
    url = f"http://{web.get_container_host_ip()}:{web.get_exposed_port(80)}"
    body = urllib.request.urlopen(url, timeout=10).read()
    assert b"nginx" in body, body[:200]
print("testcontainers: ok")
