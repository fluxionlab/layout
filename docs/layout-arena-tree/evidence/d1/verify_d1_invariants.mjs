#!/usr/bin/env node
// Reproducible d1 minimal verification script closing B-01, B-02, B-03 for Q-04 (layout-arena-tree)

import assert from 'node:assert/strict';

function tryPositiveFinite(v) {
  return typeof v === 'number' && Number.isFinite(v) && v > 0 ? v : null;
}

function normalizeScaleFactor(sf) {
  return sf === null || sf === undefined ? null : tryPositiveFinite(sf);
}

function snapPx(v) {
  const r = Math.round(v);
  return r === 0 ? 0 : r;
}

function roundRect(ox, oy, rect, scale) {
  if (scale === null) return { ...rect };
  const px = snapPx(ox * scale);
  const py = snapPx(oy * scale);
  const l = snapPx((ox + rect.x) * scale);
  const r = snapPx((ox + (rect.x + rect.w)) * scale);
  const t = snapPx((oy + rect.y) * scale);
  const b = snapPx((oy + (rect.y + rect.h)) * scale);
  const rl = (l - px) / scale;
  const rr = (r - px) / scale;
  const rt = (t - py) / scale;
  const rb = (b - py) / scale;
  return { x: rl, y: rt, w: Math.max(0, rr - rl), h: Math.max(0, rb - rt) };
}

// Minimal model of the fixed D-05 / D-06 state machine
class FixedTreeModel {
  constructor() {
    this.nodes = [];
    this.nextShaped = 1;
    this.activeInMeasurer = new Set();
    this.releasedIds = [];
    this.lastRootId = null;
    this.lastScale = null;
    this.detachedCommitted = [];
    this.pendingRemoves = [];
    this.pendingRetired = new Set();
    this.pendingDrainNodes = new Set();
  }

  createNode(display = 'Flex', text = null) {
    const id = this.nodes.length;
    this.nodes.push({
      id,
      parent: -1,
      children: [],
      display,
      text,
      layoutCache: null,
      unrounded: { x: 0, y: 0, w: 0, h: 0, shapedId: 0 },
      committed: null,
      hasCommitted: false,
      lastParentOrigin: null,
      selfDirty: true,
      descDirty: false,
      // MeasureCache model
      mcSlots: [],
      mcMaxSlots: 1,
      mcRefs: new Map(),
      mcPending: new Set(),
      mcAdopted: 0,
    });
    return id;
  }

  mcRetain(n, sid) {
    if (sid === 0) return;
    n.mcPending.delete(sid);
    n.mcRefs.set(sid, (n.mcRefs.get(sid) || 0) + 1);
  }
  mcDecRef(n, sid) {
    if (sid === 0) return;
    const c = n.mcRefs.get(sid) || 0;
    if (c <= 1) {
      n.mcRefs.delete(sid);
      n.mcPending.add(sid);
      this.pendingDrainNodes.add(n.id);
    } else {
      n.mcRefs.set(sid, c - 1);
    }
  }
  mcMeasure(n, key, reuseSid = null) {
    const sid = reuseSid !== null ? reuseSid : this.nextShaped++;
    this.activeInMeasurer.add(sid);
    this.mcRetain(n, sid);
    if (n.mcSlots.length >= n.mcMaxSlots) {
      const ev = n.mcSlots.shift();
      this.mcDecRef(n, ev.sid);
    }
    n.mcSlots.push({ key, sid });
    return sid;
  }
  mcAdopt(n, sid) {
    if (sid === n.mcAdopted) return;
    const old = n.mcAdopted;
    this.mcRetain(n, sid);
    n.mcAdopted = sid;
    this.mcDecRef(n, old);
  }
  mcClearAll(n) {
    for (const s of n.mcSlots) this.mcDecRef(n, s.sid);
    n.mcSlots = [];
    this.mcAdopt(n, 0);
    for (const sid of n.mcPending) this.pendingRetired.add(sid);
    n.mcPending.clear();
  }

  propagateUp(start) {
    let cur = start;
    while (cur !== -1) {
      this.nodes[cur].layoutCache = null;
      this.nodes[cur].descDirty = true;
      cur = this.nodes[cur].parent;
    }
  }

  appendChild(p, c) {
    const cn = this.nodes[c];
    if (cn.parent !== -1) {
      const oldP = this.nodes[cn.parent];
      oldP.children = oldP.children.filter((x) => x !== c);
      this.propagateUp(oldP.id);
    }
    if (cn.hasCommitted) this.detachedCommitted.push(c);
    cn.parent = p;
    const pn = this.nodes[p];
    pn.children.push(c);
    this.propagateUp(p);
  }

