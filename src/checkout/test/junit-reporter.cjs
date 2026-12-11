const fs = require('fs');
const path = require('path');

class JUnitReporter {
  constructor(globalConfig, options) {
    this._options = options || {};
  }

  onRunComplete(_contexts, results) {
    const outputFile =
      this._options.outputFile || path.join('reports', 'junit-unit.xml');

    const esc = (str) =>
      String(str ?? '')
        .replace(/&/g, '&amp;')
        .replace(/</g, '&lt;')
        .replace(/>/g, '&gt;')
        .replace(/"/g, '&quot;')
        .replace(/'/g, '&apos;');

    const suitesXml = results.testResults.map((suiteResult) => {
      const suiteName = path.relative(process.cwd(), suiteResult.testFilePath);
      const suiteTime = (
        (suiteResult.perfStats.end - suiteResult.perfStats.start) /
        1000
      ).toFixed(3);
      const tests = suiteResult.testResults.length;
      const failures = suiteResult.numFailingTests;
      const skipped = suiteResult.numPendingTests + suiteResult.numTodoTests;

      const casesXml = suiteResult.testResults.map((tc) => {
        const duration = ((tc.duration || 0) / 1000).toFixed(3);
        const className = tc.ancestorTitles.join(' > ') || suiteName;
        if (tc.status === 'failed') {
          const msg = (tc.failureMessages || []).join('\n');
          return (
            `    <testcase classname="${esc(className)}" name="${esc(tc.title)}" time="${duration}">\n` +
            `      <failure message="Test failed">${esc(msg)}</failure>\n` +
            `    </testcase>`
          );
        }
        if (tc.status === 'pending' || tc.status === 'todo') {
          return (
            `    <testcase classname="${esc(className)}" name="${esc(tc.title)}" time="${duration}">\n` +
            `      <skipped/>\n` +
            `    </testcase>`
          );
        }
        return `    <testcase classname="${esc(className)}" name="${esc(tc.title)}" time="${duration}"/>`;
      });

      return (
        `  <testsuite name="${esc(suiteName)}" tests="${tests}" failures="${failures}" errors="0" skipped="${skipped}" time="${suiteTime}">\n` +
        `${casesXml.join('\n')}\n` +
        `  </testsuite>`
      );
    });

    const totalTime = ((Date.now() - results.startTime) / 1000).toFixed(3);
    const xml =
      `<?xml version="1.0" encoding="UTF-8"?>\n` +
      `<testsuites tests="${results.numTotalTests}" failures="${results.numFailedTests}" errors="0" skipped="${results.numPendingTests + results.numTodoTests}" time="${totalTime}">\n` +
      `${suitesXml.join('\n')}\n` +
      `</testsuites>\n`;

    fs.mkdirSync(path.dirname(outputFile), { recursive: true });
    fs.writeFileSync(outputFile, xml, 'utf8');
  }
}

module.exports = JUnitReporter;
