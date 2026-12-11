///|
test "workspace smoke check with @delta runtime" {
  let rt = @delta.Runtime::new()
  let scope = rt.create_scope()
  scope.with_scope(() => {
    let width = @delta.atom(rt, 120.0)
    assert_eq(width.peek(), 120.0)
  })
  scope.dispose()
  assert_eq(@layout.version(), "0.1.0")
  assert_true(rt.diagnostics().is_clean())
}
