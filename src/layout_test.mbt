///|
test "arena lifecycle, delta scope cleanup, and shaped text passthrough" {
  let rt = @delta.Runtime::new()
  let tree = @layout.new_tree(rt)
  let scope = rt.create_scope()
  let measurer = @layout.MonospaceTestMeasurer::new(
    glyph_width=8.0,
    line_height=20.0,
  )
  let measured = tree.measure_intrinsic(measurer, 42, 10, Definite(50.0))
  assert_eq(measured.width, 48.0)
  assert_eq(measured.height, 40.0)
  assert_eq(measured.shaped_text.raw, 42)
  let mut stale_id = @geom.LayoutNodeId::new(0, 0)
  scope.with_scope(() => {
    let style_atom = @delta.atom(rt, @style.BoxStyle::default())
    let node = tree.create_node(user_tag=101, scope~)
    stale_id = node
    tree.bind_style_atom(scope, node, style_atom)
    assert_true(tree.is_alive(node))
    assert_eq(tree.user_tag(node), Some(101))
  })
  scope.dispose()
  assert_false(tree.is_alive(stale_id))
  assert_true(tree.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
}
