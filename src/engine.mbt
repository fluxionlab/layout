///|
/// High-level facade for the `fluxionlab/layout` L2 incremental layout kernel.
///
/// Composes `@tree.LayoutTree`, the stateless `UnifiedSolver` (`Flex` / `Grid` /
/// `Block` / `None`), and a reusable `@wire.WireEncoder`. The engine retains
/// no host measurer. Use the same shaped-text resource pool for measurement,
/// queries and retirement throughout the tree's lifetime.

///|
/// Unified incremental layout engine facade.
pub struct LayoutEngine {
  priv tree : @tree.LayoutTree
  priv solver : UnifiedSolver
  priv wire_encoder : @wire.WireEncoder
}

///|
/// Creates a new `LayoutEngine` bound to `@delta` runtime `rt`.
pub fn LayoutEngine::new(
  rt : @core.Runtime,
  wire_initial_capacity? : Int32,
) -> LayoutEngine {
  let wire_encoder = match wire_initial_capacity {
    Some(cap) => @wire.WireEncoder::new(initial_capacity=cap)
    None => @wire.WireEncoder::new()
  }
  {
    tree: @tree.LayoutTree::new(rt),
    solver: UnifiedSolver::new(),
    wire_encoder,
  }
}

///|
/// Returns the backing `@delta` `Runtime`.
pub fn LayoutEngine::runtime(self : LayoutEngine) -> @core.Runtime {
  self.tree.runtime()
}

///|
/// Returns the underlying `@tree.LayoutTree` for advanced integrations.
pub fn LayoutEngine::tree(self : LayoutEngine) -> @tree.LayoutTree {
  self.tree
}

///|
/// Returns retained resource diagnostics for leak detection.
pub fn LayoutEngine::diagnostics(
  self : LayoutEngine,
) -> @tree.RetainedDiagnostics {
  self.tree.diagnostics()
}

///|
/// Returns the current count of live nodes in the engine.
pub fn LayoutEngine::node_count(self : LayoutEngine) -> Int32 {
  self.tree.node_count()
}

///|
/// Creates a node under the explicit or ambient owner when available.
/// Managed nodes clean up before the owner's `on_cleanup` callbacks.
/// A missing implicit owner creates a standalone node. An invalid explicit
/// owner returns an invalid handle.
pub fn LayoutEngine::create_node(
  self : LayoutEngine,
  style? : @style.BoxStyle,
  user_tag? : UInt64,
  owner? : @core.OwnerScope,
) -> @geom.LayoutNodeId {
  self.tree.create_node(style?, user_tag?, owner?)
}

///|
/// Creates a text leaf with the same ownership rules as `create_node`.
pub fn LayoutEngine::create_text_node(
  self : LayoutEngine,
  text : String,
  text_style? : @text.TextStyle,
  style? : @style.BoxStyle,
  user_tag? : UInt64,
  owner? : @core.OwnerScope,
) -> @geom.LayoutNodeId {
  self.tree.create_text_node(text, text_style?, style?, user_tag?, owner?)
}

///|
/// Removes the entire subtree and its bindings. After the last removal,
/// call `release_retired_shaped_texts` if no further compute is scheduled.
pub fn LayoutEngine::remove_node(
  self : LayoutEngine,
  id : @geom.LayoutNodeId,
) -> Bool {
  self.tree.remove_node(id)
}

///|
/// Returns `true` if `id` refers to a currently live node.
pub fn LayoutEngine::is_alive(
  self : LayoutEngine,
  id : @geom.LayoutNodeId,
) -> Bool {
  self.tree.is_alive(id)
}

///|
/// Returns `true` if `id` is live and has pending dirty layout state.
pub fn LayoutEngine::is_dirty(
  self : LayoutEngine,
  id : @geom.LayoutNodeId,
) -> Bool {
  self.tree.is_dirty(id)
}

///|
/// Returns `true` if `id` currently qualifies as a `RelayoutBoundary`.
pub fn LayoutEngine::is_relayout_boundary(
  self : LayoutEngine,
  id : @geom.LayoutNodeId,
) -> Bool {
  self.tree.is_relayout_boundary(id)
}

///|
/// Returns `true` if `id` is a live text node.
pub fn LayoutEngine::is_text_node(
  self : LayoutEngine,
  id : @geom.LayoutNodeId,
) -> Bool {
  self.tree.is_text_node(id)
}

