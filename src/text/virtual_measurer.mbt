///|
const DBL_EPSILON : Double = 2.220446049250313e-16

///|
fn abs_double(v : Double) -> Double {
  if v < 0.0 {
    -v
  } else {
    v
  }
}

///|
/// Soft-wrap floating-point tolerance coupled with `MeasureCache` containment
/// tolerance (`cache_tol <= wrap_tol` across all coordinate scales).
fn wrap_tol(limit : Double) -> Double {
  let abs_l = abs_double(limit)
  let scale = if abs_l > 1.0 { abs_l } else { 1.0 }
  let scaled = 64.0 * DBL_EPSILON * scale
  if scaled > 1.0e-6 {
    scaled
  } else {
    1.0e-6
  }
}

///|
fn is_cjk_fullwidth_bmp(cp : Int32) -> Bool {
  (cp >= 0x1100 && cp <= 0x115F) ||
  (cp >= 0x2E80 && cp <= 0xA4CF) ||
  (cp >= 0xAC00 && cp <= 0xD7AF) ||
  (cp >= 0xF900 && cp <= 0xFAFF) ||
  (cp >= 0xFE10 && cp <= 0xFE6F) ||
  (cp >= 0xFF00 && cp <= 0xFF60) ||
  (cp >= 0xFFE0 && cp <= 0xFFE6)
}

///|
priv struct VirtualCluster {
  utf16_start : Int32
  utf16_end : Int32
  width : Double
  is_newline : Bool
  is_whitespace : Bool
  is_cjk_or_non_bmp : Bool
}

///|
priv struct Paragraph {
  clusters : Array[VirtualCluster]
  start_utf16 : Int32
  end_utf16 : Int32
  has_newline : Bool
  newline_end_utf16 : Int32
}

///|
priv struct WrapToken {
  clusters : Array[VirtualCluster]
  width : Double
  is_whitespace : Bool
}

///|
priv struct PlacedCluster {
  utf16_start : Int32
  utf16_end : Int32
  x : Double
  width : Double
}

///|
priv struct ShapedLine {
  y : Double
  width : Double
  utf16_start : Int32
  utf16_end : Int32
  newline_end_utf16 : Int32
  has_hard_newline : Bool
  clusters : Array[PlacedCluster]
}

///|
priv struct ShapedRecord {
  utf16_len : Int32
  font_size : Double
  line_height : Double
  lines : Array[ShapedLine]
  clusters : Array[VirtualCluster]
}

