// Records a captioned walkthrough of the live PEACE app as timestamped JPEG frames (CDP screencast).
const { chromium } = require('playwright');
const fs = require('fs'), path = require('path');
const OUT = path.join(__dirname, 'frames'); fs.rmSync(OUT, { recursive: true, force: true }); fs.mkdirSync(OUT);
const URL = process.env.PEACE_URL || 'https://ldbotto.github.io/peace-tool/';

const OVERLAY = `
(()=>{ if (window.__ov) return;
  const css = document.createElement('style'); css.textContent = \`
  #ov-cap{position:fixed;left:50%;bottom:40px;transform:translateX(-50%);max-width:1560px;width:max-content;background:rgba(18,28,36,.92);color:#fff;
    font:500 31px/1.4 system-ui,-apple-system,"Segoe UI",Roboto,Arial,sans-serif;padding:20px 38px;border-radius:16px;z-index:2147483000;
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
  #ov-cur.click::after{content:"";position:absolute;left:-18px;top:-18px;width:36px;height:36px;border-radius:50%;border:4px solid #c26a2b;animation:ovp .5s ease-out}
  @keyframes ovp{from{transform:scale(.3);opacity:1}to{transform:scale(1.6);opacity:0}}
  #ov-hl{position:fixed;z-index:2147482900;border:4px solid #c26a2b;border-radius:14px;box-shadow:0 0 0 9999px rgba(10,20,28,.28);opacity:0;transition:all .5s;pointer-events:none}
  #ov-hl.on{opacity:1}\`;
  document.documentElement.appendChild(css);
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
})();`;

