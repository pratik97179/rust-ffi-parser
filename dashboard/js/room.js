/** Draws one room of solid objects on a canvas and moves them between scenes. */
import { $, $$, calm, clamp } from './dom.js';
import { S } from './state.js';

const cv = $('#cv'),
  cx = cv.getContext('2d');
let W,
  H,
  tags = [];
/** How far the reader has turned the room, added to the camera of each scene. */
const view = { yaw: 0, pitch: 0 };
/** Runs before every frame. Returns true while it needs more frames. */
const hooks = { tick: () => false };
const INK = '#0B1017',
  RED = '#A3124A',
  AMB = '#FFC832';
const BR = {
  dart: [
    '#0175C2',
    '#3D9FDF',
    '#02569B',
    'rgb(176,210,236)',
    'rgb(214,232,246)',
    'rgb(134,180,216)',
  ],
  work: [
    '#00A79D',
    '#45CDC4',
    '#00766F',
    'rgb(168,222,218)',
    'rgb(208,240,237)',
    'rgb(122,196,190)',
  ],
  rust: [
    '#CE422B',
    '#E9765F',
    '#8F2A1A',
    'rgb(240,203,194)',
    'rgb(250,227,221)',
    'rgb(220,167,155)',
  ],
};
const ink3 = (s, on) =>
  on
    ? { fill: 'hue', col: BR[s], edge: BR[s][2] }
    : { fill: 'tint', col: BR[s] };
/* ---- camera. x right, y up, z away ---- */
const cam = {
    yaw: 0.62,
    pitch: 0.42,
    dist: 13,
    cy: 1.6,
    ox: 0,
    oy: 0,
    s: 1,
    flat: 0,
  },
  aim = { ...cam };
const proj = (x, y, z) => {
  const a = cam.yaw + view.yaw,
    c = Math.cos(a),
    s = Math.sin(a),
    X = x * c + z * s,
    Z = -x * s + z * c,
    cp = Math.cos(cam.pitch + view.pitch),
    sp = Math.sin(cam.pitch + view.pitch),
    Y = y - cam.cy,
    Y2 = Y * cp - Z * sp * -1 * -1,
    Z2 = Y * sp + Z * cp;
  const yy = Y * cp + Z * sp,
    zz = -Y * sp + Z * cp;
  const u = Math.min(W * (W < 760 ? 1.55 : 1), H * 1.5),
    f = (u * 0.92) / (cam.dist + zz * (1 - cam.flat));
  return [
    W / 2 + cam.ox + X * f * cam.s,
    H * 0.53 + cam.oy - yy * f * cam.s,
    zz,
    f * cam.s,
  ];
};
/* ---- solids keep their identity: each has an id and eases to its next place ---- */
let bnd = [0, 9999],
  solids = {},
  lines = [],
  floors = [];
