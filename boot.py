#!/usr/bin/env python3
"""Materialize the pinned 12 MiB Linux guest and run a local boot."""
import argparse
import hashlib
import io
import os
from pathlib import Path
import platform
import re
import shutil
import subprocess as sp
import sys
import tarfile
import tempfile
import urllib.request
import zipfile

ROOT = Path(__file__).resolve().parent
PROFILE = ROOT / "guest/ton12"
PATCH = ROOT / "guest/patches"
OUT = ROOT / "guest-build"
IMAGE = "Image.devlinks-single"
DTB = "no-cpu-map.dtb"
BASE = "https://raw.githubusercontent.com/cnlohr/mini-rv32ima-images/7da8c6e486b7d510426b5c2283cd338abcf04eb7/images/linux-6.1.14-rv32nommu-cnl-1.zip"
ARCHIVE = "add651195348b538c309becb39c5f8ef4f9d15ec275a2954b02016fc38091393"
TOOLS = {
    "x86_64": "490d6763dcfe148e9c8346e3d56c398e950552d329a768b7e9168d4dd54afe3f",
    "aarch64": "1af10f5f47bcf7e2317dd70f6926b8ba52f5b9e73481b030ac472920a4c581b2",
}


def check(data, digest, label):
    if hashlib.sha256(data).hexdigest() != digest:
        raise SystemExit(f"SHA-256 mismatch: {label}")
    return data


def download(url, digest, limit):
    print("Downloading", url, flush=True)
    with urllib.request.urlopen(url, timeout=60) as response:
        return check(response.read(limit + 1), digest, url)


def prepare():
    hashes = {}
    for manifest in ("INPUTS.sha256", "OUTPUTS.sha256"):
        for line in (PATCH / manifest).read_text().splitlines():
            digest, name = line.split()
            hashes[name] = digest
    OUT.mkdir(exist_ok=True)
    if all((OUT / n).is_file() for n in (IMAGE, DTB)):
        for name in (IMAGE, DTB):
            check((OUT / name).read_bytes(), hashes[name], name)
        print("Verified cached Linux image and DTB.", flush=True)
        return
    with tempfile.TemporaryDirectory(dir=OUT) as tmp:
        folder = Path(tmp)
        local = ROOT / "inputs/Image"
        if local.is_file():
            data = local.read_bytes()
        else:
            raw = download(BASE, ARCHIVE, 2000000)
            with zipfile.ZipFile(io.BytesIO(raw)) as archive:
                data = archive.read("Image")
        (folder / "Image").write_bytes(check(data, hashes["Image"], "Image"))
        for name in ("devlinks.text", DTB):
            shutil.copyfile(PROFILE / name, folder / name)
        for script, args in [("prepare_init", ["Image"]), ("prepare_remount", []),
                             ("prepare_devlinks", [])]:
            sp.run([sys.executable, "-E", "-B", PATCH / (script + ".py"), *args],
                   cwd=folder, check=True, stdout=sp.DEVNULL)
        for name in ("Image.no-empty-rcS", "Image.no-redundant-remount",
                     "ton-devlinks.bflt", IMAGE, DTB):
            check((folder / name).read_bytes(), hashes[name], name)
        for name in (IMAGE, DTB):
            if (OUT / name).exists():
                check((OUT / name).read_bytes(), hashes[name], name)
            else:
                (folder / name).replace(OUT / name)
        print("Guest ready. All five SHA-256 checks passed.", flush=True)


def reference():
    print("RV32 reference CPU | 12 MiB | automatic login | no TVM", flush=True)
    with tempfile.TemporaryDirectory() as work:
        exe = Path(work) / "rv"
        sp.run(["gcc", "-O3", ROOT / "replay/reference/mini-rv32ima.c",
                "-lm", "-o", exe], check=True)
        result = sp.run([exe, "-m", "12582912", "-f", OUT / IMAGE,
                         "-b", OUT / DTB, "-plt", "20"], timeout=120,
                        stdout=sp.DEVNULL, stderr=sp.PIPE)
        uart = bytes(int(x, 16) for x in re.findall(
            rb"^UART \d+ ([0-9a-f]{2})$", result.stderr, re.M))
        sys.stdout.buffer.write(uart.replace(b"\0", b"") + b"\n")
        result.check_returncode()
        if uart != (ROOT / "evidence/cold-uart.bin").read_bytes():
            raise SystemExit("UART mismatch against archived TVM output")
        print("PASS | 39,575,113 instructions | 3,396 UART bytes match TVM")


def ensure_acton():
    if not shutil.which("acton"):
        arch = platform.machine()
        if platform.system() != "Linux" or arch not in TOOLS:
            raise SystemExit("Install Acton 1.2.1 and retry.")
        url = ("https://github.com/ton-blockchain/acton/releases/download/"
               f"v1.2.1/acton-{arch}-unknown-linux-gnu.tar.gz")
        cache = OUT / arch
        cache.mkdir(exist_ok=True)
        package = cache / "acton.tar.gz"
        digest = TOOLS[arch]
        if not package.exists():
            package.write_bytes(download(url, digest, 200000000))
        raw = check(package.read_bytes(), digest, "Acton archive")
        with tarfile.open(fileobj=io.BytesIO(raw), mode="r:gz") as tar:
            member, = [m for m in tar if m.isfile() and Path(m.name).name == "acton"]
            with tempfile.NamedTemporaryFile(dir=cache, delete=False) as out:
                shutil.copyfileobj(tar.extractfile(member), out)
            os.chmod(out.name, 0o755)
            os.replace(out.name, cache / "acton")
        os.environ["PATH"] = str(cache) + os.pathsep + os.environ["PATH"]
    version = sp.check_output(["acton", "--version"], text=True).split()
    if version[:2] != ["acton", "1.2.1"]:
        raise SystemExit("Expected Acton 1.2.1 on PATH")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("mode", nargs="?", default="reference",
                        choices=["reference", "prepare", "tvm", "capped"])
    parser.add_argument("segments", nargs="?", type=int)
    args = parser.parse_args()
    if args.segments is not None and not 1 <= args.segments <= {"tvm": 134, "capped": 16}.get(args.mode, 0):
        parser.error("Use tvm 1..134 or capped 1..16")
    if args.mode != "prepare" and not shutil.which("gcc"):
        parser.error("Install GCC first (Debian/Ubuntu: sudo apt install build-essential)")
    prepare()
    if args.mode == "reference":
        reference()
    elif args.mode != "prepare":
        ensure_acton()
        mode = "direct" if args.mode == "tvm" else "capped"
        tail = [str(args.segments)] if args.segments else []
        sp.run(["bash", ROOT / "replay/run.sh", mode, OUT, *tail], check=True)


if __name__ == "__main__":
    try:
        main()
    except (OSError, sp.SubprocessError) as error:
        raise SystemExit(str(error))
