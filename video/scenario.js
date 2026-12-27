// Runs inside the PEACE page: overlays (captions, pointer, highlights, cards) and the walkthrough itself.
// record.R injects it with window.__say = {id: {cap, dur}} from narration.json and the narration audio, and records the screen.
(()=>{ if (window.__ov) return;
  const css = document.createElement('style'); css.textContent = `*{scrollbar-width:none!important} .vid-card,#intro-link,.rp-link{display:none!important} .hero-grid{display:block!important} #share-bar input{filter:blur(4px)} #rng-smoking{visibility:hidden} dialog[open]{position:fixed;inset:0;margin:auto;z-index:2147482000;box-shadow:0 0 0 9999px rgba(0,0,0,.35)!important;height:fit-content} #ov-card .sm{display:block!important} .rp-in .ci{white-space:normal!important}
  #ov-cap{position:fixed;left:50%;bottom:40px;transform:translateX(-50%);max-width:1560px;width:max-content;background:rgba(18,28,36,.92);color:#fff;
    font:500 31px/1.4 system-ui,-apple-system,"Segoe UI",Roboto,Arial,sans-serif;padding:20px 38px;border-radius:16px;z-index:2147483640;
    box-shadow:0 8px 30px rgba(0,0,0,.25);opacity:0;transition:opacity .45s;text-align:center;pointer-events:none}
  #ov-cap b{color:#9fd6ea;font-weight:700} #ov-cap.on{opacity:1}
  #ov-step{position:fixed;right:36px;top:30px;background:#1f6f8b;color:#fff;font:700 22px system-ui,sans-serif;padding:10px 22px;border-radius:30px;z-index:2147483000;opacity:0;transition:opacity .4s;pointer-events:none}
  #ov-step.on{opacity:1}
  #ov-card{position:fixed;inset:0;z-index:2147483600;background:linear-gradient(135deg,#123c4c,#1f6f8b 60%,#2b86a6);color:#fff;display:flex;flex-direction:column;
    align-items:center;justify-content:center;text-align:center;padding:60px;opacity:0;transition:opacity .7s;pointer-events:none;font-family:system-ui,-apple-system,"Segoe UI",Roboto,Arial,sans-serif}
  #ov-card.on{opacity:1}
  #ov-card h1{font-size:96px;letter-spacing:.08em;margin:0 0 8px} #ov-card .sub{font-size:33px;opacity:.9;max-width:1350px;line-height:1.4}
  #ov-card .q{font-size:45px;font-weight:600;max-width:1470px;line-height:1.35;margin-top:34px} #ov-card .sm{font-size:25px;opacity:.85;margin-top:40px;max-width:1400px;line-height:1.5}
  #ov-card .url{margin-top:34px;font-size:39px;font-weight:700;background:rgba(255,255,255,.14);padding:15px 33px;border-radius:10px}
  #ov-cur{position:fixed;left:-60px;top:-60px;width:39px;height:39px;z-index:2147483500;pointer-events:none;transition:left .7s cubic-bezier(.4,0,.2,1),top .7s cubic-bezier(.4,0,.2,1)}
  #ov-cur.click::after{content:"";position:absolute;left:-18px;top:-18px;width:36px;height:36px;border-radius:50%;border:4px solid #c26a2b;animation:ovp .5s ease-out forwards}
  @keyframes ovp{from{transform:scale(.3);opacity:1}to{transform:scale(1.6);opacity:0}}
  #ov-hl{position:fixed;z-index:2147482900;border:4px solid #c26a2b;border-radius:14px;box-shadow:0 0 0 9999px rgba(10,20,28,.28);opacity:0;transition:all .5s;pointer-events:none}
  #ov-hl.on{opacity:1} html:has(dialog[open]) #ov-hl{box-shadow:none}`;
  document.documentElement.appendChild(css);
  HTMLDialogElement.prototype.showModal = HTMLDialogElement.prototype.show;   // so that captions stay on top of the evidence window
  const mk = (id, html='') => { const e=document.createElement('div'); e.id=id; e.innerHTML=html; document.documentElement.appendChild(e); return e; };
  mk('ov-cap'); mk('ov-step'); mk('ov-card'); mk('ov-hl');
  mk('ov-cur', '<svg viewBox="0 0 24 24" width="39" height="39"><path d="M3 2l7.5 19 2.6-7.9L21 10.5z" fill="#fff" stroke="#111" stroke-width="1.6" stroke-linejoin="round"/></svg>');
  window.__ov = {
    cap(h){ const c=document.getElementById('ov-cap'); if(!h){ c.classList.remove('on'); return; } c.innerHTML=h; c.classList.add('on'); },
    step(t){ const s=document.getElementById('ov-step'); if(!t){ s.classList.remove('on'); return; } s.textContent=t; s.classList.add('on'); },
    card(h){ const c=document.getElementById('ov-card'); if(!h){ c.classList.remove('on'); return; } c.innerHTML=h; c.classList.add('on'); },
    cur(x,y){ const c=document.getElementById('ov-cur'); c.style.left=x+'px'; c.style.top=y+'px'; },
    click(){ const c=document.getElementById('ov-cur'); c.classList.remove('click'); void c.offsetWidth; c.classList.add('click'); },
    hl(sel,pad=9){ const h=document.getElementById('ov-hl'); if(!sel){ h.classList.remove('on'); return; }
      const r=document.querySelector(sel).getBoundingClientRect(); Object.assign(h.style,{left:(r.left-pad)+'px',top:(r.top-pad)+'px',width:(r.width+2*pad)+'px',height:(r.height+2*pad)+'px'}); h.classList.add('on'); }
  };
})();
(async () => {
  const $ = s => document.querySelector(s), ov = window.__ov, wait = ms => new Promise(r => setTimeout(r, ms));
  const LOG = []; let free = 0;   // when the current sentence has been said
  const say = async (id, hold = 0) => { await done(); const s = window.__say[id]; LOG.push([id, Date.now() / 1000 + .15]); ov.cap(s.cap); free = Date.now() + 150 + s.dur * 1000 + 350; if (hold) await wait(hold); };
  const done = async (extra = 0) => { const ms = free - Date.now() + extra; if (ms > 0) await wait(ms); };
  const quiet = async (step) => { await done(150); ov.cap(''); ov.hl(''); if (step !== undefined) ov.step(step); };
  const rect = s => $(s).getBoundingClientRect(), mid = s => { const r = rect(s); return [r.left + r.width / 2, r.top + r.height / 2]; };
  const moveTo = async s => { ov.cur(...mid(s)); await wait(780); };
  const click = async s => { await moveTo(s); ov.click(); $(s).click(); await wait(350); };
  const tab = async t => { const s = `#tabbtn-${t}`; await click(s); scrollTo(0, 0); await wait(450); };
  const scrollY_ = async (s, off = 170) => { scrollTo({ top: rect(s).top + scrollY - off, behavior: 'smooth' }); await wait(850); };
  const centre = async s => { const r = rect(s); await scrollY_(s, Math.max(120, (innerHeight - 160 - r.height) / 2)); };
  const set = (s, v, type = 'change') => { $(s).value = v; $(s).dispatchEvent(new Event(type, { bubbles: true })); };
  const pick = async (s, v) => { await moveTo(s); ov.click(); set(s, v); await wait(200); };
  const slide = async (s, from, to, step, ms) => { const b = rect(s), x = v => b.left + 12 + (b.width - 24) * (v - $(s).min) / ($(s).max - $(s).min), y = b.top + b.height / 2;
    ov.cur(x(from), y); await wait(780); $('#ov-cur').style.transition = 'none';
    for (let v = from; step > 0 ? v <= to : v >= to; v += step) { set(s, v, 'input'); ov.cur(x(v), y); await wait(ms); } $('#ov-cur').style.transition = ''; };

  const park = () => ov.cur(1880, 900);
  // evidence window: highlight one line, found by its label
  const mark = async t => { document.querySelectorAll('#ov-row').forEach(e => e.removeAttribute('id')); const d = [...document.querySelectorAll('#ev-body dt')].find(e => e.textContent === t); if (!d) throw new Error('no line ' + t); d.nextElementSibling.id = 'ov-row'; d.nextElementSibling.scrollIntoView({ block: 'nearest' }); await wait(60); ov.hl('#ov-row', 8); };
  // title
  ov.cur(1980, 1140);
  ov.card(`<h1>PEACE</h1><div class="sub">Population Estimates of Attributable Fraction for Congenital Conditions Everywhere</div>
    <div class="q">How many birth defects and other adverse pregnancy outcomes are attributable to maternal smoking, diabetes, obesity or low folate, and how many could be prevented?</div>`);
  await wait(900); window.__peaceRec('start'); await wait(700);
  await say('title'); ov.cap(''); await done(900); ov.card(''); await wait(700);
  // start page
  await say('what'); await say('how'); await quiet('Start: choose a country');
  const type = async (s, v) => { await moveTo(s); ov.click(); const e = $(s); e.focus({ preventScroll: true }); e.value = ''; for (const c of v) { e.value += c; await wait(75); } e.dispatchEvent(new Event('input', { bubbles: true })); e.dispatchEvent(new Event('change', { bubbles: true })); e.blur(); await wait(250); };
  window.confirm = () => true;
  await say('begin', 700); ov.hl('.start-own', 6); await wait(2300); ov.hl('.start-ctry', 6); await moveTo('#home-country'); await wait(3600); ov.hl(''); await pick('#home-country', 'ITA'); await done();
  park(); ov.hl('.start-ctry', 6); await say('fill'); await done(); ov.hl('');
  await say('who', 100); await click('#home-done [data-check]'); await wait(300); await centre('#preset-obesity'); ov.hl('#preset-obesity', 8); await done(200); ov.hl('');
  scrollTo(0, 0); await wait(200); await tab('welcome'); await say('see', 100); await moveTo('#home-go'); await done(-300); ov.click(); $('#home-go').click(); scrollTo(0, 0); await wait(350); await quiet('Results');
  // results
  park(); ov.hl('#popline', 6); await say('whose'); await done(); ov.hl('#headline', 6); await say('main', 6400); ov.hl('.hl-part:nth-child(2)', 8); await done();
  ov.hl('.hl-part:nth-child(1)', 8); await say('rates', 9500); await moveTo('.hl-part [data-jump="out-filter"]'); await done(); ov.hl('');
  // the evidence behind a result
  const P2 = '.hl-part:nth-child(2) ';
  await say('evidence', 900); await click(P2 + '.hl-ev summary'); await wait(900); ov.hl(P2 + '.hl-ev', 8); await wait(1100); ov.hl(''); await click(P2 + '.src-btn'); park(); await wait(300);
  await mark('Number of studies'); await wait(2200); await mark('Confounding'); await wait(1900); await mark('Source'); await done(); ov.hl('');
  await say('differ', 3300); await mark('Estimate'); await wait(4300); await mark('Other estimate'); await done(400); ov.hl(''); await click('#ev-x'); await quiet();
  // the chart
  park(); await scrollY_('#chart-title', 130); await say('chart'); await done();
  await say('cases', 300); await click('#metric-seg button[data-m=att]'); await wait(900); await done(); ov.cap('');
  await scrollY_('#rf-seg', 230); await click('#rf-seg button[data-rf=obesity]'); await scrollY_('#chart-title', 130); park(); await wait(1200); await quiet('Prevention scenario');
  // prevention
  await say('reduce', 100); await scrollY_('#rf-seg', 230); await click('#rf-seg button[data-rf=smoking]'); await scrollY_('#chart-title', 130); await moveTo('#red-btns [data-red="25"]'); ov.click(); $('#red-btns [data-red="25"]').click(); ov.hl('.slider-row', 8); await done(); ov.hl('');
  park(); ov.hl('#red-out', 8); await say('orange', 5400); ov.hl(''); await scrollY_('#chart-legend', 130); await done(300);
  await scrollY_('#chart-title', 130); ov.hl('#red-out', 8); await say('best'); await quiet('Results');
  // the table
  await scrollY_('.convert-row', 130); ov.hl('.convert-row', 8); await say('convert', 4200); ov.hl(''); await scrollY_('#res-table', 100); await quiet('Your own data');
  // your own data, with an example
  ov.card('<div class="q" style="margin:0">Your own data</div>'); await wait(900); $('#btn-reset').click(); $('#red-btns [data-red="0"]').click(); $('#metric-seg button[data-m=paf]').click(); $('#tabbtn-welcome').click(); scrollTo(0, 0); await wait(300); ov.card(''); await wait(700);
  await say('own', 300); ov.hl('.start-own', 6); await wait(2300); ov.hl(''); await click('#home-own'); scrollTo(0, 0); await wait(200); await scrollY_('#in-country', 230); await pick('#in-country', 'ITA'); await type('#in-region', 'Example province'); await type('#in-births', '40,000'); await done(300);
  await scrollY_('.rf-table', 190); await say('survey', 300); await click('#rng-btn'); await scrollY_('.rf-table', 190); ov.hl('#rf-inputs tr.rf-vals', 6); await type('#rf-smoking-prev', '12'); await type('#rf-smoking-prevLo', '10'); await type('#rf-smoking-prevHi', '14'); await done(); ov.hl('');
  await centre('#in-more'); park(); await say('registry', 200); ov.hl('#in-more', 6); await wait(1500); ov.hl(''); await click('#in-more > summary'); await scrollY_('.out-tools', 330);
  { const g = $('#out-inputs button').getBoundingClientRect(); ov.cur(g.left + 40, g.top + 14); await wait(780); ov.click(); $('#out-inputs button').click(); await wait(500); }
  const sb = '#' + [...document.querySelectorAll('#out-inputs input')].find(e => /^Spina bifida/.test(e.getAttribute('aria-label'))).id;
  await type(sb, '6'); ov.hl(sb, 8); await done(); ov.hl('');
  await say('paste', 200); ov.hl('#btn-paste', 8); await moveTo('#btn-paste'); await done(); ov.hl('');
  await say('diabetes', 900); await centre('#preset-diabetes'); await pick('#preset-diabetes', [...$('#preset-diabetes').options].find(o => /^Europe/.test(o.text)).value); ov.hl('#preset-diabetes', 8); await quiet('Folic acid');
  // folic acid
  await tab('folate'); park(); await say('folate'); await done(); await say('coverage', 200); await centre('#fa-prev'); ov.hl('#fa-prev', 8); await type('#fa-prev', '11'); await wait(1300); ov.hl(''); await click('#fa-total');
  await centre('#fa-cov1'); await type('#fa-cov0', '20'); ov.hl('#fa-cov1', 8); await type('#fa-cov1', '70'); await done(); ov.hl(''); scrollTo({ top: 0, behavior: 'smooth' }); await wait(850); park(); ov.hl('#fa-kpis', 6); await wait(2600); await quiet('Compare risk factors');
  // compare
  await tab('compare'); park(); await scrollY_('#cmp-table', 110); await say('compare'); await done(); scrollTo({ top: 0, behavior: 'smooth' }); await wait(700); ov.hl('#tab-compare .panel p', 8); await say('add'); await quiet('Interpreting the estimates');
  // limits and evidence
  await tab('limits'); park(); await say('limits', 3500); scrollTo({ top: 500, behavior: 'smooth' }); await quiet('Odds ratios and sources');
  await tab('ors'); park(); await scrollY_('#ev-panel', 130); await say('ors', 2900); scrollTo({ top: 0, behavior: 'smooth' }); await wait(800); await moveTo('#or-edit summary'); ov.click(); $('#or-edit').open = true; await wait(500);
  if ($('#or-table .upd')) { await centre('#or-table .upd'); ov.hl('#or-table .upd', 5); park(); } await quiet('Learning center');
  // learning center
  await tab('explore'); await say('explore', 200); await scrollY_('.xp-grid', 170); await slide('#xp-p', +$('#xp-p').value, 40, 1, 45);
  await wait(300); scrollTo({ top: 0, behavior: 'smooth' }); await wait(800); await click('#xp-scen [data-s=orcommon]'); ov.hl('#xp-explain', 6); await done(1800); await quiet('Share and report');
  // share and report, for the country example
  $('#btn-reset').click(); set('#in-country', 'ITA'); await tab('results'); await say('share', 100); await click('#out-menu summary'); await wait(250); await click('#out-menu [data-share]'); await wait(250); ov.hl('#share-bar', 4); await done(400); ov.hl('');
  $('#share-bar [data-close]').click(); await wait(250); await say('report', 100); await moveTo('#btn-report'); ov.click(); await wait(350); ov.step(''); ov.cur(1980, 1140);
  PEACE.buildReport(); { const w = document.createTreeWalker($('#report'), 4); while (w.nextNode()) w.currentNode.data = w.currentNode.data.replace(/ ?Available at: \S+/, '').replace(/^\s*ldbotto\.github\.io\S*\s*$/, ''); } document.body.classList.add('print-report'); document.body.style.zoom = '1.35';
  // each report page as a sheet of paper; buildReport may have shrunk a page to fit
  document.querySelectorAll('#report .rp-page').forEach(p => { const z = +p.style.zoom || 1, mm = v => (v / z).toFixed(1) + 'mm'; Object.assign(p.style, { background: '#fff', width: mm(186), boxSizing: 'content-box', minHeight: mm(262), margin: mm(5) + ' auto', padding: mm(11) + ' ' + mm(12), boxShadow: '0 6px 30px rgba(0,0,0,.25)' }); });
  const css = document.createElement('style'); css.textContent = '@media print{html,body.print-report{background:#d9dee3!important}}'; document.head.appendChild(css);
  scrollTo(0, 0); window.__peaceRec('print'); await wait(4200); { const p = document.querySelectorAll('#report .rp-page')[1]; scrollTo({ top: p.getBoundingClientRect().top + scrollY - 20, behavior: 'smooth' }); } await done(1800); ov.cap(''); await wait(400);
  // phone
  ov.card(`<div style="display:flex;gap:130px;align-items:center"><div style="text-align:left"><h1>PEACE</h1><div class="sub" style="max-width:620px">On a computer, a tablet or a phone. Nothing to install.</div></div>
    <div style="width:410px;height:850px;border:14px solid #0d1b22;border-radius:46px;overflow:hidden;background:#fff;box-shadow:0 20px 60px rgba(0,0,0,.4)"><iframe id="ov-ph" src="${location.pathname}" style="width:382px;height:822px;border:0"></iframe></div></div>`);
  await wait(1300); window.__peaceRec('screen'); document.body.classList.remove('print-report'); document.body.style.zoom = '1.5'; css.remove();
  const ph = $('#ov-ph').contentWindow, pd = ph.document; pd.documentElement.style.scrollbarWidth = 'none'; await say('phone', 500);
  pd.querySelector('#tabbtn-results').click(); ph.scrollTo(0, 0); await wait(1500); ph.scrollTo({ top: pd.querySelector('#chart-title').getBoundingClientRect().top + ph.scrollY - 60, behavior: 'smooth' }); await done(1500); ov.cap('');
  // close: no web address, because it may change
  ov.card(''); await wait(80); ov.card(`<h1>PEACE</h1><div class="q" style="margin-top:14px">Published evidence and local data, in one free tool</div>
    <div class="sub" style="margin-top:26px;line-height:1.6">Attributable and avoidable cases, in numbers and charts<br>What-if scenarios for prevention<br>Transparent sources, methods and uncertainty</div>
    <div class="url">We welcome your feedback</div><div class="sm" style="margin:18px 0 90px">Contact details: About &amp; FAQ page</div>`);
  await wait(300); await say('bring'); await say('transparent'); await say('feedback'); await done(2200);
  window.__peaceRec(JSON.stringify({ end: Date.now() / 1000, log: LOG, errors: window.__errs || [] }));
})().catch(e => window.__peaceRec(JSON.stringify({ failed: String(e && e.stack || e) })));
