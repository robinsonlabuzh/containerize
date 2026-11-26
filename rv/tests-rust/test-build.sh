#!/usr/bin/env bash
# test-build.sh
# Builds an image whose lock needs Rust (gifski, built from source) and checks
# the package loads while no Rust toolchain or build tools ship in the image.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
IMAGE="robinsonlabuzh/rv-test-rust:latest"

"${SCRIPT_DIR}/../build.sh" --lock "${SCRIPT_DIR}/rv.lock" --tag "$IMAGE" \
  --rust-toolchain "${RUST_TOOLCHAIN:-1.91.0}" "$@"

echo ""
echo "Verifying gifski loads..."
docker run --rm "$IMAGE" Rscript -e 'library(gifski); cat("OK: gifski\n")'

echo "Verifying no build toolchain in the runtime image..."
docker run --rm "$IMAGE" bash -c '
  status=0
  for t in cargo rustc rustup cmake; do
    if command -v "$t" >/dev/null; then echo "FAIL: $t present"; status=1; fi
  done
  for d in /opt/cargo /opt/rustup; do
    if [ -e "$d" ]; then echo "FAIL: $d present"; status=1; fi
  done
  exit $status
'

echo ""
echo "Rust package loads; no toolchain in the image."
