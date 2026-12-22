ARG BASE_IMAGE
FROM ${BASE_IMAGE}
RUN dnf -y install --setopt=install_weak_deps=False dbus-daemon sway wtype mesa-dri-drivers \
 && dnf clean all
RUN setcap -r /usr/bin/sway || true
