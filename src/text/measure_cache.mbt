///|
/// Non-symmetric containment tolerance coupled with `wrap_tol`:
/// `cache_tol(a, b) <= wrap_tol(b)` holds across all coordinate scales so any
/// cached hit matches cold greedy wrapping without height divergence, while
/// rejecting any real narrowing `>= 0.001 px` up through `1.0e8`.
fn cache_tol(a : Double, b : Double) -> Double {
  let abs_a = abs_double(a)
  let abs_b = abs_double(b)
  let max_ab = if abs_a > abs_b { abs_a } else { abs_b }
  let scale = if max_ab > 1.0 { max_ab } else { 1.0 }
  let scaled = 16.0 * DBL_EPSILON * scale
  if scaled > 1.0e-7 {
    scaled
  } else {
    1.0e-7
  }
}

///|
/// Checks whether a cached measurement on one axis (`entry_req`, producing
/// `entry_actual`) can be reused for a new request `req` on the same axis:
/// - `MaxContent` reuses for `MaxContent` and any `Definite(v)` with
///   `entry_actual <= v + cache_tol(entry_actual, v)` (never `MinContent`).
/// - `MinContent` reuses ONLY for `MinContent`.
/// - `Definite(prev)` reuses for `Definite(v)` iff `v == prev` (strict
///   equality, preventing redundant re-measures on overflow / critical bands)
///   or (`v <= prev && entry_actual <= v + cache_tol(entry_actual, v)`) with
///   strictly zero upward slack above `prev`.
fn axis_compatible(
  entry_req : @style.AvailableSpace,
  entry_actual : Double,
  req : @style.AvailableSpace,
) -> Bool {
  match entry_req {
    MaxContent =>
      match req {
        MaxContent => true
        Definite(v_req) =>
          entry_actual <= v_req + cache_tol(entry_actual, v_req)
        MinContent => false
      }
    MinContent =>
      match req {
        MinContent => true
        _ => false
      }
    Definite(v_prev) =>
      match req {
        Definite(v_req) =>
          v_req == v_prev ||
          (
            v_req <= v_prev &&
            entry_actual <= v_req + cache_tol(entry_actual, v_req)
          )
        _ => false
      }
  }
}

///|
priv struct CachedMeasure {
  req_w : @style.AvailableSpace
  req_h : @style.AvailableSpace
  result : TextMeasureResult
}

///|
/// Single-node multi-slot text measurement cache with W3C/Yoga containment
/// reuse and deterministic reference-counted `ShapedTextId` retirement ledger.
///
/// `MeasureCache` never retains a reference to `&TextMeasurer`, guaranteeing
/// zero Perceus reference cycles.
pub struct MeasureCache {
  priv max_definite_slots : Int32
  priv mut last_text : String?
  priv mut last_style : TextStyle?
  priv mut min_content : CachedMeasure?
  priv mut max_content : CachedMeasure?
  priv definite_slots : Array[CachedMeasure]
  priv ledger : ShapedTextLedger
  priv mut adopted : @geom.ShapedTextId
  priv mut hit_count : Int32
  priv mut miss_count : Int32
}

///|
/// Creates a new `MeasureCache` with bounded LRU capacity for `Definite` width
/// slots (default `8`; values `<= 0` are clamped to `1`).
pub fn MeasureCache::new(max_definite_slots~ : Int32 = 8) -> MeasureCache {
  ShapedTextLedger::new().new_cache(max_definite_slots~)
}

///|
/// Creates a cache sharing this ledger. Its shaped ID counts and drain methods
/// cover the whole group. Call `clear_all` before discarding any member cache.
pub fn ShapedTextLedger::new_cache(
  self : ShapedTextLedger,
  max_definite_slots~ : Int32 = 8,
) -> MeasureCache {
  let cap = if max_definite_slots <= 0 { 1 } else { max_definite_slots }
  {
    max_definite_slots: cap,
    last_text: None,
    last_style: None,
    min_content: None,
    max_content: None,
    definite_slots: [],
    ledger: self,
    adopted: @geom.ShapedTextId::none(),
    hit_count: 0,
    miss_count: 0,
  }
}

///|
/// Returns the configured maximum number of LRU `Definite` cache slots.
pub fn MeasureCache::max_definite_slots(self : MeasureCache) -> Int32 {
  self.max_definite_slots
}

