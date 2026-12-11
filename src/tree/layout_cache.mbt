///|
/// Execution mode for a layout pass on a node.
///
/// - `ComputeSize`: probe pass computing outer dimensions without mutating
///   committed frame state or adopting `ShapedTextId` handles.
/// - `PerformLayout`: final layout pass computing dimensions, positioning
///   children, adopting `ShapedTextId` handles, and recording committed inputs.
#derive(Eq, Hash, Debug)
pub(all) enum RunMode {
  ComputeSize
  PerformLayout
}

///|
/// Controls whether a node's own `BoxStyle` dimensions are applied (`InherentSize`)
/// or ignored to measure intrinsic content (`ContentSize`).
#derive(Eq, Hash, Debug)
pub(all) enum SizingMode {
  ContentSize
  InherentSize
}

///|
fn sanitize_opt_non_negative(v : Double?) -> Double? {
  match v {
    Some(x) =>
      match @geom.try_finite(x) {
        Some(f) => Some(if f <= 0.0 { 0.0 } else { f })
        None => None
      }
    None => None
  }
}

///|
fn sanitize_opt_finite(v : Double?) -> Double? {
  match v {
    Some(x) => @geom.try_finite(x)
    None => None
  }
}

///|
/// Immutable, NaN-free constraint input passed to a node during layout
/// negotiation and used as the key for node-level `LayoutCache` lookups.
#derive(Eq, Hash, Debug)
pub struct LayoutInput {
  priv run_mode : RunMode
  priv sizing_mode : SizingMode
  priv known_width : Double?
  priv known_height : Double?
  priv parent_width : Double?
  priv parent_height : Double?
  priv available_width : @style.AvailableSpace
  priv available_height : @style.AvailableSpace
}

///|
/// Constructs a sanitized `LayoutInput`. Any `NaN` or `±Inf` optional dimension
/// is normalized to `None`; negative finite values are clamped to `0.0` with
/// `-0.0` normalized to `+0.0`.
pub fn LayoutInput::new(
  run_mode~ : RunMode = PerformLayout,
  sizing_mode~ : SizingMode = InherentSize,
  known_width~ : Double? = None,
  known_height~ : Double? = None,
  parent_width~ : Double? = None,
  parent_height~ : Double? = None,
  available_width~ : @style.AvailableSpace = @style.AvailableSpace::max_content(),
  available_height~ : @style.AvailableSpace = @style.AvailableSpace::max_content(),
) -> LayoutInput {
  {
    run_mode,
    sizing_mode,
    known_width: sanitize_opt_non_negative(known_width),
    known_height: sanitize_opt_non_negative(known_height),
    parent_width: sanitize_opt_non_negative(parent_width),
    parent_height: sanitize_opt_non_negative(parent_height),
    available_width,
    available_height,
  }
}

///|
pub fn LayoutInput::run_mode(self : LayoutInput) -> RunMode {
  self.run_mode
}

///|
pub fn LayoutInput::sizing_mode(self : LayoutInput) -> SizingMode {
  self.sizing_mode
}

///|
pub fn LayoutInput::known_width(self : LayoutInput) -> Double? {
  self.known_width
}

///|
pub fn LayoutInput::known_height(self : LayoutInput) -> Double? {
  self.known_height
}

///|
pub fn LayoutInput::parent_width(self : LayoutInput) -> Double? {
  self.parent_width
}

///|
pub fn LayoutInput::parent_height(self : LayoutInput) -> Double? {
  self.parent_height
}

///|
pub fn LayoutInput::available_width(
  self : LayoutInput,
) -> @style.AvailableSpace {
  self.available_width
}

///|
pub fn LayoutInput::available_height(
  self : LayoutInput,
) -> @style.AvailableSpace {
  self.available_height
}

///|
pub fn LayoutInput::with_run_mode(
  self : LayoutInput,
  run_mode : RunMode,
) -> LayoutInput {
  { ..self, run_mode, }
}

///|
/// Immutable, NaN-free layout result returned by `LayoutContext::compute_child`
/// and `ChildSolver::compute_container`.
#derive(Eq, Hash, Debug)
pub struct LayoutOutput {
  priv size : @geom.Size
  priv content_size : @geom.Size
  priv first_baseline : Double?
}