///|
/// Scans a MoonBit UTF-16 `String` into indivisible `VirtualCluster` units,
/// pairing UTF-16 high/low surrogates (`0xD800..=0xDBFF` + `0xDC00..=0xDFFF`)
/// and `\r\n` sequences so neither is ever split.
fn scan_utf16_clusters(text : String, font_size : Double) -> Array[VirtualCluster] {
  let len = text.length()
  let out : Array[VirtualCluster] = []
  let narrow_w = @geom.sanitize_non_negative(font_size * 0.5)
  let wide_w = @geom.sanitize_non_negative(font_size)
  let mut i : Int32 = 0
  while i < len {
    let cu = text.code_unit_at(i).to_int()
    if cu == 0x000D {
      // CR or CRLF
      if i + 1 < len && text.code_unit_at(i + 1).to_int() == 0x000A {
        out.push({
          utf16_start: i,
          utf16_end: i + 2,
          width: 0.0,
          is_newline: true,
          is_whitespace: false,
          is_cjk_or_non_bmp: false,
        })
        i = i + 2
      } else {
        out.push({
          utf16_start: i,
          utf16_end: i + 1,
          width: 0.0,
          is_newline: false,
          is_whitespace: false,
          is_cjk_or_non_bmp: false,
        })
        i = i + 1
      }
    } else if cu == 0x000A {
      out.push({
        utf16_start: i,
        utf16_end: i + 1,
        width: 0.0,
        is_newline: true,
        is_whitespace: false,
        is_cjk_or_non_bmp: false,
      })
      i = i + 1
    } else if cu >= 0xD800 && cu <= 0xDBFF && i + 1 < len {
      let lo = text.code_unit_at(i + 1).to_int()
      if lo >= 0xDC00 && lo <= 0xDFFF {
        // Valid UTF-16 surrogate pair -> non-BMP code point (e.g. Emoji).
        out.push({
          utf16_start: i,
          utf16_end: i + 2,
          width: wide_w,
          is_newline: false,
          is_whitespace: false,
          is_cjk_or_non_bmp: true,
        })
        i = i + 2
      } else {
        // Lone high surrogate: handle safely as single BMP unit without panic.
        out.push({
          utf16_start: i,
          utf16_end: i + 1,
          width: narrow_w,
          is_newline: false,
          is_whitespace: false,
          is_cjk_or_non_bmp: false,
        })
        i = i + 1
      }
    } else if cu == 0x0020 || cu == 0x0009 {
      out.push({
        utf16_start: i,
        utf16_end: i + 1,
        width: narrow_w,
        is_newline: false,
        is_whitespace: true,
        is_cjk_or_non_bmp: false,
      })
      i = i + 1
    } else if is_cjk_fullwidth_bmp(cu) {
      out.push({
        utf16_start: i,
        utf16_end: i + 1,
        width: wide_w,
        is_newline: false,
        is_whitespace: false,
        is_cjk_or_non_bmp: true,
      })
      i = i + 1
    } else {
      out.push({
        utf16_start: i,
        utf16_end: i + 1,
        width: narrow_w,
        is_newline: false,
        is_whitespace: false,
        is_cjk_or_non_bmp: false,
      })
      i = i + 1
    }
  }
  out
}

///|
fn split_paragraphs(
  clusters : Array[VirtualCluster],
  utf16_len : Int32,
) -> Array[Paragraph] {
  let paragraphs : Array[Paragraph] = []
  let mut cur : Array[VirtualCluster] = []
  let mut para_start : Int32 = 0
  for c in clusters {
    if c.is_newline {
      paragraphs.push({
        clusters: cur,
        start_utf16: para_start,
        end_utf16: c.utf16_start,
        has_newline: true,
        newline_end_utf16: c.utf16_end,
      })
      cur = []
      para_start = c.utf16_end
    } else {
      cur.push(c)
    }
  }
  paragraphs.push({
    clusters: cur,
    start_utf16: para_start,
    end_utf16: utf16_len,
    has_newline: false,
    newline_end_utf16: utf16_len,
  })
  paragraphs
}

///|
fn tokenize_paragraph(
  clusters : Array[VirtualCluster],
  wrap : TextWrap,
) -> Array[WrapToken] {
  let tokens : Array[WrapToken] = []
  match wrap {
    BreakWord =>
      for c in clusters {
        tokens.push({
          clusters: [c],
          width: c.width,
          is_whitespace: c.is_whitespace,
        })
      }
    Wrap | NoWrap => {
      let mut word : Array[VirtualCluster] = []
      let mut word_w = 0.0
      for c in clusters {
        if c.is_whitespace || c.is_cjk_or_non_bmp {
          if word.length() > 0 {
            tokens.push({ clusters: word, width: word_w, is_whitespace: false })
            word = []
            word_w = 0.0
          }
          tokens.push({
            clusters: [c],
            width: c.width,
            is_whitespace: c.is_whitespace,
          })
        } else {
          word.push(c)
          word_w = @geom.sanitize_non_negative(word_w + c.width)
        }
      }
      if word.length() > 0 {
        tokens.push({ clusters: word, width: word_w, is_whitespace: false })
      }
    }
  }
  tokens
}

