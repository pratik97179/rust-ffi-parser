/** The decision folder: documents that rise from a pocket and can be opened. */
import { $, calm } from './dom.js';
import { DOCS, chosen, plural } from './data.js';
import { S as state } from './state.js';
import { H, W, view } from './room.js';
import { show } from './app.js';

const st = $('#fs'),
  d3 = $('#d3'),
  cl = (v, a, b) => Math.max(a, Math.min(b, v)),
  N = DOCS.length;
const PALE = ['#F3F5F6', '#E4E8EB', '#D8DDE1', '#CDD3D8', '#C3CAD0'];
let mode = 0,
  cur = -1,
  hov = -1,
  tilt = [0, 0],
  raf = 0,
  last = 0;
d3.innerHTML =
  '<div class="bk"></div>' +
  DOCS.map(
    (d, i) =>
      `<button class="sh" data-i="${i}" style="--p:${PALE[i % PALE.length]}" aria-expanded="false"><span class="tab">${d.question}<span class="dots" aria-hidden="true">${d.decisions.map((_, j) => `<i style="--c:var(--c${j})"></i>`).join('')}</span></span><span class="pg"><span class="big">${d.answer}</span><span class="why">${d.why}</span><span class="ls">${d.decisions.map((k, j) => `<span style="--c:var(--c${j})"><i></i><b>${chosen(k).name}${k.outcome === 'reverted' ? ', later undone' : ''}</b><em>${k.followed}</em></span>`).join('')}</span><span class="cue">See the options</span></span></button>`,
  )
    .reverse()
    .join('') +
  `<div class="fo"><div class="f"><b>Decisions</b><p>${plural(N, 'document')}, ${plural(
    DOCS.reduce((a, d) => a + d.decisions.length, 0),
    'decision',
  )}</p></div></div>`;
const sh = [...d3.querySelectorAll('.sh')].sort(
    (a, b) => a.dataset.i - b.dataset.i,
  ),
  fo = $('.fo'),
  bk = $('.bk'),
  TOP = 400;
const S = sh.map((e, i) => ({
    x: 0,
    y: TOP - 60 - i * 42,
    z: -14 - i * 34,
    rx: 0,
    ry: 0,
    o: 1,
  })),
  F = { y: 0, rx: -7 };
const lay = () => {
  sh.forEach((e, i) => {
    const t = e.querySelector('.tab');
    t.style.setProperty(
      '--x',
      innerWidth <= 760
        ? '0px'
        : (e.offsetWidth - t.offsetWidth) * [0, 1, 0.5, 0, 1][i % 5] + 'px',
    );
  });
};
const goal = (i) => {
  const s = S[i],
    on = i === cur && mode;
  if (!on)
    return {
      x: 0,
      y: TOP - 60 - i * 42 + F.y - (hov === i && s.z < 0 ? 20 : 0),
      z: -14 - i * 34,
      rx: 0,
      ry: 0,
      o: mode === 2 ? 0 : 1,
    };
  if (mode === 2)
    return { x: -Math.max(520, W * 0.6), y: 70, z: 60, rx: 0, ry: -14, o: 0 };
  return {
    x: 0,
    y: 70,
    z: s.y < 190 || s.z > 0 ? 60 : -14 - i * 34,
    rx: tilt[0],
    ry: tilt[1],
    o: 1,
  };
};
/* leaving: go behind the pocket first, then down into it */
const step = (t) => {
  const dt = Math.min(40, t - last || 16);
  last = t;
  let mv = 0;
  const ap = (o, k, v, r) => {
    const d = v - o[k];
    if (Math.abs(d) < (k === 'o' ? 0.004 : 0.03)) {
      o[k] = v;
      return;
    }
    o[k] = calm ? v : o[k] + d * (1 - Math.exp(-dt / r));
    mv = 1;
  };
  ap(F, 'y', mode === 2 ? 1000 : mode ? 385 : 0, mode ? 130 : 170);
  ap(F, 'rx', hov >= 0 && !mode ? -13 : -7, 110);
  S.forEach((s, i) => {
    const g = goal(i),
      back = !(i === cur && mode) && s.z > 0;
    for (const k in g) {
      if (back && k === 'y') continue;
      ap(
        s,
        k,
        g[k],
        k === 'rx' || k === 'ry'
          ? 90
          : k === 'z'
            ? back
              ? 60
              : 120
            : k === 'o'
              ? mode === 2
                ? 70
                : 110
              : k === 'x'
                ? 150
                : 130,
      );
    }
    if (back) mv = 1;
    const e = sh[i];
    e.style.transform = `translate3d(${s.x.toFixed(2)}px,${s.y.toFixed(2)}px,${s.z.toFixed(2)}px) rotateX(${s.rx.toFixed(2)}deg) rotateY(${s.ry.toFixed(2)}deg)`;
    e.style.opacity = s.o;
    e.style.visibility = s.o < 0.02 ? 'hidden' : '';
    e.style.filter =
      s.z > 0
        ? `drop-shadow(${(-s.ry * 1.4).toFixed(1)}px ${(26 + s.rx).toFixed(1)}px 22px rgb(11 16 23/${((s.z / 60) * 0.34).toFixed(2)}))`
        : '';
  });
  fo.style.transform = `translate3d(0,${TOP + F.y}px,0) rotateX(${F.rx}deg)`;
  bk.style.transform = `translate3d(0,${TOP - 60 - (N - 1) * 42 + 16 + F.y}px,-190px)`;
  raf = mv ? requestAnimationFrame(step) : 0;
};
const wake = () => {
  if (!raf) {
    last = performance.now();
    raf = requestAnimationFrame(step);
  }
};

