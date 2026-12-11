///|
const NO_NODE : Int32 = -1

///|
/// Internal Arena node slot using intrusive `Int32` indices for parent/child
/// and sibling links (zero object-to-object reference cycles).
priv struct NodeSlot {
  mut alive : Bool
  mut id : @geom.LayoutNodeId
  mut user_tag : UInt64
  mut style : @style.BoxStyle
  mut text : String?
  mut text_style : @text.TextStyle?
  mut measure_cache : @text.MeasureCache?
  mut parent : Int32
  mut first_child : Int32
  mut last_child : Int32
  mut prev_sibling : Int32
  mut next_sibling : Int32
  mut child_count : Int32
  mut style_dirty : Bool
  mut self_dirty : Bool
  mut has_dirty_descendant : Bool
  mut in_pending_measure_drain : Bool
  mut children_synced : Bool
  mut style_binding : @delta.EffectHandle?
  mut text_binding : @delta.EffectHandle?
  mut children_binding : @delta.PatchSubscription?
}

///|
fn NodeSlot::new_live(
  id : @geom.LayoutNodeId,
  style : @style.BoxStyle,
  user_tag : UInt64,
) -> NodeSlot {
  {
    alive: true,
    id,
    user_tag,
    style,
    text: None,
    text_style: None,
    measure_cache: None,
    parent: NO_NODE,
    first_child: NO_NODE,
    last_child: NO_NODE,
    prev_sibling: NO_NODE,
    next_sibling: NO_NODE,
    child_count: 0,
    style_dirty: true,
    self_dirty: true,
    has_dirty_descendant: false,
    in_pending_measure_drain: false,
    children_synced: false,
    style_binding: None,
    text_binding: None,
    children_binding: None,
  }
}

///|
fn NodeSlot::reinit_live(
  self : NodeSlot,
  id : @geom.LayoutNodeId,
  style : @style.BoxStyle,
  user_tag : UInt64,
) -> Unit {
  self.alive = true
  self.id = id
  self.user_tag = user_tag
  self.style = style
  self.text = None
  self.text_style = None
  self.measure_cache = None
  self.parent = NO_NODE
  self.first_child = NO_NODE
  self.last_child = NO_NODE
  self.prev_sibling = NO_NODE
  self.next_sibling = NO_NODE
  self.child_count = 0
  self.style_dirty = true
  self.self_dirty = true
  self.has_dirty_descendant = false
  self.in_pending_measure_drain = false
  self.children_synced = false
  self.style_binding = None
  self.text_binding = None
  self.children_binding = None
}

///|
fn NodeSlot::reset_dead(self : NodeSlot) -> Unit {
  self.alive = false
  self.id = @geom.LayoutNodeId::invalid()
  self.user_tag = 0UL
  self.style = @style.BoxStyle::default()
  self.text = None
  self.text_style = None
  self.measure_cache = None
  self.parent = NO_NODE
  self.first_child = NO_NODE
  self.last_child = NO_NODE
  self.prev_sibling = NO_NODE
  self.next_sibling = NO_NODE
  self.child_count = 0
  self.style_dirty = false
  self.self_dirty = false
  self.has_dirty_descendant = false
  self.in_pending_measure_drain = false
  self.children_synced = false
  self.style_binding = None
  self.text_binding = None
  self.children_binding = None
}
