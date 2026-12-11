# fluxionlab/layout

Arena-backed incremental Flexbox & CSS Grid layout engine for MoonBit 1.0. Built on `fluxionlab/delta` (`@delta`) as part of the FluxionLab **L2 cross-platform core**, emitting `O(|Δ_layout|)` `LayoutPatch` streams and 8-byte-aligned flat binary buffers for Desktop (`macOS` + `Windows`), Mobile (`fluxionlab/basis` on `iOS` + `Android`), and embedded `fluxionlab/locus` canvases.

- **Project Profile & Milestones**: [`docs/agent-project-profile.md`](docs/agent-project-profile.md)
- **Cross-Repo L2/L3 Seam Contract**: [`docs/l2-architecture-and-seam-contract.md`](docs/l2-architecture-and-seam-contract.md)

## Quick Contract Check

```mbt check
///|
test "readme: ambient scope layout tree and zero-leak disposal" {
  let rt = @delta.Runtime::new()
  let tree = @layout.new_tree(rt)
  let scope = rt.create_scope()
  let mut node = @layout.LayoutNodeId::invalid()
  scope.with_scope(() => {
    node = tree.create_node(user_tag=7UL)
    assert_true(tree.is_alive(node))
  })
  assert_eq(@layout.snap_to_pixel_grid(10.33, 2.0), 10.5)
  scope.dispose()
  assert_false(tree.is_alive(node))
  assert_true(tree.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
}
```
