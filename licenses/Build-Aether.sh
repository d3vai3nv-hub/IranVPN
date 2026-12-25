#!/bin/sh
# Builds aether.exe 2.5.4 with the Tor fix for Windows. Needs git, curl, Rust with
# the target x86_64-pc-windows-gnu, mingw-w64 (posix), cmake, nasm and libclang.
# Usage: scripts/Build-Aether.sh <empty work folder>
set -eu
patch=$(cd "$(dirname "$0")" && pwd)/net-c-windows.patch
git clone -q https://github.com/patterniha/Aether "$1"
cd "$1"
git checkout -q --detach 84b2eb3c1a7d8f6135c5b1d40bb71baa0ecfaa6c
mkdir vendor-fix
curl -fsSL https://static.crates.io/crates/saturating-time/saturating-time-0.4.0.crate -o vendor-fix/crate.tgz
echo "802bdbfcca9a239cb46eeaaedea507e37bb13ba1a673762d2e2ef7a9dac63144  vendor-fix/crate.tgz" | sha256sum -c -
tar xzf vendor-fix/crate.tgz -C vendor-fix
mv vendor-fix/saturating-time-0.4.0 vendor-fix/saturating-time
patch -p1 < "$patch"
cd aether
# The static C++ runtime comes first, so users need no extra DLL.
mkdir ../static
cp "$(x86_64-w64-mingw32-g++-posix -print-file-name=libstdc++.a)" "$(x86_64-w64-mingw32-gcc-posix -print-file-name=libwinpthread.a)" ../static/
static=$(cd ../static && pwd)
CMAKE_POLICY_VERSION_MINIMUM=3.5 cargo rustc --release --features tor --target x86_64-pc-windows-gnu --bin aether -- \
  -L "native=$static" -C "link-arg=-L$static" -C link-arg=-Wl,-Bstatic -C link-arg=-lstdc++ -C link-arg=-lwinpthread