let k = 1;
const fit = () => {
  const top = W < 760 ? 172 : 104;
  k = Math.min(1, (H - top) / (W < 760 ? 680 : 742));
  d3.parentElement.style.transform = `scale(${k})`;
  st.style.top = top + 'px';
  lay();
  wake();
};
const go = (m, i = state.document) => {
  const was = mode;
  view.yaw = view.pitch = 0;
  state.open = m;
  state.document = i;
  hov = -1;
  tilt = [0, 0];
  show();
  if (m < was && m) sh[i].focus({ preventScroll: true });
  else if (m === 2) $('[data-back]')?.focus({ preventScroll: true });
  else if (!m && was) sh[i].focus({ preventScroll: true });
};
const sync = () => {
  const on = state.section === 'decisions';
  st.classList.toggle('on', on);
  mode = state.open;
  cur = mode ? state.document : -1;
  sh.forEach((e, j) => {
    e.setAttribute('aria-expanded', mode > 0 && j === cur);
    e.tabIndex = mode === 2 ? -1 : 0;
  });
  if (on) wake();
};
d3.addEventListener('click', (e) => {
  const b = e.target.closest('.sh');
  if (!b || mode === 2) return;
  e.stopPropagation();
  const i = +b.dataset.i;
  go(mode === 1 && i === cur ? 2 : 1, i);
});
addEventListener('pointermove', (e) => {
  if (state.section !== 'decisions' || mode === 2) return;
  const b = e.target.closest?.('.sh');
  hov = b ? +b.dataset.i : -1;
  if (mode === 1 && e.pointerType === 'mouse' && !calm) {
    if (b && hov === cur) {
      const r = st.getBoundingClientRect(),
        x = (e.clientX - r.left - r.width / 2) / ((b.offsetWidth * k) / 2),
        y =
          ((e.clientY - r.top) / k - 70 - b.offsetHeight / 2) /
          (b.offsetHeight / 2);
      tilt = [cl(-y, -1, 1) * 8, cl(x, -1, 1) * 11];
    } else tilt = [0, 0];
  }
  wake();
});
d3.addEventListener('focusin', (e) => {
  const b = e.target.closest('.sh');
  if (b?.matches(':focus-visible')) {
    hov = +b.dataset.i;
    wake();
  }
});
d3.addEventListener('focusout', () => {
  hov = -1;
  wake();
});
addEventListener('keydown', (e) => {
  if (e.key === 'Escape' && state.section === 'decisions' && mode) go(mode - 1);
});
document.fonts?.ready.then(lay);
export const folder = { go, sync, lay: fit };
