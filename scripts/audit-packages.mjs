#!/usr/bin/env node
import { spawnSync } from "node:child_process";
import { mkdtempSync, mkdirSync, readFileSync, writeFileSync, rmSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";

const reportDir = process.env.SECURITY_REPORT_DIR || "security-report";
mkdirSync(reportDir, { recursive: true });
const errors = [];
const npm = {};
let nix = [];

function run(command, args, cwd) {
  const result = spawnSync(command, args, {
    cwd, encoding: "utf8", maxBuffer: 64 * 1024 * 1024,
    timeout: 30 * 60 * 1000,
  });
  if (result.error) throw result.error;
  return result;
}

function checked(command, args) {
  const result = run(command, args);
  if (result.status !== 0) throw new Error(result.stderr || `${command} exited ${result.status}`);
  return result.stdout.trim();
}

function auditNpm(name, lockPath) {
  const work = mkdtempSync(join(tmpdir(), "dotfiles-audit-"));
  try {
    const lock = JSON.parse(readFileSync(lockPath, "utf8"));
    // Audit the committed dependency resolution without installing or running code.
    const root = lock.packages?.[""] || { name: lock.name, version: lock.version };
    writeFileSync(join(work, "package.json"), JSON.stringify(root));
    writeFileSync(join(work, "package-lock.json"), JSON.stringify(lock));
    const result = run("npm", ["audit", "--omit=dev", "--ignore-scripts", "--json"], work);
    const data = JSON.parse(result.stdout);
    if (![0, 1].includes(result.status) || data.error || !data.metadata) {
      throw new Error(JSON.stringify(data.error) || result.stderr || "Invalid npm audit response");
    }
    npm[name] = data;
  } catch (error) {
    errors.push(`${name}: ${error.message}`);
  } finally {
    rmSync(work, { recursive: true, force: true });
  }
}

try {
  // Both machines use the same package set; scan the personal configuration's
  // derivation graph, including build dependencies, without compiling Emacs daily.
  const drv = checked("nix", ["eval", "--raw", ".#darwinConfigurations.hc100-macbook.system.drvPath"]);
  const result = run("nix", ["run", "--inputs-from", ".", "nixpkgs#vulnix", "--", "--json", drv]);
  writeFileSync(join(reportDir, "vulnix.stderr.log"), result.stderr || "");
  if (![0, 2].includes(result.status)) throw new Error(result.stderr || `vulnix exited ${result.status}`);
  nix = JSON.parse(result.stdout);
  if (!Array.isArray(nix)) throw new Error("Invalid vulnix JSON response");
} catch (error) {
  errors.push(`Nix scan: ${error.message}`);
}

auditNpm("speca-cli", "packages/speca-cli-package-lock.json");
try {
  const source = checked("nix", ["build", ".#awsp.src", "--no-link", "--print-out-paths"]);
  auditNpm("awsp", join(source, "package-lock.json"));
} catch (error) {
  errors.push(`awsp source: ${error.message}`);
}

writeFileSync(join(reportDir, "audit.json"), JSON.stringify({ nix, npm, errors }, null, 2));
console.log(`Security reports written to ${reportDir}; scanner errors: ${errors.length}`);
// Findings are reported separately; scanner failures must never appear clean.
if (errors.length) {
  console.error(errors.join("\n"));
  process.exitCode = 1;
}
