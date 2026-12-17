# openvscode-pythondevenv

Customized [OpenVSCode Server](https://github.com/gitpod-io/openvscode-server) image with Python 3.12 and Beancount tooling.

Published to GitHub Container Registry: `ghcr.io/catalingb/openvscode-pythondevenv`

## Image

- Built on Ubuntu 24.04 (`buildpack-deps:24.04-curl`) with Python 3.12 in `/opt/venv` (first on `PATH`).
- OpenVSCode Server is built from the latest official release tarball. The upstream `gitpod/openvscode-server` Docker Hub image is no longer updated (frozen at `1.105.1`).
- Runs as the non-root `openvscode-server` user (UID 1000).
- Pre-installed VS Code extensions from Open VSX: `ms-python.python`, `ms-python.flake8`, `Lencerf.beancount`.

Tags:

- `latest` - latest build from the default branch
- `<openvscode-version>` - e.g. `1.109.5`, matching the bundled OpenVSCode Server release
- `vX.Y.Z` / `X.Y` - created for git release tags (`v*.*.*`)
- `sha-<short>` - commit builds

## Usage

```bash
docker run -it --init -p 3000:3000 \
  -v "$(pwd):/home/workspace" \
  ghcr.io/catalingb/openvscode-pythondevenv:latest
```

Open http://localhost:3000 in your browser. The default working directory is `/home/workspace`.

## Included Python packages

Pinned in [`requirements.txt`](requirements.txt):

- `beancount`, `beanprice`, `smart-importer`, `beancount-import`, `tariochbctools`, `fava-dashboards`
- `nordigen`, `thefuzz`, `babel`, `argh`, `argcomplete`, `packaging`
- `flake8`, `pre-commit`

## Development

Build locally:

```bash
docker build -t openvscode-pythondevenv .
# or pin an upstream OpenVSCode Server release
docker build --build-arg OPENVSCODE_VERSION=1.109.5 -t openvscode-pythondevenv .
```

## Workflows

- `.github/workflows/docker-publish.yml` - builds and smoke-tests the image on pushes to `main`, pull requests, release tags, and manual dispatch; pushes to GHCR, generates SBOM/provenance, and signs with cosign when publishing.
- `.github/workflows/rebuild-upstream.yml` - runs daily (and on demand) to check for the latest stable OpenVSCode Server GitHub release, then builds and pushes a new image if that upstream version has not been published yet.
- `.github/dependabot.yml` - weekly updates for GitHub Actions, Docker, and pip dependencies.
