#!/usr/bin/env bash
set -euo pipefail
cd "$(git rev-parse --show-toplevel)"
exec > >(tee "$HOME/lfx-setup.log") 2>&1
add_remote() {
  git -C "$1" remote get-url "$2" >/dev/null 2>&1 || git -C "$1" remote add "$2" "https://github.com/$3.git"
}
add_remote . upstream bsc-loca/core_tile
if [ ! -d ../riscv-formal/.git ]; then
  git clone https://github.com/lily1c/riscv-formal.git ../riscv-formal
fi
add_remote ../riscv-formal upstream YosysHQ/riscv-formal
# Resolve the relative BSC links against the original organization.
while read -r key url; do
  if [[ $url == ../* ]]; then
    git config --local "$key" "https://github.com/bsc-loca/${url#../}"
  fi
done < <(git config -f .gitmodules --get-regexp '^submodule\..*\.url$')
core=rtl/core/sargantana
git submodule update --init --recursive -- "$core"
add_remote "$core" fork lily1c/sargantana
if ! git -C "$core" symbolic-ref -q HEAD >/dev/null; then
  git -C "$core" switch -c lfx-rvfi || git -C "$core" switch lfx-rvfi
fi
sudo apt-get update -qq
sudo env DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends gcc-riscv64-unknown-elf device-tree-compiler libboost-regex-dev verilator g++ make flex bison
if [ ! -x "$HOME/oss-cad-suite/bin/sby" ]; then
  archive=$(mktemp)
  curl -fLsS --retry 3 https://github.com/YosysHQ/oss-cad-suite-build/releases/download/2026-12-25/oss-cad-suite-linux-x64-20261225.tgz -o "$archive"
  echo "a4ade254b907ec8c3b886131926ab1ff58bf60e583599c0119a32d99af9a847a  $archive" | sha256sum -c -
  tar -xzf "$archive" -C "$HOME"
  rm -f "$archive"
fi
line='export PATH="$HOME/oss-cad-suite/bin:$PATH"'
grep -Fxq "$line" "$HOME/.bashrc" || echo "$line" >> "$HOME/.bashrc"
export PATH="$HOME/oss-cad-suite/bin:$PATH"
yosys -V
sby --help >/dev/null
verilator --version
riscv64-unknown-elf-gcc -dumpversion
git submodule update --init --recursive --jobs 3 -- rtl/common_cells rtl/icache/icache rtl/icache/vidriol rtl/dcache simulator/bsc-dm simulator/reference/riscv-isa-sim riscv-tests
df -h /workspaces
echo 'LFX setup complete'