///|
fn build_line_from_clusters(
  clusters : Array[VirtualCluster],
  fallback_offset : Int32,
) -> ShapedLine {
  let placed : Array[PlacedCluster] = []
  let mut x = 0.0
  for c in clusters {
    placed.push({
      utf16_start: c.utf16_start,
      utf16_end: c.utf16_end,
      x,
      width: c.width,
    })
    x = @geom.sanitize_non_negative(x + c.width)
  }
  let utf16_start = if clusters.length() > 0 {
    clusters[0].utf16_start
  } else {
    fallback_offset
  }
  let utf16_end = if clusters.length() > 0 {
    clusters[clusters.length() - 1].utf16_end
  } else {
    fallback_offset
  }
  {
    y: 0.0,
    width: x,
    utf16_start,
    utf16_end,
    newline_end_utf16: utf16_end,
    has_hard_newline: false,
    clusters: placed,
  }
}

///|
fn trim_trailing_whitespace(clusters : Array[VirtualCluster]) -> Array[VirtualCluster] {
  let mut end_idx = clusters.length()
  while end_idx > 0 && clusters[end_idx - 1].is_whitespace {
    end_idx = end_idx - 1
  }
  if end_idx == clusters.length() {
    clusters
  } else {
    let trimmed : Array[VirtualCluster] = []
    for i = 0; i < end_idx; i = i + 1 {
      trimmed.push(clusters[i])
    }
    trimmed
  }
}

///|
fn layout_paragraph(
  para : Paragraph,
  wrap : TextWrap,
  avail_w : @style.AvailableSpace,
) -> Array[ShapedLine] {
  let lines : Array[ShapedLine] = []
  if para.clusters.is_empty() {
    lines.push({
      y: 0.0,
      width: 0.0,
      utf16_start: para.start_utf16,
      utf16_end: para.end_utf16,
      newline_end_utf16: para.newline_end_utf16,
      has_hard_newline: para.has_newline,
      clusters: [],
    })
    return lines
  }
  match (wrap, avail_w) {
    (NoWrap, _) | (_, MaxContent) =>
      lines.push(build_line_from_clusters(para.clusters, para.start_utf16))
    (_, MinContent) => {
      let tokens = tokenize_paragraph(para.clusters, wrap)
      for tok in tokens {
        if !tok.is_whitespace {
          lines.push(build_line_from_clusters(tok.clusters, para.start_utf16))
        }
      }
      if lines.is_empty() {
        lines.push({
          y: 0.0,
          width: 0.0,
          utf16_start: para.start_utf16,
          utf16_end: para.end_utf16,
          newline_end_utf16: para.newline_end_utf16,
          has_hard_newline: para.has_newline,
          clusters: [],
        })
      }
    }
    (_, Definite(max_w)) => {
      let limit = max_w + wrap_tol(max_w)
      let tokens = tokenize_paragraph(para.clusters, wrap)
      let mut cur : Array[VirtualCluster] = []
      let mut cur_w = 0.0
      let mut wrapped_once = false
      for tok in tokens {
        if cur.is_empty() {
          if tok.is_whitespace && wrapped_once {
            // Skip breaking whitespace at the start of a soft-wrapped line.
            continue
          }
          if tok.width <= limit || tok.clusters.length() <= 1 {
            for c in tok.clusters {
              cur.push(c)
            }
            cur_w = tok.width
          } else {
            // Emergency cluster-level break for an overwide word on a fresh line.
            for c in tok.clusters {
              if cur.is_empty() {
                cur.push(c)
                cur_w = c.width
              } else if cur_w + c.width <= limit {
                cur.push(c)
                cur_w = @geom.sanitize_non_negative(cur_w + c.width)
              } else {
                let fallback = cur[0].utf16_start
                lines.push(build_line_from_clusters(cur, fallback))
                wrapped_once = true
                cur = [c]
                cur_w = c.width
              }
            }
          }
        } else if cur_w + tok.width <= limit {
          for c in tok.clusters {
            cur.push(c)
          }
          cur_w = @geom.sanitize_non_negative(cur_w + tok.width)
        } else {
          let fallback = cur[0].utf16_start
          let trimmed = trim_trailing_whitespace(cur)
          lines.push(build_line_from_clusters(trimmed, fallback))
          wrapped_once = true
          cur = []
          cur_w = 0.0
          if tok.is_whitespace {
            continue
          }
          if tok.width <= limit || tok.clusters.length() <= 1 {
            for c in tok.clusters {
              cur.push(c)
            }
            cur_w = tok.width
          } else {
            for c in tok.clusters {
              if cur.is_empty() {
                cur.push(c)
                cur_w = c.width
              } else if cur_w + c.width <= limit {
                cur.push(c)
                cur_w = @geom.sanitize_non_negative(cur_w + c.width)
              } else {
                let fb = cur[0].utf16_start
                lines.push(build_line_from_clusters(cur, fb))
                cur = [c]
                cur_w = c.width
              }
            }
          }
        }
      }
      if !cur.is_empty() {
        let fallback = cur[0].utf16_start
        lines.push(build_line_from_clusters(cur, fallback))
      }
      if lines.is_empty() {
        lines.push({
          y: 0.0,
          width: 0.0,
          utf16_start: para.start_utf16,
          utf16_end: para.end_utf16,
          newline_end_utf16: para.newline_end_utf16,
          has_hard_newline: para.has_newline,
          clusters: [],
        })
      }
    }
  }
  // Attach paragraph's hard-newline metadata to its final visual line.
  if lines.length() > 0 && para.has_newline {
    let last_idx = lines.length() - 1
    let last = lines[last_idx]
    lines[last_idx] = {
      ..last,
      newline_end_utf16: para.newline_end_utf16,
      has_hard_newline: true,
    }
  }
  lines
}

