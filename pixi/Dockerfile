# Two-stage build:
#   builder  - ghcr.io/prefix-dev/pixi base, install environment via pixi install --locked
#   runtime  - minimal base + self-contained conda env; no pixi, no build tools
#
# Build args:
#   PIXI_VERSION - pixi image tag, e.g. "0.41.4" (default: latest)

ARG PIXI_VERSION=latest

# ── Stage 1: builder ───────────────────────────────────────────────────────────
FROM ghcr.io/prefix-dev/pixi:${PIXI_VERSION} AS builder

WORKDIR /project

# Build context contains pixi.lock and whichever config is present
# (pixi.toml, pyproject.toml, or both)
COPY . .

RUN pixi install --locked

# ── Stage 2: runtime ───────────────────────────────────────────────────────────
FROM debian:trixie-slim

# Conda environments hard-code their install prefix (script shebangs, pkg-config
# files, etc.), so the env must live at the same path it was built at.
COPY --from=builder /project/.pixi/envs/default /project/.pixi/envs/default
ENV PATH="/project/.pixi/envs/default/bin:$PATH"

CMD ["/bin/bash"]
