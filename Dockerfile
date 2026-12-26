# Common environment for ROS 2 development. It contains no source code and no
# keys: the workspace is mounted at /ws. See doc/01_design.md.
FROM ghcr.io/astral-sh/uv:0.14.0@sha256:63f073253f2826c7776cfd6072c08003422c4ada0ed87c7edc734ad2358f2c7f AS uv

FROM ros:lyrical-ros-base@sha256:2c189bf7c3778598c7e3146caaad8a5bef6c68a35994656ba1374248e8bab65f

ENV DEBIAN_FRONTEND=noninteractive
# python3-vcs2l replaces python3-vcstool of the base image; both provide "vcs".
# The Mesa packages let OpenGL, EGL and Vulkan use the GPU.
RUN apt-get update \
    && apt-get install -y --no-install-recommends \
        python3-vcs2l \
        ros-lyrical-ros-gz \
        ros-lyrical-rqt-common-plugins \
        ros-lyrical-rviz2 \
        libegl-mesa0 libgl1-mesa-dri libglx-mesa0 mesa-utils mesa-vulkan-drivers vulkan-tools \
    && rm -rf /var/lib/apt/lists/*

COPY --from=uv /uv /usr/local/bin/uv

# Give the user of the base image the ids of the user on the host, so that files
# in the workspace have the same owner on both sides
ARG HOST_UID=1000
ARG HOST_GID=1000
RUN groupmod --non-unique --gid "${HOST_GID}" ubuntu \
    && usermod --non-unique --uid "${HOST_UID}" --gid "${HOST_GID}" ubuntu \
    && chown -R ubuntu:ubuntu /home/ubuntu \
    && install -d -o ubuntu -g ubuntu /ws

COPY --chmod=755 ros-env ws-deps /usr/local/bin/
RUN echo '. /usr/local/bin/ros-env' >> /etc/bash.bashrc

# RViz supports only X11, so every Qt program uses it. The venv for uv must see
# the Python packages of ROS, which come from apt.
ENV QT_QPA_PLATFORM=xcb \
    UV_LINK_MODE=copy \
    UV_PYTHON=/usr/bin/python3 \
    UV_PYTHON_DOWNLOADS=never
USER ubuntu
WORKDIR /ws
ENTRYPOINT ["ros-env"]
CMD ["sleep", "infinity"]
