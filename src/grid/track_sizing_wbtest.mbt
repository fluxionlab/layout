///|
fn wb_assert_near(
  actual : Double,
  expected : Double,
  eps~ : Double = 1.0e-6,
) -> Unit raise {
  let diff = if actual > expected {
    actual - expected
  } else {
    expected - actual
  }
  if diff > eps {
    fail("expected \{expected}, got \{actual} (diff=\{diff})")
  }
}

///|
fn wb_dummy_item(
  col_start : Int32,
  col_end : Int32,
  row_start~ : Int32 = 0,
  row_end~ : Int32 = 1,
) -> GridItem {
  {
    node_id: @geom.LayoutNodeId::invalid(),
    style: @style.BoxStyle::default(),
    dom_index: 0,
    order: 0,
    col_start,
    col_end,
    row_start,
    row_end,
    col_target_w: None,
    col_area_w: 0.0,
  }
}

///|
fn wb_contrib(
  min_c : Double,
  min_content : Double,
  max_content : Double,
) -> ItemContributions {
  {
    min_contrib: min_c,
    min_content_contrib: min_content,
    max_content_contrib: max_content,
    baseline_ascent: None,
  }
}

///|
test "M-02 WB: distribute_extra_space_to_tracks respects finite growth_limit and distributes overflow to beyond tracks" {
  // Case 1: [minmax(auto, 40px), auto] with extra=120 -> [40, 80] (col0 capped at finite limit 40)
  let t1 = [
    GridTrack::from_track_size(
      @style.GridTrackSize::minmax(
        @style.GridMinTrack::auto(),
        @style.GridMaxTrack::px(40.0),
      ),
    ),
    GridTrack::from_track_size(@style.GridTrackSize::auto()),
  ]
  initialize_tracks(t1, Some(200.0))
  distribute_extra_space_to_tracks(t1, [0, 1], 120.0, true, [1])
  apply_planned_to_base(t1)
  wb_assert_near(t1[0].base_size, 40.0)
  wb_assert_near(t1[1].base_size, 80.0)

  // Case 2: [auto(base=30, limit=30), auto(base=10, limit=80)] with extra=60 -> [30, 70]
  // Track 0 has 0 room below its existing finite growth_limit (30); all 60 goes to Track 1!
  let t2 = [
    GridTrack::from_track_size(@style.GridTrackSize::auto()),
    GridTrack::from_track_size(@style.GridTrackSize::auto()),
  ]
  t2[0].base_size = 30.0
  t2[0].growth_limit = Some(30.0)
  t2[1].base_size = 10.0
  t2[1].growth_limit = Some(80.0)
  distribute_extra_space_to_tracks(t2, [0, 1], 60.0, true, [0, 1])
  apply_planned_to_base(t2)
  wb_assert_near(t2[0].base_size, 30.0)
  wb_assert_near(t2[1].base_size, 70.0)

  // Case 3: Beyond-limit overflow when col0 has fixed max (Px 50) and col1 has intrinsic max (Auto):
  // col0 base=20 limit=50, col1 base=10 limit=10, extra=70 -> Phase 1: col0 +30 (hits 50), col1 +0;
  // Phase 2: remaining=40 goes ONLY to beyond=[1] -> col0=50, col1=50!
  let t3 = [
    GridTrack::from_track_size(
      @style.GridTrackSize::minmax(
        @style.GridMinTrack::auto(),
        @style.GridMaxTrack::px(50.0),
      ),
    ),
    GridTrack::from_track_size(@style.GridTrackSize::auto()),
  ]
  t3[0].base_size = 20.0
  t3[0].growth_limit = Some(50.0)
  t3[1].base_size = 10.0
  t3[1].growth_limit = Some(10.0)
  distribute_extra_space_to_tracks(t3, [0, 1], 70.0, true, [1])
  apply_planned_to_base(t3)
  wb_assert_near(t3[0].base_size, 50.0)
  wb_assert_near(t3[1].base_size, 50.0)
}

///|
test "M-02 WB: same-span planned_increase max aggregation is independent of item enumeration order" {
  let run_batch = fn(order : Array[(Array[Int32], Double)]) -> Array[Double] {
    let tracks = [
      GridTrack::from_track_size(@style.GridTrackSize::auto()),
      GridTrack::from_track_size(@style.GridTrackSize::auto()),
      GridTrack::from_track_size(@style.GridTrackSize::auto()),
    ]
    initialize_tracks(tracks, None)
    for pair in order {
      let (affected, extra) = pair
      distribute_extra_space_to_tracks(tracks, affected, extra, true, affected)
    }
    apply_planned_to_base(tracks)
    [tracks[0].base_size, tracks[1].base_size, tracks[2].base_size]
  }
  let fwd = run_batch([([0, 1], 100.0), ([1, 2], 140.0)])
  let rev = run_batch([([1, 2], 140.0), ([0, 1], 100.0)])
  for i = 0; i < 3; i = i + 1 {
    wb_assert_near(fwd[i], rev[i])
  }
  // [0,1] -> +50, +50; [1,2] -> +70, +70; max per track -> [50, 70, 70]
  wb_assert_near(fwd[0], 50.0)
  wb_assert_near(fwd[1], 70.0)
  wb_assert_near(fwd[2], 70.0)
}

