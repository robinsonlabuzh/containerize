# Two-stage build:
#   builder  - fetch rv, install system deps via rv sysdeps, populate R library via rv sync
#   runtime  - r-ver + runtime shared libs + R library only; no rv, no build tools
#
# Build args:
#   R_VERSION  - R version string, e.g. "4.5"  (parsed from rv.lock by build.sh)
#   RV_VERSION - rv release tag, e.g. "v0.20.0" (omit for latest)

ARG R_VERSION=4.5
ARG RV_VERSION=""

# ── Stage 1: builder ───────────────────────────────────────────────────────────
FROM rocker/r-ver:${R_VERSION} AS builder

ARG RV_VERSION
RUN set -eux; \
  apt-get update && apt-get install -y --no-install-recommends curl && rm -rf /var/lib/apt/lists/*; \
  if [ -z "$RV_VERSION" ]; then \
  curl -fsSL https://raw.githubusercontent.com/A2-ai/rv/refs/heads/main/scripts/install.sh | bash; \
  mv ~/.local/bin/rv /usr/local/bin/rv; \
  else \
  ARCH="$(dpkg --print-architecture)"; \
  case "$ARCH" in \
  amd64) RV_ARCH="x86_64" ;; \
  arm64) RV_ARCH="aarch64" ;; \
  *) echo "Unsupported architecture: $ARCH" && exit 1 ;; \
  esac; \
  curl -fsSL "https://github.com/A2-ai/rv/releases/download/${RV_VERSION}/rv-${RV_VERSION}-${RV_ARCH}-unknown-linux-musl.tar.gz" \
  | tar -xz -C /usr/local/bin rv; \
  fi

WORKDIR /project
COPY rproject.toml ./rproject.toml
COPY rv.lock ./rv.lock

# Resolve system deps, install them, sync the R library, then move it to a fixed
# path so the runtime stage can COPY it without knowing the R version or arch.
#
# Runtime deps are worked out from what was actually built rather than reusing
# the sysdeps list (which is mostly -dev packages):
#   - every apt package that owns a shared lib linked by the R library's .so files
#   - plus any non -dev sysdeps (CLI tools such as pandoc that packages may call)
RUN set -eux; \
  SYSDEPS="$(rv sysdeps)"; \
  if [ -n "$SYSDEPS" ]; then \
  apt-get update && echo "$SYSDEPS" | xargs apt-get install -y --no-install-recommends; \
  rm -rf /var/lib/apt/lists/*; \
  fi; \
  rv sync; \
  mv "$(rv library)" /rvlib; \
  { \
  echo "$SYSDEPS" | grep -v -e '-dev$' || true; \
  find /rvlib -name '*.so' -exec ldd {} + 2>/dev/null \
  | awk '$2 == "=>" && $3 ~ /^\// { print $3 }' | sort -u \
  | while read -r lib; do \
  dpkg -S "$lib" 2>/dev/null || dpkg -S "$(realpath "$lib")" 2>/dev/null || true; \
  done \
  | cut -d: -f1; \
  } | sed '/^$/d' | sort -u > /runtime-deps.txt; \
  echo "Runtime deps:"; cat /runtime-deps.txt

# ── Stage 2: runtime ───────────────────────────────────────────────────────────
FROM rocker/r-ver:${R_VERSION}

# Install runtime deps only (no -dev headers, no rv, no compiler)
COPY --from=builder /runtime-deps.txt /tmp/runtime-deps.txt
RUN set -eux; \
  PKGS="$(cat /tmp/runtime-deps.txt | tr '\n' ' ')"; \
  if [ -n "$PKGS" ]; then \
  apt-get update; \
  echo "$PKGS" | xargs apt-get install -y --no-install-recommends; \
  rm -rf /var/lib/apt/lists/*; \
  fi; \
  rm /tmp/runtime-deps.txt

# R puts R_LIBS entries at the front of .libPaths() at startup.
COPY --from=builder /rvlib /rvlib
ENV R_LIBS=/rvlib

CMD ["/bin/bash"]
