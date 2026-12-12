///|
/// Returns `true` iff slot `idx` currently qualifies as a `RelayoutBoundary`:
/// alive, has a committed frame along with saved `last_layout_input` and
/// `last_parent_origin`, and satisfies `BoxStyle::is_relayout_boundary_candidate_in_parent`.
fn LayoutTree::is_relayout_boundary_idx(self : LayoutTree, idx : Int32) -> Bool {
  let slot = self.slots[idx]
  if !slot.alive ||
    !slot.has_committed_frame ||
    slot.last_layout_input is None ||
    slot.last_parent_origin is None {
    return false
  }
  let parent_idx = slot.parent
  if parent_idx == NO_NODE {
    slot.style.is_relayout_boundary_candidate()
  } else {
    let parent_align = self.slots[parent_idx].style.align_items()
    slot.style.is_relayout_boundary_candidate_in_parent(parent_align)
  }
}

///|
/// Enqueues `idx` into `dirty_roots` in O(1) with deduplication via
/// `slot.in_dirty_roots`, storing the full generational `LayoutNodeId`.
fn LayoutTree::enqueue_dirty_root_idx(self : LayoutTree, idx : Int32) -> Unit {
  let slot = self.slots[idx]
  if !slot.alive || slot.in_dirty_roots {
    return
  }
  slot.in_dirty_roots = true
  self.dirty_roots.push(slot.id)
}

///|
/// Records a committed node (by full generational `LayoutNodeId`, guarding
/// against same-frame slot-reuse ABA) for visibility verification on the next
/// `compute_incremental`.
fn LayoutTree::record_detached_committed_idx(
  self : LayoutTree,
  idx : Int32,
) -> Unit {
  let slot = self.slots[idx]
  if slot.alive && slot.has_committed_frame {
    self.detached_committed.push(slot.id)
  }
}

///|
/// Propagates descendant dirtiness upward from `start_idx`, clearing each
/// ancestor's `LayoutCache` and truncating at the first valid
/// `RelayoutBoundary` (whose own style has not changed) or at the tree root.
fn LayoutTree::propagate_dirty_up_idx(
  self : LayoutTree,
  start_idx : Int32,
) -> Unit {
  let epoch = self.frame_seq
  let mut cur = start_idx
  while cur != NO_NODE {
    let slot = self.slots[cur]
    if !slot.alive {
      break
    }
    let is_boundary = self.is_relayout_boundary_idx(cur) && !slot.style_dirty
    if is_boundary {
      slot.has_dirty_descendant = true
      slot.dirty_propagated_epoch = epoch
      slot.layout_cache.clear()
      self.enqueue_dirty_root_idx(cur)
      break
    }
    let already_propagated = slot.dirty_propagated_epoch == epoch &&
      slot.has_dirty_descendant &&
      slot.layout_cache.is_empty()
    slot.has_dirty_descendant = true
    slot.dirty_propagated_epoch = epoch
    slot.layout_cache.clear()
    if slot.parent == NO_NODE {
      self.enqueue_dirty_root_idx(cur)
      break
    }
    if already_propagated {
      break
    }
    cur = slot.parent
  }
}

///|
/// Returns `Some(depth)` iff `idx` is live, reachable from `root_idx` along
/// parent links, and neither `idx` nor any ancestor up to and including
/// `root_idx` has `Display::None` (`depth == 0` when `idx == root_idx`).
/// Returns `None` otherwise.
fn LayoutTree::depth_under_root_idx(
  self : LayoutTree,
  idx : Int32,
  root_idx : Int32,
) -> Int32? {
  let mut cur = idx
  let mut depth : Int32 = 0
  while cur != NO_NODE {
    let slot = self.slots[cur]
    if !slot.alive || slot.style.display() == @style.Display::None {
      return None
    }
    if cur == root_idx {
      return Some(depth)
    }
    depth = depth + 1
    cur = slot.parent
  }
  None
}

///|
/// Returns `true` iff `idx` is live, reachable from `root_idx` along parent
/// links, and neither `idx` nor any ancestor up to and including `root_idx`
/// has `Display::None`.
fn LayoutTree::is_visible_under_root_idx(
  self : LayoutTree,
  idx : Int32,
  root_idx : Int32,
) -> Bool {
  self.depth_under_root_idx(idx, root_idx) is Some(_)
}

