///|
test "whitebox: expand_tracks recursion depth guard handles raw deep Repeat" {
  // Construct a raw Repeat chain exceeding MAX_REPEAT_EXPAND_DEPTH directly
  // (bypassing GridTrackSize::repeat's defensive clone depth cap) to verify
  // expand_tracks_into's own depth guard prevents unbounded recursion and
  // yields a strictly flat array with no Repeat elements.
  let mut chain : GridTrackSize = GridTrackSize::Px(4.0)
  for _i = 0; _i < MAX_REPEAT_EXPAND_DEPTH + 4; _i = _i + 1 {
    chain = GridTrackSize::Repeat(1, [chain])
  }
  let expanded = GridTrackSize::expand_tracks([chain])
  assert_eq(expanded, [])

  // Exact boundary: depth MAX_REPEAT_EXPAND_DEPTH (16 nested Repeats) still expands.
  let mut boundary : GridTrackSize = GridTrackSize::Px(8.0)
  for _i = 0; _i < MAX_REPEAT_EXPAND_DEPTH; _i = _i + 1 {
    boundary = GridTrackSize::Repeat(1, [boundary])
  }
  assert_eq(GridTrackSize::expand_tracks([boundary]), [GridTrackSize::Px(8.0)])
}