///|
/// Zero-sized `LayoutOutput` (used for `Display::None` short-circuit).
pub fn LayoutOutput::zero() -> LayoutOutput {
  {
    size: @geom.Size::zero(),
    content_size: @geom.Size::zero(),
    first_baseline: None,
  }
}

///|
/// Constructs a `LayoutOutput` whose `content_size` equals `size` and with no
/// baseline.
pub fn LayoutOutput::from_size(size : @geom.Size) -> LayoutOutput {
  { size, content_size: size, first_baseline: None, }
}

///|
/// Constructs a `LayoutOutput`, defaulting `content_size` to `size` when
/// omitted and sanitizing `first_baseline` so non-finite values become `None`.
pub fn LayoutOutput::new(
  size~ : @geom.Size,
  content_size? : @geom.Size,
  first_baseline~ : Double? = None,
) -> LayoutOutput {
  let cs = match content_size {
    Some(c) => c
    None => size
  }
  {
    size,
    content_size: cs,
    first_baseline: sanitize_opt_finite(first_baseline),
  }
}

///|
pub fn LayoutOutput::size(self : LayoutOutput) -> @geom.Size {
  self.size
}

///|
pub fn LayoutOutput::content_size(self : LayoutOutput) -> @geom.Size {
  self.content_size
}

///|
pub fn LayoutOutput::first_baseline(self : LayoutOutput) -> Double? {
  self.first_baseline
}

///|
const MAX_MEASURE_CACHE_SLOTS : Int32 = 9

///|
#derive(Eq)
priv struct LayoutCacheKey {
  sizing_mode : SizingMode
  known_width : Double?
  known_height : Double?
  parent_width : Double?
  parent_height : Double?
  available_width : @style.AvailableSpace
  available_height : @style.AvailableSpace
}

///|
fn LayoutCacheKey::from_input(input : LayoutInput) -> LayoutCacheKey {
  {
    sizing_mode: input.sizing_mode,
    known_width: input.known_width,
    known_height: input.known_height,
    parent_width: input.parent_width,
    parent_height: input.parent_height,
    available_width: input.available_width,
    available_height: input.available_height,
  }
}

///|
/// Per-node multi-slot layout cache: 1 final `PerformLayout` slot plus up to 9
/// LRU `ComputeSize` probe slots.
priv struct LayoutCache {
  mut final_entry : (LayoutCacheKey, LayoutOutput)?
  measure_entries : Array[(LayoutCacheKey, LayoutOutput)]
}

///|
fn LayoutCache::new() -> LayoutCache {
  { final_entry: None, measure_entries: [], }
}

///|
fn LayoutCache::is_empty(self : LayoutCache) -> Bool {
  self.final_entry is None && self.measure_entries.is_empty()
}

///|
fn LayoutCache::clear(self : LayoutCache) -> Unit {
  self.final_entry = None
  self.measure_entries.clear()
}

///|
fn LayoutCache::get(self : LayoutCache, input : LayoutInput) -> LayoutOutput? {
  let key = LayoutCacheKey::from_input(input)
  match input.run_mode {
    PerformLayout =>
      match self.final_entry {
        Some((k, out)) => if k == key { Some(out) } else { None }
        None => None
      }
    ComputeSize => {
      if self.final_entry is Some((k, out)) && k == key {
        return Some(out)
      }
      let len = self.measure_entries.length()
      let mut i = len - 1
      while i >= 0 {
        let (k, out) = self.measure_entries[i]
        if k == key {
          if i < len - 1 {
            let promoted = self.measure_entries.remove(i)
            self.measure_entries.push(promoted)
          }
          return Some(out)
        }
        i = i - 1
      }
      None
    }
  }
}

///|
fn LayoutCache::store(
  self : LayoutCache,
  input : LayoutInput,
  output : LayoutOutput,
) -> Unit {
  let key = LayoutCacheKey::from_input(input)
  match input.run_mode {
    PerformLayout => self.final_entry = Some((key, output))
    ComputeSize => {
      let len = self.measure_entries.length()
      for i = 0; i < len; i = i + 1 {
        let (k, _) = self.measure_entries[i]
        if k == key {
          ignore(self.measure_entries.remove(i))
          self.measure_entries.push((key, output))
          return
        }
      }
      if self.measure_entries.length() >= MAX_MEASURE_CACHE_SLOTS {
        ignore(self.measure_entries.remove(0))
      }
      self.measure_entries.push((key, output))
    }
  }
}
