import test from "node:test";
import assert from "node:assert/strict";
import { spawnSync } from "node:child_process";
import { mkdtempSync, writeFileSync, rmSync } from "node:fs";
import { tmpdir } from "node:os";
import { join, resolve } from "node:path";
import { securityBody, updatesBody } from "./report-package-status.mjs";

test("scanner failures remain visible even without CVE results", () => {
  const text = securityBody({ errors: ["NVD unavailable"], nix: [], npm: {} });
  assert.match(text, /Scanner failures/);
  assert.match(text, /NVD unavailable/);
});

test("Nix and npm findings retain their own headings and severity", () => {
  const text = securityBody({
    errors: [],
    nix: [{ name: "openssl-1.0", affected_by: ["CVE-2026-1234"], cvssv3_basescore: { "CVE-2026-1234": 9.8 } }],
    npm: { speca: { vulnerabilities: { zod: { name: "zod", severity: "high", range: "<4.6.6", via: [{ url: "https://github.com/advisories/example" }] } } } },
  });
  assert.match(text, /## Nix derivation graph/);
  assert.match(text, /CVSS 9.8/);
  assert.match(text, /## speca runtime npm dependencies/);
  assert.match(text, /zod: high/);
});

test("clean scans resolve to an empty report; unavailable data cannot look clean", () => {
  assert.equal(securityBody({ errors: [], nix: [], npm: {} }), "");
  assert.throws(() => securityBody({}));
});

test("new releases are surfaced with their wait policy rather than silently missed", () => {
  const report = updatesBody([
    { name: "recent", current: "1", latest: "2", updateAvailable: true, oldEnough: false, publishedAt: "2026-12-11" },
    { name: "unchanged", current: "1", latest: "1", updateAvailable: false },
  ]);
  assert.match(report, /recent/);
  assert.match(report, /wait/);
  assert.doesNotMatch(report, /unchanged/);
});

test("a missing report is a failure, never a clean scan", () => {
  const work = mkdtempSync(join(tmpdir(), "package-report-test-"));
  try {
    const result = spawnSync(process.execPath, ["scripts/report-package-status.mjs"], {
      encoding: "utf8", env: { ...process.env, SECURITY_REPORT_DIR: work, GITHUB_STEP_SUMMARY: "" },
    });
    assert.equal(result.status, 1);
    assert.match(result.stdout, /Scanner failures/);
    assert.doesNotMatch(result.stdout, /No findings reported/);
  } finally {
    rmSync(work, { recursive: true, force: true });
  }
});

test("advancing the held HashiCorp revision is rejected before package evaluation", () => {
  const work = mkdtempSync(join(tmpdir(), "hashicorp-hold-test-"));
  try {
    writeFileSync(join(work, "flake.lock"), JSON.stringify({ nodes: {
      root: { inputs: { "nixpkgs-hashicorp": "held" } },
      held: { original: { rev: "unexpected-update" }, locked: { rev: "unexpected-update" } },
    } }));
    const result = spawnSync(process.execPath, [resolve("scripts/check-hashicorp-hold.mjs")], { cwd: work, encoding: "utf8" });
    assert.notEqual(result.status, 0);
    assert.match(result.stderr, /must remain revision-pinned/);
  } finally {
    rmSync(work, { recursive: true, force: true });
  }
});