(async () => {
  const b = await chromium.launch();
  const ctx = await b.newContext({ viewport: { width: 1920, height: 1080 }, deviceScaleFactor: 1, colorScheme: 'light' });
  await ctx.grantPermissions(['clipboard-read', 'clipboard-write'], { origin: new globalThis.URL(URL).origin });
  const p = await ctx.newPage();
  await p.goto(URL); await p.evaluate(() => localStorage.clear()); await p.goto(URL);
  await p.evaluate(() => { document.body.style.zoom = '1.5'; navigator.clipboard.writeText = () => Promise.resolve(); });
  await p.evaluate(OVERLAY);
  const cdp = await ctx.newCDPSession(p); const frames = [];
  cdp.on('Page.screencastFrame', async f => {
    const n = frames.length; fs.writeFileSync(path.join(OUT, `f${String(n).padStart(5, '0')}.jpg`), Buffer.from(f.data, 'base64'));
    frames.push(f.metadata.timestamp); try { await cdp.send('Page.screencastFrameAck', { sessionId: f.sessionId }); } catch (e) {}
  });
  const CAPS = [];
  const ov = (fn, ...a) => { if (fn === 'cap' || fn === 'card') CAPS.push([Date.now() / 1000, fn, a[0] || '']); return p.evaluate(([fn, a]) => window.__ov[fn](...a), [fn, a]); };
  const wait = ms => p.waitForTimeout(ms);
  const rect = sel => p.evaluate(s => { const r = document.querySelector(s).getBoundingClientRect(); return {x:r.left,y:r.top,width:r.width,height:r.height}; }, sel);
  const center = async sel => { const r = await rect(sel); return [r.x + r.width / 2, r.y + r.height / 2]; };
  const moveTo = async sel => { const [x, y] = await center(sel); await ov('cur', x, y); await wait(800); };
  const click = async sel => { await moveTo(sel); await ov('click'); await p.evaluate(s => { const e = document.querySelector(s); if (/INPUT|TEXTAREA|SELECT/.test(e.tagName)) e.focus(); e.click(); }, sel); await wait(500); };
  const tab = async t => { await click(`#tabbtn-${t}`); await p.evaluate(() => scrollTo(0, 0)); await wait(400); };
  const scrollTo = async (sel, block = 'start', off = 0) => {
    await p.evaluate(([s, blk, off]) => { const e = document.querySelector(s); const r = e.getBoundingClientRect();
      const y = blk === 'center' ? r.top + scrollY - (innerHeight - r.height) / 2 : r.top + scrollY - off; window.scrollTo({ top: y, behavior: 'smooth' }); }, [sel, block, off]);
    await wait(1100); };
  const say = async (h, ms) => { await ov('cap', h); await wait(ms); };

  await ov('cur', 1980, 1140);
  await ov('card', `<h1>PEACE</h1><div class="sub">Population Estimates of Attributable Fraction for Congenital Conditions Everywhere</div>
    <div class="q">How many adverse pregnancy outcomes in a population are attributable to maternal smoking, diabetes and obesity, and how many could be prevented?</div>`);
  await wait(300);
  await cdp.send('Page.startScreencast', { format: 'jpeg', quality: 92, maxWidth: 1920, maxHeight: 1080, everyNthFrame: 1 });
  await wait(6000);
  await ov('card', '');
  await wait(900);

  // 1. Start
  await say('PEACE is a free web tool for public health programmes, researchers and birth defect registries. It runs in the browser: nothing to install.', 5200);
  await say('It combines <b>published relative risks</b> with <b>your local data</b> on births, outcomes and exposures.', 4600);

  // 2. Inputs
  await ov('cap', ''); await ov('step', 'Step 1 · Your population');
  await tab('inputs');
  await say('Start by describing your population: a name and the number of births.', 1200);
  await click('#in-region'); await p.keyboard.type('Example region', { delay: 70 });
  await click('#in-births'); await p.evaluate(() => { const e = document.getElementById('in-births'); e.select(); }); await p.keyboard.press('Backspace'); await p.keyboard.type('250000', { delay: 110 });
  await p.keyboard.press('Tab'); await wait(1800);
  await scrollTo('.rf-table', 'start', 135); await ov('hl', '.rf-table');
  await say('Enter how common each risk factor is among pregnant women. The defaults are illustrative values from the literature; <b>ⓘ</b> shows each source.', 5600);
  await ov('hl', ''); await scrollTo('#btn-paste', 'start', 180); await ov('hl', '#btn-paste');
  await moveTo('#btn-paste');
  await say('Then enter how often each outcome occurs, per 10,000 births. Values can be <b>pasted from a spreadsheet</b> or uploaded as a CSV file.', 5600);
  await ov('hl', '');
  await say('Out-of-range values are flagged as you type. Inputs are saved in your browser, and can be saved to a file.', 4200);

  // 3. Results
  await ov('cap', ''); await ov('step', 'Step 2 · Results');
  await tab('results'); await wait(400);
  await ov('hl', '#kpis');
  await say('Results are shown for one risk factor at a time, here smoking in pregnancy.', 4000);
  await ov('hl', ''); await scrollTo('#chart', 'start', 210); await ov('hl', '#chart');
  await say('For each outcome: the <b>attributable fraction</b>, the share of cases attributable to the risk factor, with a 95% uncertainty interval.', 5600);
  await ov('hl', ''); await click('#metric-seg button[data-m=att]'); await ov('hl', '#chart');
  await say('Switch to the <b>number of cases</b> attributable to the risk factor in your population.', 4600);
  await ov('hl', '');
  await click('#rf-seg button[data-rf=diabetes]'); await wait(300);
  await say('Choose another risk factor: pre-gestational diabetes,', 2800);
  await click('#rf-seg button[data-rf=obesity]');
  await say('or obesity before pregnancy.', 2600);
  await click('#rf-seg button[data-rf=smoking]');

  // 4. Prevention
  await ov('cap', ''); await ov('step', 'Prevention scenario');
  await scrollTo('.slider-row', 'center'); await ov('hl', '.slider-row', 10);
  await say('What if an intervention reduced exposure? Move the slider to set a reduction.', 3000);
  const [sx, sy] = await center('#red-slider'); const box = await rect('#red-slider');
  await ov('cur', box.x + 12, sy); await wait(800);
  for (let v = 0; v <= 30; v++) {
    await p.evaluate(v => { const s = document.getElementById('red-slider'); s.value = v; s.dispatchEvent(new Event('input')); }, v);
    await ov('cur', box.x + 12 + (box.width - 24) * v / 100, sy); await wait(70);
  }
  await wait(600); await ov('hl', ''); await scrollTo('#chart', 'start', 210); await ov('hl', '#chart');
  await say('The <b style="color:#f0a46c">orange</b> figures show the cases that could be avoided if exposure fell by 30%.', 5400);
  await say('This is a best case: it assumes women who stop being exposed have the risk of women never exposed.', 4800);
  await ov('hl', '');

  // 5. Compare
  await ov('cap', ''); await ov('step', 'Compare risk factors');
  await tab('compare'); await wait(300);
  await say('Compare smoking, diabetes and obesity side by side, outcome by outcome.', 5000);

  // 5b. Formula sandbox
  await ov('cap', ''); await ov('step', 'Formula sandbox');
  await tab('explore'); await wait(400);
  await scrollTo('.xp-grid', 'start', 170); await wait(600); await ov('hl', '#xp-cards', 8);
  await say('<b>Explore the formulas</b> is a sandbox: four standard formulas for the attributable fraction, side by side.', 3000);
  await ov('hl', ''); await wait(300);
  { const b = await rect('#xp-p'); const y = b.y + b.height / 2;
    const from = await p.evaluate(() => +document.getElementById('xp-p').value);
    await ov('cur', b.x + 12 + (b.width - 24) * from / 100, y); await wait(800);
    for (let v = from; v <= 40; v += 1) {
      await p.evaluate(v => { const s = document.getElementById('xp-p'); s.value = v; s.dispatchEvent(new Event('input', { bubbles: true })); }, v);
      await ov('cur', b.x + 12 + (b.width - 24) * v / 100, y); await wait(60); } }
  await say('Move the sliders and watch how the fraction responds to how common the exposure is and how strong the association.', 3800);
  await p.evaluate(() => window.scrollTo({ top: 0, behavior: 'smooth' })); await wait(900);
  await click('#xp-scen [data-s=orcommon]'); await ov('hl', '#xp-explain', 6);
  await say('Worked examples show one idea at a time, such as why an odds ratio overstates the effect when the outcome is common.', 5600);
  await ov('hl', '');

  // 6. Odds ratios
  await ov('cap', ''); await ov('step', 'Evidence');
  await tab('ors'); await wait(400);
  await say('Every odds ratio shows its source. You can replace any value with better local evidence.', 5000);
  await click('#tab-ors button[data-rf=diabetes]'); await wait(300);
  const badge = '#or-table .upd';
  if (await p.locator(badge).count()) { await scrollTo(badge, 'center'); await ov('hl', badge, 4); }
  await say('Values corrected or added since the original workbook are marked, with the reason.', 4800);
  await ov('hl', '');
  await tab('limits'); await wait(300);
  await say('The estimates assume causal effects and transferable relative risks. <b>Interpreting the estimates</b> explains the limits.', 5400);

  // 7. Share and report
  await ov('cap', ''); await ov('step', 'Share and report');
  await tab('results'); await wait(300);
  await click('#rf-seg button[data-rf=smoking]'); await wait(300);
  await click('#tab-results [data-share]'); await wait(300); await ov('hl', '#share-bar', 4);
  await say('Share your exact inputs with a link: it opens PEACE with the same values.', 5000);
  await ov('hl', ''); await p.evaluate(() => { const c = document.querySelector('#share-bar [data-close]'); c && c.click(); });
  await moveTo('#btn-report'); await ov('click');
  await say('Or create a <b>one-page report</b> with inputs, results, uncertainty, methods and citation, to print or save as PDF.', 1600);
  await ov('step', '');
  await p.evaluate(() => { PEACE.buildReport(); document.body.classList.add('print-report');
    const s = document.createElement('style'); s.id = 'rp-show'; s.textContent = '@media print{html,body.print-report{background:#d9dee3!important} body.print-report #report{background:#fff;width:210mm;min-height:297mm;margin:14px auto;padding:11mm 12mm;box-shadow:0 6px 30px rgba(0,0,0,.25);transform-origin:top center}}'; document.head.appendChild(s); scrollTo(0, 0); });
  await p.emulateMedia({ media: 'print' }); await wait(2600);
  await p.evaluate(() => window.scrollTo({ top: 780, behavior: 'smooth' })); await wait(3200);
  await ov('cap', ''); await wait(500); await p.emulateMedia({ media: 'screen' }); await p.evaluate(() => { document.body.classList.remove('print-report'); document.getElementById('rp-show').remove(); });

  // 8. Close
  await ov('card', `<h1>PEACE</h1><div class="sub">Free to use in any browser</div><div class="url">ldbotto.github.io/peace-tool</div>
    <div class="sm">Botto LD, Mastroiacovo P. PEACE: Population Estimates of Attributable Fraction for Congenital Conditions Everywhere [web application].<br>International Center on Birth Defects (ICBD), ICBDSR; 2027.</div>`);
  await wait(6500); const tEnd = Date.now() / 1000;
  await cdp.send('Page.stopScreencast'); await wait(300);
  fs.writeFileSync(path.join(__dirname, 'frames.json'), JSON.stringify(frames)); fs.writeFileSync(path.join(__dirname, 'caps.json'), JSON.stringify(CAPS)); fs.writeFileSync(path.join(__dirname, 'end.json'), JSON.stringify(tEnd));
  console.log(frames.length, 'frames,', (frames[frames.length - 1] - frames[0]).toFixed(1), 's');
  await b.close();
})();
