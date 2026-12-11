///|
/// Retained-memory diagnostics for verifying zero-leak Perceus slot disposal.
#derive(Eq, Debug)
pub struct RetainedDiagnostics {
  active_nodes : Int32
  active_bindings : Int32
  pending_retired_texts : Int32
  created_nodes : Int32
}

///|
pub fn RetainedDiagnostics::is_clean(self : RetainedDiagnostics) -> Bool {
  self.active_nodes == 0 &&
  self.active_bindings == 0 &&
  self.pending_retired_texts == 0
}

///|
/// Constraint input passed through `ChildSolver` during mutual `Flex <-> Grid`
/// recursive layout solving.
#derive(Eq, Debug)
pub struct LayoutInput {
  available_width : @style.AvailableSpace
  available_height : @style.AvailableSpace
  known_width : Double?
  known_height : Double?
}

///|
pub fn LayoutInput::new(
  available_width : @style.AvailableSpace,
  available_height : @style.AvailableSpace,
  known_width? : Double? = None,
  known_height? : Double? = None,
) -> LayoutInput {
  { available_width, available_height, known_width, known_height }
}

///|
/// Open recursive child-dispatch contract enabling `src/flex` and `src/grid`
/// to measure and lay out arbitrarily nested `Flex <-> Grid` children without
/// circular package imports.
pub(open) trait ChildSolver {
  compute_child_layout(
    Self,
    tree : LayoutTree,
    node : @geom.LayoutNodeId,
    input : LayoutInput,
    measurer : &@text.TextMeasurer,
  ) -> @geom.LayoutFrame
}

///|
priv struct NodeSlot {
  mut gen : Int32
  mut alive : Bool
  mut user_tag : UInt64
  mut text_id : Int32?
  mut style : @style.BoxStyle
  mut dirty : Bool
  mut in_dirty_roots : Bool
  mut has_emitted_frame : Bool
  mut frame : @geom.LayoutFrame
  mut style_effect : @core.EffectHandle?
}

///|
/// Arena-backed layout tree coupled with `@delta.Runtime` and `OwnerScope`
/// automatic lifecycle cleanup.
pub struct LayoutTree {
  priv rt : @core.Runtime
  priv slots : Array[NodeSlot]
  priv free_indices : Array[Int32]
  priv dirty_roots : Array[@geom.LayoutNodeId]
  priv pending_removes : Array[(@geom.LayoutNodeId, UInt64)]
  priv retired_shaped_texts : Array[@geom.ShapedTextId]
  priv mut active_nodes : Int32
  priv mut active_bindings : Int32
  priv mut created_nodes : Int32
}

///|
pub fn LayoutTree::new(rt : @core.Runtime) -> LayoutTree {
  {
    rt,
    slots: [],
    free_indices: [],
    dirty_roots: [],
    pending_removes: [],
    retired_shaped_texts: [],
    active_nodes: 0,
    active_bindings: 0,
    created_nodes: 0,
  }
}

///|
pub fn LayoutTree::runtime(self : LayoutTree) -> @core.Runtime {
  self.rt
}

///|
fn pack_node_id(index : Int32, gen : Int32) -> @geom.LayoutNodeId {
  let g = gen.reinterpret_as_uint().to_uint64()
  let idx = index.reinterpret_as_uint().to_uint64()
  @geom.LayoutNodeId::from_u64((g << 32) | idx)
}