const box = (id, x, y, z, w, h, d, o = {}) => ({
  id,
  x,
  y,
  z,
  w,
  h,
  d,
  a: 1,
  ...o,
});
const keep = (old, nw, put) => {
  put([
    ...nw.map((n, i) => {
      const o = old.filter((q) => !q.die)[i],
        c = { ...n, a: n.a && [...n.a], b: n.b && [...n.b], al: 0 };
      if (o) {
        c.al = o.al;
        if (n.a && o.a) {
          c.a = [...o.a];
          c.b = [...o.b];
        } else if (!n.a)
          for (const k of ['x0', 'x1', 'z0', 'z1', 'y']) c[k] = o[k] ?? n[k];
      }
      c.t = n;
      return c;
    }),
    ...old
      .filter((q) => !q.die)
      .slice(nw.length)
      .map((q) => ({ ...q, die: 1 })),
  ]);
};
const setScene = (q) => {
  const seen = new Set();
  q.boxes.forEach((b) => {
    seen.add(b.id);
    const o = solids[b.id];
    if (o) {
      o.t = b;
      o.fill = b.fill;
      o.edge = b.edge;
      o.lw = b.lw;
      o.dash = b.dash;
      o.die = 0;
      o.col = b.col;
      o.tone = b.tone;
    } else solids[b.id] = { ...b, h: b.h * 0.02, a: 0, t: b };
  });
  for (const k in solids)
    if (!seen.has(k)) {
      solids[k].die = 1;
      solids[k].t = { ...solids[k].t, a: 0, h: solids[k].t.h * 0.02 };
    }
  keep(lines, q.lines || [], (n) => (lines = n));
  keep(floors, q.floors || [], (n) => (floors = n));
  Object.assign(aim, q.cam);
  setTags(q.tags || []);
  fitScene(q);
  wake();
};
/* The scene is always framed inside the space the words leave free. */
let framed = null;
const refit = (turn) => {
  if (framed) fitScene(framed, turn);
};
const fitScene = (q, turn) => {
  framed = q;
  const keep = { ...cam },
    sp = view.yaw,
    sq = view.pitch,
    ph = W < 760;
  if (!turn) view.yaw = view.pitch = 0;
  if (!q.boxes.length) {
    bnd = [8, W - 8];
    Object.assign(aim, { s: 1, ox: 0, oy: 0 });
    view.yaw = sp;
    view.pitch = sq;
    return;
  }
  const R = ph
    ? [14, S.section === 'journal' ? 226 : 200, W - 14, H - 80]
    : [
        q.wide || 306,
        Math.max(
          128,
          $('#say').getBoundingClientRect().bottom +
            (S.section === 'journal' ? 62 : 28),
        ),
        W - $('#right').offsetWidth - 74,
        H - (S.section === 'measurements' ? 150 : 92),
      ];
  bnd = ph ? [8, W - 8] : [W < 1100 ? 216 : 276, R[2] + 40];
  let s = 1,
    ox = 0,
    oy = 0;
  for (let n = 0; n < 7; n++) {
    Object.assign(cam, aim, { s, ox, oy });
    const b = [1e9, 1e9, -1e9, -1e9],
      add = (x0, y0, x1, y1) => {
        b[0] = Math.min(b[0], x0);
        b[1] = Math.min(b[1], y0);
        b[2] = Math.max(b[2], x1);
        b[3] = Math.max(b[3], y1);
      };
    q.boxes.forEach((o) => {
      for (const i of [-1, 1])
        for (const j of [0, 1])
          for (const k of [-1, 1]) {
            const p = proj(
              o.x + (i * o.w) / 2,
              o.y + j * o.h,
              o.z + (k * o.d) / 2,
            );
            add(p[0], p[1], p[0], p[1]);
          }
    });
    (q.floors || []).forEach((f) =>
      [
        [f.x0, f.z0],
        [f.x1, f.z0],
        [f.x0, f.z1],
        [f.x1, f.z1],
      ].forEach(([x, z]) => {
        const p = proj(x, f.y, z);
        add(p[0], p[1], p[0], p[1]);
      }),
    );
    if (W < 1200) {
      b[0] -= 26;
      b[2] += 26;
      b[1] -= 44;
      b[3] += 24;
    } else
      tags.forEach((t) => {
        const p = proj(...t.at),
          x = p[0] - t.w * (t.ax ?? 0.5) + (t.dx || 0),
          y = p[1] - t.hh * (t.ay ?? 1) + (t.dy || 0);
        add(x, y, x + t.w, y + t.hh);
      });
    s *= clamp(
      Math.min((R[2] - R[0]) / (b[2] - b[0]), (R[3] - R[1]) / (b[3] - b[1])),
      0.5,
      1.6,
    );
    if (n % 2) {
      ox += (R[0] + R[2] - b[0] - b[2]) / 2;
      oy += (R[1] + R[3] - b[1] - b[3]) / 2;
    }
  }
  Object.assign(aim, { s, ox, oy });
  Object.assign(cam, keep);
  view.yaw = sp;
  view.pitch = sq;
};
const setTags = (t) => {
  const box = $('#tags');
  box.innerHTML = t
    .map((q, i) => `<div class="tag ${q.c || ''}" data-i="${i}">${q.h}</div>`)
    .join('');
  tags = t;
  $$('.tag', box).forEach((e, i) => {
    t[i].el = e;
    t[i].w = e.offsetWidth;
    t[i].hh = e.offsetHeight;
  });
};
const FC = [
    [0, 1, 2, 3],
    [4, 5, 6, 7],
    [0, 1, 5, 4],
    [2, 3, 7, 6],
    [1, 2, 6, 5],
    [0, 3, 7, 4],
  ],
  NM = [
    [0, 0, -1],
    [0, 0, 1],
    [0, -1, 0],
    [0, 1, 0],
    [1, 0, 0],
    [-1, 0, 0],
  ];
