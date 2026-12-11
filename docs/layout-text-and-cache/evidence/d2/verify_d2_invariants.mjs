// Reproducible d2 verification script for B-01 (D-05 disjoint retirement ledger),
// B-02 (D-04/D-06 tolerance consistency across 0..1e8 and boundary jitters),
// and B-03 (D-04 exact-equality repeat hit on width/height overflow & critical band).

const DBL_EPSILON = Number.EPSILON; // 2.220446049250313e-16
const LINE_H = 20.0;

function cacheTol(a, b) {
  return Math.max(1.0e-7, 16.0 * DBL_EPSILON * Math.max(Math.abs(a), Math.abs(b), 1.0));
}

function wrapTol(limit) {
  return Math.max(1.0e-6, 64.0 * DBL_EPSILON * Math.max(Math.abs(limit), 1.0));
}

function widthCompatible(entryReqW, entryActualW, reqW) {
  if (entryReqW.kind === 'MaxContent') {
    if (reqW.kind === 'MaxContent') return true;
    if (reqW.kind === 'Definite') {
      return entryActualW <= reqW.value + cacheTol(entryActualW, reqW.value);
    }
    return false;
  }
  if (entryReqW.kind === 'MinContent') {
    return reqW.kind === 'MinContent';
  }
  // Definite(w_prev): strict equality OR containment with NO upward slack above w_prev
  if (reqW.kind === 'Definite') {
    return (
      reqW.value === entryReqW.value ||
      (reqW.value <= entryReqW.value &&
        entryActualW <= reqW.value + cacheTol(entryActualW, reqW.value))
    );
  }
  return false;
}

function heightCompatible(entryReqH, entryActualH, reqH) {
  if (entryReqH.kind === 'MaxContent') {
    if (reqH.kind === 'MaxContent') return true;
    if (reqH.kind === 'Definite') {
      return entryActualH <= reqH.value + cacheTol(entryActualH, reqH.value);
    }
    return false;
  }
  if (entryReqH.kind === 'MinContent') {
    return reqH.kind === 'MinContent';
  }
  // Definite(h_prev): strict equality OR containment with NO upward slack above h_prev
  if (reqH.kind === 'Definite') {
    return (
      reqH.value === entryReqH.value ||
      (reqH.value <= entryReqH.value &&
        entryActualH <= reqH.value + cacheTol(entryActualH, reqH.value))
    );
  }
  return false;
}

function measureGreedy(text, availW, availH, opts = {}) {
  const { maxLines = null, charW = 8.0, noWrap = false, clampHeight = true } = opts;
  const tokens = text.split(/( )/).filter((t) => t.length > 0);
  const lines = [];
  if (availW.kind === 'MaxContent' || noWrap) {
    lines.push(tokens.join(''));
  } else if (availW.kind === 'MinContent') {
    for (const t of tokens) {
      if (t === ' ') continue;
      lines.push(t);
    }
  } else {
    const maxW = availW.value;
    const wtol = wrapTol(maxW);
    let cur = '';
    let curW = 0;
    for (const t of tokens) {
      const tw = t.length * charW;
      if (cur.length === 0) {
        if (t === ' ') continue;
        cur = t;
        curW = tw;
      } else if (curW + tw <= maxW + wtol) {
        cur += t;
        curW += tw;
      } else {
        lines.push(cur);
        if (t === ' ') {
          cur = '';
          curW = 0;
        } else {
          cur = t;
          curW = tw;
        }
      }
    }
    if (cur.length > 0) lines.push(cur);
  }
  let clipped = lines;
  if (maxLines !== null && clipped.length > maxLines) {
    clipped = clipped.slice(0, maxLines);
  }
  if (clampHeight && availH.kind === 'Definite') {
    const htol = wrapTol(availH.value);
    const maxByH = Math.max(0, Math.floor((availH.value + htol) / LINE_H));
    if (clipped.length > maxByH) clipped = clipped.slice(0, maxByH);
  }
  const w = clipped.reduce((m, l) => Math.max(m, l.length * charW), 0.0);
  const h = clipped.length * LINE_H;
  return { w, h, lineCount: clipped.length };
}