///|
/// Returns `id`'s parent handle, if any.
pub fn LayoutEngine::parent(
  self : LayoutEngine,
  id : @geom.LayoutNodeId,
) -> @geom.LayoutNodeId? {
  self.tree.parent(id)
}

///|
/// Returns the number of direct children of `id`.
pub fn LayoutEngine::child_count(
  self : LayoutEngine,
  id : @geom.LayoutNodeId,
) -> Int32 {
  self.tree.child_count(id)
}

///|
/// Returns the first direct child of `id`, if any.
pub fn LayoutEngine::first_child(
  self : LayoutEngine,
  id : @geom.LayoutNodeId,
) -> @geom.LayoutNodeId? {
  self.tree.first_child(id)
}

///|
/// Returns the last direct child of `id`, if any.
pub fn LayoutEngine::last_child(
  self : LayoutEngine,
  id : @geom.LayoutNodeId,
) -> @geom.LayoutNodeId? {
  self.tree.last_child(id)
}

///|
/// Returns the previous sibling of `id`, if any.
pub fn LayoutEngine::prev_sibling(
  self : LayoutEngine,
  id : @geom.LayoutNodeId,
) -> @geom.LayoutNodeId? {
  self.tree.prev_sibling(id)
}

///|
/// Returns the next sibling of `id`, if any.
pub fn LayoutEngine::next_sibling(
  self : LayoutEngine,
  id : @geom.LayoutNodeId,
) -> @geom.LayoutNodeId? {
  self.tree.next_sibling(id)
}

///|
/// Returns the direct child of `id` at `index`, if in range.
pub fn LayoutEngine::child_at(
  self : LayoutEngine,
  id : @geom.LayoutNodeId,
  index : Int32,
) -> @geom.LayoutNodeId? {
  self.tree.child_at(id, index)
}

///|
/// Returns a snapshot array of `id`'s direct children.
pub fn LayoutEngine::children(
  self : LayoutEngine,
  id : @geom.LayoutNodeId,
) -> Array[@geom.LayoutNodeId] {
  self.tree.children(id)
}

///|
/// Iterates `id`'s direct children in order.
pub fn LayoutEngine::for_each_child(
  self : LayoutEngine,
  id : @geom.LayoutNodeId,
  f : (@geom.LayoutNodeId) -> Unit,
) -> Unit {
  self.tree.for_each_child(id, f)
}

///|
/// Appends `child` as the last child of `parent`.
pub fn LayoutEngine::append_child(
  self : LayoutEngine,
  parent : @geom.LayoutNodeId,
  child : @geom.LayoutNodeId,
) -> Bool {
  self.tree.append_child(parent, child)
}

///|
/// Inserts `child` into `parent` at `index`.
pub fn LayoutEngine::insert_child_at(
  self : LayoutEngine,
  parent : @geom.LayoutNodeId,
  index : Int32,
  child : @geom.LayoutNodeId,
) -> Bool {
  self.tree.insert_child_at(parent, index, child)
}

///|
/// Detaches `child` from `parent`.
pub fn LayoutEngine::remove_child(
  self : LayoutEngine,
  parent : @geom.LayoutNodeId,
  child : @geom.LayoutNodeId,
) -> Bool {
  self.tree.remove_child(parent, child)
}

///|
/// Replaces `old_child` under `parent` with `new_child`.
pub fn LayoutEngine::replace_child(
  self : LayoutEngine,
  parent : @geom.LayoutNodeId,
  old_child : @geom.LayoutNodeId,
  new_child : @geom.LayoutNodeId,
) -> Bool {
  self.tree.replace_child(parent, old_child, new_child)
}

///|
/// Replaces `parent`'s entire child list with `children`.
pub fn LayoutEngine::set_children(
  self : LayoutEngine,
  parent : @geom.LayoutNodeId,
  children : Array[@geom.LayoutNodeId],
) -> Bool {
  self.tree.set_children(parent, children)
}

///|
/// Returns the current `BoxStyle` of `id`, if alive.
pub fn LayoutEngine::style(
  self : LayoutEngine,
  id : @geom.LayoutNodeId,
) -> @style.BoxStyle? {
  self.tree.style(id)
}

///|
/// Updates the `BoxStyle` of `id`.
pub fn LayoutEngine::set_style(
  self : LayoutEngine,
  id : @geom.LayoutNodeId,
  style : @style.BoxStyle,
) -> Bool {
  self.tree.set_style(id, style)
}