///|
fn MeasureCache::replace_min_content(
  self : MeasureCache,
  entry : CachedMeasure,
) -> Unit {
  let new_id = entry.result.shaped_text_id()
  let old_id = match self.min_content {
    Some(prev) => prev.result.shaped_text_id()
    None => @geom.ShapedTextId::none()
  }
  self.ledger.retain(new_id)
  self.min_content = Some(entry)
  self.ledger.dec_ref(old_id)
}

///|
fn MeasureCache::replace_max_content(
  self : MeasureCache,
  entry : CachedMeasure,
) -> Unit {
  let new_id = entry.result.shaped_text_id()
  let old_id = match self.max_content {
    Some(prev) => prev.result.shaped_text_id()
    None => @geom.ShapedTextId::none()
  }
  self.ledger.retain(new_id)
  self.max_content = Some(entry)
  self.ledger.dec_ref(old_id)
}

///|
fn MeasureCache::insert_definite(
  self : MeasureCache,
  entry : CachedMeasure,
) -> Unit {
  let new_id = entry.result.shaped_text_id()
  self.ledger.retain(new_id)
  let evicted_id = if self.definite_slots.length() >= self.max_definite_slots {
    let evicted = self.definite_slots.remove(0)
    evicted.result.shaped_text_id()
  } else {
    @geom.ShapedTextId::none()
  }
  self.definite_slots.push(entry)
  self.ledger.dec_ref(evicted_id)
}

///|
fn MeasureCache::invalidate_slots(self : MeasureCache) -> Unit {
  match self.min_content {
    Some(entry) => {
      self.min_content = None
      self.ledger.dec_ref(entry.result.shaped_text_id())
    }
    None => ()
  }
  match self.max_content {
    Some(entry) => {
      self.max_content = None
      self.ledger.dec_ref(entry.result.shaped_text_id())
    }
    None => ()
  }
  for entry in self.definite_slots {
    self.ledger.dec_ref(entry.result.shaped_text_id())
  }
  self.definite_slots.clear()
}

///|
/// Measures `(text, style)` under `(available_width, available_height)` using
/// cached containment reuse whenever valid, delegating to `measurer` on miss.
///
/// If `(text, style)` differs from the currently cached key, all cached slots
/// are invalidated (decrementing their reference counts) while preserving the
/// currently adopted frame handle.
pub fn MeasureCache::measure(
  self : MeasureCache,
  measurer : &TextMeasurer,
  text : String,
  style : TextStyle,
  available_width : @style.AvailableSpace,
  available_height : @style.AvailableSpace,
) -> TextMeasureResult {
  let key_matches = match (self.last_text, self.last_style) {
    (Some(prev_text), Some(prev_style)) =>
      prev_text == text && prev_style == style
    _ => false
  }
  if !key_matches {
    self.invalidate_slots()
    self.last_text = Some(text)
    self.last_style = Some(style)
  }
  match available_width {
    MinContent => {
      match self.min_content {
        Some(entry) =>
          if axis_compatible(
              entry.req_h,
              entry.result.size().height(),
              available_height,
            ) {
            self.hit_count = self.hit_count + 1
            return entry.result
          }
        None => ()
      }
      self.miss_count = self.miss_count + 1
      let res = measurer.measure(text, style, available_width, available_height)
      self.replace_min_content({
        req_w: available_width,
        req_h: available_height,
        result: res,
      })
      res
    }
    MaxContent => {
      match self.max_content {
        Some(entry) =>
          if axis_compatible(
              entry.req_h,
              entry.result.size().height(),
              available_height,
            ) {
            self.hit_count = self.hit_count + 1
            return entry.result
          }
        None => ()
      }
      self.miss_count = self.miss_count + 1
      let res = measurer.measure(text, style, available_width, available_height)
      self.replace_max_content({
        req_w: available_width,
        req_h: available_height,
        result: res,
      })
      res
    }
    Definite(_) => {
      match self.max_content {
        Some(entry) =>
          if axis_compatible(
              entry.req_w,
              entry.result.size().width(),
              available_width,
            ) &&
            axis_compatible(
              entry.req_h,
              entry.result.size().height(),
              available_height,
            ) {
            self.hit_count = self.hit_count + 1
            return entry.result
          }
        None => ()
      }
      let len = self.definite_slots.length()
      let mut i = len - 1
      while i >= 0 {
        let entry = self.definite_slots[i]
        if axis_compatible(
            entry.req_w,
            entry.result.size().width(),
            available_width,
          ) &&
          axis_compatible(
            entry.req_h,
            entry.result.size().height(),
            available_height,
          ) {
          if i < len - 1 {
            let promoted = self.definite_slots.remove(i)
            self.definite_slots.push(promoted)
          }
          self.hit_count = self.hit_count + 1
          return entry.result
        }
        i = i - 1
      }
      self.miss_count = self.miss_count + 1
      let res = measurer.measure(text, style, available_width, available_height)
      self.insert_definite({
        req_w: available_width,
        req_h: available_height,
        result: res,
      })
      res
    }
  }
}