///|
fn clamp_utf16(offset : Int32, utf16_len : Int32) -> Int32 {
  if offset < 0 {
    0
  } else if offset > utf16_len {
    utf16_len
  } else {
    offset
  }
}

///|
/// Snaps a UTF-16 code-unit offset downward to a cluster start if it falls
/// inside a multi-unit cluster (UTF-16 surrogate pair or `\r\n`).
fn snap_offset_down(
  clusters : Array[VirtualCluster],
  utf16_len : Int32,
  raw_offset : Int32,
) -> Int32 {
  let off = clamp_utf16(raw_offset, utf16_len)
  for c in clusters {
    if off <= c.utf16_start {
      return off
    }
    if off < c.utf16_end {
      return c.utf16_start
    }
  }
  off
}

///|
/// Snaps a UTF-16 code-unit offset upward to a cluster end if it falls inside
/// a multi-unit cluster (UTF-16 surrogate pair or `\r\n`).
fn snap_offset_up(
  clusters : Array[VirtualCluster],
  utf16_len : Int32,
  raw_offset : Int32,
) -> Int32 {
  let off = clamp_utf16(raw_offset, utf16_len)
  for c in clusters {
    if off <= c.utf16_start {
      return off
    }
    if off < c.utf16_end {
      return c.utf16_end
    }
  }
  off
}

///|
/// Structured error raised by `VirtualTextMeasurer` diagnostic assertions when
/// invalid `release` calls or leaked `ShapedTextId` handles are detected.
#derive(Eq, Debug)
pub suberror TextMeasurerError {
  DoubleRelease(@geom.ShapedTextId)
  UnknownShapedTextId(@geom.ShapedTextId)
  NoneShapedTextId
  LeakedShapedTexts(Int32)
  InvalidReleases(Int32)
}

///|
/// 100% pure-memory deterministic text measurer and UTF-16 layout query stub.
///
/// Implements `TextMeasurer` and `TextLayoutQuery`. Issues consecutive IDs,
/// tracks active handles and diagnoses duplicate, unknown or empty releases
/// without retaining a history of every measurement.
pub struct VirtualTextMeasurer {
  priv mut next_id : UInt64
  priv active : Map[@geom.ShapedTextId, ShapedRecord]
  priv mut measure_call_count : Int32
  priv mut release_call_count : Int32
  priv mut double_release_count : Int32
  priv mut unknown_release_count : Int32
  priv mut none_release_count : Int32
  priv mut first_invalid_error : TextMeasurerError?
  priv strict_abort : Bool
}