const hatch = (() => {
  const mk = (c, bg) => {
    const e = document.createElement('canvas');
    e.width = e.height = 16;
    const g = e.getContext('2d');
    if (bg) {
      g.fillStyle = bg;
      g.fillRect(0, 0, 16, 16);
    }
    g.strokeStyle = c;
    g.lineWidth = 2.4;
    g.beginPath();
    for (let i = -16; i < 32; i += 8) {
      g.moveTo(i, 16);
      g.lineTo(i + 16, 0);
    }
    g.stroke();
    return e;
  };
  return {
    ink: mk('rgba(11,16,23,.75)'),
    red: mk('rgba(163,18,74,.95)', 'rgba(255,255,255,.35)'),
  };
})();
const poly = (p) => {
  cx.beginPath();
  p.forEach((q, i) => (i ? cx.lineTo(q[0], q[1]) : cx.moveTo(q[0], q[1])));
  cx.closePath();
};
const drawBox = (b) => {
  if (b.a < 0.02) return;
  const x0 = b.x - b.w / 2,
    x1 = b.x + b.w / 2,
    z0 = b.z - b.d / 2,
    z1 = b.z + b.d / 2,
    y0 = b.y,
    y1 = b.y + Math.max(0.004, b.h),
    v = [
      [x0, y0, z0],
      [x1, y0, z0],
      [x1, y1, z0],
      [x0, y1, z0],
      [x0, y0, z1],
      [x1, y0, z1],
      [x1, y1, z1],
      [x0, y1, z1],
    ].map((p) => proj(...p));
  cx.globalAlpha = b.a;
  const area = (f) => {
    let s = 0;
    for (let i = 0; i < 4; i++) {
      const p = v[f[i]],
        q = v[f[(i + 1) % 4]];
      s += p[0] * q[1] - q[0] * p[1];
    }
    return s;
  };
  const fr = FC.map((f, i) => ({
      f,
      i,
      s: area(f) * [1, -1, -1, -1, 1, -1][i] * 1,
      z: f.reduce((a, k) => a + v[k][2], 0),
    })).sort((a, b) => b.z - a.z),
    front = fr.slice(3),
    back = fr.slice(0, 3);
  cx.lineJoin = 'round';
  const ink = b.edge || INK;
  front.forEach((q) => {
    poly(q.f.map((k) => v[k]));
    if (b.fill === 'ghost' || b.fill === 'wire') {
      cx.fillStyle =
        q.i === 3
          ? 'rgb(236,240,243)'
          : q.i > 3
            ? 'rgb(188,196,204)'
            : 'rgb(217,222,227)';
      cx.fill();
    }
    const top = q.i === 3,
      side = q.i > 3;
    if (b.fill === 'solid') {
      cx.fillStyle = top ? '#2B343E' : side ? '#05080C' : '#111820';
      cx.fill();
    } else if (b.fill === 'pale') {
      cx.fillStyle = top ? '#EEF1F3' : side ? '#C9CFD4' : '#DDE2E6';
      cx.fill();
    } else if (b.fill === 'glass') {
      cx.fillStyle = top
        ? 'rgb(238,241,244)'
        : side
          ? 'rgb(176,185,194)'
          : 'rgb(211,217,223)';
      cx.fill();
    } else if (b.fill === 'hatch' || b.fill === 'red') {
      cx.fillStyle = b.fill === 'red' ? '#EBD3DD' : top ? '#D4D9DD' : '#C2C8CE';
      cx.fill();
      cx.fillStyle = cx.createPattern(
        hatch[b.fill === 'red' ? 'red' : 'ink'],
        'repeat',
      );
      cx.fill();
    } else if (b.fill === 'tint') {
      cx.fillStyle = b.col[top ? 4 : side ? 5 : 3];
      cx.fill();
    } else if (b.fill === 'hue') {
      cx.fillStyle = b.col[top ? 1 : side ? 2 : 0];
      cx.fill();
    } else if (b.fill === 'alarm') {
      cx.fillStyle = top ? '#C64575' : side ? '#6F0B32' : RED;
      cx.fill();
    }
    cx.lineWidth = b.lw || 2.2;
    cx.strokeStyle = b.fill === 'solid' ? '#05080C' : ink;
    if (b.fill === 'solid') cx.lineWidth = 1;
    cx.setLineDash(b.dash ? [7, 6] : []);
    cx.stroke();
  });
  cx.setLineDash([]);
  cx.globalAlpha = 1;
};
const shadow = (b) => {
  if (b.a < 0.05 || b.y > 0.02 || b.fill === 'wire' || b.fill === 'ghost')
    return;
  const p = proj(b.x, 0, b.z),
    r = Math.hypot(b.w, b.d) * p[3] * 0.72;
  const g = cx.createRadialGradient(0, 0, 0, 0, 0, r);
  g.addColorStop(0, `rgba(20,30,40,${0.42 * b.a})`);
  g.addColorStop(1, 'rgba(20,30,40,0)');
  cx.save();
  cx.translate(p[0], p[1]);
  cx.scale(1, Math.max(0.05, Math.sin(cam.pitch + view.pitch)));
  cx.fillStyle = g;
  cx.fillRect(-r, -r, r * 2, r * 2);
  cx.restore();
};
const seg = (a, b, w, c, dash) => {
  const p = proj(...a),
    q = proj(...b);
  if (Math.min(p[2], q[2]) < -cam.dist * 0.8) return;
  cx.beginPath();
  cx.moveTo(p[0], p[1]);
  cx.lineTo(q[0], q[1]);
  cx.lineWidth = w;
  cx.strokeStyle = c;
  cx.setLineDash(dash || []);
  cx.stroke();
  cx.setLineDash([]);
};
let raf = 0;
const wake = () => {
  if (!raf) raf = requestAnimationFrame(tick);
};
const tick = () => {
  let mv = 0;
  const k = calm ? 1 : 0.15;
  for (const q in aim) {
    const d = aim[q] - cam[q];
    if (Math.abs(d) > 0.0008) {
      cam[q] += d * k;
      mv = 1;
    } else cam[q] = aim[q];
  }
  for (const id in solids) {
    const b = solids[id];
    if (b.w8 > performance.now()) {
      mv = 1;
      continue;
    }
    for (const p of ['x', 'y', 'z', 'w', 'h', 'd', 'a']) {
      const d = b.t[p] - b[p];
      if (Math.abs(d) > 0.002) {
        b[p] += d * k;
        mv = 1;
      } else b[p] = b.t[p];
    }
    if (b.die && b.a < 0.03) delete solids[id];
  }
  for (const l of [...lines, ...floors]) {
    const e = (l.die ? 0 : 1) - l.al;
    if (Math.abs(e) > 0.01) {
      l.al += e * k;
      mv = 1;
    } else l.al = l.die ? 0 : 1;
    if (l.die) continue;
    const go = (o, t, q) => {
      const d = t[q] - o[q];
      if (Math.abs(d) > 0.002) {
        o[q] += d * k;
        mv = 1;
      } else o[q] = t[q];
    };
    if (l.t.a)
      for (const e of ['a', 'b'])
        for (let i = 0; i < 3; i++) go(l[e], l.t[e], i);
    else for (const q of ['x0', 'x1', 'z0', 'z1', 'y']) go(l, l.t, q);
  }
  if (hooks.tick()) mv = 1;
  draw();
  raf = mv ? requestAnimationFrame(tick) : 0;
};
/* Blocks never intersect, so some axis always separates two of them. The one on the eye's side of that gap is in front. */
const eyeAt = () => {
  const w = cam.yaw + view.yaw,
    p = cam.pitch + view.pitch;
  return [
    cam.dist * Math.cos(p) * Math.sin(w),
    cam.cy + cam.dist * Math.sin(p),
    -cam.dist * Math.cos(p) * Math.cos(w),
  ];
};
const inOrder = (a) => {
  const e = eyeAt(),
    n = a.length,
    R = a.map(
      (b) =>
        b.r || [
          b.x - b.w / 2,
          b.x + b.w / 2,
          b.y,
          b.y + b.h,
          b.z - b.d / 2,
          b.z + b.d / 2,
        ],
    ),
    out = [],
    seen = new Uint8Array(n),
    E = 0.012;
  const behind = (A, B) => {
    for (let k = 0; k < 6; k += 2) {
      if (A[k + 1] <= B[k] + E) {
        if (e[k >> 1] >= B[k]) return 1;
        if (e[k >> 1] <= A[k + 1]) return 0;
      } else if (B[k + 1] <= A[k] + E) {
        if (e[k >> 1] <= B[k + 1]) return 1;
        if (e[k >> 1] >= A[k]) return 0;
      }
    }
    return 0;
  };
  const dep = R.map((r) =>
      Math.hypot(
        (r[0] + r[1]) / 2 - e[0],
        (r[2] + r[3]) / 2 - e[1],
        (r[4] + r[5]) / 2 - e[2],
      ),
    ),
    ord = [...a.keys()].sort((i, j) => dep[j] - dep[i]);
  const go = (i) => {
    if (seen[i]) return;
    seen[i] = 1;
    for (const j of ord) if (!seen[j] && behind(R[j], R[i])) go(j);
    out.push(a[i]);
  };
  ord.forEach(go);
  return out;
};
const draw = () => {
  cx.clearRect(0, 0, W, H);
  const g = cam.flat > 0.5 ? 0.05 : 0.16;
  if (cam.pitch > 0.06)
    for (let i = -30; i <= 30; i += 2)
      for (let j = -12; j < 30; j += 6) {
        seg([i, 0, j], [i, 0, j + 6], 1, `rgba(255,255,255,${g})`);
        if (i >= -12)
          for (const e of j < 24 ? [j, -j - 6] : [j])
            seg([e, 0, i], [e + 6, 0, i], 1, `rgba(255,255,255,${g})`);
      }
  const all = Object.values(solids);
  all.forEach(shadow);
  floors.forEach((f) => {
    const p = [
      [f.x0, f.y, f.z0],
      [f.x1, f.y, f.z0],
      [f.x1, f.y, f.z1],
      [f.x0, f.y, f.z1],
    ].map((q) => proj(...q));
    f._p = p;
  });
  const slab = (f) => {
    cx.globalAlpha = f.al ?? 1;
    poly(f._p);
    cx.fillStyle = f.fill || 'rgba(255,255,255,.16)';
    cx.fill();
    cx.lineWidth = f.lw || 1.2;
    cx.strokeStyle = f.edge || INK;
    cx.setLineDash(f.dash ? [7, 6] : []);
    cx.stroke();
    cx.setLineDash([]);
    cx.globalAlpha = 1;
  };
  floors.filter((f) => f.under).forEach(slab);
  lines
    .filter((l) => l.under)
    .forEach((l) => {
      cx.globalAlpha = l.al ?? 1;
      seg(l.a, l.b, l.w || 1.4, l.c || INK, l.dash);
      cx.globalAlpha = 1;
    });
  const cut = floors.filter((f) => !f.under && !f.die),
    cy = cut.length ? cut[0].y : 1e9;
  const lo = [],
    hi = [];
  all.forEach((b) => {
    if (b.y >= cy - 0.01) hi.push(b);
    else if (b.y + b.h > cy + 0.01) {
      lo.push({ ...b, h: cy - b.y });
      hi.push({ ...b, y: cy, h: b.y + b.h - cy });
    } else lo.push(b);
  });
  inOrder(lo).forEach(drawBox);
  cut.forEach(slab);
  inOrder(hi).forEach(drawBox);
  lines
    .filter((l) => !l.under)
    .forEach((l) => {
      cx.globalAlpha = l.al ?? 1;
      seg(l.a, l.b, l.w || 1.4, l.c || INK, l.dash);
      cx.globalAlpha = 1;
    });
  drawFaces();
  const kept = [];
  tags.forEach?.((t) => {
    if (t.alt) {
      const a = proj(...(t.a0 || ((t.a0 = t.at), (t.o0 = t.out), t.at))),
        b = proj(...t.alt[0]),
        far = t.byx ? b[0] > a[0] : b[2] < a[2];
      t.at = far ? t.alt[0] : t.a0;
      t.out = far ? t.alt[1] : t.o0;
    }
    const p = proj(...t.at);
    let ox = p[0] - t.w * (t.ax ?? 0.5) + (t.dx || 0),
      oy = p[1] - t.hh * (t.ay ?? 1) + (t.dy || 0);
    if (t.out) {
      const e = proj(...t.at.map((v, i) => v + t.out[i])),
        dx = e[0] - p[0],
        dy = e[1] - p[1],
        l = Math.hypot(dx, dy) || 1;
      ox = p[0] - t.w / 2 + (dx / l) * (t.w / 2 + 12);
      oy = p[1] - t.hh / 2 + (dy / l) * (t.hh / 2 + 9);
    }
    const x = clamp(ox, bnd[0], bnd[1] - t.w);
    let y = oy,
      hide = 0;
    const hit = () =>
        kept.find(
          (k) =>
            x < k[2] + 5 &&
            x + t.w > k[0] - 5 &&
            y < k[3] - 1 &&
            y + t.hh > k[1] + 1,
        ),
      must = t.must;
    let q,
      n = 0;
    while ((q = hit()) && n++ < 8) {
      if (must) y = q[1] - t.hh - 2;
      else {
        hide = 1;
        break;
      }
    }
    if (!hide) kept.push([x, y, x + t.w, y + t.hh]);
    t.el.style.visibility = hide ? 'hidden' : '';
    t.el.style.transform = `translate(${x.toFixed(1)}px,${y.toFixed(1)}px)`;
  });
};
/* ---- text that lies on a face: an element is mapped onto four projected corners ---- */
let faces = [],
  faceKey = '';