class MiniLruCache {
  constructor(capacity = 8) {
    this.capacity = capacity;
    this.maxSlot = null;
    this.minSlot = null;
    this.definiteSlots = [];
    this.measureCalls = 0;
  }
  measure(availW, availH, fn) {
    if (availW.kind === 'MinContent') {
      if (
        this.minSlot &&
        heightCompatible(this.minSlot.reqH, this.minSlot.res.h, availH)
      ) {
        return this.minSlot.res;
      }
      this.measureCalls++;
      const res = fn(availW, availH);
      this.minSlot = { reqW: availW, reqH: availH, res };
      return res;
    }
    if (availW.kind === 'MaxContent') {
      if (
        this.maxSlot &&
        heightCompatible(this.maxSlot.reqH, this.maxSlot.res.h, availH)
      ) {
        return this.maxSlot.res;
      }
      this.measureCalls++;
      const res = fn(availW, availH);
      this.maxSlot = { reqW: availW, reqH: availH, res };
      return res;
    }
    if (
      this.maxSlot &&
      widthCompatible(this.maxSlot.reqW, this.maxSlot.res.w, availW) &&
      heightCompatible(this.maxSlot.reqH, this.maxSlot.res.h, availH)
    ) {
      return this.maxSlot.res;
    }
    for (let i = this.definiteSlots.length - 1; i >= 0; i--) {
      const e = this.definiteSlots[i];
      if (
        widthCompatible(e.reqW, e.res.w, availW) &&
        heightCompatible(e.reqH, e.res.h, availH)
      ) {
        // Move to MRU end
        this.definiteSlots.splice(i, 1);
        this.definiteSlots.push(e);
        return e.res;
      }
    }
    this.measureCalls++;
    const res = fn(availW, availH);
    if (this.definiteSlots.length >= this.capacity) {
      this.definiteSlots.shift();
    }
    this.definiteSlots.push({ reqW: availW, reqH: availH, res });
    return res;
  }
}

// =========================================================================
// PART 1: B-02 Verification (1e6/1e7 scale + wrap boundary jitter + 3 CE)
// =========================================================================
console.log('=== PART 1: B-02 Tolerance & Containment Verification ===');
for (const scale of [100, 1e5, 1e6, 2e6, 1e7, 1e8]) {
  const ct = cacheTol(scale, scale);
  const wt = wrapTol(scale);
  const rejects0001 = !(scale <= scale - 0.001 + ct);
  const ordered = ct <= wt;
  console.log(
    `scale=${scale}: cacheTol=${ct.toExponential(3)}, wrapTol=${wt.toExponential(3)}, cacheTol<=wrapTol=${ordered}, rejects_0.001px=${rejects0001}`,
  );
  if (!rejects0001 || !ordered) throw new Error(`Scale check failed at ${scale}`);
}

const textHW = 'hello world';
const maxHW = measureGreedy(textHW, { kind: 'MaxContent' }, { kind: 'MaxContent' });
const wCrit = maxHW.w - wrapTol(maxHW.w);
const jitterWidths = [
  maxHW.w,
  maxHW.w - 1e-12,
  maxHW.w - 1e-9,
  maxHW.w - 1e-7,
  maxHW.w - 5e-7,
  wCrit + 1e-8,
  wCrit + 1e-10,
  wCrit - 1e-10,
  wCrit - 1e-8,
  maxHW.w - 1e-5,
  maxHW.w - 1e-3,
];

