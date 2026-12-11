///|
/// Computed layout frame of a node in unscrolled parent-relative logical
/// coordinates.
#derive(Eq, Hash, Debug)
pub struct LayoutFrame {
  priv rect : Rect
  priv content_size : Size
  priv padding : Edges
  priv border : Edges
  priv first_baseline : Double?
  priv shaped_text_id : ShapedTextId
}

///|
fn sanitize_baseline(v : Double?) -> Double? {
  match v {
    Some(b) => try_finite(b)
    None => None
  }
}

///|
/// Empty default `LayoutFrame`.
pub fn LayoutFrame::empty() -> LayoutFrame {
  {
    rect: Rect::empty(),
    content_size: Size::zero(),
    padding: Edges::zero(),
    border: Edges::zero(),
    first_baseline: None,
    shaped_text_id: ShapedTextId::none(),
  }
}

///|
/// Constructs a `LayoutFrame`, sanitizing `first_baseline` so non-finite
/// values become `None` and `-0.0` becomes `Some(0.0)`.
pub fn LayoutFrame::new(
  rect~ : Rect,
  content_size? : Size = Size::zero(),
  padding? : Edges = Edges::zero(),
  border? : Edges = Edges::zero(),
  first_baseline? : Double? = None,
  shaped_text_id? : ShapedTextId = ShapedTextId::none(),
) -> LayoutFrame {
  {
    rect,
    content_size,
    padding,
    border,
    first_baseline: sanitize_baseline(first_baseline),
    shaped_text_id,
  }
}

///|
pub fn LayoutFrame::rect(self : LayoutFrame) -> Rect {
  self.rect
}

///|
pub fn LayoutFrame::content_size(self : LayoutFrame) -> Size {
  self.content_size
}

///|
pub fn LayoutFrame::padding(self : LayoutFrame) -> Edges {
  self.padding
}

///|
pub fn LayoutFrame::border(self : LayoutFrame) -> Edges {
  self.border
}

///|
pub fn LayoutFrame::first_baseline(self : LayoutFrame) -> Double? {
  self.first_baseline
}

///|
pub fn LayoutFrame::shaped_text_id(self : LayoutFrame) -> ShapedTextId {
  self.shaped_text_id
}

///|
pub fn LayoutFrame::with_rect(self : LayoutFrame, rect : Rect) -> LayoutFrame {
  { ..self, rect, }
}

///|
pub fn LayoutFrame::with_content_size(
  self : LayoutFrame,
  content_size : Size,
) -> LayoutFrame {
  { ..self, content_size, }
}

///|
pub fn LayoutFrame::with_padding(
  self : LayoutFrame,
  padding : Edges,
) -> LayoutFrame {
  { ..self, padding, }
}

///|
pub fn LayoutFrame::with_border(
  self : LayoutFrame,
  border : Edges,
) -> LayoutFrame {
  { ..self, border, }
}

///|
pub fn LayoutFrame::with_first_baseline(
  self : LayoutFrame,
  first_baseline : Double?,
) -> LayoutFrame {
  { ..self, first_baseline: sanitize_baseline(first_baseline) }
}

///|
pub fn LayoutFrame::with_shaped_text_id(
  self : LayoutFrame,
  shaped_text_id : ShapedTextId,
) -> LayoutFrame {
  { ..self, shaped_text_id, }
}

///|
/// Padding box obtained by insetting `rect` by `border`.
pub fn LayoutFrame::padding_box(self : LayoutFrame) -> Rect {
  self.rect.inset(self.border)
}

///|
/// Content box obtained by insetting `padding_box()` by `padding`.
pub fn LayoutFrame::content_box(self : LayoutFrame) -> Rect {
  self.padding_box().inset(self.padding)
}

///|
/// Incremental layout output patch carrying a 64-bit `user_tag` to guard
/// against cross-crate same-frame slot-reuse ABA writes.
#derive(Eq, Hash, Debug)
pub(all) enum LayoutPatch {
  Remove(node_id~ : LayoutNodeId, user_tag~ : UInt64)
  Upsert(node_id~ : LayoutNodeId, user_tag~ : UInt64, frame~ : LayoutFrame)
}

///|
pub fn LayoutPatch::node_id(self : LayoutPatch) -> LayoutNodeId {
  match self {
    Remove(node_id~, ..) => node_id
    Upsert(node_id~, ..) => node_id
  }
}

///|
pub fn LayoutPatch::user_tag(self : LayoutPatch) -> UInt64 {
  match self {
    Remove(user_tag~, ..) => user_tag
    Upsert(user_tag~, ..) => user_tag
  }
}

///|
pub fn LayoutPatch::is_remove(self : LayoutPatch) -> Bool {
  match self {
    Remove(..) => true
    Upsert(..) => false
  }
}

///|
pub fn LayoutPatch::is_upsert(self : LayoutPatch) -> Bool {
  match self {
    Remove(..) => false
    Upsert(..) => true
  }
}