///|
/// Returns the text string attached to `id`, if any.
pub fn LayoutEngine::text(
  self : LayoutEngine,
  id : @geom.LayoutNodeId,
) -> String? {
  self.tree.text(id)
}

///|
/// Returns the `TextStyle` attached to `id`, if any.
pub fn LayoutEngine::text_style(
  self : LayoutEngine,
  id : @geom.LayoutNodeId,
) -> @text.TextStyle? {
  self.tree.text_style(id)
}

///|
/// Updates the text content (and optional `TextStyle`) of `id`.
pub fn LayoutEngine::set_text(
  self : LayoutEngine,
  id : @geom.LayoutNodeId,
  text : String,
  text_style? : @text.TextStyle,
) -> Bool {
  self.tree.set_text(id, text, text_style?)
}

///|
/// Forces fresh measurement after a host font or shaping change. Keeps the
/// committed frame until the next layout. Returns false for a dead or non-text
/// node. For a global change, call this for all affected text nodes.
pub fn LayoutEngine::invalidate_text_measurement(
  self : LayoutEngine,
  id : @geom.LayoutNodeId,
) -> Bool {
  self.tree.invalidate_text_measurement(id)
}

///|
/// Clears text and cached probes. The committed handle remains adopted until
/// the next layout or node removal.
pub fn LayoutEngine::clear_text(
  self : LayoutEngine,
  id : @geom.LayoutNodeId,
) -> Bool {
  self.tree.clear_text(id)
}

///|
/// Returns the opaque host `user_tag` of `id`, if alive.
pub fn LayoutEngine::user_tag(
  self : LayoutEngine,
  id : @geom.LayoutNodeId,
) -> UInt64? {
  self.tree.user_tag(id)
}

///|
/// Coalesces tag changes until the next visible commit. A tag-only change
/// emits one Upsert with the existing frame and skips layout and measurement.
pub fn LayoutEngine::set_user_tag(
  self : LayoutEngine,
  id : @geom.LayoutNodeId,
  tag : UInt64,
) -> Bool {
  self.tree.set_user_tag(id, tag)
}

///|
/// Returns the last committed `LayoutFrame` for `id`, if committed and visible.
pub fn LayoutEngine::committed_frame(
  self : LayoutEngine,
  id : @geom.LayoutNodeId,
) -> @geom.LayoutFrame? {
  self.tree.committed_frame(id)
}

///|
/// Binds `id`'s `BoxStyle` to a reactive `@delta` getter closure.
pub fn LayoutEngine::bind_style(
  self : LayoutEngine,
  id : @geom.LayoutNodeId,
  scheduler? : &@core.Scheduler,
  getter : () -> @style.BoxStyle,
) -> Bool {
  self.tree.bind_style(id, scheduler?, getter)
}

///|
/// Detaches any active reactive style binding from `id`.
pub fn LayoutEngine::unbind_style(
  self : LayoutEngine,
  id : @geom.LayoutNodeId,
) -> Bool {
  self.tree.unbind_style(id)
}

///|
/// Returns `true` if `id` currently has an active reactive style binding.
pub fn LayoutEngine::has_style_binding(
  self : LayoutEngine,
  id : @geom.LayoutNodeId,
) -> Bool {
  self.tree.has_style_binding(id)
}

///|
/// Binds `id`'s text string and `TextStyle` to a reactive `@delta` getter
/// closure.
pub fn LayoutEngine::bind_text(
  self : LayoutEngine,
  id : @geom.LayoutNodeId,
  scheduler? : &@core.Scheduler,
  getter : () -> (String, @text.TextStyle),
) -> Bool {
  self.tree.bind_text(id, scheduler?, getter)
}

///|
/// Detaches any active reactive text binding from `id`.
pub fn LayoutEngine::unbind_text(
  self : LayoutEngine,
  id : @geom.LayoutNodeId,
) -> Bool {
  self.tree.unbind_text(id)
}

///|
/// Returns `true` if `id` currently has an active reactive text binding.
pub fn LayoutEngine::has_text_binding(
  self : LayoutEngine,
  id : @geom.LayoutNodeId,
) -> Bool {
  self.tree.has_text_binding(id)
}

