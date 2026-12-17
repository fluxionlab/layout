#!/usr/bin/env bash
set -euo pipefail

export PATH="$HOME/.moon/bin:$PATH"
if ! command -v node >/dev/null 2>&1 && [[ -d "$HOME/.nvm/versions/node" ]]; then
  LATEST_NODE_DIR="$(find "$HOME/.nvm/versions/node" -mindepth 1 -maxdepth 1 -type d | sort -V | tail -n 1)"
  if [[ -n "$LATEST_NODE_DIR" ]]; then
    export PATH="$LATEST_NODE_DIR/bin:$PATH"
  fi
fi

ROOT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
cd "$ROOT_DIR"

PKGS=()
while IFS= read -r pkg_file; do
  PKGS+=("$(dirname "$pkg_file")")
done < <(find ./src -name "moon.pkg" | sort)

verify_ensure_deps() {
  (
    set -euo pipefail
    local tmp_root
    tmp_root="$(mktemp -d)"
    trap 'rm -rf "$tmp_root"' EXIT
    tmp_root="$(cd "$tmp_root" && pwd -P)"

    mkdir -p \
      "$tmp_root/delta" \
      "$tmp_root/stale/_build/old-delta" \
      "$tmp_root/custom-delta" \
      "$tmp_root/override-delta"
    touch \
      "$tmp_root/delta/moon.mod" \
      "$tmp_root/stale/_build/old-delta/moon.mod" \
      "$tmp_root/custom-delta/moon.mod" \
      "$tmp_root/override-delta/moon.mod"

    # 1. Stale */_build/* symlink self-heals to sibling workspace delta checkout
    mkdir -p "$tmp_root/case-stale/.deps"
    ln -sfn "$tmp_root/stale/_build/old-delta" "$tmp_root/case-stale/.deps/delta"
    env -u DELTA_DIR bash "$ROOT_DIR/scripts/ensure-deps.sh" "$tmp_root/case-stale"
    if [[ ! -L "$tmp_root/case-stale/.deps/delta" ]]; then
      echo "error: ensure-deps.sh self-test (stale _build symlink): expected symlink" >&2
      exit 1
    fi
    local actual_stale
    actual_stale="$(cd "$(readlink "$tmp_root/case-stale/.deps/delta")" && pwd -P)"
    if [[ "$actual_stale" != "$tmp_root/delta" ]]; then
      echo "error: ensure-deps.sh self-test (stale _build symlink): expected '$tmp_root/delta', got '$actual_stale'" >&2
      exit 1
    fi

    # 2. Valid non-_build symlink is preserved unchanged
    mkdir -p "$tmp_root/case-valid/.deps"
    ln -sfn "$tmp_root/custom-delta" "$tmp_root/case-valid/.deps/delta"
    env -u DELTA_DIR bash "$ROOT_DIR/scripts/ensure-deps.sh" "$tmp_root/case-valid"
    if [[ ! -L "$tmp_root/case-valid/.deps/delta" ]]; then
      echo "error: ensure-deps.sh self-test (valid symlink): expected symlink" >&2
      exit 1
    fi
    local actual_valid
    actual_valid="$(cd "$(readlink "$tmp_root/case-valid/.deps/delta")" && pwd -P)"
    if [[ "$actual_valid" != "$tmp_root/custom-delta" ]]; then
      echo "error: ensure-deps.sh self-test (valid symlink): expected '$tmp_root/custom-delta', got '$actual_valid'" >&2
      exit 1
    fi

    # 3. Real directory (e.g. CI actions/checkout) is left untouched
    mkdir -p "$tmp_root/case-real/.deps/delta"
    touch "$tmp_root/case-real/.deps/delta/moon.mod"
    printf 'keep-real-dir\n' > "$tmp_root/case-real/.deps/delta/.marker"
    env -u DELTA_DIR bash "$ROOT_DIR/scripts/ensure-deps.sh" "$tmp_root/case-real"
    if [[ -L "$tmp_root/case-real/.deps/delta" || ! -d "$tmp_root/case-real/.deps/delta" || ! -f "$tmp_root/case-real/.deps/delta/.marker" ]]; then
      echo "error: ensure-deps.sh self-test (real dir): real .deps/delta directory was modified" >&2
      exit 1
    fi

    # 4. Explicit DELTA_DIR override takes precedence
    mkdir -p "$tmp_root/case-override/.deps"
    ln -sfn "$tmp_root/custom-delta" "$tmp_root/case-override/.deps/delta"
    DELTA_DIR="$tmp_root/override-delta" bash "$ROOT_DIR/scripts/ensure-deps.sh" "$tmp_root/case-override"
    if [[ ! -L "$tmp_root/case-override/.deps/delta" ]]; then
      echo "error: ensure-deps.sh self-test (DELTA_DIR override): expected symlink" >&2
      exit 1
    fi
    local actual_override
    actual_override="$(cd "$(readlink "$tmp_root/case-override/.deps/delta")" && pwd -P)"
    if [[ "$actual_override" != "$tmp_root/override-delta" ]]; then
      echo "error: ensure-deps.sh self-test (DELTA_DIR override): expected '$tmp_root/override-delta', got '$actual_override'" >&2
      exit 1
    fi
  )
}