///|
/// Creates a new `VirtualTextMeasurer`.
///
/// When `strict_abort` is `true`, any invalid `release` call aborts immediately;
/// when `false` (default), invalid releases are recorded in the diagnostic
/// counters and surfaced by `assert_no_invalid_releases()` / `assert_clean()`.
pub fn VirtualTextMeasurer::new(
  strict_abort? : Bool = false,
) -> VirtualTextMeasurer {
  {
    next_id: 1UL,
    active: {},
    measure_call_count: 0,
    release_call_count: 0,
    double_release_count: 0,
    unknown_release_count: 0,
    none_release_count: 0,
    first_invalid_error: None,
    strict_abort,
  }
}

///|
/// Total number of `measure` invocations performed on this measurer.
pub fn VirtualTextMeasurer::measure_calls(self : VirtualTextMeasurer) -> Int32 {
  self.measure_call_count
}

///|
/// Total number of valid `release` invocations that freed an active handle.
pub fn VirtualTextMeasurer::release_calls(self : VirtualTextMeasurer) -> Int32 {
  self.release_call_count
}

///|
/// Number of currently active (unreleased) `ShapedTextId` handles.
pub fn VirtualTextMeasurer::active_shaped_count(
  self : VirtualTextMeasurer,
) -> Int32 {
  self.active.length()
}

///|
/// Returns `true` iff `id` is a live shaped text handle owned by this measurer.
pub fn VirtualTextMeasurer::is_active(
  self : VirtualTextMeasurer,
  id : @geom.ShapedTextId,
) -> Bool {
  !id.is_none() && self.active.contains(id)
}

///|
/// Total number of invalid `release` calls (`double + unknown + none`).
pub fn VirtualTextMeasurer::invalid_release_calls(
  self : VirtualTextMeasurer,
) -> Int32 {
  self.double_release_count +
  self.unknown_release_count +
  self.none_release_count
}

///|
/// Number of `release` calls on an already-released `ShapedTextId`.
pub fn VirtualTextMeasurer::double_release_calls(
  self : VirtualTextMeasurer,
) -> Int32 {
  self.double_release_count
}

///|
/// Number of `release` calls on an unknown `ShapedTextId` never issued by this
/// measurer.
pub fn VirtualTextMeasurer::unknown_release_calls(
  self : VirtualTextMeasurer,
) -> Int32 {
  self.unknown_release_count
}

///|
/// Number of `release` calls on `ShapedTextId::none()`.
pub fn VirtualTextMeasurer::none_release_calls(
  self : VirtualTextMeasurer,
) -> Int32 {
  self.none_release_count
}

///|
/// Raises `TextMeasurerError` if any invalid `release` call was observed.
pub fn VirtualTextMeasurer::assert_no_invalid_releases(
  self : VirtualTextMeasurer,
) -> Unit raise TextMeasurerError {
  let total = self.invalid_release_calls()
  if total == 0 {
    return
  }
  if total == 1 {
    match self.first_invalid_error {
      Some(err) => raise err
      None => raise InvalidReleases(total)
    }
  }
  raise InvalidReleases(total)
}

///|
/// Raises `TextMeasurerError` if any invalid `release` call was observed or if
/// any allocated `ShapedTextId` remains active (leaked).
pub fn VirtualTextMeasurer::assert_clean(
  self : VirtualTextMeasurer,
) -> Unit raise TextMeasurerError {
  self.assert_no_invalid_releases()
  let leaked = self.active_shaped_count()
  if leaked > 0 {
    raise LeakedShapedTexts(leaked)
  }
}