  setDisplay(id, display) {
    const n = this.nodes[id];
    n.display = display;
    n.layoutCache = null;
    n.selfDirty = true;
    let cur = n.parent;
    while (cur !== -1) {
      this.nodes[cur].layoutCache = null;
      this.nodes[cur].descDirty = true;
      cur = this.nodes[cur].parent;
    }
  }

  clearText(id) {
    const n = this.nodes[id];
    n.text = null;
    for (const s of n.mcSlots) this.mcDecRef(n, s.sid);
    n.mcSlots = [];
    n.layoutCache = null;
    n.selfDirty = true;
    let cur = n.parent;
    while (cur !== -1) {
      this.nodes[cur].layoutCache = null;
      this.nodes[cur].descDirty = true;
      cur = this.nodes[cur].parent;
    }
  }

  isVisibleUnderRoot(id, rootId) {
    let cur = id;
    let underRoot = false;
    while (cur !== -1) {
      if (this.nodes[cur].display === 'None') return false;
      if (cur === rootId) underRoot = true;
      cur = this.nodes[cur].parent;
    }
    return underRoot;
  }

  hideSubtree(startId) {
    const stack = [startId];
    while (stack.length > 0) {
      const id = stack.pop();
      const n = this.nodes[id];
      n.layoutCache = null;
      n.selfDirty = false;
      n.descDirty = false;
      if (n.hasCommitted) {
        this.pendingRemoves.push(id);
        n.hasCommitted = false;
        n.committed = null;
        n.lastParentOrigin = null;
      }
      this.mcClearAll(n);
      for (const ch of n.children) stack.push(ch);
    }
  }

  solveNode(id, x, y, w, h, stats) {
    const n = this.nodes[id];
    if (n.display === 'None') {
      this.hideSubtree(id);
      return;
    }
    if (!n.selfDirty && !n.descDirty && n.layoutCache !== null) {
      stats.cacheHits++;
      n.unrounded = { ...n.unrounded, x, y };
      return;
    }
    stats.visited++;
    let shapedId = 0;
    if (n.children.length === 0 && n.text !== null) {
      // Simulate probe eviction + PerformLayout adopting the same/new shaped id
      shapedId = this.mcMeasure(n, 'final');
      this.mcAdopt(n, shapedId);
    } else {
      // Non-text leaf or container (including text leaf converted to container!)
      if (n.mcAdopted !== 0 || n.mcSlots.length > 0) {
        this.mcClearAll(n);
      }
      let cx = 0;
      for (const ch of n.children) {
        const cn = this.nodes[ch];
        if (cn.display === 'None') {
          if (cn.hasCommitted || cn.selfDirty || cn.descDirty) this.hideSubtree(ch);
          continue;
        }
        this.solveNode(ch, cx, 0, 33.333333333333336, 10.333333333333334, stats);
        cx += 33.333333333333336;
      }
    }
    n.unrounded = { x, y, w, h, shapedId };
    n.layoutCache = { w, h, shapedId };
    n.selfDirty = false;
    n.descDirty = false;
  }

  commitSubtree(id, parentOrigin, normScale, forceRealign, upserts) {
    const n = this.nodes[id];
    if (n.display === 'None') return;
    const originChanged =
      n.lastParentOrigin === null ||
      n.lastParentOrigin.x !== parentOrigin.x ||
      n.lastParentOrigin.y !== parentOrigin.y;
    n.lastParentOrigin = { ...parentOrigin };
    const alignedRect = roundRect(parentOrigin.x, parentOrigin.y, n.unrounded, normScale);
    const frame = { ...alignedRect, shapedId: n.unrounded.shapedId };
    if (
      !n.hasCommitted ||
      JSON.stringify(n.committed) !== JSON.stringify(frame)
    ) {
      n.committed = frame;
      n.hasCommitted = true;
      upserts.push({ id, frame });
    }
    const childOrigin = {
      x: parentOrigin.x + n.unrounded.x,
      y: parentOrigin.y + n.unrounded.y,
    };
    for (const ch of n.children) {
      if (this.nodes[ch].display === 'None') continue;
      if (forceRealign || (originChanged && normScale !== null) || !this.nodes[ch].hasCommitted || this.nodes[ch].committed?.shapedId !== this.nodes[ch].unrounded.shapedId) {
        this.commitSubtree(ch, childOrigin, normScale, forceRealign, upserts);
      } else {
        // Still recurse if child itself was solved (for simplicity in model, check unrounded diff)
        const chAligned = roundRect(childOrigin.x, childOrigin.y, this.nodes[ch].unrounded, normScale);
        const chFrame = { ...chAligned, shapedId: this.nodes[ch].unrounded.shapedId };
        if (JSON.stringify(this.nodes[ch].committed) !== JSON.stringify(chFrame)) {
          this.commitSubtree(ch, childOrigin, normScale, false, upserts);
        }
      }
    }
  }

