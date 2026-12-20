"""Validate a single crates.io patch, or reconstruct it without build permissions."""
import hashlib
import os
from pathlib import Path
import re
import subprocess
import sys
import tomllib


def package(raw):
    data = tomllib.loads(raw.decode("utf-8"))
    rows = [p for p in data["package"] if p["name"] == "serde_json"]
    if len(rows) != 1 or rows[0]["source"] != "registry+https://github.com/rust-lang/crates.io-index":
        raise ValueError("Unexpected serde_json source or multiple versions")
    return rows[0]


def patch(raw, version, checksum):
    old = package(raw)
    for v in (version, old["version"]):
        if not re.fullmatch(r"1\.0\.(0|[1-9][0-9]*)", v):
            raise ValueError("Only 1.0.x patches are automatic")
    if int(version.split(".")[2]) <= int(old["version"].split(".")[2]):
        raise ValueError("No upgrade")
    if not re.fullmatch("[0-9a-f]{64}", checksum):
        raise ValueError("Invalid checksum")
    before = 'name = "serde_json"\nversion = "' + old["version"] + '"'
    after = 'name = "serde_json"\nversion = "' + version + '"'
    result = raw.replace(before.encode(), after.encode(), 1).replace(old["checksum"].encode(), checksum.encode(), 1)
    if package(result) != dict(old, version=version, checksum=checksum):
        raise ValueError("Unexpected lock format")
    return result


if __name__ == "__main__":
    lock = Path(sys.argv[2])
    base = subprocess.check_output(["git", "show", "HEAD:" + lock.as_posix()])
    if sys.argv[1] == "verify":
        candidate = lock.read_bytes()
        if candidate != base:
            row = package(candidate)
            if patch(base, row["version"], row["checksum"]) != candidate:
                raise ValueError("Additional lock changes require review")
            with open(os.environ["GITHUB_OUTPUT"], "a", encoding="utf-8") as out:
                print("version=" + row["version"], file=out)
                print("checksum=" + row["checksum"], file=out)
                print("digest=" + hashlib.sha256(candidate).hexdigest(), file=out)
    elif sys.argv[1] == "publish":
        data = patch(base, os.environ["PATCH_VERSION"], os.environ["PATCH_CHECKSUM"])
        if hashlib.sha256(data).hexdigest() != os.environ["TESTED_LOCK"]:
            raise ValueError("Tested lock disagrees with publication")
        lock.write_bytes(data)
    else:
        raise ValueError("Unknown operation")