const fx = $('#fx');
const quad = (w, h, q) => {
  const [a, b, c, d] = q,
    x1 = b[0] - c[0],
    x2 = d[0] - c[0],
    x3 = a[0] - b[0] + c[0] - d[0],
    y1 = b[1] - c[1],
    y2 = d[1] - c[1],
    y3 = a[1] - b[1] + c[1] - d[1],
    D = x1 * y2 - x2 * y1,
    g = (x3 * y2 - x2 * y3) / D,
    k = (x1 * y3 - x3 * y1) / D;
  return [
    (b[0] - a[0] + g * b[0]) / w,
    (b[1] - a[1] + g * b[1]) / w,
    0,
    g / w,
    (d[0] - a[0] + k * d[0]) / h,
    (d[1] - a[1] + k * d[1]) / h,
    0,
    k / h,
    0,
    0,
    1,
    0,
    a[0],
    a[1],
    0,
    1,
  ];
};
const drawFaces = () =>
  faces.forEach((f) => {
    const b = solids[f.id],
      y1 = b ? b.y + b.h : f.y + f.h,
      o = b
        ? clamp((b.h / b.t.h - 0.6) / 0.4, 0, 1) * b.a
        : clamp((performance.now() - f.t0) / 300, 0, 1),
      x = b ? b.x - f.w / 2 : f.x,
      z = b ? b.z - b.d / 2 : f.z,
      p = [
        [x, y1],
        [x + f.w, y1],
        [x + f.w, y1 - f.h],
        [x, y1 - f.h],
      ].map(([u, v]) => proj(u, v, z));
    const ar =
      (p[1][0] - p[0][0]) * (p[3][1] - p[0][1]) -
      (p[3][0] - p[0][0]) * (p[1][1] - p[0][1]);
    f.el.style.opacity = ar < 40 ? 0 : o;
    if (ar >= 40)
      f.el.style.transform = `matrix3d(${quad(f.w * UP, f.h * UP, p)
        .map((v) => v.toFixed(7))
        .join()})`;
    if (!b && o < 1) wake();
  });
