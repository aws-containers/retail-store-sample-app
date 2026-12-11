import { spawnSync } from 'node:child_process';
import fs from 'node:fs';
import path from 'node:path';

const outputPath = process.argv[2] || path.join('reports', 'junit-unit.xml');
const pkgArgs = process.argv.slice(3);
const targets = pkgArgs.length > 0 ? pkgArgs : ['./repository/...', './controller/...'];

const result = spawnSync('go', ['test', '-json', '-v', ...targets], {
  encoding: 'utf8',
  maxBuffer: 20 * 1024 * 1024,
});

if (result.error) {
  console.error(`Failed to run go test: ${result.error.message}`);
  process.exit(1);
}

const suites = new Map();
const lines = (result.stdout || '').split(/\r?\n/).filter(Boolean);

for (const line of lines) {
  let ev;
  try {
    ev = JSON.parse(line);
  } catch {
    console.log(line);
    continue;
  }

  if (ev.Action === 'output' && ev.Output) {
    process.stdout.write(ev.Output);
  }

  if (!ev.Package || !ev.Test) {
    continue;
  }

  if (!suites.has(ev.Package)) {
    suites.set(ev.Package, new Map());
  }
  const cases = suites.get(ev.Package);
  if (!cases.has(ev.Test)) {
    cases.set(ev.Test, {
      name: ev.Test,
      classname: ev.Package,
      time: 0,
      status: 'run',
      output: [],
    });
  }

  const tc = cases.get(ev.Test);
  if (ev.Action === 'output' && ev.Output) {
    tc.output.push(ev.Output);
  } else if (ev.Action === 'pass' || ev.Action === 'fail' || ev.Action === 'skip') {
    tc.status = ev.Action;
    if (typeof ev.Elapsed === 'number') {
      tc.time = ev.Elapsed;
    }
  }
}

if (result.stderr) {
  process.stderr.write(result.stderr);
}

const esc = (s) =>
  String(s)
    .replace(/&/g, '&amp;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;')
    .replace(/"/g, '&quot;')
    .replace(/'/g, '&apos;');

let totalTests = 0;
let totalFailures = 0;
let totalSkipped = 0;
let totalTime = 0;
const suiteXml = [];

for (const [pkg, cases] of suites.entries()) {
  let sTests = 0;
  let sFail = 0;
  let sSkip = 0;
  let sTime = 0;
  const caseXml = [];

  for (const tc of cases.values()) {
    sTests += 1;
    sTime += tc.time;
    const text = tc.output.join('');
    if (tc.status === 'fail') {
      sFail += 1;
      caseXml.push(
        `    <testcase classname="${esc(tc.classname)}" name="${esc(tc.name)}" time="${tc.time.toFixed(3)}">\n` +
          `      <failure message="Test failed">${esc(text)}</failure>\n` +
          `    </testcase>`
      );
    } else if (tc.status === 'skip') {
      sSkip += 1;
      caseXml.push(
        `    <testcase classname="${esc(tc.classname)}" name="${esc(tc.name)}" time="${tc.time.toFixed(3)}">\n` +
          `      <skipped/>\n` +
          `    </testcase>`
      );
    } else {
      caseXml.push(
        `    <testcase classname="${esc(tc.classname)}" name="${esc(tc.name)}" time="${tc.time.toFixed(3)}"/>`
      );
    }
  }

  totalTests += sTests;
  totalFailures += sFail;
  totalSkipped += sSkip;
  totalTime += sTime;

  suiteXml.push(
    `  <testsuite name="${esc(pkg)}" tests="${sTests}" failures="${sFail}" errors="0" skipped="${sSkip}" time="${sTime.toFixed(3)}">\n` +
      `${caseXml.join('\n')}\n` +
      `  </testsuite>`
  );
}

fs.mkdirSync(path.dirname(outputPath), { recursive: true });
const xml =
  `<?xml version="1.0" encoding="UTF-8"?>\n` +
  `<testsuites tests="${totalTests}" failures="${totalFailures}" errors="0" skipped="${totalSkipped}" time="${totalTime.toFixed(3)}">\n` +
  `${suiteXml.join('\n')}\n` +
  `</testsuites>\n`;
fs.writeFileSync(outputPath, xml, 'utf8');

process.exit(result.status ?? 1);
