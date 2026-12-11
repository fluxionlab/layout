///|
/// Retained-memory diagnostics for verifying zero-leak Perceus slot disposal.
#derive(Eq, Debug)
pub struct RetainedDiagnostics {
  active_nodes : Int32
  active_bindings : Int32
  created_nodes : Int32
}

///|
pub fn RetainedDiagnostics::is_clean(self : RetainedDiagnostics) -> Bool {
  self.active_nodes == 0 && self.active_bindings == 0
}

///|
priv struct NodeSlot {
  mut gen : Int32
  mut alive : Bool
  mut user_tag : Int32
  mut style : @style.BoxStyle
  mut dirty : Bool
  mut frame : @geom.LayoutFrame
}

///|
/// Arena-backed layout tree coupled with `@delta.Runtime` and `OwnerScope`
/// automatic lifecycle cleanup.
pub struct LayoutTree {
  priv rt : @core.Runtime
  priv slots : Array[NodeSlot]
  priv free_indices : Array[Int32]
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
/// Allocates a layout node in the Arena. When called inside an active
/// `@delta.OwnerScope`, registers deterministic disposal on scope cleanup.
pub fn LayoutTree::create_node(
  self : LayoutTree,
  style? : @style.BoxStyle = @style.BoxStyle::default(),
  user_tag? : Int32 = 0,
  scope? : @core.OwnerScope,
) -> @geom.LayoutNodeId {
  let id = match self.free_indices.pop() {
    Some(idx) => {
      let slot = self.slots[idx.to_int()]
      slot.alive = true
      slot.user_tag = user_tag
      slot.style = style
      slot.dirty = true
      slot.frame = @geom.LayoutFrame::empty()
      @geom.LayoutNodeId::new(idx, slot.gen)
    }
    None => {
      let idx = self.slots.length().reinterpret_as_uint().reinterpret_as_int()
      self.slots.push({
        gen: 1,
        alive: true,
        user_tag,
        style,
        dirty: true,
        frame: @geom.LayoutFrame::empty(),
      })
      @geom.LayoutNodeId::new(idx, 1)
    }
  }
  self.active_nodes += 1
  self.created_nodes += 1
  match scope {
    Some(s) => s.on_cleanup(() => self.remove_node(id))
    None => ()
  }
  id
}

///|
pub fn LayoutTree::is_alive(
  self : LayoutTree,
  node : @geom.LayoutNodeId,
) -> Bool {
  let idx = node.index().to_int()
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
) -> Int32? {
  if !self.is_alive(node) {
    return None
  }
  Some(self.slots[node.index().to_int()].user_tag)
}

///|
pub fn LayoutTree::style(
  self : LayoutTree,
  node : @geom.LayoutNodeId,
) -> @style.BoxStyle? {
  if !self.is_alive(node) {
    return None
  }
  Some(self.slots[node.index().to_int()].style)
}

///|
pub fn LayoutTree::is_dirty(
  self : LayoutTree,
  node : @geom.LayoutNodeId,
) -> Bool {
  if !self.is_alive(node) {
    return false
  }
  self.slots[node.index().to_int()].dirty
}

///|
pub fn LayoutTree::frame(
  self : LayoutTree,
  node : @geom.LayoutNodeId,
) -> @geom.LayoutFrame? {
  if !self.is_alive(node) {
    return None
  }
  Some(self.slots[node.index().to_int()].frame)
}

///|
/// Binds a `@delta.Atom[BoxStyle]` to `node`, marking it dirty on change and
/// tearing down the subscription with `scope`.
pub fn LayoutTree::bind_style_atom(
  self : LayoutTree,
  scope : @core.OwnerScope,
  node : @geom.LayoutNodeId,
  style_atom : @core.Atom[@style.BoxStyle],
) -> Unit {
  if !self.is_alive(node) {
    return
  }
  self.active_bindings += 1
  scope.with_scope(() => {
    let _eff = @delta.autorun(self.rt, () => {
      let next_style = style_atom.get()
      if self.is_alive(node) {
        let slot = self.slots[node.index().to_int()]
        slot.style = next_style
        slot.dirty = true
      }
    })
  })
  scope.on_cleanup(() => {
    if self.active_bindings > 0 {
      self.active_bindings -= 1
    }
  })
}

///|
pub fn LayoutTree::remove_node(
  self : LayoutTree,
  node : @geom.LayoutNodeId,
) -> Unit {
  if !self.is_alive(node) {
    return
  }
  let idx = node.index().to_int()
  let slot = self.slots[idx]
  slot.alive = false
  slot.gen += 1
  slot.style = @style.BoxStyle::default()
  slot.frame = @geom.LayoutFrame::empty()
  self.free_indices.push(node.index())
  self.active_nodes -= 1
}

///|
pub fn LayoutTree::measure_intrinsic(
  _self : LayoutTree,
  measurer : &@text.TextMeasurer,
  text_key : Int32,
  char_count : Int32,
  space : @style.AvailableSpace,
) -> @text.TextMeasureResult {
  measurer.measure(text_key, char_count, space)
}

///|
pub fn LayoutTree::diagnostics(self : LayoutTree) -> RetainedDiagnostics {
  {
    active_nodes: self.active_nodes,
    active_bindings: self.active_bindings,
    created_nodes: self.created_nodes,
  }
}