///|
/// Allocates a layout node in the Arena.
/// - When `scope` is explicitly provided: returns `LayoutNodeId::invalid()` if
///   `!scope.is_alive()` (preventing dead-scope leaks); otherwise registers
///   cleanup on `scope`.
/// - When `scope` is omitted: automatically attaches cleanup to
///   `self.rt.current_scope()` when called inside an active `OwnerScope`.
pub fn LayoutTree::create_node(
  self : LayoutTree,
  style? : @style.BoxStyle = @style.BoxStyle::default(),
  user_tag? : UInt64 = 0UL,
  text_id? : Int32? = None,
  scope? : @core.OwnerScope,
) -> @geom.LayoutNodeId {
  match scope {
    Some(s) =>
      if !s.is_alive() {
        return @geom.LayoutNodeId::invalid()
      }
    None => ()
  }
  let id = match self.free_indices.pop() {
    Some(idx) => {
      let slot = self.slots[idx]
      slot.alive = true
      slot.user_tag = user_tag
      slot.text_id = text_id
      slot.style = style
      slot.dirty = true
      slot.in_dirty_roots = true
      slot.has_emitted_frame = false
      slot.frame = @geom.LayoutFrame::empty()
      slot.style_effect = None
      pack_node_id(idx, slot.gen)
    }
    None => {
      let idx = self.slots.length()
      self.slots.push({
        gen: 1,
        alive: true,
        user_tag,
        text_id,
        style,
        dirty: true,
        in_dirty_roots: true,
        has_emitted_frame: false,
        frame: @geom.LayoutFrame::empty(),
        style_effect: None,
      })
      pack_node_id(idx, 1)
    }
  }
  self.dirty_roots.push(id)
  self.active_nodes += 1
  self.created_nodes += 1
  match scope {
    Some(s) => s.on_cleanup(() => self.remove_node(id))
    None =>
      match self.rt.current_scope() {
        Some(sid) =>
          if self.rt.is_scope_alive(sid) {
            self.rt.on_cleanup(() => self.remove_node(id))
          }
        None => ()
      }
  }
  id
}

///|
pub fn LayoutTree::is_alive(
  self : LayoutTree,
  node : @geom.LayoutNodeId,
) -> Bool {
  if !node.is_valid() {
    return false
  }
  let idx = node.index()
  if idx < 0 || idx >= self.slots.length() {
    return false
  }
  let slot = self.slots[idx]
  slot.alive && slot.gen == node.gen()
}

///|
pub fn LayoutTree::user_tag(
  self : LayoutTree,
  node : @geom.LayoutNodeId,
) -> UInt64? {
  if !self.is_alive(node) {
    return None
  }
  Some(self.slots[node.index()].user_tag)
}

///|
pub fn LayoutTree::text_id(
  self : LayoutTree,
  node : @geom.LayoutNodeId,
) -> Int32? {
  if !self.is_alive(node) {
    return None
  }
  self.slots[node.index()].text_id
}

///|
pub fn LayoutTree::style(
  self : LayoutTree,
  node : @geom.LayoutNodeId,
) -> @style.BoxStyle? {
  if !self.is_alive(node) {
    return None
  }
  Some(self.slots[node.index()].style)
}

///|
pub fn LayoutTree::is_dirty(
  self : LayoutTree,
  node : @geom.LayoutNodeId,
) -> Bool {
  if !self.is_alive(node) {
    return false
  }
  self.slots[node.index()].dirty
}

///|
pub fn LayoutTree::frame(
  self : LayoutTree,
  node : @geom.LayoutNodeId,
) -> @geom.LayoutFrame? {
  if !self.is_alive(node) {
    return None
  }
  Some(self.slots[node.index()].frame)
}

///|
pub fn LayoutTree::commit_node_frame(
  self : LayoutTree,
  node : @geom.LayoutNodeId,
  next_frame : @geom.LayoutFrame,
) -> Unit {
  if !self.is_alive(node) {
    return
  }
  let slot = self.slots[node.index()]
  let old_shaped = slot.frame.shaped_text
  if old_shaped.is_present() && old_shaped != next_frame.shaped_text {
    self.retired_shaped_texts.push(old_shaped)
  }
  slot.frame = next_frame
  slot.dirty = false
  slot.has_emitted_frame = true
}

///|
fn LayoutTree::detach_style_binding(self : LayoutTree, idx : Int32) -> Unit {
  let slot = self.slots[idx]
  match slot.style_effect {
    Some(eff) => {
      slot.style_effect = None
      self.active_bindings -= 1
      eff.dispose()
    }
    None => ()
  }
}

