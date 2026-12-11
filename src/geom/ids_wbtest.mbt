///|
test "whitebox: next_generation wraps Int32 max back to 1 across all targets" {
  assert_eq(next_generation(1), 2)
  assert_eq(next_generation(2147483646), 2147483647)
  assert_eq(next_generation(2147483647), 1)
  assert_eq(next_generation(0), 1)
  assert_eq(next_generation(-1), 1)
  assert_eq(next_generation(-2147483648), 1)
}
