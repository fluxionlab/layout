///|
/// Generational value-type handle identifying a layout node slot.
///
/// Fields are private so callers cannot forge arbitrary raw `(index, generation)`
/// handles; valid handles are issued by `NodeIdAllocator` or round-tripped via
/// `from_u64`/`to_u64` across wire boundaries.
#valtype
#derive(Eq, Hash, Debug)
pub struct LayoutNodeId {
  priv index : Int32
  priv generation : Int32
}

///|
/// Sentinel invalid node handle (`index = -1`, `generation = 0`).
pub fn LayoutNodeId::invalid() -> LayoutNodeId {
  { index: -1, generation: 0 }
}

///|
/// Returns `true` iff this handle has a non-negative slot index and a positive
/// generation counter.
pub fn LayoutNodeId::is_valid(self : LayoutNodeId) -> Bool {
  self.index >= 0 && self.generation > 0
}

///|
/// Slot index (`Int32`) stored in this handle.
pub fn LayoutNodeId::index(self : LayoutNodeId) -> Int32 {
  self.index
}

///|
/// Generation counter (`Int32`) stored in this handle.
pub fn LayoutNodeId::generation(self : LayoutNodeId) -> Int32 {
  self.generation
}

///|
/// Losslessly packs `(generation, index)` into a 64-bit unsigned integer:
/// high 32 bits hold `generation`, low 32 bits hold `index`.
pub fn LayoutNodeId::to_u64(self : LayoutNodeId) -> UInt64 {
  let gen_bits = self.generation.reinterpret_as_uint().to_uint64()
  let idx_bits = self.index.reinterpret_as_uint().to_uint64()
  (gen_bits << 32) | idx_bits
}

///|
/// Losslessly unpacks a 64-bit unsigned integer produced by `to_u64`.
/// Any pattern with `index < 0` or `generation <= 0` (including `0UL`) produces
/// a handle for which `is_valid()` is `false`.
pub fn LayoutNodeId::from_u64(raw : UInt64) -> LayoutNodeId {
  let index = raw.to_uint().reinterpret_as_int()
  let generation = (raw >> 32).to_uint().reinterpret_as_int()
  { index, generation }
}

///|
/// Controlled generational slot allocator for `LayoutNodeId`.
///
/// Generations start at `1`, advance monotonically on every slot release, and
/// wrap over `<= 0` back to `1` so released slots never collide with `invalid()`
/// or live handles.
pub struct NodeIdAllocator {
  priv generations : Array[Int32]
  priv alive : Array[Bool]
  priv free_list : Array[Int32]
  priv mut live_count : Int32
}

///|
/// Creates an empty `NodeIdAllocator`.
pub fn NodeIdAllocator::new() -> NodeIdAllocator {
  { generations: [], alive: [], free_list: [], live_count: 0 }
}

///|
/// Allocates a fresh live `LayoutNodeId`, reusing a freed slot with an
/// incremented generation when available.
pub fn NodeIdAllocator::allocate(self : NodeIdAllocator) -> LayoutNodeId {
  match self.free_list.pop() {
    Some(idx) => {
      let gen = self.generations[idx]
      self.alive[idx] = true
      self.live_count = self.live_count + 1
      { index: idx, generation: gen }
    }
    None => {
      let idx = self.generations.length()
      self.generations.push(1)
      self.alive.push(true)
      self.live_count = self.live_count + 1
      { index: idx, generation: 1 }
    }
  }
}

///|
/// Returns `true` iff `id` currently refers to a live slot in this allocator.
pub fn NodeIdAllocator::is_alive(
  self : NodeIdAllocator,
  id : LayoutNodeId,
) -> Bool {
  if !id.is_valid() {
    return false
  }
  let idx = id.index
  if idx < 0 || idx >= self.generations.length() {
    return false
  }
  self.alive[idx] && self.generations[idx] == id.generation
}

///|
fn next_generation(gen : Int32) -> Int32 {
  let next = gen + 1
  if next <= 0 {
    1
  } else {
    next
  }
}

///|
/// Releases `id` if it is currently live, incrementing its slot generation to
/// invalidate stale copies and returning `true`. Returns `false` if `id` is
/// invalid, out of bounds, or already freed.
pub fn NodeIdAllocator::free(
  self : NodeIdAllocator,
  id : LayoutNodeId,
) -> Bool {
  if !self.is_alive(id) {
    return false
  }
  let idx = id.index
  self.alive[idx] = false
  self.generations[idx] = next_generation(self.generations[idx])
  self.free_list.push(idx)
  self.live_count = self.live_count - 1
  true
}

///|
/// Number of currently live handles.
pub fn NodeIdAllocator::live_count(self : NodeIdAllocator) -> Int32 {
  self.live_count
}

///|
/// Total number of slots allocated so far (live + freed).
pub fn NodeIdAllocator::slot_count(self : NodeIdAllocator) -> Int32 {
  self.generations.length()
}

///|
/// Opaque 64-bit host-issued identifier for a shaped text paragraph.
/// `0UL` is reserved as the sentinel `none()` value.
///
/// Cross-layer `@layout -> @locus` seam contract: host text pools shared across
/// `fluxionlab/layout` and `fluxionlab/locus` MUST allocate positive 31-bit
/// pool indices in `1..=2147483647` so handles convert losslessly via
/// `from_pool_index` / `to_pool_index` and satisfy `is_locus_compatible()`.
#valtype
#derive(Eq, Hash, Debug)
pub struct ShapedTextId {
  priv raw : UInt64
}

///|
/// Sentinel value representing the absence of a shaped text paragraph (`0UL`).
pub fn ShapedTextId::none() -> ShapedTextId {
  { raw: 0UL }
}

///|
/// Returns `true` iff this identifier is the `none()` sentinel (`0UL`).
pub fn ShapedTextId::is_none(self : ShapedTextId) -> Bool {
  self.raw == 0UL
}

///|
/// Constructs a `ShapedTextId` from its raw 64-bit representation.
pub fn ShapedTextId::from_u64(raw : UInt64) -> ShapedTextId {
  { raw, }
}

///|
/// Returns the raw 64-bit representation of this `ShapedTextId`.
pub fn ShapedTextId::to_u64(self : ShapedTextId) -> UInt64 {
  self.raw
}

///|
/// Constructs a `ShapedTextId` from a positive 31-bit host text pool index
/// (`1..=2147483647`) for the `@layout -> @locus` shared pool contract.
/// Non-positive inputs (`<= 0`) return `ShapedTextId::none()`.
pub fn ShapedTextId::from_pool_index(index : Int) -> ShapedTextId {
  if index <= 0 {
    ShapedTextId::none()
  } else {
    { raw: index.to_uint64() }
  }
}

///|
/// Losslessly extracts the positive 31-bit host pool index (`1..=2147483647`).
/// Returns `None` for `none()` (`0UL`) or any raw 64-bit value exceeding
/// `2147483647UL`.
pub fn ShapedTextId::to_pool_index(self : ShapedTextId) -> Int? {
  if self.raw >= 1UL && self.raw <= 2147483647UL {
    Some(self.raw.to_int())
  } else {
    None
  }
}

///|
/// Returns `true` iff this identifier complies with the `@layout -> @locus`
/// 31-bit host text pool domain (`0UL` sentinel or `1..=2147483647UL`).
pub fn ShapedTextId::is_locus_compatible(self : ShapedTextId) -> Bool {
  self.raw == 0UL || self.raw <= 2147483647UL
}