///|
/// Computes the exact unrounded cumulative parent origin of `idx` relative to
/// `root_idx` by summing ancestor `(raw_x, raw_y)` top-down (matching cold
/// layout IEEE-754 summation order bit-for-bit).
fn LayoutTree::compute_parent_origin_idx(
  self : LayoutTree,
  idx : Int32,
  root_idx : Int32,
) -> @geom.Point {
  if idx == root_idx {
    return @geom.Point::zero()
  }
  let ancestors : Array[Int32] = []
  let mut cur = self.slots[idx].parent
  while cur != NO_NODE {
    ancestors.push(cur)
    if cur == root_idx {
      break
    }
    cur = self.slots[cur].parent
  }
  let mut ox = 0.0
  let mut oy = 0.0
  let mut i = ancestors.length() - 1
  while i >= 0 {
    let s = self.slots[ancestors[i]]
    ox = ox + s.raw_x
    oy = oy + s.raw_y
    i = i - 1
  }
  @geom.Point::new(ox, oy)
}

///|
/// Iteratively hides `start_idx` and its entire subtree (optionally skipping
/// `skip_idx` and its descendants when switching roots to a descendant per
/// N-06):
/// - Unconditionally clears `LayoutCache` on every visited node (B-02(1))
/// - Clears dirty/queue flags and committed/cached frame fields
/// - Pushes `LayoutPatch::Remove` for every node that had a committed frame
/// - Drops all cached and adopted references in the shared ledger
fn LayoutTree::hide_subtree_except_idx(
  self : LayoutTree,
  start_idx : Int32,
  skip_idx : Int32,
) -> Unit {
  if start_idx == skip_idx {
    return
  }
  let stack : Array[Int32] = [start_idx]
  while stack.pop() is Some(idx) {
    if idx == skip_idx {
      continue
    }
    let slot = self.slots[idx]
    if !slot.alive {
      continue
    }
    slot.layout_cache.clear()
    slot.style_dirty = false
    slot.self_dirty = false
    slot.has_dirty_descendant = false
    slot.in_dirty_roots = false
    slot.dirty_propagated_epoch = -1
    if slot.has_committed_frame {
      self.pending_removes.push(
        @geom.LayoutPatch::Remove(
          node_id=slot.id,
          user_tag=slot.committed_user_tag,
        ),
      )
      slot.has_committed_frame = false
      slot.committed_frame = None
      slot.committed_user_tag = 0UL
      slot.raw_x = 0.0
      slot.raw_y = 0.0
      slot.raw_width = 0.0
      slot.raw_height = 0.0
      slot.raw_content_size = @geom.Size::zero()
      slot.raw_padding = @geom.Edges::zero()
      slot.raw_border = @geom.Edges::zero()
      slot.raw_first_baseline = None
    }
    slot.last_parent_origin = None
    slot.last_layout_input = None
    slot.raw_shaped_text_id = @geom.ShapedTextId::none()
    if slot.measure_cache is Some(cache) {
      cache.clear_all()
      slot.measure_cache = None
    }
    let mut child = slot.first_child
    while child != NO_NODE {
      if child != skip_idx {
        stack.push(child)
      }
      child = self.slots[child].next_sibling
    }
  }
}

///|
fn LayoutTree::hide_subtree_idx(self : LayoutTree, start_idx : Int32) -> Unit {
  self.hide_subtree_except_idx(start_idx, NO_NODE)
}

///|
fn LayoutTree::clear_dirty_roots_queue(self : LayoutTree) -> Unit {
  for cand_id in self.dirty_roots {
    if self.is_alive(cand_id) {
      self.slots[cand_id.index()].in_dirty_roots = false
    }
  }
  self.dirty_roots.clear()
}

