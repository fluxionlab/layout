///|
test "wb: wrap_tol scales cleanly and remains >= 1e-6 across 0..1e8" {
  assert_eq(wrap_tol(0.0), 1.0e-6)
  assert_eq(wrap_tol(100.0), 1.0e-6)
  assert_eq(wrap_tol(1.0e7), 1.0e-6)
  let t_huge = wrap_tol(1.0e8)
  assert_true(t_huge > 1.0e-6 && t_huge < 1.0e-5)
}

///|
test "wb: lone UTF-16 surrogates are scanned safely as single units without panic" {
  // Construct UTF-16LE bytes for: 'A' (0x0041), lone high surrogate (0xD83D),
  // 'B' (0x0042), lone low surrogate (0xDE00), valid pair 😀 (0xD83D, 0xDE00)
  let raw_bytes = Bytes::from_array([
    b'\x41', b'\x00', // 'A'
     b'\x3D', b'\xD8', // lone high surrogate
     b'\x42', b'\x00', // 'B'
     b'\x00', b'\xDE', // lone low surrogate
     b'\x3D', b'\xD8', // 😀 high
     b'\x00', b'\xDE', // 😀 low
  ])
  let s = raw_bytes.to_unchecked_string()
  assert_eq(s.length(), 6)
  let clusters = scan_utf16_clusters(s, 16.0)
  // Expect 5 clusters: [0..1], [1..2], [2..3], [3..4], [4..6]
  assert_eq(clusters.length(), 5)
  assert_eq(clusters[0].utf16_start, 0)
  assert_eq(clusters[0].utf16_end, 1)
  assert_eq(clusters[1].utf16_start, 1)
  assert_eq(clusters[1].utf16_end, 2)
  assert_eq(clusters[2].utf16_start, 2)
  assert_eq(clusters[2].utf16_end, 3)
  assert_eq(clusters[3].utf16_start, 3)
  assert_eq(clusters[3].utf16_end, 4)
  assert_eq(clusters[4].utf16_start, 4)
  assert_eq(clusters[4].utf16_end, 6)
  assert_eq(clusters[4].width, 16.0)

  // Measure and query the lone-surrogate string end-to-end via VirtualTextMeasurer
  let vm = VirtualTextMeasurer::new()
  let max_c = @style.AvailableSpace::max_content()
  let res = vm.measure(s, TextStyle::default(), max_c, max_c)
  // 4 narrow (32) + 1 Emoji (16) = 48
  assert_eq(res.size(), @geom.Size::new(48.0, 20.0))
  // Offset 5 is inside the valid trailing Emoji [4..6] -> snaps to 4 (x=32.0)
  assert_eq(
    vm.caret_rect(res.shaped_text_id(), 5),
    Some(@geom.Rect::new(32.0, 0.0, 1.0, 20.0)),
  )
  // Selection [4, 5) expands to full Emoji [4, 6) (x=32, w=16)
  assert_eq(vm.selection_rects(res.shaped_text_id(), 4, 5), [
    @geom.Rect::new(32.0, 0.0, 16.0, 20.0),
  ])
  vm.release(res.shaped_text_id())
  vm.assert_clean()
}
