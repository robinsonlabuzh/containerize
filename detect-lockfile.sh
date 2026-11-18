#!/usr/bin/env bash
# detect-lockfile.sh
# Detect the lock file type in a given directory and output LOCK_TYPE and LOCK_FILE.
# Writes to GITHUB_OUTPUT if running in a GitHub Actions environment, otherwise prints.
#
# Usage:
#   bash detect-lockfile.sh <directory> [lock-type]
#
#   lock-type: "rv" or "pixi" — overrides auto-detection; required if both lock files are present

set -euo pipefail

DIR="${1:?Usage: detect-lockfile.sh <directory> [lock-type]}"
EXPLICIT_TYPE="${2:-}"

die() { echo "Error: $*" >&2; exit 1; }

if [[ -n "$EXPLICIT_TYPE" ]]; then
  LOCK_TYPE="$EXPLICIT_TYPE"
else
  HAS_RV=false
  HAS_PIXI=false
  [[ -f "${DIR}/rv.lock" ]]   && HAS_RV=true
  [[ -f "${DIR}/pixi.lock" ]] && HAS_PIXI=true

  if [[ "$HAS_RV" == true && "$HAS_PIXI" == true ]]; then
    die "both rv.lock and pixi.lock found in ${DIR} — set lock-type to 'rv' or 'pixi'"
  elif [[ "$HAS_RV" == true ]]; then
    LOCK_TYPE="rv"
  elif [[ "$HAS_PIXI" == true ]]; then
    LOCK_TYPE="pixi"
  else
    die "no rv.lock or pixi.lock found in ${DIR}"
  fi
fi

case "$LOCK_TYPE" in
  rv)
    [[ -f "${DIR}/rv.lock" ]]       || die "lock-type is 'rv' but no rv.lock found in ${DIR}"
    [[ -f "${DIR}/rproject.toml" ]] || die "rv.lock found in ${DIR} but rproject.toml is missing"
    ;;
  pixi)
    [[ -f "${DIR}/pixi.lock" ]] || die "lock-type is 'pixi' but no pixi.lock found in ${DIR}"
    [[ -f "${DIR}/pixi.toml" || -f "${DIR}/pyproject.toml" ]] \
      || die "pixi.lock found in ${DIR} but neither pixi.toml nor pyproject.toml is present"
    ;;
  *)
    die "unknown lock-type '${LOCK_TYPE}' — must be 'rv' or 'pixi'"
    ;;
esac

LOCK_FILE="${DIR}/${LOCK_TYPE}.lock"

echo "Detected lock type: ${LOCK_TYPE}"
echo "Lock file:          ${LOCK_FILE}"

if [[ -n "${GITHUB_OUTPUT:-}" ]]; then
  echo "lock-type=${LOCK_TYPE}" >> "$GITHUB_OUTPUT"
  echo "lock-file=${LOCK_FILE}" >> "$GITHUB_OUTPUT"
fi
