# AGENTS.md — `fluxionlab/layout`

Authoritative project profile, architectural invariants, package boundaries, and test gates live in [`docs/agent-project-profile.md`](docs/agent-project-profile.md) and the cross-repo L2/L3 seam specification [`docs/l2-architecture-and-seam-contract.md`](docs/l2-architecture-and-seam-contract.md). Read both first before making design or code changes.

## MoonBit 1.0 Conventions

- `moon.mod` sets `source = "src"`:
  - `src/` is the root facade package (`fluxionlab/layout`).
  - `src/<subpkg>/` defines sub-packages (`fluxionlab/layout/<subpkg>`), each containing its own `moon.pkg`, source `.mbt` files, blackbox tests (`*_test.mbt`), whitebox tests (`*_wbtest.mbt`), and generated interface `pkg.generated.mbti`.
- Separate top-level items with `///|` block markers.
- Never hand-edit `*.mbti` files; run `bash scripts/update-mbti.sh` after code changes (never bare `moon info` without package paths, which would touch `.deps/delta`) and verify `pkg.generated.mbti` diffs.
- Keep 100% pure MoonBit across all packages (zero `extern "js"` or OS-specific `extern "C"` calls). Before finishing any step or milestone, run `bash scripts/ci.sh` (must pass across `native`, `js`, and `wasm-gc` with zero warnings).
- Upstream `fluxionlab/delta` (linked at `.deps/delta` via `bash scripts/ensure-deps.sh`) is **strictly read-only**; never modify files outside this repository.
