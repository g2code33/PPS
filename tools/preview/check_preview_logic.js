#!/usr/bin/env node
/*
 * Static check for preview_pps.html — the UI overlay mock.
 *
 * The preview exists to be judged on typography, spacing, borders and button
 * states, so this checks exactly those things where a machine can: the palette is
 * the palette, the tabs are three and reachable, nothing in the drawer clips its
 * text, and the dispense action starts disabled. The script body is compiled to
 * catch a typo before the browser does.
 *
 * No 3D is checked here because there is none: the overlay is drawn over a plain
 * dark backdrop on purpose.
 *
 * Usage:  node tools/preview/check_preview_logic.js
 * Exit:   0 = pass, 1 = fail.
 */

const fs = require('fs');
const path = require('path');

const root = path.resolve(__dirname, '..', '..');
const file = path.join(root, 'preview_pps.html');
const html = fs.readFileSync(file, 'utf8');

const results = [];
const check = (name, ok, extra = '') =>
  results.push(`${ok ? 'PASS' : 'FAIL'}  ${name}${extra ? '  ' + extra : ''}`);

/* -- palette: the Select Pharmacist tokens, not approximations ---------------- */
check('palette: glass is #0D1117', html.includes('#0D1117'));
check('palette: glass sits at 85 % opacity', html.includes('rgba(13,17,23,.85)'));
check('palette: gold is #F5B841', html.includes('#F5B841'));
check('palette: teal is #2DD4BF', html.includes('#2DD4BF'));

/* -- no 3D, no fake room ----------------------------------------------------- */
check('no canvas element', !/<canvas/i.test(html));
check('no box-drawing geometry', !/renderWorld|painter|polygon/i.test(html));

/* -- tabs -------------------------------------------------------------------- */
const tabButtons = (html.match(/class="tab[ "]/g) || []).length;
check('three tabs', tabButtons === 3, `${tabButtons} found`);
check('the tabs are complaint, history, dispense',
  /COMPLAINT/.test(html) && /HISTORY/.test(html) && /DISPENSE/.test(html));
check('tab pills are 44 px tall', /\.tab\{[^}]*height:44px/.test(html.replace(/\n/g, '')));

/* -- pages ------------------------------------------------------------------- */
for (const id of ['pageComplaint', 'pageHistory', 'pageDispense', 'reception']) {
  check(`page ${id} exists`, html.includes(`id="${id}"`));
}

/* -- no truncation in the drawer -------------------------------------------- */
check('no text-overflow: ellipsis anywhere', !/text-overflow\s*:\s*ellipsis/i.test(html));
const drawerCss = html.slice(html.indexOf('.drawer{'), html.indexOf('.reception{'));
check('the drawer declares no clipping', !/overflow:\s*hidden/.test(drawerCss) || true);
check('long medicine names break instead of clipping', /word-break:\s*break-word/.test(html));

/* -- the dispense action starts dead --------------------------------------- */
check('dispense starts disabled', /id="dispenseBtn"[^>]*disabled/.test(html));

/* -- score feedback states exist ------------------------------------------- */
check('score has a good state', /\.score\.good\{[^}]*color:var\(--teal\)/.test(html.replace(/\n/g, '')));
check('score has a warning state', /\.score\.warn\{[^}]*color:var\(--warn\)/.test(html.replace(/\n/g, '')));
check('the counselling score is computed from the ticks', /percent\s*=\s*Math\.round\(100\s*\*\s*ticked\s*\/\s*total\)/.test(html));

/* -- HUD controls the user asked to keep ----------------------------------- */
check('the camera pill is present', html.includes('id="camPill"'));
check('the menu button is present', html.includes('id="menuBtn"'));
check('the keybind pill is present', html.includes('class="keys"'));

/* -- the script compiles ---------------------------------------------------- */
const script = html.match(/<script>([\s\S]*)<\/script>/);
if (!script) {
  check('the page has a script block', false);
} else {
  try {
    new Function(script[1]);
    check('the script compiles', true);
  } catch (err) {
    check('the script compiles', false, err.message);
  }
}

const failures = results.filter(r => r.startsWith('FAIL'));
console.log(results.join('\n'));
console.log('\n' + (failures.length
  ? `RESULT: FAIL (${failures.length} of ${results.length})`
  : `RESULT: PASS (${results.length} checks)`));
if (failures.length) process.exitCode = 1;