///|
fn NodeSlot::commit_frame(
  self : NodeSlot,
  frame : @geom.LayoutFrame,
  upserts : Array[@geom.LayoutPatch],
) -> Unit {
  if self.committed_user_tag == self.user_tag &&
    self.committed_frame == Some(frame) {
    return
  }
  self.committed_frame = Some(frame)
  self.committed_user_tag = self.user_tag
  self.has_committed_frame = true
  upserts.push(
    @geom.LayoutPatch::Upsert(node_id=self.id, user_tag=self.user_tag, frame~),
  )
}

///|
/// Visibility cleanup has dropped hidden and detached frames. Geometry commits
/// have already included the latest tag for every node they visited. Reuse the
/// aligned frame for remaining tag edits, without walking ancestors or children.
fn LayoutTree::commit_pending_tags(
  self : LayoutTree,
  upserts : Array[@geom.LayoutPatch],
) -> Unit {
  if self.pending_tags.is_empty() {
    return
  }
  for id in self.pending_tags.keys() {
    if self.is_alive(id) {
      let slot = self.slots[id.index()]
      if slot.committed_frame is Some(frame) {
        slot.commit_frame(frame, upserts)
      }
    }
  }
  self.pending_tags = {}
}

///|
/// Commits aligned (or unrounded) `LayoutFrame`s for `idx` and only the
/// descendant subtrees whose layout, position, or cumulative pixel-grid
/// origin actually changed (or all visible descendants when `force_realign` is
/// `true` on a `scale_factor` change).
fn LayoutTree::commit_subtree_idx(
  self : LayoutTree,
  idx : Int32,
  parent_origin : @geom.Point,
  norm_scale : Double?,
  force_realign : Bool,
  upserts : Array[@geom.LayoutPatch],
) -> Unit {
  let slot = self.slots[idx]
  if !slot.alive || slot.style.display() == @style.Display::None {
    return
  }
  slot.last_committed_frame = self.frame_seq
  slot.last_parent_origin = Some(parent_origin)
  let raw_rect = @geom.Rect::new(
    slot.raw_x,
    slot.raw_y,
    slot.raw_width,
    slot.raw_height,
  )
  let raw_frame = @geom.LayoutFrame::new(
    rect=raw_rect,
    content_size=slot.raw_content_size,
    padding=slot.raw_padding,
    border=slot.raw_border,
    first_baseline=slot.raw_first_baseline,
    shaped_text_id=slot.raw_shaped_text_id,
  )
  let aligned_frame = match norm_scale {
    Some(sf) =>
      @geom.round_layout_frame_to_pixel_grid(parent_origin, raw_frame, sf)
    None => raw_frame
  }
  slot.commit_frame(aligned_frame, upserts)
  let child_origin = @geom.Point::new(
    parent_origin.x() + slot.raw_x,
    parent_origin.y() + slot.raw_y,
  )
  let mut child = slot.first_child
  while child != NO_NODE {
    let c_slot = self.slots[child]
    if c_slot.alive && c_slot.style.display() != @style.Display::None {
      let child_origin_changed = c_slot.last_parent_origin != Some(child_origin)
      let child_solved = c_slot.last_solved_frame == self.frame_seq
      let child_moved_or_new = !c_slot.has_committed_frame ||
        c_slot.pos_dirty_frame == self.frame_seq
      if force_realign ||
        child_solved ||
        child_moved_or_new ||
        (child_origin_changed && norm_scale is Some(_)) {
        self.commit_subtree_idx(
          child, child_origin, norm_scale, force_realign, upserts,
        )
      } else if child_origin_changed {
        c_slot.last_parent_origin = Some(child_origin)
      }
    }
    child = c_slot.next_sibling
  }
}

///|
fn LayoutTree::finalize_patches_and_retirements(
  self : LayoutTree,
  upserts : Array[@geom.LayoutPatch],
  measurer : &@text.TextMeasurer,
  visited_nodes : Int32,
  layout_cache_hits : Int32,
  text_measure_calls : Int32,
) -> ComputeResult {
  self.commit_pending_tags(upserts)
  // Wait for every cache to finish probing and adopting before notifying
  // the host, so a same-frame handoff can cancel a pending retirement.
  ignore(self.release_retired_shaped_texts(measurer))
  let emitted_removes = self.pending_removes.length()
  let emitted_upserts = upserts.length()
  let patches : Array[@geom.LayoutPatch] = Array(
    capacity=emitted_removes + emitted_upserts,
  )
  for r in self.pending_removes {
    patches.push(r)
  }
  self.pending_removes.clear()
  for u in upserts {
    patches.push(u)
  }
  {
    patches,
    stats: {
      visited_nodes,
      layout_cache_hits,
      text_measure_calls,
      emitted_removes,
      emitted_upserts,
    },
  }
}