///|
/// Binds `id`'s direct children to a reactive `@delta` `RxList[LayoutNodeId]`.
pub fn LayoutEngine::bind_children(
  self : LayoutEngine,
  id : @geom.LayoutNodeId,
  list : @list.RxList[@geom.LayoutNodeId],
  scheduler? : &@core.Scheduler,
) -> Bool {
  self.tree.bind_children(id, list, scheduler?)
}

///|
/// Detaches any active reactive children binding from `id`.
pub fn LayoutEngine::unbind_children(
  self : LayoutEngine,
  id : @geom.LayoutNodeId,
) -> Bool {
  self.tree.unbind_children(id)
}

///|
/// Returns `true` if `id` currently has an active reactive children binding.
pub fn LayoutEngine::has_children_binding(
  self : LayoutEngine,
  id : @geom.LayoutNodeId,
) -> Bool {
  self.tree.has_children_binding(id)
}

///|
/// Runs incremental layout for `root_id` using the built-in `UnifiedSolver`
/// (`Flex` / `Grid` / `Block` / `None`).
pub fn LayoutEngine::compute_incremental(
  self : LayoutEngine,
  root_id : @geom.LayoutNodeId,
  available_width : @style.AvailableSpace,
  available_height : @style.AvailableSpace,
  measurer : &@text.TextMeasurer,
  scale_factor? : Double,
) -> @tree.ComputeResult {
  self.tree.compute_incremental(
    root_id,
    available_width,
    available_height,
    self.solver,
    measurer,
    scale_factor?,
  )
}

///|
/// Convenience entry point for incremental layout under a definite logical
/// viewport `(width, height)`.
pub fn LayoutEngine::compute(
  self : LayoutEngine,
  root_id : @geom.LayoutNodeId,
  width : Double,
  height : Double,
  measurer : &@text.TextMeasurer,
  scale_factor? : Double,
) -> @tree.ComputeResult {
  self.compute_incremental(
    root_id,
    @style.AvailableSpace::definite(width),
    @style.AvailableSpace::definite(height),
    measurer,
    scale_factor?,
  )
}

///|
/// Runs incremental layout for `root_id` using a caller-supplied `ChildSolver`.
pub fn LayoutEngine::compute_with_solver(
  self : LayoutEngine,
  root_id : @geom.LayoutNodeId,
  available_width : @style.AvailableSpace,
  available_height : @style.AvailableSpace,
  solver : &@tree.ChildSolver,
  measurer : &@text.TextMeasurer,
  scale_factor? : Double,
) -> @tree.ComputeResult {
  self.tree.compute_incremental(
    root_id,
    available_width,
    available_height,
    solver,
    measurer,
    scale_factor?,
  )
}

///|
/// Runs incremental layout and encodes the resulting `LayoutPatch` stream into
/// an owned flat binary `Bytes` payload using the engine's reusable
/// `WireEncoder`.
pub fn LayoutEngine::compute_wire(
  self : LayoutEngine,
  root_id : @geom.LayoutNodeId,
  available_width : @style.AvailableSpace,
  available_height : @style.AvailableSpace,
  measurer : &@text.TextMeasurer,
  scale_factor? : Double,
) -> (@tree.ComputeResult, Bytes) {
  let result = self.compute_incremental(
    root_id,
    available_width,
    available_height,
    measurer,
    scale_factor?,
  )
  let bytes = self.wire_encoder.encode_to_bytes(result.patches)
  (result, bytes)
}

///|
/// Runs incremental layout and encodes the resulting `LayoutPatch` stream into
/// the engine's reusable scratch buffer, returning a zero-copy
/// `ArrayView[Byte]` view.
///
/// The returned `ArrayView[Byte]` is only valid until the next `compute_wire`,
/// `compute_wire_view`, `encode_patches_view`, or `encode_patches_bytes` call
/// on this `LayoutEngine` (synchronous single-frame FFI consumption contract).
pub fn LayoutEngine::compute_wire_view(
  self : LayoutEngine,
  root_id : @geom.LayoutNodeId,
  available_width : @style.AvailableSpace,
  available_height : @style.AvailableSpace,
  measurer : &@text.TextMeasurer,
  scale_factor? : Double,
) -> (@tree.ComputeResult, ArrayView[Byte]) {
  let result = self.compute_incremental(
    root_id,
    available_width,
    available_height,
    measurer,
    scale_factor?,
  )
  let view = self.wire_encoder.encode(result.patches)
  (result, view)
}