const UP = 96,
  setFaces = (a) => {
    a = a || [];
    const k = a.map((f) => f.id + f.h + f.w + f.c).join();
    if (k !== faceKey) {
      fx.innerHTML = a
        .map(
          (f) =>
            `<div class="fa ${f.c}" ${f.a || ''} style="width:${f.w * UP}px;height:${f.h * UP}px;--c:${f.col}">${f.html}</div>`,
        )
        .join('');
      const n = performance.now();
      a.forEach((f, i) => {
        const b = solids[f.id];
        if (b && b.a < 0.1 && !calm) b.w8 = n + f.wait;
        f.t0 = n + f.wait;
      });
    } else a.forEach((f, i) => (f.t0 = 0));
    faceKey = k;
    a.forEach((f, i) => (f.el = fx.children[i]));
    faces = a;
    wake();
  };
const resize = () => {
  W = innerWidth;
  H = innerHeight;
  const r = Math.min(2, devicePixelRatio || 1);
  cv.width = W * r;
  cv.height = H * r;
  cx.setTransform(r, 0, 0, r, 0, 0);
};
const ISO = { yaw: 0.62, pitch: 0.4, flat: 0 };
export {
  ISO,
  H,
  W,
  aim,
  box,
  cam,
  cv,
  draw,
  hooks,
  ink3,
  proj,
  refit,
  resize,
  setFaces,
  setScene,
  view,
  wake,
};