///|
/// A fixed, clipped box can still export a new first baseline. After the
/// top-down solve, check every candidate, including those solved by an ancestor.
/// Invalidate the affected parent paths bottom-up, merging siblings by depth.
/// Reuse the child's fresh layout and stop at an unchanged enclosing boundary.
/// No intermediate geometry has been committed yet.
fn LayoutTree::refresh_baselines(
  self : LayoutTree,
  ctx : LayoutContext,
  root_idx : Int32,
  root_input : LayoutInput,
  candidates : Array[(Int32, Int32)],
  solved_roots : Array[(Int32, Int32)],
) -> Unit {
  let levels : Array[Map[Int32, Unit]] = []
  for (depth, idx) in candidates {
    let slot = self.slots[idx]
    if depth > 0 &&
      slot.last_solved_frame == self.frame_seq &&
      slot.committed_frame is Some(previous) &&
      previous.first_baseline() != slot.raw_first_baseline {
      while levels.length() < depth {
        levels.push({})
      }
      levels[depth - 1].set(slot.parent, ())
    }
  }
  if levels.is_empty() {
    return
  }
  while levels.pop() is Some(level) {
    let depth = levels.length()
    for idx in level.keys() {
      let slot = self.slots[idx]
      // Ancestors may have cached ComputeSize probes for baseline alignment
      // as well as a final result under the current viewport.
      slot.layout_cache.clear()
      if idx == root_idx || self.is_relayout_boundary_idx(idx) {
        let input = if idx == root_idx {
          root_input
        } else {
          slot.last_layout_input.unwrap()
        }
        let before = slot.raw_first_baseline
        ignore(ctx.compute_node_idx(idx, input))
        solved_roots.push((depth, idx))
        if idx == root_idx ||
          (
            slot.committed_frame is Some(previous) &&
            previous.first_baseline() == slot.raw_first_baseline &&
            before == slot.raw_first_baseline
          ) {
          continue
        }
      }
      levels[depth - 1].set(slot.parent, ())
    }
  }
  solved_roots.sort_by(fn(a, b) { a.0 - b.0 })
}

