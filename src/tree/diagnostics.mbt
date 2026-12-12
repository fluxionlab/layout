///|
/// Real-time retention diagnostics for a `LayoutTree`. `active_shaped_texts`
/// counts distinct nonempty IDs held by the tree or awaiting retirement.
///
/// Mirrors `@delta.RetainedDiagnostics` so lifecycle tests can assert strict
/// simultaneous cleanliness across `LayoutTree`, `@delta.Runtime`, and
/// `@text.VirtualTextMeasurer`.
#derive(Eq, Debug)
pub struct RetainedDiagnostics {
  active_nodes : Int32
  active_style_bindings : Int32
  active_text_bindings : Int32
  active_children_bindings : Int32
  cached_measure_entries : Int32
  active_shaped_texts : Int32
}

///|
/// Returns `true` iff every retained node, reactive binding, text measurement
/// cache entry, and active or pending-retirement `ShapedTextId` has been
/// released back to zero.
pub fn RetainedDiagnostics::is_clean(self : RetainedDiagnostics) -> Bool {
  self.active_nodes == 0 &&
  self.active_style_bindings == 0 &&
  self.active_text_bindings == 0 &&
  self.active_children_bindings == 0 &&
  self.cached_measure_entries == 0 &&
  self.active_shaped_texts == 0
}