verify_readme_symlink() {
  if [[ ! -L "src/README.mbt.md" ]]; then
    echo "error: src/README.mbt.md must be a symlink to ../README.mbt.md so README doctests are compiled and executed." >&2
    exit 1
  fi
  local target
  target="$(readlink "src/README.mbt.md")"
  if [[ "$target" != "../README.mbt.md" ]]; then
    echo "error: src/README.mbt.md symlink target must be '../README.mbt.md', got '$target'." >&2
    exit 1
  fi
  if [[ ! -f "src/README.mbt.md" ]] || ! cmp -s "README.mbt.md" "src/README.mbt.md"; then
    echo "error: src/README.mbt.md is missing or differs from root README.mbt.md." >&2
    exit 1
  fi
}

run_target_check() {
  local target="$1"
  local log_file
  log_file="$(mktemp)"
  local status=0
  moon check --deny-warn --target "$target" "${PKGS[@]}" >"$log_file" 2>&1 || status=$?
  cat "$log_file"
  if [[ "$status" -ne 0 ]]; then
    rm -f "$log_file"
    return "$status"
  fi
  if grep -F "skipping path" "$log_file" >/dev/null 2>&1; then
    echo "error: moon check ($target) skipped a path instead of checking all packages!" >&2
    rm -f "$log_file"
    return 1
  fi
  rm -f "$log_file"
}

run_target_tests() {
  local target="$1"
  local log_file
  log_file="$(mktemp)"
  local status=0
  moon test --deny-warn --target "$target" -v "${PKGS[@]}" >"$log_file" 2>&1 || status=$?
  cat "$log_file"
  if [[ "$status" -ne 0 ]]; then
    rm -f "$log_file"
    return "$status"
  fi
  if grep -F "skipping path" "$log_file" >/dev/null 2>&1; then
    echo "error: moon test ($target) skipped a path instead of executing all packages/doctests!" >&2
    rm -f "$log_file"
    return 1
  fi
  if ! grep -E '\[fluxionlab/layout\] test README\.mbt\.md:[0-9]+ .* ok$' "$log_file" >/dev/null 2>&1; then
    echo "error: moon test ($target) did not execute any passing README.mbt.md doctest!" >&2
    rm -f "$log_file"
    return 1
  fi
  rm -f "$log_file"
}

echo "==> [0/6] Ensuring local workspace dependencies (.deps/delta) & verifying ensure-deps.sh..."
bash scripts/ensure-deps.sh "$ROOT_DIR"
verify_ensure_deps
verify_readme_symlink

echo "==> [1/6] Checking formatting (moon fmt --check ./src)..."
moon fmt --check ./src

echo "==> [2/6] Updating & verifying package interfaces (.mbti)..."
moon info "${PKGS[@]}"
UNTRACKED_MBTI="$(git ls-files --others --exclude-standard -- 'src/*.mbti' 'src/**/*.mbti')"
if ! git diff --exit-code -- 'src/*.mbti' 'src/**/*.mbti' || [[ -n "$UNTRACKED_MBTI" ]]; then
  echo "error: .mbti interface files under src/ are out of date or untracked. Run 'bash scripts/update-mbti.sh' and commit the updated .mbti files." >&2
  if [[ -n "$UNTRACKED_MBTI" ]]; then
    echo "untracked .mbti files:" >&2
    echo "$UNTRACKED_MBTI" >&2
  fi
  exit 1
fi

echo "==> [3/6] Typechecking all packages & README doctests across targets..."
run_target_check native
run_target_check js
run_target_check wasm-gc

echo "==> [4/6] Running test suite & README doctests on native backend..."
run_target_tests native

echo "==> [5/6] Running test suite & README doctests on js backend..."
run_target_tests js

echo "==> [6/6] Running test suite & README doctests on wasm-gc backend..."
run_target_tests wasm-gc

if git -C .deps/delta rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  if ! git -C .deps/delta diff --exit-code >/dev/null 2>&1; then
    echo "error: upstream .deps/delta working tree was unexpectedly modified!" >&2
    exit 1
  fi
fi

echo "==> All CI gates passed."