///|
/// Incrementally computes layout for the tree rooted at `root_id` under
/// `(available_width, available_height)` with optional physical pixel-grid
/// alignment (`scale_factor`). Solves dirty roots and updates ancestors when
/// a boundary's exported baseline changes. Work also depends on tree depth,
/// candidate sorting, container passes and visibility or scale changes.
/// Tag-only edits reuse committed frames. All Removes precede all Upserts.
///
/// At the end of the compute, `measurer.release(id)` reports each final local
/// retirement. Host reclamation must wait for commit and all other consumers.
pub fn LayoutTree::compute_incremental(
  self : LayoutTree,
  root_id : @geom.LayoutNodeId,
  available_width : @style.AvailableSpace,
  available_height : @style.AvailableSpace,
  solver : &ChildSolver,
  measurer : &@text.TextMeasurer,
  scale_factor? : Double,
) -> ComputeResult {
  self.frame_seq = self.frame_seq + 1
  let norm_scale : Double? = match scale_factor {
    Some(sf) => @geom.try_positive_finite(sf)
    None => None
  }
  let scale_changed = self.last_scale_factor != norm_scale

  // 1. Handle invalid/dead root_id: hide abandoned previous root & detached nodes
  if !self.is_alive(root_id) {
    if self.last_root_id is Some(old_root) && self.is_alive(old_root) {
      self.hide_subtree_idx(old_root.index())
    }
    if !self.detached_committed.is_empty() {
      let detached = self.detached_committed.copy()
      self.detached_committed.clear()
      for cand_id in detached {
        if self.is_alive(cand_id) {
          self.hide_subtree_idx(cand_id.index())
        }
      }
    }
    self.clear_dirty_roots_queue()
    self.last_root_id = None
    self.last_root_input = None
    self.last_scale_factor = norm_scale
    return self.finalize_patches_and_retirements([], measurer, 0, 0, 0)
  }

  let root_idx = root_id.index()
  let root_changed = match self.last_root_id {
    Some(prev_root) => prev_root != root_id
    None => true
  }

  // 2. Root switch cleanup (B-02(3), N-06): hide abandoned old_root subtree
  if self.last_root_id is Some(old_root) &&
    old_root != root_id &&
    self.is_alive(old_root) {
    if !self.is_visible_under_root_idx(old_root.index(), root_idx) {
      self.hide_subtree_except_idx(old_root.index(), root_idx)
    }
  }

  // 3. Detached / reparented committed nodes cleanup (B-02(2), N-03)
  if !self.detached_committed.is_empty() {
    let detached = self.detached_committed.copy()
    self.detached_committed.clear()
    for cand_id in detached {
      if !self.is_alive(cand_id) {
        continue
      }
      let c_idx = cand_id.index()
      if !self.is_visible_under_root_idx(c_idx, root_idx) {
        // A detached ancestor may still contain the new visible root.
        self.hide_subtree_except_idx(c_idx, root_idx)
      }
    }
  }

  let root_input = LayoutInput::new(
    run_mode=PerformLayout,
    sizing_mode=InherentSize,
    known_width=None,
    known_height=None,
    parent_width=available_width.into_option(),
    parent_height=available_height.into_option(),
    available_width~,
    available_height~,
  )

  // 4. Display::None root short-circuit
  if self.slots[root_idx].style.display() == @style.Display::None {
    self.hide_subtree_idx(root_idx)
    self.clear_dirty_roots_queue()
    self.last_root_id = Some(root_id)
    self.last_root_input = Some(root_input)
    self.last_scale_factor = norm_scale
    return self.finalize_patches_and_retirements([], measurer, 0, 0, 0)
  }

  let root_input_changed = self.last_root_input != Some(root_input)
  let root_slot = self.slots[root_idx]
  let need_full_root_solve = root_changed ||
    root_input_changed ||
    !root_slot.has_committed_frame ||
    root_slot.style_dirty ||
    root_slot.self_dirty ||
    root_slot.has_dirty_descendant ||
    root_slot.in_dirty_roots

  let ctx = LayoutContext::new(self, solver, measurer)
  let solved_roots : Array[(Int32, Int32)] = []

  if need_full_root_solve || !self.dirty_roots.is_empty() {
    let raw_dirty = self.dirty_roots.copy()
    self.dirty_roots.clear()

    // Phase A: Collect all visible candidate roots (including `root_idx` when
    // `need_full_root_solve` is true and every live visible `dirty_roots`
    // entry), promoting any boundary that lost eligibility upward while
    // clearing `LayoutCache` along the promotion path (N-04).
    let candidates : Array[(Int32, Int32)] = []
    let in_candidates : Map[Int32, Unit] = Map([])
    if need_full_root_solve {
      in_candidates.set(root_idx, ())
      candidates.push((0, root_idx))
    }
    for cand_id in raw_dirty {
      if !self.is_alive(cand_id) {
        continue
      }
      let b_idx = cand_id.index()
      self.slots[b_idx].in_dirty_roots = false
      match self.depth_under_root_idx(b_idx, root_idx) {
        None => continue
        Some(b_depth) =>
          if b_idx == root_idx ||
            (
              self.is_relayout_boundary_idx(b_idx) &&
              !self.slots[b_idx].style_dirty
            ) {
            if !in_candidates.contains(b_idx) {
              in_candidates.set(b_idx, ())
              candidates.push((b_depth, b_idx))
            }
          } else {
            let mut cur = self.slots[b_idx].parent
            let mut target = root_idx
            while cur != NO_NODE {
              let c_slot = self.slots[cur]
              c_slot.has_dirty_descendant = true
              c_slot.layout_cache.clear()
              if cur == root_idx ||
                (self.is_relayout_boundary_idx(cur) && !c_slot.style_dirty) {
                target = cur
                break
              }
              cur = c_slot.parent
            }
            if !in_candidates.contains(target) {
              if self.depth_under_root_idx(target, root_idx) is Some(t_depth) {
                in_candidates.set(target, ())
                candidates.push((t_depth, target))
              }
            }
          }
      }
    }

    // Phase B: Sort candidates shallowest-first (top-down by depth under
    // `root_idx`). Solving ancestors first guarantees:
    // - If an ancestor's solve penetrates and solves a deeper boundary (e.g.,
    //   direct child boundary or cache-missed intermediate), the deeper
    //   boundary gets `last_solved_frame == self.frame_seq` and is skipped
    //   in this pass. A changed baseline can still affect its ancestors.
    // - If a clean intermediate container between ancestor and deeper boundary
    //   lawfully hits `LayoutCache`, the deeper boundary remains dirty and
    //   unsolved, so it is solved cleanly when reached (closes DEF-02).
    candidates.sort_by(fn(a, b) {
      let (da, ia) = a
      let (db, ib) = b
      if da != db {
        da - db
      } else {
        ia - ib
      }
    })

    // Phase C: Solve each non-redundant visible candidate top-down.
    for pair in candidates {
      let (_, b_idx) = pair
      let b_slot = self.slots[b_idx]
      if !b_slot.alive || self.depth_under_root_idx(b_idx, root_idx) is None {
        continue
      }
      if b_idx == root_idx {
        if b_slot.last_solved_frame == self.frame_seq {
          continue
        }
        if root_slot.raw_x != 0.0 || root_slot.raw_y != 0.0 {
          root_slot.raw_x = 0.0
          root_slot.raw_y = 0.0
          root_slot.pos_dirty_frame = self.frame_seq
        }
        ignore(ctx.compute_node_idx(root_idx, root_input))
        solved_roots.push((0, root_idx))
      } else {
        if b_slot.last_solved_frame == self.frame_seq {
          continue
        }
        if !b_slot.style_dirty &&
          !b_slot.self_dirty &&
          !b_slot.has_dirty_descendant {
          continue
        }
        match b_slot.last_layout_input {
          Some(saved_input) => {
            ignore(ctx.compute_node_idx(b_idx, saved_input))
            solved_roots.push(pair)
          }
          None =>
            if self.slots[root_idx].last_solved_frame != self.frame_seq {
              if root_slot.raw_x != 0.0 || root_slot.raw_y != 0.0 {
                root_slot.raw_x = 0.0
                root_slot.raw_y = 0.0
                root_slot.pos_dirty_frame = self.frame_seq
              }
              ignore(ctx.compute_node_idx(root_idx, root_input))
              solved_roots.push((0, root_idx))
            }
        }
      }
    }
    // Phase D: Resolve exported baseline changes before emitting patches.
    self.refresh_baselines(ctx, root_idx, root_input, candidates, solved_roots)
  }

  // 5. Commit phase (B-01 full-tree realignment on scale_factor switch, or
  // shallowest-first deduplicated local subtree commit otherwise).
  let upserts : Array[@geom.LayoutPatch] = []
  if scale_changed {
    self.commit_subtree_idx(
      root_idx,
      @geom.Point::zero(),
      norm_scale,
      true,
      upserts,
    )
  } else {
    for (_, b_idx) in solved_roots {
      let b_slot = self.slots[b_idx]
      if !b_slot.alive ||
        b_slot.last_committed_frame == self.frame_seq ||
        self.depth_under_root_idx(b_idx, root_idx) is None {
        continue
      }
      let origin = self.compute_parent_origin_idx(b_idx, root_idx)
      self.commit_subtree_idx(b_idx, origin, norm_scale, false, upserts)
    }
  }

  self.last_root_id = Some(root_id)
  self.last_root_input = Some(root_input)
  self.last_scale_factor = norm_scale

  self.finalize_patches_and_retirements(
    upserts,
    measurer,
    ctx.visited_nodes,
    ctx.layout_cache_hits,
    ctx.text_measure_calls,
  )
}