///|
/// Encodes `patches` into the engine's reusable `WireEncoder` scratch buffer,
/// returning a zero-copy `ArrayView[Byte]` valid until the next wire-encoding
/// call on this engine.
pub fn LayoutEngine::encode_patches_view(
  self : LayoutEngine,
  patches : Array[@geom.LayoutPatch],
) -> ArrayView[Byte] {
  self.wire_encoder.encode(patches)
}

///|
/// Encodes `patches` using the engine's reusable `WireEncoder` and copies the
/// payload into an owned `Bytes`.
pub fn LayoutEngine::encode_patches_bytes(
  self : LayoutEngine,
  patches : Array[@geom.LayoutPatch],
) -> Bytes {
  self.wire_encoder.encode_to_bytes(patches)
}

///|
/// Returns the number of backing buffer reallocations performed by the engine's
/// internal `WireEncoder` (zero in steady state).
pub fn LayoutEngine::wire_encoder_reallocation_count(
  self : LayoutEngine,
) -> Int32 {
  self.wire_encoder.reallocation_count()
}

///|
/// Takes this tree's pending retirement notices in order. The caller assumes
/// responsibility for forwarding these IDs to the host resource pool.
pub fn LayoutEngine::drain_retired_shaped_texts(
  self : LayoutEngine,
) -> Array[@geom.ShapedTextId] {
  self.tree.drain_retired_shaped_texts()
}

///|
/// Forwards pending last-reference notices to the same host resource pool
/// used for measurement. Returns the number of notices sent.
pub fn LayoutEngine::release_retired_shaped_texts(
  self : LayoutEngine,
  measurer : &@text.TextMeasurer,
) -> Int32 {
  self.tree.release_retired_shaped_texts(measurer)
}

///|
/// Queries the UTF-16 caret rectangle for `node_id`'s currently committed
/// `ShapedTextId` via `query`.
///
/// Returns `None` safely if `node_id` is not alive, has no committed frame, or
/// has no adopted `ShapedTextId`. Coordinates follow the `TextLayoutQuery`
/// contract (shaped-paragraph content-local coordinates).
pub fn LayoutEngine::caret_rect(
  self : LayoutEngine,
  node_id : @geom.LayoutNodeId,
  utf16_offset : Int32,
  query : &@text.TextLayoutQuery,
) -> @geom.Rect? {
  match self.tree.committed_frame(node_id) {
    Some(frame) => {
      let shaped_id = frame.shaped_text_id()
      if shaped_id.is_none() {
        None
      } else {
        query.caret_rect(shaped_id, utf16_offset)
      }
    }
    None => None
  }
}

///|
/// Queries UTF-16 selection rectangles `[start_utf16, end_utf16)` for
/// `node_id`'s currently committed `ShapedTextId` via `query`.
///
/// Returns `[]` safely if `node_id` is not alive, has no committed frame, or
/// has no adopted `ShapedTextId`.
pub fn LayoutEngine::selection_rects(
  self : LayoutEngine,
  node_id : @geom.LayoutNodeId,
  start_utf16 : Int32,
  end_utf16 : Int32,
  query : &@text.TextLayoutQuery,
) -> Array[@geom.Rect] {
  match self.tree.committed_frame(node_id) {
    Some(frame) => {
      let shaped_id = frame.shaped_text_id()
      if shaped_id.is_none() {
        []
      } else {
        query.selection_rects(shaped_id, start_utf16, end_utf16)
      }
    }
    None => []
  }
}

///|
/// Performs a UTF-16 hit-test query at paragraph-local `point` against
/// `node_id`'s currently committed `ShapedTextId` via `query`.
///
/// Returns `None` safely if `node_id` is not alive, has no committed frame, or
/// has no adopted `ShapedTextId`.
pub fn LayoutEngine::hit_test_point(
  self : LayoutEngine,
  node_id : @geom.LayoutNodeId,
  point : @geom.Point,
  query : &@text.TextLayoutQuery,
) -> @text.TextHitResult? {
  match self.tree.committed_frame(node_id) {
    Some(frame) => {
      let shaped_id = frame.shaped_text_id()
      if shaped_id.is_none() {
        None
      } else {
        query.hit_test_point(shaped_id, point)
      }
    }
    None => None
  }
}