///|
/// Deterministically measures `text` under `style` and available space
/// constraints, returning a `TextMeasureResult` with a fresh `ShapedTextId`.
pub fn VirtualTextMeasurer::measure(
  self : VirtualTextMeasurer,
  text : String,
  style : TextStyle,
  available_width : @style.AvailableSpace,
  _available_height : @style.AvailableSpace,
) -> TextMeasureResult {
  self.measure_call_count = self.measure_call_count + 1
  let id = @geom.ShapedTextId::from_u64(self.next_id)
  self.next_id = self.next_id + 1UL
  let font_size = style.font_size()
  let line_height = style.line_height().resolve(font_size)
  let utf16_len = text.length()
  if utf16_len == 0 {
    self.active.set(id, {
      utf16_len: 0,
      font_size,
      line_height,
      lines: [],
      clusters: [],
    })
    return TextMeasureResult::new(
      size=@geom.Size::zero(),
      first_baseline=0.0,
      last_baseline=0.0,
      line_count=0,
      shaped_text_id=id,
    )
  }
  let clusters = scan_utf16_clusters(text, font_size)
  let paragraphs = split_paragraphs(clusters, utf16_len)
  let all_lines : Array[ShapedLine] = []
  for para in paragraphs {
    let para_lines = layout_paragraph(para, style.wrap(), available_width)
    for line in para_lines {
      all_lines.push(line)
    }
  }
  let final_lines : Array[ShapedLine] = match style.max_lines() {
    Some(limit) if all_lines.length() > limit => {
      let clipped : Array[ShapedLine] = []
      for i = 0; i < limit; i = i + 1 {
        clipped.push(all_lines[i])
      }
      clipped
    }
    _ => all_lines
  }
  let mut max_line_w = 0.0
  for i = 0; i < final_lines.length(); i = i + 1 {
    let line = final_lines[i]
    let y = @geom.sanitize_non_negative(i.to_double() * line_height)
    final_lines[i] = { ..line, y, }
    if line.width > max_line_w {
      max_line_w = line.width
    }
  }
  let line_count = final_lines.length()
  let total_h = @geom.sanitize_non_negative(
    line_count.to_double() * line_height,
  )
  let half_leading = if line_height > font_size {
    (line_height - font_size) * 0.5
  } else {
    0.0
  }
  let ascent = @geom.sanitize_non_negative(font_size * 0.75 + half_leading)
  let first_baseline = if line_count > 0 { ascent } else { 0.0 }
  let last_baseline = if line_count > 0 {
    @geom.sanitize_non_negative(
      (line_count - 1).to_double() * line_height + ascent,
    )
  } else {
    0.0
  }
  self.active.set(id, {
    utf16_len,
    font_size,
    line_height,
    lines: final_lines,
    clusters,
  })
  TextMeasureResult::new(
    size=@geom.Size::new(max_line_w, total_h),
    first_baseline~,
    last_baseline~,
    line_count~,
    shaped_text_id=id,
  )
}

///|
/// Releases an active `ShapedTextId`, recording any invalid release (`none()`,
/// double release, or unknown ID) in diagnostic counters (and aborting
/// immediately when `strict_abort = true`).
pub fn VirtualTextMeasurer::release(
  self : VirtualTextMeasurer,
  id : @geom.ShapedTextId,
) -> Unit {
  if id.is_none() {
    self.none_release_count = self.none_release_count + 1
    if self.first_invalid_error is None {
      self.first_invalid_error = Some(NoneShapedTextId)
    }
    if self.strict_abort {
      abort("VirtualTextMeasurer: attempted to release ShapedTextId::none()")
    }
    return
  }
  if self.active.contains(id) {
    self.active.remove(id)
    self.release_call_count = self.release_call_count + 1
    return
  }
  // Every nonzero ID below next_id was issued. An inactive one has already
  // been released, so no history of retired IDs is required.
  if id.to_u64() < self.next_id {
    self.double_release_count = self.double_release_count + 1
    if self.first_invalid_error is None {
      self.first_invalid_error = Some(DoubleRelease(id))
    }
    if self.strict_abort {
      abort(
        "VirtualTextMeasurer: double release of ShapedTextId(\{id.to_u64()})",
      )
    }
    return
  }
  self.unknown_release_count = self.unknown_release_count + 1
  if self.first_invalid_error is None {
    self.first_invalid_error = Some(UnknownShapedTextId(id))
  }
  if self.strict_abort {
    abort(
      "VirtualTextMeasurer: release of unknown ShapedTextId(\{id.to_u64()})",
    )
  }
}

