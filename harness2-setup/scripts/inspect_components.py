"""Inspect the eight Harness² components (c1..c8) on both executor surfaces.

Run with the harness2 venv:  python inspect_components.py
Makes no network or model calls: it only imports harness2 and writes temp files.
"""

from __future__ import annotations

import tempfile
from pathlib import Path

from harness2.core import tree as T
from harness2.substrate.codex import CODEX_SURFACE
from harness2.substrate.opencode import OPENCODE_SURFACE

# One representative editable path per component, per surface.
SAMPLES = {
    "opencode": {
        "c1 system prompt": "systemprompt.md",
        "c2 guardrails": "guardrails.md",
        "c3 memory": "LongTermMEMORY.md",
        "c4 tool guidance": "tool_descriptions/tool_guidance.md",
        "c5 subagents": "sub_agents/reviewer/AGENT.md",
        "c6 skills": "skills/ledger-check/SKILL.md",
        "c7 scripts": "scripts/summarize.py",
        "c8 plugins": "plugin/enforce.ts",
    },
    "codex": {
        "c1-c4 always-on (AGENTS.md)": "AGENTS.md",
        "c5 subagents": "sub_agents/reviewer/AGENT.md",
        "c6 skills": ".agents/skills/ledger-check/SKILL.md",
        "c7 scripts": "scripts/summarize.py",
        "c8 plugins/hooks": CODEX_SURFACE.hooks_file,
    },
}

# Paths that must never be on the editable surface (escape / secrets / outside).
FORBIDDEN = ["../etc/passwd", "/etc/passwd", ".env", "scripts/../../x.py", "random/notes.md"]


def inspect(surface) -> None:
    print(f"\n=== surface: {surface.name} ===")
    print(f"always_on        : {surface.always_on}")
    print(f"always_on_max    : {surface.always_on_max} chars")
    print(f"skill_dir        : {surface.skill_dir}")
    print(f"plugin_dir       : {surface.plugin_dir}")
    print(f"hooks_file       : {surface.hooks_file}")
    print("stubs            :")
    for rel, body in surface.stubs:
        print(f"   {rel:32s} {body.strip()[:70]}")

    with tempfile.TemporaryDirectory() as d:
        T.write_tree(surface, {}, Path(d), stubs=True)
        files = sorted(str(p.relative_to(d)) for p in Path(d).rglob("*") if p.is_file())
        print(f"materialised tree: {files}")

    print("editable-surface check (is_allowed):")
    for comp, rel in SAMPLES[surface.name].items():
        ok = T.is_allowed(surface, rel) if rel else False
        print(f"   {comp:30s} {rel!s:45s} {'ALLOWED' if ok else 'not allowed'}")
    print("forbidden paths (must all be rejected):")
    for rel in FORBIDDEN:
        ok = T.is_allowed(surface, rel)
        print(f"   {rel:30s} {'!! ALLOWED' if ok else 'rejected'}")
        assert not ok, rel


def validate_demo_harness() -> None:
    print("\n=== validate() on a full 8-component OpenCode harness ===")
    h = {
        "systemprompt.md": "Reconcile the ledger.\n",
        "guardrails.md": "- Never print secrets.\n- When summing ledgers, load the `ledger-check` skill.\n",
        "LongTermMEMORY.md": "Include both signs when summing.\n",
        "tool_descriptions/tool_guidance.md": "Use python for arithmetic.\n",
        "sub_agents/reviewer/AGENT.md": "---\nmode: subagent\ndescription: reviews totals\n---\nCheck the total.\n",
        "skills/ledger-check/SKILL.md": "---\nname: ledger-check\ndescription: verify ledger sums\n---\nRe-add all rows.\n",
        "scripts/summarize.py": "print('ok')\n",
        "plugin/enforce.ts": "export const Enforce = async () => ({});\n",
    }
    census = T.validate(OPENCODE_SURFACE, h)
    print("census:", census)


if __name__ == "__main__":
    inspect(OPENCODE_SURFACE)
    inspect(CODEX_SURFACE)
    validate_demo_harness()
    print("\nALL COMPONENT CHECKS PASSED")
