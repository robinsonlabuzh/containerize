# Two-stage build:
#   builder  - fetch rv (and git, for git-sourced packages), install system deps
#              via rv sysdeps, populate R library via rv sync
#   runtime  - r-ver + runtime shared libs + R library only; no rv, no build tools
#
# Build args:
#   R_VERSION  - R version string, e.g. "4.5"  (parsed from rv.lock by build.sh)
#   RV_VERSION - rv release tag, e.g. "v0.20.0" (omit for latest)
#   RUST_TOOLCHAIN     - rustup toolchain, e.g. "1.91.0", for locks with packages
#                        built from Rust sources (bixverse, gifski, ...). Empty =
#                        no Rust. Builder-only, never in the runtime image.
#   BUILD_ONLY_SYSDEPS - extra apt packages (space separated) to keep out of
#                        the runtime image even though they are not -dev.

ARG R_VERSION=4.5
ARG RV_VERSION=""

# ── Stage 1: builder ───────────────────────────────────────────────────────────
FROM rocker/r-ver:${R_VERSION} AS builder

ARG RV_VERSION
ARG RUST_TOOLCHAIN=""
ARG BUILD_ONLY_SYSDEPS=""
RUN set -eux; \
  apt-get update && apt-get install -y --no-install-recommends curl git && rm -rf /var/lib/apt/lists/*; \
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
# Rust: rv sysdeps does not report Rust (SystemRequirements: Cargo, rustc), so
# the toolchain is opt-in via RUST_TOOLCHAIN. If sysdeps ever lists cargo/rustc
# they are dropped from the apt list and rustup "stable" is used. Distro rustc
# is usually too old anyway (bixverse needs >= 1.90). The toolchain lives under
# /opt in this stage only; the runtime stage never copies it. Rust .so files
# link the Rust std statically, so the ldd scan below covers their runtime needs.
# xz-utils comes along because CRAN Rust packages ship vendored crates as
# vendor.tar.xz (also unreported by rv sysdeps).
#
# Runtime deps are worked out from what was actually built rather than reusing
# the sysdeps list (which is mostly -dev packages):
#   - every apt package that owns a shared lib linked by the R library's .so files
#   - plus any non -dev sysdeps (CLI tools such as pandoc that packages may call),
#     minus build tools (compilers, cargo, cmake, ...) and BUILD_ONLY_SYSDEPS
RUN set -eux; \
  SYSDEPS="$(rv sysdeps)"; \
  RUST_RE='^(cargo|rustc)(-[0-9.]+)?$'; \
  if echo "$SYSDEPS" | grep -Eq "$RUST_RE"; then \
  RUST_TOOLCHAIN="${RUST_TOOLCHAIN:-stable}"; \
  SYSDEPS="$(echo "$SYSDEPS" | grep -Ev "$RUST_RE" || true)"; \
  fi; \
  if [ -n "$SYSDEPS" ]; then \
  apt-get update && echo "$SYSDEPS" | xargs apt-get install -y --no-install-recommends; \
  rm -rf /var/lib/apt/lists/*; \
  fi; \
  if [ -n "$RUST_TOOLCHAIN" ]; then \
  apt-get update && apt-get install -y --no-install-recommends xz-utils; \
  rm -rf /var/lib/apt/lists/*; \
  export CARGO_HOME=/opt/cargo RUSTUP_HOME=/opt/rustup; \
  curl -fsSL https://sh.rustup.rs | sh -s -- -y --no-modify-path \
  --profile minimal --default-toolchain "$RUST_TOOLCHAIN"; \
  export PATH="/opt/cargo/bin:$PATH"; \
  rustc --version; cargo --version; \
  fi; \
  rv sync; \
  mv "$(rv library)" /rvlib; \
  BUILD_TOOLS_RE="^($(echo cargo rustc cmake make gcc g++ gfortran \
  build-essential pkg-config git $BUILD_ONLY_SYSDEPS \
  | tr -s ' ' '\n' | sed 's/[+.]/\\&/g' | paste -sd'|' -))(-[0-9.]+)?$"; \
  { \
  echo "$SYSDEPS" | grep -v -e '-dev$' | grep -Ev "$BUILD_TOOLS_RE" || true; \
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

# Install runtime deps only (no -dev headers, no rv, no compiler, no Rust toolchain)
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
