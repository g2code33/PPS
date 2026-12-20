#!/usr/bin/env node
/*
 * Logic check for preview_pps.html.
 *
 * The preview is the review instrument for the in-game HUD, so it must not be the
 * one artefact nobody checks. There is no browser in the build environment, so
 * this drives the preview's own code against a stub DOM and a recording canvas:
 * geometry has to be finite, the patient has to arrive, the panel has to gate on
 * the questions, V has to switch cameras, Esc has to pause, and the bar has to
 * show what the scenario record says.
 *
 * Usage:  node tools/preview/check_preview_logic.js
 * Exit:   0 = pass, 1 = fail.
 */

const fs = require('fs');
const path = require('path');

const root = path.resolve(__dirname, '..', '..');
const html = fs.readFileSync(path.join(root, 'preview_pps.html'), 'utf8');
const match = html.match(/<script>([\s\S]*)<\/script>/);
if (!match) {
  console.error('FAIL  preview_pps.html has no <script> block');
  process.exit(1);
}
const previewJs = match[1];

/* ------------------------------ stub DOM --------------------------------- */
const stubs = `
var fakePolys = [], fakeNan = false, fakeMinX = 1e9, fakeMaxX = -1e9, fakeMinY = 1e9, fakeMaxY = -1e9, fakeCur = [];
var fakeCtx = {
  setTransform(){}, fillRect(){}, beginPath(){ fakeCur = []; },
  moveTo(x,y){ fakeCur.push([x,y]); }, lineTo(x,y){ fakeCur.push([x,y]); },
  closePath(){ if (fakeCur.length){ fakePolys.push(fakeCur.slice());
    for (const p of fakeCur){ if (!isFinite(p[0]) || !isFinite(p[1])) fakeNan = true;
      fakeMinX = Math.min(fakeMinX,p[0]); fakeMaxX = Math.max(fakeMaxX,p[0]);
      fakeMinY = Math.min(fakeMinY,p[1]); fakeMaxY = Math.max(fakeMaxY,p[1]); } } },
  fill(){}, stroke(){}, ellipse(){}, createRadialGradient(){ return { addColorStop(){} } },
  set fillStyle(v){}, get fillStyle(){ return '' },
  set strokeStyle(v){}, get strokeStyle(){ return '' },
  set lineWidth(v){}, get lineWidth(){ return 1 }
};
function mkEl(id){
  const classes = new Set();
  const el = {
    id, children: [], textContent: '', _html: '', style: {}, disabled: false, title: '', tooltip_text: '',
    classList: { add: c=>classes.add(c), remove: c=>classes.delete(c),
      toggle: (c,on)=>{ on === undefined ? (classes.has(c) ? classes.delete(c) : classes.add(c)) : (on ? classes.add(c) : classes.delete(c)); },
      contains: c=>classes.has(c) },
    get className(){ return [...classes].join(' '); },
    set className(v){ classes.clear(); v.split(/\\s+/).filter(Boolean).forEach(c=>classes.add(c)); },
    get innerHTML(){ return el._html; },
    set innerHTML(v){ el._html = v; el.children = []; },
    appendChild(c){ el.children.push(c); return c; },
    insertAdjacentHTML(_pos, h){ el._html += h; },
    querySelector(sel){ el._q = el._q || {}; return el._q[sel] || (el._q[sel] = mkEl(sel)); },
    addEventListener(){}, scrollIntoView(){}, setPointerCapture(){}, releasePointerCapture(){},
    getBoundingClientRect(){ return { left: 0, top: 0 }; }, focus(){}
  };
  return el;
}
var fakeEls = {};
global.document = {
  getElementById(id){ return fakeEls[id] || (fakeEls[id] = mkEl(id)); },
  createElement(){ return mkEl('created'); }
};
global.window = { addEventListener(){}, devicePixelRatio: 1 };
var fakeCanvas = fakeEls['stage'] = mkEl('stage');
fakeCanvas.clientWidth = 1440; fakeCanvas.clientHeight = 900;
fakeCanvas.getContext = () => fakeCtx;
var fakeRaf = 0;
global.requestAnimationFrame = (fn) => { if (fakeRaf++ < 2) setImmediate(() => fn(performance.now() + 16)); };
var fakeClock = 0;
global.performance = { now: () => (fakeClock += 16) };
global.setTimeout = () => 0;
global.clearTimeout = () => {};
`;

/* ------------------------------- checks ---------------------------------- */
const checks = `
const report = [];
function check(name, cond, extra){ report.push((cond ? 'PASS' : 'FAIL') + '  ' + name + (extra ? '  ' + extra : '')); }

frame(performance.now());
check('3D: a frame paints polygons', fakePolys.length > 0, fakePolys.length + ' polys');
check('3D: no NaN vertices', !fakeNan);

for (let i = 0; i < 400; i++) update(0.05);
check('patient walks in and stops at the counter', state.patient.walking === false,
      '(' + state.patient.x.toFixed(2) + ', ' + state.patient.z.toFixed(2) + ')');
check('pharmacist is within talking range', canTalk(), distToPatient().toFixed(2) + ' m');

interact();
check('E opens the consultation on history', state.panelOpen && state.phase === 'history');
renderPanel();
check('assess is locked before the history is taken', fakeEls.panelFoot.querySelector('#toAssess').disabled === true);
ask(QUESTIONS[0]); ask(QUESTIONS[1]); ask(QUESTIONS[2]);
renderPanel();
check('three questions unlock assess', fakeEls.panelFoot.querySelector('#toAssess').disabled === false);

setPhase('dispense');
check('the shelf offers four medicines', SHELF.length === 4);
check('exactly one shelf answer is correct', SHELF.filter(d => d.correct).length === 1);
check('the antibiotic is marked unsafe', SHELF.find(d => d.id === 'amox').unsafe === true);

toggleCamera();
check('V switches to first person', cam.third === false);
check('the camera chip says so', fakeEls.camLabel.textContent === '1st Person');
toggleCamera();
check('V switches back', cam.third === true);

togglePause();
check('Esc opens the pause card', state.paused === true && fakeEls.scrim.classList.contains('show'));
togglePause();
check('Esc closes it', state.paused === false);

check('bar: mode', fakeEls.chipMode.textContent === 'Guided Practice');
check('bar: level', fakeEls.chipLevel.textContent === 'Level 100');
check('bar: scenario', fakeEls.chipScenario.textContent === 'An adult with a persistent headache');

resetScenario();
check('restart returns the patient to the door', state.patient.walking === true && state.asked.size === 0);

const failures = report.filter(r => r.startsWith('FAIL'));
console.log(report.join('\\n'));
console.log('\\n' + (failures.length ? 'RESULT: FAIL (' + failures.length + ')' : 'RESULT: PASS (' + report.length + ' checks)'));
if (failures.length) process.exitCode = 1;
`;

try {
  new Function(stubs + previewJs + checks)();
} catch (err) {
  console.error('FAIL  the preview threw: ' + err.message);
  process.exit(1);
}