  computeIncremental(rootId, scaleFactor = null) {
    const normScale = normalizeScaleFactor(scaleFactor);
    const scaleChanged = this.lastScale !== normScale;
    const stats = { visited: 0, cacheHits: 0 };

    // B-02(3): root switch hides abandoned old_root subtree
    if (this.lastRootId !== null && this.lastRootId !== rootId) {
      if (!this.isVisibleUnderRoot(this.lastRootId, rootId)) {
        this.hideSubtree(this.lastRootId);
      }
    }
    // B-02(2): detached_committed checks reachability AND Display::None ancestors
    for (const d of this.detachedCommitted) {
      if (!this.isVisibleUnderRoot(d, rootId)) {
        this.hideSubtree(d);
      }
    }
    this.detachedCommitted = [];

    this.solveNode(rootId, 0, 10.3, 100, 20, stats);

    const upserts = [];
    this.commitSubtree(rootId, { x: 0, y: 0 }, normScale, scaleChanged, upserts);

    // B-03: Deferred drain of MeasureCache retired IDs AFTER all measure/adopt calls finish
    for (const nid of this.pendingDrainNodes) {
      const n = this.nodes[nid];
      for (const sid of n.mcPending) this.pendingRetired.add(sid);
      n.mcPending.clear();
    }
    this.pendingDrainNodes.clear();

    for (const sid of this.pendingRetired) {
      assert.ok(this.activeInMeasurer.has(sid), `Invalid/double release of shapedId=${sid}`);
      this.activeInMeasurer.delete(sid);
      this.releasedIds.push(sid);
    }
    this.pendingRetired.clear();

    const removes = this.pendingRemoves.splice(0, this.pendingRemoves.length);
    this.lastRootId = rootId;
    this.lastScale = normScale;
    return { removes, upserts, stats };
  }
}

// ---- Test B-01: scale_factor transitions (1.0 -> 1.5 -> None -> NaN) on clean cached tree ----
{
  const t = new FixedTreeModel();
  const root = t.createNode('Flex');
  const c1 = t.createNode('Flex');
  const c2 = t.createNode('Flex');
  t.appendChild(root, c1);
  t.appendChild(root, c2);

  const f1 = t.computeIncremental(root, 1.0);
  assert.equal(f1.upserts.length, 3);
  const c1_1x = t.nodes[c1].committed;

  // Clean tree, switch 1.0 -> 1.5: zero solver visits, cache hit, yet committed frames update!
  const f2 = t.computeIncremental(root, 1.5);
  assert.equal(f2.stats.visited, 0);
  assert.equal(f2.stats.cacheHits, 1);
  const c1_15x = t.nodes[c1].committed;
  const c2_15x = t.nodes[c2].committed;
  assert.notDeepEqual(c1_1x, c1_15x);
  assert.equal(c1_15x.x + c1_15x.w, c2_15x.x, 'Gapless after 1.0->1.5 transition');

  // Switch 1.5 -> None: zero solver visits, frames restore unrounded values!
  const f3 = t.computeIncremental(root, null);
  assert.equal(f3.stats.visited, 0);
  assert.deepEqual(t.nodes[c1].committed, {
    x: 0, y: 0, w: 33.333333333333336, h: 10.333333333333334, shapedId: 0
  });

  // Switch None -> NaN (normalizes to None): zero upserts!
  const f4 = t.computeIncremental(root, Number.NaN);
  assert.equal(f4.upserts.length, 0);
}

// ---- Test B-02(1): Display::None -> Display::Flex clears hidden LayoutCache & re-measures ----
{
  const t = new FixedTreeModel();
  const root = t.createNode('Flex');
  const box = t.createNode('Flex');
  const leaf = t.createNode('Flex', 'hello');
  t.appendChild(root, box);
  t.appendChild(box, leaf);

  t.computeIncremental(root, null);
  const sid1 = t.nodes[leaf].committed.shapedId;
  assert.ok(t.activeInMeasurer.has(sid1));

  // Hide box -> removes box & leaf, releases sid1, clears leaf's LayoutCache
  t.setDisplay(box, 'None');
  const rHide = t.computeIncremental(root, null);
  assert.deepEqual(rHide.removes.sort(), [box, leaf].sort());
  assert.equal(t.activeInMeasurer.size, 0);
  assert.equal(t.nodes[leaf].layoutCache, null);

  // Restore box -> leaf MUST re-solve, re-measure new sid2, and emit Upsert!
  t.setDisplay(box, 'Flex');
  const rShow = t.computeIncremental(root, null);
  const upsertedIds = rShow.upserts.map((u) => u.id);
  assert.ok(upsertedIds.includes(box));
  assert.ok(upsertedIds.includes(leaf));
  const sid2 = t.nodes[leaf].committed.shapedId;
  assert.notEqual(sid2, sid1);
  assert.ok(t.activeInMeasurer.has(sid2));
}