///|
/// Returns the caret rectangle (width `1.0`, height `line_height`) for a UTF-16
/// code-unit offset on an active shaped paragraph, snapping internal surrogate
/// pair or `\r\n` offsets to the cluster start.
pub fn VirtualTextMeasurer::caret_rect(
  self : VirtualTextMeasurer,
  id : @geom.ShapedTextId,
  utf16_offset : Int32,
) -> @geom.Rect? {
  if id.is_none() {
    return None
  }
  let record = match self.active.get(id) {
    Some(r) => r
    None => return None
  }
  if record.lines.is_empty() {
    return Some(@geom.Rect::new(0.0, 0.0, 1.0, record.line_height))
  }
  let off = snap_offset_down(record.clusters, record.utf16_len, utf16_offset)
  for i = 0; i < record.lines.length(); i = i + 1 {
    let line = record.lines[i]
    if off < line.utf16_start {
      if i > 0 {
        let prev = record.lines[i - 1]
        return Some(@geom.Rect::new(prev.width, prev.y, 1.0, record.line_height))
      }
      return Some(@geom.Rect::new(0.0, line.y, 1.0, record.line_height))
    }
    let continues_directly = i + 1 < record.lines.length() &&
      !line.has_hard_newline &&
      record.lines[i + 1].utf16_start == line.utf16_end
    if off < line.utf16_end || (off == line.utf16_end && !continues_directly) {
      for c in line.clusters {
        if off <= c.utf16_start || off < c.utf16_end {
          return Some(@geom.Rect::new(c.x, line.y, 1.0, record.line_height))
        }
      }
      return Some(@geom.Rect::new(line.width, line.y, 1.0, record.line_height))
    }
    if line.has_hard_newline && off < line.newline_end_utf16 {
      return Some(@geom.Rect::new(line.width, line.y, 1.0, record.line_height))
    }
  }
  let last = record.lines[record.lines.length() - 1]
  Some(@geom.Rect::new(last.width, last.y, 1.0, record.line_height))
}

///|
/// Returns per-line selection rectangles for the UTF-16 range
/// `[start_utf16, end_utf16)` (supporting reversed ranges and snapping start
/// down / end up so surrogate pairs and `\r\n` are never split).
pub fn VirtualTextMeasurer::selection_rects(
  self : VirtualTextMeasurer,
  id : @geom.ShapedTextId,
  start_utf16 : Int32,
  end_utf16 : Int32,
) -> Array[@geom.Rect] {
  if id.is_none() {
    return []
  }
  let record = match self.active.get(id) {
    Some(r) => r
    None => return []
  }
  if record.lines.is_empty() {
    return []
  }
  let clamped_a = clamp_utf16(start_utf16, record.utf16_len)
  let clamped_b = clamp_utf16(end_utf16, record.utf16_len)
  if clamped_a == clamped_b {
    return []
  }
  let (raw_s, raw_e) = if clamped_a < clamped_b {
    (clamped_a, clamped_b)
  } else {
    (clamped_b, clamped_a)
  }
  let s = snap_offset_down(record.clusters, record.utf16_len, raw_s)
  let e = snap_offset_up(record.clusters, record.utf16_len, raw_e)
  if s >= e {
    return []
  }
  let rects : Array[@geom.Rect] = []
  let newline_w = if record.font_size > 0.0 {
    @geom.sanitize_non_negative(record.font_size * 0.5)
  } else {
    1.0
  }
  for line in record.lines {
    let mut found = false
    let mut min_x = 0.0
    let mut max_x = 0.0
    for c in line.clusters {
      if c.utf16_end > s && c.utf16_start < e {
        if !found {
          min_x = c.x
          max_x = @geom.sanitize_non_negative(c.x + c.width)
          found = true
        } else {
          let right = @geom.sanitize_non_negative(c.x + c.width)
          if right > max_x {
            max_x = right
          }
        }
      }
    }
    if found {
      let w = @geom.sanitize_non_negative(max_x - min_x)
      rects.push(@geom.Rect::new(min_x, line.y, w, record.line_height))
    } else if line.has_hard_newline &&
      s < line.newline_end_utf16 &&
      e > line.utf16_end {
      rects.push(
        @geom.Rect::new(line.width, line.y, newline_w, record.line_height),
      )
    }
  }
  rects
}