///|
test "M-02 WB: distribute_extra_space_to_flex_tracks splits by fr ratio and handles 0fr fallback" {
  let t1 = [
    GridTrack::from_track_size(@style.GridTrackSize::px(100.0)),
    GridTrack::from_track_size(@style.GridTrackSize::fr(1.0)),
    GridTrack::from_track_size(@style.GridTrackSize::fr(3.0)),
  ]
  initialize_tracks(t1, None)
  distribute_extra_space_to_flex_tracks(t1, [1, 2], 200.0)
  apply_planned_to_base(t1)
  wb_assert_near(t1[0].base_size, 100.0)
  wb_assert_near(t1[1].base_size, 50.0)
  wb_assert_near(t1[2].base_size, 150.0)

  // All 0fr -> equal split with zero NaN
  let t2 = [
    GridTrack::from_track_size(@style.GridTrackSize::fr(0.0)),
    GridTrack::from_track_size(@style.GridTrackSize::fr(0.0)),
  ]
  initialize_tracks(t2, None)
  distribute_extra_space_to_flex_tracks(t2, [0, 1], 90.0)
  apply_planned_to_base(t2)
  wb_assert_near(t2[0].base_size, 45.0)
  wb_assert_near(t2[1].base_size, 45.0)
}

///|
test "M-02 WB: W3C §11.7 Fr cascading freeze, sum(fr)<1, 0fr safety, and micro-fr MaxContent back-derivation" {
  // 1. Cascading freeze: [1fr(base=120), 1fr(base=80), 2fr(base=0)] in avail=260, gap=0
  // Round 1: 260/4 = 65 -> freezes track 0 (120) AND track 1 (80) -> leftover = 60
  // Round 2: 60/2 = 30 -> track 2 = 60 -> final [120, 80, 60]
  let t1 = [
    GridTrack::from_track_size(@style.GridTrackSize::fr(1.0)),
    GridTrack::from_track_size(@style.GridTrackSize::fr(1.0)),
    GridTrack::from_track_size(@style.GridTrackSize::fr(2.0)),
  ]
  t1[0].base_size = 120.0
  t1[1].base_size = 80.0
  t1[2].base_size = 0.0
  expand_flexible_tracks(
    t1,
    0.0,
    @style.AvailableSpace::definite(260.0),
    [],
    [],
    true,
  )
  wb_assert_near(t1[0].base_size, 120.0)
  wb_assert_near(t1[1].base_size, 80.0)
  wb_assert_near(t1[2].base_size, 60.0)

  // 2. sum(fr) < 1.0: [0.25fr, 0.25fr] in avail=400 -> denom=1.0 -> [100, 100]
  let t2 = [
    GridTrack::from_track_size(@style.GridTrackSize::fr(0.25)),
    GridTrack::from_track_size(@style.GridTrackSize::fr(0.25)),
  ]
  expand_flexible_tracks(
    t2,
    0.0,
    @style.AvailableSpace::definite(400.0),
    [],
    [],
    true,
  )
  wb_assert_near(t2[0].base_size, 100.0)
  wb_assert_near(t2[1].base_size, 100.0)

  // 3. Micro-fr [0.001fr, 1fr] under MaxContent with 50px item in col0:
  // No blowup to 50,000px! flex_fraction = 50 -> [50, 50]
  let t3 = [
    GridTrack::from_track_size(@style.GridTrackSize::fr(0.001)),
    GridTrack::from_track_size(@style.GridTrackSize::fr(1.0)),
  ]
  t3[0].base_size = 50.0
  expand_flexible_tracks(
    t3,
    0.0,
    @style.AvailableSpace::max_content(),
    [wb_dummy_item(0, 1)],
    [wb_contrib(50.0, 50.0, 50.0)],
    true,
  )
  wb_assert_near(t3[0].base_size, 50.0)
  wb_assert_near(t3[1].base_size, 50.0)

  // 4. 0fr alongside 1fr under MaxContent: 0fr base_size=60 must NOT push 1fr up to 60!
  let t4 = [
    GridTrack::from_track_size(@style.GridTrackSize::fr(0.0)),
    GridTrack::from_track_size(@style.GridTrackSize::fr(1.0)),
  ]
  t4[0].base_size = 60.0
  expand_flexible_tracks(
    t4,
    0.0,
    @style.AvailableSpace::max_content(),
    [wb_dummy_item(0, 2)],
    [wb_contrib(100.0, 100.0, 100.0)],
    true,
  )
  // Spanning item 100px minus 0fr base 60px -> 1fr needs 40px -> [60, 40]
  wb_assert_near(t4[0].base_size, 60.0)
  wb_assert_near(t4[1].base_size, 40.0)
}

///|
test "M-02 WB: W3C §11.6 maximize_tracks caps at finite growth_limit and freezes saturated tracks" {
  // Track 0: base=20, limit=50 (room 30)
  // Track 1: base=20, limit=200 (room 180)
  // avail = 160, gap = 10 -> free = 160 - 50 = 110
  // Round 1: share=55 -> Track 0 saturates at 50 (consumes 30, remaining 80)
  // Round 2: Track 1 gets +80 -> 100; total = 50 + 10 + 100 = 160
  let tracks = [
    GridTrack::from_track_size(
      @style.GridTrackSize::minmax(
        @style.GridMinTrack::px(20.0),
        @style.GridMaxTrack::px(50.0),
      ),
    ),
    GridTrack::from_track_size(
      @style.GridTrackSize::minmax(
        @style.GridMinTrack::px(20.0),
        @style.GridMaxTrack::px(200.0),
      ),
    ),
  ]
  initialize_tracks(tracks, Some(160.0))
  maximize_tracks(tracks, 10.0, @style.AvailableSpace::definite(160.0))
  wb_assert_near(tracks[0].base_size, 50.0)
  wb_assert_near(tracks[1].base_size, 100.0)
}
