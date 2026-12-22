import { $, calm } from './dom.js';
/* ---- controls. Each pattern belongs to one kind of choice. Markup is morphed in place, so markers slide. ---- */
const at = (k, v, on, x = '') =>
  `data-set="${k}" data-val="${v}" aria-pressed="${on}" ${x}`;
/* a rail is a scale you travel along */
const rail = (key, stops, cur, label) =>
  `<div class="rail" data-rail="${key}" role="group" aria-label="${label}" style="--p:${stops[cur].p}"><i class="rl"></i><i class="th"></i>${stops.map((q, i) => `<button ${at(key, i, i === cur, q.x || '')} class="${q.c || ''}" style="--q:${q.p}${q.dc ? ';--dc:' + q.dc : ''}"><u></u><span>${q.n}</span><small>${q.m || ''}</small></button>`).join('')}</div>`;
const list = (key, cur, a) =>
  `<div class="list" style="--i:${cur}">${a.map((q, i) => `<button data-set="${key}" data-val="${i}" ${i === cur ? 'aria-current="true"' : ''}><span>${q[0]}</span>${q[1]}</button>`).join('')}</div>`;
const morph = (a, b) => {
  if (a.nodeType === 3) {
    if (a.data !== b.data) {
      a.data = b.data;
      const p = a.parentElement;
      if (!calm && p.closest('#right,#say') && !p.closest('button,select'))
        p.animate([{ opacity: 0.25 }, { opacity: 1 }], {
          duration: 240,
          easing: 'ease-out',
        });
    }
    return;
  }
  for (const q of [...a.attributes])
    if (!b.hasAttribute(q.name)) a.removeAttribute(q.name);
  for (const q of b.attributes)
    if (a.getAttribute(q.name) !== q.value) a.setAttribute(q.name, q.value);
  kids(a, b);
  if (a.tagName === 'SELECT') a.value = b.value;
};
const kids = (a, b) => {
  const x = [...a.childNodes],
    y = [...b.childNodes];
  y.forEach((n, i) => {
    const o = x[i];
    if (!o) a.append(n);
    else if (
      o.nodeName !== n.nodeName ||
      (o.nodeType === 1 &&
        (o.className.baseVal ?? o.className).split(' ')[0] !==
          (n.className.baseVal ?? n.className).split(' ')[0])
    )
      o.replaceWith(n);
    else morph(o, n);
  });
  x.slice(y.length).forEach((n) => n.remove());
};
const put = (sel, h) => {
  const e = $(sel),
    t = document.createElement('template');
  t.innerHTML = h;
  kids(e, t.content);
};
export { at, list, put, rail };