// ---- Test B-02(2): Reparent committed visible leaf into already-Display::None container ----
{
  const t = new FixedTreeModel();
  const root = t.createNode('Flex');
  const hiddenBox = t.createNode('None');
  const visLeaf = t.createNode('Flex', 'visible');
  t.appendChild(root, hiddenBox);
  t.appendChild(root, visLeaf);

  t.computeIncremental(root, null);
  assert.equal(t.nodes[hiddenBox].hasCommitted, false);
  assert.equal(t.nodes[visLeaf].hasCommitted, true);
  assert.equal(t.activeInMeasurer.size, 1);

  t.appendChild(hiddenBox, visLeaf);
  const r = t.computeIncremental(root, null);
  assert.deepEqual(r.removes, [visLeaf]);
  assert.equal(t.nodes[visLeaf].hasCommitted, false);
  assert.equal(t.activeInMeasurer.size, 0);
}

// ---- Test B-02(3): Root switch hides abandoned old root subtree ----
{
  const t = new FixedTreeModel();
  const rootA = t.createNode('Flex');
  const leafA = t.createNode('Flex', 'A');
  t.appendChild(rootA, leafA);
  const rootB = t.createNode('Flex');
  const leafB = t.createNode('Flex', 'B');
  t.appendChild(rootB, leafB);

  t.computeIncremental(rootA, null);
  assert.equal(t.activeInMeasurer.size, 1);
  const rSwitch = t.computeIncremental(rootB, null);
  assert.deepEqual(rSwitch.removes.sort(), [rootA, leafA].sort());
  assert.deepEqual(rSwitch.upserts.map((u) => u.id).sort(), [rootB, leafB].sort());
  assert.equal(t.activeInMeasurer.size, 1);
  assert.ok(t.activeInMeasurer.has(t.nodes[leafB].committed.shapedId));
}

// ---- Test B-03(1): Probe eviction followed by same-frame adopt(S1) revokes retirement (zero early release) ----
{
  const t = new FixedTreeModel();
  const leaf = t.createNode('Flex', 'probe-test');
  const n = t.nodes[leaf];
  const s1 = t.mcMeasure(n, 'probe1');
  const s2 = t.mcMeasure(n, 'probe2'); // evicts s1 into mcPending (NOT drained yet!)
  assert.ok(n.mcPending.has(s1));
  t.mcAdopt(n, s1); // revokes s1 from mcPending!
  assert.equal(n.mcPending.has(s1), false);
  // End-of-frame drain only releases items still in mcPending (none here, s1 is adopted & s2 is in slot!)
  for (const sid of n.mcPending) t.pendingRetired.add(sid);
  n.mcPending.clear();
  assert.equal(t.pendingRetired.has(s1), false);
  assert.ok(t.activeInMeasurer.has(s1));
}

// ---- Test B-03(2): Text leaf converted to container OR clearText releases old adopted ShapedTextId ----
{
  const t = new FixedTreeModel();
  const root = t.createNode('Flex');
  const node = t.createNode('Flex', 'becomes-container');
  t.appendChild(root, node);
  t.computeIncremental(root, null);
  const sid1 = t.nodes[node].committed.shapedId;
  assert.ok(t.activeInMeasurer.has(sid1));

  // Convert text leaf into container by appending a child
  const child = t.createNode('Flex');
  t.appendChild(node, child);
  t.computeIncremental(root, null);
  assert.equal(t.nodes[node].committed.shapedId, 0);
  assert.equal(t.activeInMeasurer.size, 0);

  // Also test clearText on a standalone text leaf
  const leaf2 = t.createNode('Flex', 'will-clear');
  t.appendChild(root, leaf2);
  t.computeIncremental(root, null);
  assert.equal(t.activeInMeasurer.size, 1);
  t.clearText(leaf2);
  t.computeIncremental(root, null);
  assert.equal(t.nodes[leaf2].committed.shapedId, 0);
  assert.equal(t.activeInMeasurer.size, 0);
}

console.log(JSON.stringify({
  status: 'PASS',
  verified: ['B-01', 'B-02(1)', 'B-02(2)', 'B-02(3)', 'B-03(1)', 'B-03(2)']
}, null, 2));
