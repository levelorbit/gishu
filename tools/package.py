"""Reproduce the compilers and stage private, unsigned files in a new directory."""

import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import stat
import subprocess
import sys
import tempfile
import zipfile


ROOT = Path(__file__).resolve().parents[1]
TARGETS = ("macos-arm64", "linux-x64", "windows-x64")
PATTERNS = (
    "LICENSE", "README.md", ".gitattributes", "hellfire", "docs/*.md",
    "editors/Hellfire.tmbundle/info.plist", "editors/Hellfire.tmbundle/Syntaxes/*.tmLanguage",
    "compiler/*.hellfire", "engine/*.hellfire", "examples/*.hellfire", "examples/*.json", "std/*.hellfire",
    "runtime/*.c", "runtime/*.h", "runtime/*.s", "runtime/x64.sha256",
    "runtime/windows-x64/*.s", "runtime/linux-x64/*.s", "tools/compiler.sources",
    "tools/independence_bench.json", "tests/unit.sources",
    "tests/simulation/**/*.hellfire", "tests/simulation/*/coverage.sources",
) + tuple(f"{folder}/*.{ext}" for folder in ("tests", "tools")
          for ext in ("hellfire", "c", "sh", "py", "ps1"))


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def inventory(folder, names):
    return "".join(f"{sha(folder / name)}  {name}\n" for name in sorted(names)).encode()


def source_mode(name):
    return 0o755 if name == "hellfire" or name.endswith(".sh") else 0o644


def sources(dest, working):
    git = (ROOT / ".git").exists()
    if git:
        def query(*args):
            return subprocess.check_output(["git", *args], cwd=ROOT, env=dict(os.environ, GIT_NO_LAZY_FETCH="1"))
        if not working and query("status", "--porcelain"):
            raise ValueError("Use a clean checkout or request a private --working-tree snapshot.")
        tracked = set(query("ls-files", "-z", "--cached", "--others", "--exclude-standard").decode().split("\0"))
    elif working or not (ROOT / "SOURCE.sha256").is_file():
        raise ValueError("Use a checkout or an extracted source package.")
    else:
        tracked = {line[66:] for line in (ROOT / "SOURCE.sha256").read_text().splitlines()}
    names = []
    for pattern in PATTERNS:
        for path in ROOT.glob(pattern):
            name = path.relative_to(ROOT).as_posix()
            if name not in tracked:
                continue
            if (not path.is_file() or path.is_symlink() or path != path.resolve()
                    or not re.fullmatch(r"[a-zA-Z0-9._/-]+", name)):
                raise ValueError(f"Unexpected source entry {name!r}")
            target = dest / name
            target.parent.mkdir(exist_ok=True, parents=True)
            shutil.copyfile(path, target)
            target.chmod(source_mode(name))
            names.append(name)
    for name in ("LICENSE", "README.md", "docs/guide.md", "docs/development.md", "hellfire", "tools/compiler.sources"):
        if name not in names:
            raise ValueError(f"Missing {name}")
    files = sorted(n for n in names if n.startswith(("compiler/", "engine/")))
    if files != (dest / "tools/compiler.sources").read_text().splitlines():
        raise ValueError("Compiler source inventory mismatch")
    hashes = inventory(dest, names)
    if not git and hashes != (ROOT / "SOURCE.sha256").read_bytes():
        raise ValueError("Source package inventory mismatch")
    (dest / "SOURCE.sha256").write_bytes(hashes)


def archive(root, output):
    with zipfile.ZipFile(output, "x") as package:
        for path in sorted(p for p in root.rglob("*") if p.is_file()):
            info = zipfile.ZipInfo(root.name + "/" + path.relative_to(root).as_posix())
            info.create_system = 3
            mode = source_mode(path.relative_to(root).as_posix())
            info.external_attr = (stat.S_IFREG | mode) << 16
            package.writestr(info, path.read_bytes(), compress_type=zipfile.ZIP_DEFLATED, compresslevel=9)
    with zipfile.ZipFile(output) as package:
        if package.testzip():
            raise ValueError("Corrupt archive")


