from concurrent.futures import ThreadPoolExecutor
from hashlib import file_digest
from pathlib import Path
from shutil import copyfileobj
from urllib.request import ProxyHandler, Request, build_opener
import sys


ENGINE_DIR = Path(__file__).resolve().parent
FILES = {
    "source": (
        "https://github.com/godotengine/godot/releases/download/4.7.2-stable/"
        "godot-4.7.2-stable.tar.xz",
        47_744_300,
        "a18ce0ccec3ecc40b0dd6c4f5132ca934e9fb7c2979717940ff32aee1eb35481",
    ),
    "llvm": (
        "https://github.com/mstorsjo/llvm-mingw/releases/download/20261202/"
        "llvm-mingw-20261202-ucrt-x86_64.zip",
        190_692_164,
        "89853ceeae5863c9e69b13576d0da910b586aff5b250a3a4c2951cd71b497158",
    ),
}
CHUNK_SIZE = 256 * 1024


def ranged_file(url, start, stop, total, target):
    expected = stop - start
    if target.is_file() and target.stat().st_size == expected:
        return
    for attempt in range(3):
        try:
            headers = {"Range": f"bytes={start}-{stop - 1}", "User-Agent": "NightMarket-Local-Engine"}
            request = Request(url, headers=headers)
            with build_opener(ProxyHandler({})).open(request, timeout=20) as response:
                if response.status != 206 or response.headers.get("Content-Range") != f"bytes {start}-{stop - 1}/{total}":
                    raise OSError("unexpected range response")
                with target.open("wb") as handle:
                    copyfileobj(response, handle)
            if target.stat().st_size != expected:
                raise OSError("partial chunk")
            return
        except OSError:
            if attempt == 2:
                raise RuntimeError(f"could not fetch {target.name}") from None


def verified(path, size, sha256):
    if not path.is_file() or path.stat().st_size != size:
        return False
    with path.open("rb") as data:
        return file_digest(data, "sha256").hexdigest() == sha256


def fetch(kind):
    url, total, sha256 = FILES[kind]
    filename = Path(url).name
    archive = ENGINE_DIR / filename
    if verified(archive, total, sha256):
        print(f"{filename} verified", flush=True)
        return
    cache = ENGINE_DIR / "downloads" / f"{kind}-{CHUNK_SIZE}"
    cache.mkdir(parents=True, exist_ok=True)
    request = Request(url, headers={"Range": "bytes=0-0", "User-Agent": "NightMarket-Local-Engine"})
    with build_opener(ProxyHandler({})).open(request, timeout=20) as response:
        resolved = response.geturl()
    chunks = list(range(0, total, CHUNK_SIZE))
    chunk_paths = [cache / f"{start:09d}.part" for start in chunks]
    with ThreadPoolExecutor(max_workers=16) as pool:
        downloads = (
            pool.submit(ranged_file, resolved, start, min(start + CHUNK_SIZE, total), total, target)
            for start, target in zip(chunks, chunk_paths)
        )
        for count, download in enumerate(list(downloads), 1):
            download.result()
            if count % 64 == 0:
                print(f"{filename}: {count}/{len(chunks)} chunks", flush=True)
    assembled = cache / filename
    with assembled.open("wb") as output:
        for chunk in chunk_paths:
            with chunk.open("rb") as source:
                copyfileobj(source, output)
    if not verified(assembled, total, sha256):
        raise RuntimeError(f"checksum failed for {filename}")
    assembled.replace(archive)
    print(f"{filename} verified", flush=True)


if __name__ == "__main__":
    if len(sys.argv) != 2 or sys.argv[1] not in FILES:
        raise SystemExit("Specify 'source' or 'llvm'.")
    fetch(sys.argv[1])
