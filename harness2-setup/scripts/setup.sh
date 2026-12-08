#!/usr/bin/env bash
# Reproducible Harness² install, as executed for INSTALL_REPORT.md.
# Pins the upstream commit that was verified. Makes no model/API calls.
set -euo pipefail

H2_DIR="${H2_DIR:-$HOME/harness2}"
H2_REPO="https://github.com/google-research/harness2"
H2_COMMIT="${H2_COMMIT:-6868817518876de8fd170c6a8354daca273b6191}"

command -v uv >/dev/null || { echo "uv is required: https://docs.astral.sh/uv/" >&2; exit 1; }

[ -d "$H2_DIR/.git" ] || git clone "$H2_REPO" "$H2_DIR"
git -C "$H2_DIR" fetch -q origin main || true
git -C "$H2_DIR" checkout -q "$H2_COMMIT"
echo "harness2 at $(git -C "$H2_DIR" rev-parse --short HEAD)"

cd "$H2_DIR"
[ -d .venv ] || uv venv --python 3.12 .venv
VIRTUAL_ENV="$H2_DIR/.venv" uv pip install -e '.[render]' pytest
"$H2_DIR/.venv/bin/python" --version
echo "Done. Activate with: source $H2_DIR/.venv/bin/activate"