let jitterChecks = 0;
let jitterMismatches = 0;
for (const wReq of jitterWidths) {
  const cold = measureGreedy(textHW, { kind: 'Definite', value: wReq }, { kind: 'MaxContent' });
  const hitFromMax = widthCompatible({ kind: 'MaxContent' }, maxHW.w, { kind: 'Definite', value: wReq });
  jitterChecks++;
  if (hitFromMax && (cold.w !== maxHW.w || cold.h !== maxHW.h || cold.lineCount !== maxHW.lineCount)) {
    jitterMismatches++;
  }
  for (const wReq2 of jitterWidths) {
    const cold2 = measureGreedy(textHW, { kind: 'Definite', value: wReq2 }, { kind: 'MaxContent' });
    const hitPair = widthCompatible({ kind: 'Definite', value: wReq }, cold.w, { kind: 'Definite', value: wReq2 });
    jitterChecks++;
    if (hitPair && (cold2.w !== cold.w || cold2.h !== cold.h || cold2.lineCount !== cold.lineCount)) {
      jitterMismatches++;
    }
  }
}

const bigCharW = 1.0e6;
const maxBig = measureGreedy(textHW, { kind: 'MaxContent' }, { kind: 'MaxContent' }, { charW: bigCharW });
const bigCrit = maxBig.w - wrapTol(maxBig.w);
const bigWidths = [
  maxBig.w,
  maxBig.w - 1e-8,
  maxBig.w - 1e-7,
  bigCrit + 1e-9,
  bigCrit - 1e-9,
  maxBig.w - 0.001,
  maxBig.w - 0.01,
  maxBig.w - 1.0,
];
let bigChecks = 0;
let bigMismatches = 0;
for (const w1 of bigWidths) {
  const cold1 = measureGreedy(textHW, { kind: 'Definite', value: w1 }, { kind: 'MaxContent' }, { charW: bigCharW });
  const hitMax = widthCompatible({ kind: 'MaxContent' }, maxBig.w, { kind: 'Definite', value: w1 });
  bigChecks++;
  if (hitMax && (cold1.w !== maxBig.w || cold1.h !== maxBig.h || cold1.lineCount !== maxBig.lineCount)) {
    bigMismatches++;
  }
  for (const w2 of bigWidths) {
    const cold2 = measureGreedy(textHW, { kind: 'Definite', value: w2 }, { kind: 'MaxContent' }, { charW: bigCharW });
    const hitPair = widthCompatible({ kind: 'Definite', value: w1 }, cold1.w, { kind: 'Definite', value: w2 });
    bigChecks++;
    if (hitPair && (cold2.w !== cold1.w || cold2.h !== cold1.h || cold2.lineCount !== cold1.lineCount)) {
      bigMismatches++;
    }
  }
}

const sampleText = 'hello world foo bar baz qux';
const maxC = measureGreedy(sampleText, { kind: 'MaxContent' }, { kind: 'MaxContent' });
let positiveChecks = 0;
let positiveMismatches = 0;
for (let w = maxC.w; w <= maxC.w + 200; w += 5.5) {
  const actual = measureGreedy(sampleText, { kind: 'Definite', value: w }, { kind: 'MaxContent' });
  const hit = widthCompatible({ kind: 'MaxContent' }, maxC.w, { kind: 'Definite', value: w });
  positiveChecks++;
  if (!hit || actual.w !== maxC.w || actual.h !== maxC.h || actual.lineCount !== maxC.lineCount) {
    positiveMismatches++;
  }
}
for (let wPrev = 40; wPrev <= 240; wPrev += 10) {
  const prevRes = measureGreedy(sampleText, { kind: 'Definite', value: wPrev }, { kind: 'MaxContent' });
  for (let wReq = prevRes.w; wReq <= wPrev; wReq += 2.5) {
    const reqRes = measureGreedy(sampleText, { kind: 'Definite', value: wReq }, { kind: 'MaxContent' });
    const hit = widthCompatible({ kind: 'Definite', value: wPrev }, prevRes.w, { kind: 'Definite', value: wReq });
    positiveChecks++;
    if (!hit || reqRes.w !== prevRes.w || reqRes.h !== prevRes.h || reqRes.lineCount !== prevRes.lineCount) {
      positiveMismatches++;
    }
  }
}