def reproduce(seed, source, output, work):
    empty = work / "empty"
    empty.mkdir()
    env = dict(os.environ, PATH=str(empty), LC_ALL="C")
    def command(tool, *args):
        return subprocess.check_output([tool, *args], cwd=source, env=env, text=True).strip()
    version = command(seed, "--version").split()
    if len(version) != 3 or version[0] != "hellfire" or version[2] not in TARGETS or not re.fullmatch(r"[0-9.]+[-a-z0-9]*", version[1]):
        raise ValueError("Expected a verified standalone Hellfire compiler")
    name = "hellfire-" + version[1]
    first = work / ("first.exe" if version[2] == "windows-x64" else "first")
    command(seed, "rebuild", "-o", first)
    if command(first, "--version").split() != version:
        raise ValueError("The installed compiler version differs from the source")
    for target in TARGETS:
        artifact = output / (name + "-" + target + (".exe" if target == "windows-x64" else ""))
        control = first
        if target != version[2]:
            control = work / artifact.name
            command(seed, "rebuild", "--target", target, "-o", control)
        result = json.loads(command(first, "rebuild", "--target", target, "-o", artifact, "--json"))
        if sha(control) != sha(artifact) or sha(artifact) != result["sha256"]:
            raise ValueError(f"Compiler generations disagree for {target}")
        print(f"MATCH  {target}  {sha(artifact)}")
    if sha(first) != sha(seed):
        raise ValueError("Seed differs from the reproducible build. Verify the source and rebuild before staging.")
    return name


def evidence(source, compiler, output, name):
    (source / "build").mkdir()
    shutil.copy2(compiler, source / "build/hellfire")
    env = dict(os.environ, LC_ALL="C")
    if env.get("HELLFIRE_SEED"):
        env["HELLFIRE_SEED"] = str(Path(env["HELLFIRE_SEED"]).resolve(strict=True))
    elif (ROOT / "build/hellfirec").is_file():
        env["HELLFIRE_SEED"] = str(ROOT / "build/hellfirec")
    checks = subprocess.check_output(["/bin/sh", "tests/independence.sh"], cwd=source, env=env, text=True)
    records = source.parent / (name + "-evidence")
    records.mkdir()
    # Test diagnostics can contain absolute machine paths. Retain only counts and omissions.
    summary = {"checks": sum(line.startswith("PASS") for line in checks.splitlines()),
               "skips": [line for line in checks.splitlines() if line.startswith("SKIP")],
               "compiler_sha256": sha(compiler), "source_inventory": sha(source / "SOURCE.sha256")}
    (records / "verification.json").write_text(json.dumps(summary, indent=2) + "\n")
    (records / "stdlib.txt").write_bytes(subprocess.check_output([compiler, "docs"], cwd=source))
    (records / "stdlib.json").write_bytes(subprocess.check_output([compiler, "docs", "--json"], cwd=source))
    subprocess.run([sys.executable, "tools/independence_bench.py", "--source", ".", "--candidate", compiler,
                    "--output", records / "bench.json"], check=True, cwd=source)
    (records / "packages.sha256").write_bytes(inventory(output, [p.name for p in output.iterdir()]))
    archive(records, output / (records.name + ".zip"))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--compiler", type=Path, default=ROOT / "build/hellfire")
    parser.add_argument("--compiler-sha256", help="expected digest from an independently trusted source")
    parser.add_argument("--working-tree", action="store_true")
    parser.add_argument("--evidence", action="store_true", help="run developer checks and benchmarks")
    parser.add_argument("--output", type=Path, help="new directory, defaults to a private directory in build")
    args = parser.parse_args()
    original = args.compiler.resolve(strict=True)
    build = ROOT / "build"
    build.mkdir(exist_ok=True)
    if args.output and (args.output.exists() or args.output.is_symlink()):
        parser.error("Choose a new output directory")
    with tempfile.TemporaryDirectory(dir=build) as temp:
        work = Path(temp)
        compiler = work / ("seed.exe" if os.name == "nt" else "seed")
        shutil.copyfile(original, compiler)
        if args.compiler_sha256 is not None and sha(compiler) != args.compiler_sha256.lower():
            raise ValueError("Compiler SHA-256 mismatch. No compiler was executed.")
        compiler.chmod(0o700)
        tree, staged = work / "hellfire", work / "files"
        staged.mkdir(mode=0o700)
        sources(tree, args.working_tree)
        name = reproduce(compiler, tree, staged, work)
        archive(tree, staged / (name + "-source.zip"))
        if args.evidence:
            evidence(tree, compiler, staged, name)
        (staged / "SHA256SUMS").write_bytes(inventory(staged, [p.name for p in staged.iterdir()]))
        if args.output:
            output = args.output.resolve()
            output.mkdir(mode=0o700)
        else:
            output = Path(tempfile.mkdtemp(prefix="private-", dir=build))
        for file in sorted(staged.iterdir()):
            shutil.copy2(file, output / file.name)
        print(f"Private staging  {output}")


if __name__ == "__main__":
    try:
        main()
    except (ValueError, OSError, subprocess.CalledProcessError) as error:
        sys.exit(str(error))
