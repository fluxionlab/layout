///|
/// Counts every probe slot and adopted frame across a group of measurement
/// caches. One layout tree shares a ledger. It stores only IDs and counts,
/// with no references back to caches, nodes, measurers or the tree.
pub struct ShapedTextLedger {
  priv ref_counts : Map[@geom.ShapedTextId, Int32]
  priv mut pending : Map[@geom.ShapedTextId, Unit]
}

///|
/// Creates an independent retirement domain for one host resource pool.
pub fn ShapedTextLedger::new() -> ShapedTextLedger {
  { ref_counts: {}, pending: {}, }
}

///|
fn ShapedTextLedger::retain(
  self : ShapedTextLedger,
  id : @geom.ShapedTextId,
) -> Unit {
  if id.is_none() {
    return
  }
  match self.ref_counts.get(id) {
    Some(count) => self.ref_counts.set(id, count + 1)
    None => {
      self.pending.remove(id)
      self.ref_counts.set(id, 1)
    }
  }
}

///|
fn ShapedTextLedger::dec_ref(
  self : ShapedTextLedger,
  id : @geom.ShapedTextId,
) -> Unit {
  if id.is_none() {
    return
  }
  match self.ref_counts.get(id) {
    Some(1) => {
      self.ref_counts.remove(id)
      // Map preserves insertion order. Retaining an ID removes its old
      // entry, so a later retirement takes a new position with no tombstones.
      self.pending.set(id, ())
    }
    Some(count) => self.ref_counts.set(id, count - 1)
    None => abort("unbalanced ShapedTextId reference")
  }
}

///|
/// Number of distinct live or pending IDs across all associated caches.
pub fn ShapedTextLedger::retained_count(self : ShapedTextLedger) -> Int32 {
  self.ref_counts.length() + self.pending.length()
}

///|
fn ShapedTextLedger::drain_retired_into(
  self : ShapedTextLedger,
  out : Array[@geom.ShapedTextId],
) -> Unit {
  if self.pending.is_empty() {
    return
  }
  for id in self.pending.keys() {
    out.push(id)
  }
  self.pending = {}
}

///|
/// Removes pending IDs in final retirement order, once per ID. Drain only
/// after all caches have finished measuring and adopting for this frame.
pub fn ShapedTextLedger::drain_retired(
  self : ShapedTextLedger,
) -> Array[@geom.ShapedTextId] {
  let out : Array[@geom.ShapedTextId] = Array(capacity=self.pending.length())
  self.drain_retired_into(out)
  out
}
