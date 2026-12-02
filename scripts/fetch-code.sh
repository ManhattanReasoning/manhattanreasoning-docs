#!/usr/bin/env bash
# Check the public manhattan-reasoning-sdk repo out twice, exactly as CI does
# (.github/workflows/deploy.yml runs this script):
#
#   _code/      the SDK's latest release tag (highest vX.Y.Z), resolved now.
#               mkdocstrings reads the Python API reference from _code/src,
#               so the reference matches what `pip install` gives you.
#   _examples/  the SDK's main branch. The example pages include its
#               examples/<name>/README.md. Examples aren't part of the PyPI
#               package, so an examples-only fix shows up without a release.
#
# Public repo, plain HTTPS -- no deploy key or auth needed.
#
# Overrides, e.g. to preview an SDK branch or a local clone:
#   SDK_REF=my-branch ./scripts/fetch-code.sh          # API reference ref
#   EXAMPLES_REF=my-branch ./scripts/fetch-code.sh     # examples ref
#   SDK_REPO=../manhattan-reasoning-sdk SDK_REF=my-branch EXAMPLES_REF=my-branch \
#     ./scripts/fetch-code.sh                          # both from a local clone
set -euo pipefail

REPO="${SDK_REPO:-https://github.com/ManhattanReasoning/manhattan-reasoning-sdk.git}"
# A local clone given as a relative path: make it absolute before we cd.
if [ -d "$REPO" ]; then
  REPO="$(cd "$REPO" && pwd)"
fi

cd "$(dirname "$0")/.."

# Highest plain vX.Y.Z tag (pre-release tags like v1.0.0-rc1 are skipped).
latest_release_tag() {
  git ls-remote --tags --refs --sort=-v:refname "$REPO" 'v*' \
    | sed 's#.*refs/tags/##' \
    | grep -E '^v[0-9]+\.[0-9]+\.[0-9]+$' \
    | head -n1 || true
}

SDK_REF="${SDK_REF:-$(latest_release_tag)}"
EXAMPLES_REF="${EXAMPLES_REF:-main}"

if [ -z "$SDK_REF" ]; then
  echo "error: no vX.Y.Z release tag found in $REPO (set SDK_REF to override)" >&2
  exit 1
fi

# checkout <dest> <ref>: shallow-fetch <ref> from $REPO into <dest>, detached.
checkout() {
  local dest="$1" ref="$2"
  if [ ! -d "$dest/.git" ]; then
    git init -q "$dest"
  fi
  git -C "$dest" fetch -q --depth 1 "$REPO" "$ref"
  git -C "$dest" checkout -q --detach FETCH_HEAD
  echo "  $dest/ <- $ref @ $(git -C "$dest" rev-parse --short HEAD)"
}

echo "Checking out manhattan-reasoning-sdk from $REPO:"
checkout _code "$SDK_REF"
checkout _examples "$EXAMPLES_REF"

# In CI, expose the refs to later steps and the run summary.
if [ -n "${GITHUB_OUTPUT:-}" ]; then
  {
    echo "sdk_ref=$SDK_REF"
    echo "sdk_sha=$(git -C _code rev-parse --short HEAD)"
    echo "examples_ref=$EXAMPLES_REF"
    echo "examples_sha=$(git -C _examples rev-parse --short HEAD)"
  } >> "$GITHUB_OUTPUT"
fi
if [ -n "${GITHUB_STEP_SUMMARY:-}" ]; then
  {
    echo "| Content | SDK ref | Commit |"
    echo "|---|---|---|"
    echo "| API reference (\`_code/\`) | \`$SDK_REF\` | \`$(git -C _code rev-parse --short HEAD)\` |"
    echo "| Examples (\`_examples/\`) | \`$EXAMPLES_REF\` | \`$(git -C _examples rev-parse --short HEAD)\` |"
  } >> "$GITHUB_STEP_SUMMARY"
fi

echo "Done. Now run: mkdocs serve"
