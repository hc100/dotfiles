#!/usr/bin/env node
import { appendFileSync, readFileSync } from "node:fs";
import { execFileSync } from "node:child_process";
import { pathToFileURL } from "node:url";

export function securityBody(audit) {
  const sections = [];
  if (audit.errors.length) sections.push("## Scanner failures\n\n" + audit.errors.map(e => `- ${e}`).join("\n"));
  for (const [name, data] of Object.entries(audit.npm)) {
    const findings = Object.values(data.vulnerabilities || {}).map(v => {
      const links = v.via.filter(x => typeof x === "object").map(x => x.url).filter(Boolean);
      return `- ${v.name}: ${v.severity}; affected ${v.range}${links.length ? `; ${[...new Set(links)].join(", ")}` : ""}`;
    }).sort();
    if (findings.length) sections.push(`## ${name} runtime npm dependencies\n\n${findings.join("\n")}`);
  }
  const nix = audit.nix.flatMap(p => (p.affected_by || []).map(cve => ({
    name: p.name, cve, score: p.cvssv3_basescore?.[cve],
  }))).sort((a, b) => (b.score || 0) - (a.score || 0) || a.name.localeCompare(b.name) || a.cve.localeCompare(b.cve));
  if (nix.length) sections.push("## Nix derivation graph\n\nHeuristic candidates, including build dependencies. Names can collide with unrelated products; verify platform applicability, upstream advisories and backported patches before acting.\n\n" + nix.map(p => `- ${p.name}: ${p.cve}${p.score == null ? "" : ` (CVSS ${p.score})`}`).join("\n"));
  return sections.join("\n\n");
}

export function updatesBody(updates) {
  return updates.filter(p => p.updateAvailable).map(p => [
    `## ${p.name}`, "", `- Current: ${p.current}`, `- Candidate: ${p.latest}`,
    `- Published: ${p.publishedAt}`,
    `- Release-age policy: ${p.oldEnough ? "eligible for review" : "wait for the normal 7-day window; emergency fixes require review"}`,
  ].join("\n")).join("\n\n");
}

function gh(args) {
  return execFileSync("gh", args, { encoding: "utf8" }).trim();
}

function publish(title, marker, content) {
  const repo = process.env.GITHUB_REPOSITORY;
  if (!/^[\w.-]+\/[\w.-]+$/.test(repo || "")) throw new Error("GITHUB_REPOSITORY is required");
  const issues = JSON.parse(gh(["issue", "list", "--repo", repo, "--state", "open", "--search", `${title} in:title`, "--limit", "100", "--json", "number,title,body"]));
  const existing = issues.find(i => i.title === title && i.body.includes(marker));
  if (!content) {
    if (existing) gh(["issue", "close", String(existing.number), "--repo", repo]);
    return;
  }
  // Stable body avoids repeat notifications for unchanged findings. Logs remain
  // on each Actions run; no run timestamp is embedded in the issue identity.
  const body = `${marker}\n\n${content.slice(0, 55000)}\n\nHashiCorp updates remain on hold. Findings require review; no automatic installation or merge occurs.\n\nSee the latest Package checks run for full JSON reports and scanner logs.`;
  if (existing?.body === body) return;
  if (existing) gh(["issue", "edit", String(existing.number), "--repo", repo, "--body", body]);
  else gh(["issue", "create", "--repo", repo, "--title", title, "--body", body]);
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  const directory = process.env.SECURITY_REPORT_DIR || "security-report";
  let audit;
  let updates;
  let updateFailure;
  try {
    audit = JSON.parse(readFileSync(`${directory}/audit.json`, "utf8"));
  } catch (error) {
    audit = { nix: [], npm: {}, errors: [`Audit report unavailable: ${error.message}`] };
  }
  try {
    updates = JSON.parse(readFileSync(`${directory}/updates.json`, "utf8"));
  } catch (error) {
    updateFailure = `Update check failed: ${error.message}. Check the Actions logs; existing updates have not been resolved.`;
    audit.errors.push(updateFailure);
  }
  const security = securityBody(audit);
  const candidates = updateFailure || updatesBody(updates);
  const summary = `# Package security\n\n${security || "No findings reported by the configured scanners."}\n\n# Custom package updates\n\n${candidates || "No updates found."}\n`;
  console.log(summary);
  if (process.env.GITHUB_STEP_SUMMARY) appendFileSync(process.env.GITHUB_STEP_SUMMARY, summary.slice(0, 500000));
  if (process.argv.includes("--publish")) {
    publish("Package security findings", "<!-- dotfiles-package-security -->", security);
    publish("Custom package updates", "<!-- dotfiles-package-updates -->", candidates);
  }
  if (audit.errors.length) process.exitCode = 1;
}