///|
/// Binds a tracked reactive style closure `() -> BoxStyle` (accepting `@delta`
/// `Atom::get`, `Computed::get`, or derived style expressions) to `node`.
/// Re-binding or calling `remove_node` immediately disposes the previous effect
/// with zero leaks.
pub fn LayoutTree::bind_style(
  self : LayoutTree,
  node : @geom.LayoutNodeId,
  read_style : () -> @style.BoxStyle,
  scope? : @core.OwnerScope,
  scheduler? : &@core.Scheduler,
) -> Unit {
  if !self.is_alive(node) {
    return
  }
  match scope {
    Some(s) => if !s.is_alive() { return }
    None => ()
  }
  let idx = node.index()
  self.detach_style_binding(idx)
  let register = () => {
    let eff = @delta.autorun_with_options(self.rt, scheduler?, _ctx => {
      let next_style = read_style()
      if self.is_alive(node) {
        let slot = self.slots[idx]
        if slot.style != next_style {
          slot.style = next_style
          slot.dirty = true
          if !slot.in_dirty_roots {
            slot.in_dirty_roots = true
            self.dirty_roots.push(node)
          }
        }
      }
    })
    if self.is_alive(node) && eff.is_alive() {
      self.slots[idx].style_effect = Some(eff)
      self.active_bindings += 1
      match scope {
        Some(s) =>
          s.on_cleanup(() => {
            if self.is_alive(node) {
              self.detach_style_binding(idx)
            }
          })
        None =>
          match self.rt.current_scope() {
            Some(sid) =>
              if self.rt.is_scope_alive(sid) {
                self.rt.on_cleanup(() => {
                  if self.is_alive(node) {
                    self.detach_style_binding(idx)
                  }
                })
              }
            None => ()
          }
      }
    } else {
      eff.dispose()
    }
  }
  // Create the effect detached from outer scope ownership so `slot.style_effect`
  // owns its exact lifecycle and never double-disposes or leaks on early remove.
  self.rt.without_owner(register)
}

///|
pub fn LayoutTree::remove_node(
  self : LayoutTree,
  node : @geom.LayoutNodeId,
) -> Unit {
  if !self.is_alive(node) {
    return
  }
  let idx = node.index()
  self.detach_style_binding(idx)
  let slot = self.slots[idx]
  if slot.has_emitted_frame {
    self.pending_removes.push((node, slot.user_tag))
  }
  if slot.frame.shaped_text.is_present() {
    self.retired_shaped_texts.push(slot.frame.shaped_text)
  }
  slot.alive = false
  slot.gen = if slot.gen == 2147483647 { 1 } else { slot.gen + 1 }
  slot.user_tag = 0UL
  slot.text_id = None
  slot.style = @style.BoxStyle::default()
  slot.dirty = false
  slot.in_dirty_roots = false
  slot.has_emitted_frame = false
  slot.frame = @geom.LayoutFrame::empty()
  self.free_indices.push(idx)
  self.active_nodes -= 1
}

///|
/// Drains queued `LayoutPatch::Remove` records (emitted strictly before any
/// `Upsert` patches in `compute_incremental`).
pub fn LayoutTree::drain_pending_removes(
  self : LayoutTree,
  out : Array[@geom.LayoutPatch],
) -> Unit {
  for i = 0; i < self.pending_removes.length(); i = i + 1 {
    let (node, user_tag) = self.pending_removes[i]
    out.push(Remove(node~, user_tag~))
  }
  self.pending_removes.clear()
}

///|
/// Drains retired `ShapedTextId` handles into the host `TextMeasurer::release`
/// hook so native text layouts (`CTFrame` / `IDWriteTextLayout` /
/// `StaticLayout`) are freed deterministically.
pub fn LayoutTree::flush_retired_texts(
  self : LayoutTree,
  measurer : &@text.TextMeasurer,
) -> Unit {
  for i = 0; i < self.retired_shaped_texts.length(); i = i + 1 {
    measurer.release(self.retired_shaped_texts[i])
  }
  self.retired_shaped_texts.clear()
}

///|
pub fn LayoutTree::dirty_root_count(self : LayoutTree) -> Int32 {
  let mut count = 0
  for i = 0; i < self.dirty_roots.length(); i = i + 1 {
    if self.is_alive(self.dirty_roots[i]) {
      count += 1
    }
  }
  count
}

///|
pub fn LayoutTree::measure_intrinsic(
  _self : LayoutTree,
  measurer : &@text.TextMeasurer,
  text_id : Int32,
  max_width : @style.AvailableSpace,
  max_height? : @style.AvailableSpace = MaxContent,
) -> @text.TextMeasureResult {
  measurer.measure(text_id, max_width, max_height)
}

///|
pub fn LayoutTree::diagnostics(self : LayoutTree) -> RetainedDiagnostics {
  {
    active_nodes: self.active_nodes,
    active_bindings: self.active_bindings,
    pending_retired_texts: self.retired_shaped_texts.length(),
    created_nodes: self.created_nodes,
  }
}