const ce1 = widthCompatible({ kind: 'MinContent' }, 40, { kind: 'Definite', value: 32 });
const ce2 = widthCompatible({ kind: 'Definite', value: 64 }, 40, { kind: 'Definite', value: 120 });
const ce3 = heightCompatible({ kind: 'MaxContent' }, 80, { kind: 'Definite', value: 20 });

console.log(`Jitter checks (w_max=88 & w_crit): ${jitterChecks}, mismatches: ${jitterMismatches}`);
console.log(`Large-scale 1.1e7 checks: ${bigChecks}, mismatches: ${bigMismatches}`);
console.log(`General containment checks: ${positiveChecks}, mismatches: ${positiveMismatches}`);
console.log(`Counterexamples: CE1(MinContent->Def)=${ce1}, CE2(max_lines widen)=${ce2}, CE3(tight height)=${ce3}`);
if (jitterMismatches || bigMismatches || positiveMismatches || ce1 || ce2 || ce3) {
  throw new Error('PART 1 FAILED');
}

// =========================================================================
// PART 2: B-03 Verification (Exact-repeat hits on overflow & critical band)
// =========================================================================
console.log('=== PART 2: B-03 Overflow & Critical-Band Repeat Hit Verification ===');
const b03Cases = [
  {
    name: 'Case 1 (Emoji w=16 in Definite(10))',
    w: { kind: 'Definite', value: 10 },
    h: { kind: 'MaxContent' },
    fn: (aw, ah) => measureGreedy('X', aw, ah, { charW: 16.0 }),
  },
  {
    name: 'Case 2 (NoWrap w=88 in Definite(50))',
    w: { kind: 'Definite', value: 50 },
    h: { kind: 'MaxContent' },
    fn: (aw, ah) => measureGreedy('hello world', aw, ah, { noWrap: true }),
  },
  {
    name: 'Case 3 (2-line D-06 unclipped h=40 in Definite(20))',
    w: { kind: 'Definite', value: 50 },
    h: { kind: 'Definite', value: 20 },
    fn: (aw, ah) => measureGreedy('hello world', aw, ah, { clampHeight: false }),
  },
  {
    name: 'Case 4 (Critical band w=88-5e-7 in [w_max-wrapTol, w_max-cacheTol])',
    w: { kind: 'Definite', value: 88.0 - 5.0e-7 },
    h: { kind: 'MaxContent' },
    fn: (aw, ah) => measureGreedy('hello world', aw, ah),
  },
];

for (const tc of b03Cases) {
  const c = new MiniLruCache(8);
  const cold = tc.fn(tc.w, tc.h);
  for (let i = 0; i < 8; i++) {
    const r = c.measure(tc.w, tc.h, tc.fn);
    if (r.w !== cold.w || r.h !== cold.h || r.lineCount !== cold.lineCount) {
      throw new Error(`Result mismatch in ${tc.name}`);
    }
  }
  console.log(
    `${tc.name}: repeats=8, measure_calls=${c.measureCalls} (expected 1), lru_slots=${c.definiteSlots.length} (expected 1)`,
  );
  if (c.measureCalls !== 1 || c.definiteSlots.length !== 1) {
    throw new Error(`B-03 failed on ${tc.name}`);
  }
}