///|
/// Adopts `id` as the active rendered frame's `ShapedTextId`.
/// Retains `id` (revoking any pending retirement) before decrementing the
/// previously adopted handle so switching or re-adopting never causes an early
/// release.
pub fn MeasureCache::adopt(
  self : MeasureCache,
  id : @geom.ShapedTextId,
) -> Unit {
  if id == self.adopted {
    return
  }
  let old_id = self.adopted
  self.ledger.retain(id)
  self.adopted = id
  self.ledger.dec_ref(old_id)
}

///|
/// Invalidates all cached measurement slots and the cached `(text, style)` key
/// while keeping the currently adopted `ShapedTextId` alive.
pub fn MeasureCache::invalidate(self : MeasureCache) -> Unit {
  self.invalidate_slots()
  self.last_text = None
  self.last_style = None
}

///|
/// Drops this cache's slots and adopted handle. Only IDs with no remaining
/// reference in the ledger enter the retirement queue.
pub fn MeasureCache::clear_all(self : MeasureCache) -> Unit {
  self.invalidate()
  self.adopt(@geom.ShapedTextId::none())
}

///|
/// Drains all deduplicated pending retired `ShapedTextId`s into `out` in
/// final retirement order for this ledger.
pub fn MeasureCache::drain_retired_into(
  self : MeasureCache,
  out : Array[@geom.ShapedTextId],
) -> Unit {
  self.ledger.drain_retired_into(out)
}

///|
/// Drains and returns all deduplicated pending retired `ShapedTextId`s.
pub fn MeasureCache::drain_retired(
  self : MeasureCache,
) -> Array[@geom.ShapedTextId] {
  self.ledger.drain_retired()
}

///|
/// Drains all pending retired `ShapedTextId`s and invokes `measurer.release`
/// once for each, returning the number of handles released.
pub fn MeasureCache::release_retired(
  self : MeasureCache,
  measurer : &TextMeasurer,
) -> Int32 {
  let retired = self.drain_retired()
  for id in retired {
    measurer.release(id)
  }
  retired.length()
}

///|
/// Returns the total number of currently populated cache slots
/// (`min_content` + `max_content` + `definite_slots`).
pub fn MeasureCache::cached_entry_count(self : MeasureCache) -> Int32 {
  let min_c : Int32 = if self.min_content is Some(_) { 1 } else { 0 }
  let max_c : Int32 = if self.max_content is Some(_) { 1 } else { 0 }
  min_c + max_c + self.definite_slots.length()
}

///|
/// Returns the number of distinct non-none `ShapedTextId`s currently kept
/// alive by cache slots and adopted frames in this ledger.
pub fn MeasureCache::live_shaped_count(self : MeasureCache) -> Int32 {
  self.ledger.ref_counts.length()
}

///|
/// Returns the number of distinct retired `ShapedTextId`s awaiting drain or
/// release.
pub fn MeasureCache::pending_retirement_count(self : MeasureCache) -> Int32 {
  self.ledger.pending.length()
}

///|
/// Returns the currently adopted frame's `ShapedTextId` (or `none()`).
pub fn MeasureCache::adopted_shaped_text_id(
  self : MeasureCache,
) -> @geom.ShapedTextId {
  self.adopted
}

///|
/// Returns total cache hits recorded since creation.
pub fn MeasureCache::cache_hits(self : MeasureCache) -> Int32 {
  self.hit_count
}

///|
/// Returns total cache misses recorded since creation.
pub fn MeasureCache::cache_misses(self : MeasureCache) -> Int32 {
  self.miss_count
}
