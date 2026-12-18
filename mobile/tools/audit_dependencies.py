#!/usr/bin/env python3
"""Audit the exact resolved hosted Dart dependency versions against OSV."""
import json
import subprocess
import time
import urllib.request

deps = json.loads(subprocess.check_output(["dart", "pub", "deps", "--json"], text=True))
packages = [
    {"package": {"ecosystem": "Pub", "name": p["name"]}, "version": p["version"]}
    for p in deps.get("packages", [])
    if p.get("source") == "hosted" and p.get("version")
]
if not packages:
    raise SystemExit("No hosted packages resolved; dependency scan cannot be verified")
request = urllib.request.Request(
    "https://api.osv.dev/v1/querybatch",
    data=json.dumps({"queries": packages}).encode(),
    headers={"Content-Type": "application/json"},
)
for attempt in range(3):
    try:
        with urllib.request.urlopen(request, timeout=45) as response:
            results = json.load(response)["results"]
        break
    except (OSError, KeyError, ValueError):
        if attempt == 2:
            raise SystemExit("OSV dependency audit unavailable")
        time.sleep(3 * (attempt + 1))
if len(results) != len(packages):
    raise SystemExit("Incomplete OSV dependency audit results")
affected = [(p["package"]["name"], p["version"], [v["id"] for v in result.get("vulns", [])]) for p, result in zip(packages, results) if result.get("vulns")]
print(f"Audited {len(packages)} resolved hosted Dart packages")
for name, version, ids in affected:
    print(f"Advisory: {name} {version}: {', '.join(ids)}")
if affected:
    raise SystemExit("Known applicable dependency advisory requires review")
print("PASS: no matching published OSV advisories")
