# source this file: isolates Harness² state for the Vision X runtime.
VX_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
export H2_DIR="${H2_DIR:-$HOME/harness2}"
[ -f "$H2_DIR/.venv/bin/activate" ] || { echo "harness2 venv not found at $H2_DIR/.venv (set H2_DIR)" >&2; return 1; }
source "$H2_DIR/.venv/bin/activate"
export HARNESS2_RUNS_DIR="$VX_DIR/runs"
export H2_RUNTIME_DIR="$VX_DIR"
# Make sure no model credentials leak in from the outer shell.
unset HARNESS2_SOLVER_MODEL HARNESS2_JUDGE_MODEL HARNESS2_IMPROVER_MODEL \
      HARNESS2_CODEX_API_KEY HARNESS2_JUDGE_API_KEY OPENAI_API_KEY ANTHROPIC_API_KEY \
      GOOGLE_API_KEY GEMINI_API_KEY GOOGLE_GENERATIVE_AI_API_KEY
echo "Vision X runtime: runs=$HARNESS2_RUNS_DIR  python=$(python --version 2>&1)"