// Verify zero upward slack still preserved on critical-band entry:
const critWidenHit = widthCompatible({ kind: 'Definite', value: 88.0 - 5.0e-7 }, 88.0, {
  kind: 'Definite',
  value: 88.0,
});
const overflowWidenHit = widthCompatible({ kind: 'Definite', value: 10.0 }, 16.0, {
  kind: 'Definite',
  value: 12.0,
});
const overflowHeightWidenHit = heightCompatible({ kind: 'Definite', value: 20.0 }, 40.0, {
  kind: 'Definite',
  value: 25.0,
});
console.log(
  `Zero upward slack checks: critWidenHit=${critWidenHit}, overflowWidenHit=${overflowWidenHit}, overflowHeightWidenHit=${overflowHeightWidenHit} (all expected false)`,
);
if (critWidenHit || overflowWidenHit || overflowHeightWidenHit) {
  throw new Error('Zero upward slack check failed');
}

// =========================================================================
// PART 3: B-01 Verification (Disjoint ref_counts & pending_set ledger)
// =========================================================================
console.log('=== PART 3: B-01 Disjoint Retirement Ledger Verification ===');
class DisjointLedger {
  constructor() {
    this.refCounts = new Map();
    this.pendingSet = new Set();
    this.pendingOrder = [];
    this.adopted = 0;
  }
  assertDisjoint() {
    for (const id of this.refCounts.keys()) {
      if (this.pendingSet.has(id)) throw new Error(`Disjointness violated for id=${id}`);
    }
  }
  retain(id) {
    if (id === 0) return;
    this.pendingSet.delete(id);
    this.refCounts.set(id, (this.refCounts.get(id) || 0) + 1);
    this.assertDisjoint();
  }
  decRef(id) {
    if (id === 0) return;
    const c = this.refCounts.get(id) || 0;
    if (c <= 1) {
      this.refCounts.delete(id);
      if (!this.pendingSet.has(id)) {
        this.pendingSet.add(id);
        this.pendingOrder.push(id);
      }
    } else {
      this.refCounts.set(id, c - 1);
    }
    this.assertDisjoint();
  }
  replaceSlot(oldId, newId) {
    this.retain(newId);
    this.decRef(oldId);
  }
  adopt(newId) {
    if (newId === this.adopted) return;
    const oldId = this.adopted;
    this.retain(newId);
    this.decRef(oldId);
    this.adopted = newId;
  }
  drainRetired() {
    const out = [];
    for (const id of this.pendingOrder) {
      if (this.pendingSet.has(id)) {
        this.pendingSet.delete(id);
        out.push(id);
      }
    }
    this.pendingOrder = [];
    return out;
  }
}

const active = new Set([1, 2]);
const released = new Set();
let earlyReleases = 0;
let doubleReleases = 0;
function hostRelease(id, adoptedId) {
  if (id === adoptedId) earlyReleases++;
  if (released.has(id)) {
    doubleReleases++;
    return;
  }
  active.delete(id);
  released.add(id);
}

const ledger = new DisjointLedger();
ledger.retain(1);
ledger.decRef(1);
ledger.adopt(1);
for (const id of ledger.drainRetired()) hostRelease(id, ledger.adopted);
if (!active.has(1) || earlyReleases !== 0 || doubleReleases !== 0) throw new Error('Scenario A failed');
ledger.retain(2);
ledger.replaceSlot(2, 2);
if (ledger.pendingSet.size !== 0 || ledger.refCounts.get(2) !== 1) throw new Error('Scenario B failed');
ledger.decRef(2);
ledger.retain(2);
ledger.decRef(2);
const drainedC = ledger.drainRetired();
if (drainedC.length !== 1 || drainedC[0] !== 2) throw new Error('Scenario C failed');
hostRelease(drainedC[0], ledger.adopted);
ledger.adopt(0);
for (const id of ledger.drainRetired()) hostRelease(id, ledger.adopted);
console.log(
  `DisjointLedger checks passed: active=${active.size}, released=${released.size}, earlyReleases=${earlyReleases}, doubleReleases=${doubleReleases}`,
);
if (active.size !== 0 || released.size !== 2 || earlyReleases !== 0 || doubleReleases !== 0) {
  throw new Error('PART 3 FAILED');
}
console.log('ALL D2 B-01, B-02 & B-03 INVARIANTS VERIFIED.');
