# syntax=docker/dockerfile:1

# Upstream stopped publishing the gitpod/openvscode-server Docker Hub image
# after 1.105.1 (Oct 2025), so this image is built from the latest official
# OpenVSCode Server release tarball, mirroring upstream's Dockerfile recipe.
FROM buildpack-deps:24.04-curl

ARG OPENVSCODE_VERSION=1.109.5
ARG OPENVSCODE_SERVER_ROOT="/home/.openvscode-server"
ARG USERNAME=openvscode-server
ARG USER_UID=1000
ARG USER_GID=1000

ENV DEBIAN_FRONTEND=noninteractive \
    LANG=C.UTF-8 \
    LC_ALL=C.UTF-8 \
    HOME=/home/workspace \
    EDITOR=code \
    VISUAL=code \
    GIT_EDITOR="code --wait" \
    OPENVSCODE_SERVER_ROOT=${OPENVSCODE_SERVER_ROOT} \
    OPENVSCODE=${OPENVSCODE_SERVER_ROOT}/bin/openvscode-server \
    VSCODE_EXTENSIONS=/home/openvscode-server/.openvscode-server/extensions \
    PATH="/opt/venv/bin:${PATH}"

RUN apt-get update && apt-get install -y --no-install-recommends \
        git \
        sudo \
        libatomic1 \
        ca-certificates \
        curl \
        python3 \
        python3-dev \
        python3-venv \
        python-is-python3 \
        iputils-ping \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /home/

# Download and extract the upstream OpenVSCode Server release.
RUN set -eux; \
    tag="openvscode-server-v${OPENVSCODE_VERSION}"; \
    arch="$(uname -m)"; \
    case "${arch}" in \
        x86_64) arch="x64" ;; \
        aarch64) arch="arm64" ;; \
        armv7l) arch="armhf" ;; \
        *) echo "Unsupported architecture: ${arch}" >&2; exit 1 ;; \
    esac; \
    curl -fsSL -o /tmp/openvscode-server.tar.gz \
        "https://github.com/gitpod-io/openvscode-server/releases/download/${tag}/${tag}-linux-${arch}.tar.gz"; \
    tar -xzf /tmp/openvscode-server.tar.gz -C /home; \
    mv "/home/${tag}-linux-${arch}" "${OPENVSCODE_SERVER_ROOT}"; \
    rm -f /tmp/openvscode-server.tar.gz; \
    cp "${OPENVSCODE_SERVER_ROOT}/bin/remote-cli/openvscode-server" \
       "${OPENVSCODE_SERVER_ROOT}/bin/remote-cli/code"

# Create the non-root user used by OpenVSCode Server. Ubuntu 24.04 base images
# already ship an "ubuntu" user with UID/GID 1000; rename it so the runtime user
# keeps UID 1000 (matching typical host workspace ownership) instead of failing
# with a duplicate-ID error.
RUN if id -u ubuntu >/dev/null 2>&1 && \
       [ "$(id -u ubuntu)" = "${USER_UID}" ] && \
       [ "$(id -g ubuntu)" = "${USER_GID}" ]; then \
        usermod --login "${USERNAME}" --home "/home/${USERNAME}" --move-home --shell /bin/bash ubuntu && \
        groupmod --new-name "${USERNAME}" ubuntu; \
    else \
        groupadd --gid "${USER_GID}" "${USERNAME}" && \
        useradd --uid "${USER_UID}" --gid "${USERNAME}" -m -s /bin/bash "${USERNAME}"; \
    fi && \
    echo "${USERNAME} ALL=(root) NOPASSWD:ALL" > "/etc/sudoers.d/${USERNAME}" && \
    chmod 0440 "/etc/sudoers.d/${USERNAME}" && \
    chmod g+rw /home && \
    mkdir -p /home/workspace && \
    chown -R "${USERNAME}:${USERNAME}" /home/workspace "${OPENVSCODE_SERVER_ROOT}"

# Install Python 3.12 packages into an isolated virtualenv that is first on PATH.
COPY requirements.txt /tmp/requirements.txt
RUN python3 -m venv /opt/venv && \
    /opt/venv/bin/pip install --no-cache-dir --upgrade pip && \
    /opt/venv/bin/pip install --no-cache-dir -r /tmp/requirements.txt && \
    rm /tmp/requirements.txt

USER ${USERNAME}
WORKDIR /home/workspace/

# Pre-install extensions from Open VSX into a directory outside /home/workspace
# so mounting a host workspace there does not hide them. Pylance is not
# available on Open VSX, so the Python extension uses its bundled language server.
RUN mkdir -p "${VSCODE_EXTENSIONS}" && \
    for ext in \
        ms-python.python \
        ms-python.flake8 \
        Lencerf.beancount \
    ; do \
        "${OPENVSCODE}" --extensions-dir "${VSCODE_EXTENSIONS}" --install-extension "${ext}" --force; \
    done

EXPOSE 3000

ENTRYPOINT [ "/bin/sh", "-c", "exec ${OPENVSCODE_SERVER_ROOT}/bin/openvscode-server --host 0.0.0.0 --without-connection-token --extensions-dir \"${VSCODE_EXTENSIONS}\" \"${@}\"", "--" ]
