#!/usr/bin/env bash
# Check the public manhattan-reasoning-sdk repo out into _code/ at the ref in
# ./sdk-ref, the same ref CI builds against. mkdocstrings reads the Python API
# reference from it, and the example pages include its examples/*/README.md.
#
# Public repo, plain HTTPS -- no deploy key or auth needed.
#
# Overrides, e.g. to preview an SDK branch or a local clone:
#   SDK_REF=my-branch ./scripts/fetch-code.sh
#   SDK_REPO=../manhattan-reasoning-sdk SDK_REF=my-branch ./scripts/fetch-code.sh
set -euo pipefail

cd "$(dirname "$0")/.."

DEST="_code"
REPO="${SDK_REPO:-https://github.com/ManhattanReasoning/manhattan-reasoning-sdk.git}"
REF="${SDK_REF:-$(grep -v '^[[:space:]]*#' sdk-ref | grep -v '^[[:space:]]*$' | head -n1 | tr -d '[:space:]')}"

if [ -z "$REF" ]; then
  echo "error: no ref in sdk-ref" >&2
  exit 1
fi

if [ ! -d "$DEST/.git" ]; then
  echo "Creating $DEST ..."
  git init -q "$DEST"
fi

echo "Checking out manhattan-reasoning-sdk @ $REF into $DEST ..."
git -C "$DEST" fetch -q --depth 1 "$REPO" "$REF"
git -C "$DEST" checkout -q --detach FETCH_HEAD
echo "Done ($(git -C "$DEST" rev-parse --short HEAD)). Now run: mkdocs serve"
