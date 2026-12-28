#!/usr/bin/env node
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { execFileSync } from "node:child_process";

// Change only after the owner explicitly lifts the incident hold.
const revision = "15f4ee454b1dce334612fa6843b3e05cf546efab";
const output = "/nix/store/7r9ds9iw4ryaphd20z7gz9hpxk867k1z-terraform-1.15.0";
const lock = JSON.parse(readFileSync("flake.lock", "utf8"));
const input = lock.nodes[lock.nodes.root.inputs["nixpkgs-hashicorp"]];
assert.equal(input.original.rev, revision, "HashiCorp input must remain revision-pinned");
assert.equal(input.locked.rev, revision, "HashiCorp lock must not advance");

for (const host of ["hc100-macbook", "work-macbook"]) {
  const actual = execFileSync("nix", [
    "eval", "--raw", `.#darwinConfigurations.${host}.pkgs.terraform.outPath`,
  ], { encoding: "utf8" }).trim();
  assert.equal(actual, output, `${host}: Terraform output changed during the hold`);
}
console.log("HashiCorp hold verified: Terraform 1.15.0 and its existing output are unchanged.");