///|
/// Hit-tests a local 2D point against an active shaped paragraph, returning a
/// `TextHitResult` whose UTF-16 offset always lies on a valid cluster boundary
/// (never inside a surrogate pair).
pub fn VirtualTextMeasurer::hit_test_point(
  self : VirtualTextMeasurer,
  id : @geom.ShapedTextId,
  local_point : @geom.Point,
) -> TextHitResult? {
  if id.is_none() {
    return None
  }
  let record = match self.active.get(id) {
    Some(r) => r
    None => return None
  }
  if record.lines.is_empty() {
    return Some(TextHitResult::new(0, Leading, 0))
  }
  let line_count = record.lines.length()
  let py = local_point.y()
  let line_idx = if record.line_height <= 0.0 || py <= 0.0 {
    0
  } else if py >= line_count.to_double() * record.line_height {
    line_count - 1
  } else {
    let raw = (py / record.line_height).floor().to_int()
    if raw < 0 {
      0
    } else if raw >= line_count {
      line_count - 1
    } else {
      raw
    }
  }
  let line = record.lines[line_idx]
  if line.clusters.is_empty() {
    return Some(TextHitResult::new(line.utf16_start, Leading, line_idx))
  }
  let px = local_point.x()
  if px <= 0.0 {
    return Some(
      TextHitResult::new(line.clusters[0].utf16_start, Leading, line_idx),
    )
  }
  for c in line.clusters {
    let right = @geom.sanitize_non_negative(c.x + c.width)
    if px < right {
      let mid = c.x + c.width * 0.5
      if px < mid {
        return Some(TextHitResult::new(c.utf16_start, Leading, line_idx))
      } else {
        return Some(TextHitResult::new(c.utf16_end, Trailing, line_idx))
      }
    }
  }
  let last = line.clusters[line.clusters.length() - 1]
  Some(TextHitResult::new(last.utf16_end, Trailing, line_idx))
}

///|
pub impl TextMeasurer for VirtualTextMeasurer with fn measure(
  self,
  text,
  style,
  available_width,
  available_height,
) -> TextMeasureResult {
  VirtualTextMeasurer::measure(
    self,
    text,
    style,
    available_width,
    available_height,
  )
}

///|
pub impl TextMeasurer for VirtualTextMeasurer with fn release(self, id) -> Unit {
  VirtualTextMeasurer::release(self, id)
}

///|
pub impl TextLayoutQuery for VirtualTextMeasurer with fn caret_rect(
  self,
  id,
  utf16_offset,
) -> @geom.Rect? {
  VirtualTextMeasurer::caret_rect(self, id, utf16_offset)
}

///|
pub impl TextLayoutQuery for VirtualTextMeasurer with fn selection_rects(
  self,
  id,
  start_utf16,
  end_utf16,
) -> Array[@geom.Rect] {
  VirtualTextMeasurer::selection_rects(self, id, start_utf16, end_utf16)
}

///|
pub impl TextLayoutQuery for VirtualTextMeasurer with fn hit_test_point(
  self,
  id,
  local_point,
) -> TextHitResult? {
  VirtualTextMeasurer::hit_test_point(self, id, local_point)
}
