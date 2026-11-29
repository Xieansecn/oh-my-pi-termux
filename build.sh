#!/usr/bin/env bash
set -euo pipefail

die() {
	printf 'build.sh: %s\n' "$*" >&2
	exit 1
}

readonly BIONIC_ERR='requires native Termux/Android arm64 with Bionic libc (not Linux/glibc, macOS, proot, or non-arm64)'

ROOT="$(cd "$(dirname "$0")" && pwd -P)"
# Product source; override UPSTREAM_REPO for a fork that carries the same patch.
UPSTREAM_REPO="${UPSTREAM_REPO:-https://github.com/can1357/oh-my-pi.git}"
# Bundled patch targets v19.3.0; override UPSTREAM_REF only for a matching ref.
UPSTREAM_REF="${UPSTREAM_REF:-v19.3.0}"
# Patch version defaults to the ref tag without its leading `v`; override for a non-tag ref.
PATCH_VERSION="${PATCH_VERSION:-${UPSTREAM_REF#v}}"
# Repo-local build cache keeps rebuilds idempotent; override SRC to share a checkout.
SRC="${SRC:-$ROOT/.build/oh-my-pi}"
# Explicit NAPI wins; PATH shim is next on Termux, then the known cached tool path.
if [[ -z "${NAPI:-}" ]]; then
	if command -v napi >/dev/null 2>&1; then
		NAPI="$(command -v napi)"
	else
		NAPI="$HOME/.cache/omp-android/tools/node_modules/.bin/napi"
	fi
fi
# Derived from SRC so one override moves source and output; override OUT independently if needed.
OUT="${OUT:-$SRC/packages/natives/native/android-build}"
# Shipped with this repo; older versions stay alongside for reproducible builds.
PATCH="$ROOT/patches/android-bionic-build-v${PATCH_VERSION}.patch"
# Product artifact filename in OUT; derived from OUT.
ADDON="$OUT/pi_natives.android-arm64.node"

readonly ROOT
readonly UPSTREAM_REPO
readonly UPSTREAM_REF
readonly PATCH_VERSION
readonly SRC
readonly NAPI
readonly OUT
readonly PATCH
readonly ADDON

YES=0

usage() {
	cat <<EOF
Usage: build.sh [--yes] [--help]

Build the Termux Android arm64 addon (pi_natives.android-arm64.node) from
oh-my-pi. This script only builds; it does not install.
Without --yes, the script asks for confirmation before cloning or building (default: No).
Non-interactive runs must pass --yes.

Options:
  -h, --help          Show this help and exit
  -y, --yes           Skip the interactive confirmation

Environment overrides:
  UPSTREAM_REPO       Git repository to clone
                      (default: $UPSTREAM_REPO)
  UPSTREAM_REF        Branch or tag to build
                      (default: $UPSTREAM_REF)
  PATCH_VERSION       Patch version selected from patches/
                      (default: $PATCH_VERSION, from UPSTREAM_REF without a leading v)
  SRC                 Source checkout directory
                      (default: $SRC)
  NAPI                napi CLI executable
                      (default: $NAPI)
  OUT                 Output directory
                      (default: $OUT)

Examples:
  ./build.sh
  UPSTREAM_REF=v19.2.1 ./build.sh
  SRC=~/src/oh-my-pi OUT=~/out ./build.sh

On success the artifact absolute path is printed as the last line.
EOF
}

parse_args() {
	local arg
	for arg in "$@"; do
		case "$arg" in
			-h|--help)
				usage
				exit 0
				;;
			-y|--yes)
				YES=1
				;;
			-*)
				die "unknown option: $arg; try: build.sh --help"
				;;
			*)
				die "unexpected argument: $arg; build.sh takes no positional arguments; try: build.sh --help"
				;;
		esac
	done
}

preflight() {
	local tool p missing=() available=()
	if [[ ! -x "$NAPI" ]]; then
		die "napi is not executable: $NAPI; set NAPI=/path/to/napi or install @napi-rs/cli (npm install -g @napi-rs/cli)"
	fi
	for tool in git bun llvm-strip file readelf; do
		if ! command -v "$tool" >/dev/null 2>&1; then
			missing+=("$tool")
		fi
	done
	if ((${#missing[@]})); then
		die "missing required tools: ${missing[*]}; install with: pkg install git binutils llvm file (Bun: https://bun.sh)"
	fi
	if [[ ! -f "$PATCH" ]]; then
		for p in "$ROOT"/patches/android-bionic-build-v*.patch; do
			if [[ -e "$p" ]]; then
				available+=("${p##*/}")
			fi
		done
		die "patch not found: $PATCH; available: ${available[*]:-none}; set PATCH_VERSION to a supported version (see --help)"
	fi
}

# Rejects Linux/glibc, macOS, proot and non-arm64 hosts.
require_bionic() {
	local prefix platform arch kernel abi linker bun_path bun_info
	if [[ -z "${PREFIX:-}" ]]; then
		die "$BIONIC_ERR"
	fi
	if ! prefix=$(readlink -f "$PREFIX" 2>/dev/null); then
		die "$BIONIC_ERR"
	fi
	case "$prefix" in
		/data/data/*/files/usr|/data/user/0/*/files/usr) ;;
		*) die "$BIONIC_ERR" ;;
	esac
	if ! platform=$(bun -e 'process.stdout.write(process.platform)' 2>/dev/null); then
		die "$BIONIC_ERR"
	fi
	if [[ "$platform" != android ]]; then
		die "$BIONIC_ERR"
	fi
	if ! arch=$(bun -e 'process.stdout.write(process.arch)' 2>/dev/null); then
		die "$BIONIC_ERR"
	fi
	if [[ "$arch" != arm64 ]]; then
		die "$BIONIC_ERR"
	fi
	if ! kernel=$(uname -o 2>/dev/null); then
		die "$BIONIC_ERR"
	fi
	if [[ "$kernel" != Android ]]; then
		die "$BIONIC_ERR"
	fi
	if ! command -v getprop >/dev/null 2>&1; then
		die "$BIONIC_ERR"
	fi
	if ! abi=$(getprop ro.product.cpu.abi 2>/dev/null); then
		die "$BIONIC_ERR"
	fi
	if [[ "$abi" != arm64-v8a ]]; then
		die "$BIONIC_ERR"
	fi
	if [[ ! -e /system/bin/linker64 ]]; then
		die "$BIONIC_ERR"
	fi
	if ! linker=$(readlink -f /system/bin/linker64 2>/dev/null) || [[ ! -x "$linker" ]]; then
		die "$BIONIC_ERR"
	fi
	if ! bun_path=$(command -v bun 2>/dev/null); then
		die "$BIONIC_ERR"
	fi
	if ! bun_path=$(readlink -f "$bun_path" 2>/dev/null); then
		die "$BIONIC_ERR"
	fi
	if ! bun_info=$(file -b -L "$bun_path" 2>/dev/null); then
		die "$BIONIC_ERR"
	fi
	case "$bun_info" in
		*"ELF 64-bit LSB"*) ;;
		*) die "$BIONIC_ERR" ;;
	esac
	case "$bun_info" in
		*"ARM aarch64"*) ;;
		*) die "$BIONIC_ERR" ;;
	esac
	case "$bun_info" in
		*"/system/bin/linker64"*|*"/apex/com.android.runtime/bin/linker64"*) ;;
		*) die "$BIONIC_ERR" ;;
	esac
}

fetch_source() {
	local head ref
	if [[ -d "$SRC" ]]; then
		if ! git -C "$SRC" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
			die "source path exists but is not a git worktree: $SRC; remove it or set SRC to another directory"
		fi
		head=$(git -C "$SRC" rev-parse --short HEAD 2>/dev/null) || head=unknown
		ref=$(git -C "$SRC" rev-parse --abbrev-ref HEAD 2>/dev/null) || ref=unknown
		if [[ "$ref" == HEAD ]]; then
			ref=$(git -C "$SRC" describe --tags --always 2>/dev/null) || ref=detached
		fi
		printf 'build.sh: reusing checkout %s (HEAD %s, ref %s)\n' "$SRC" "$head" "$ref"
		return
	fi
	if [[ -e "$SRC" ]]; then
		die "source path is not a directory: $SRC; remove it or set SRC to another directory"
	fi
	if ! git clone --quiet --depth 1 --branch "$UPSTREAM_REF" "$UPSTREAM_REPO" "$SRC"; then
		die "cannot clone $UPSTREAM_REPO@$UPSTREAM_REF into $SRC; check network access and that the ref exists (set UPSTREAM_REPO/UPSTREAM_REF)"
	fi
}

apply_patch() {
	local patch="$PATCH"
	if git -C "$SRC" apply --check --reverse "$patch" >/dev/null 2>&1; then
		printf 'build.sh: patch already applied to %s\n' "$SRC"
	else
		if ! git -C "$SRC" diff --quiet; then
			die "dirty worktree: $SRC; commit or stash changes in the checkout, or use a clean SRC"
		fi
		if ! git -C "$SRC" diff --cached --quiet; then
			die "dirty index (staged changes): $SRC; commit or stash changes in the checkout, or use a clean SRC"
		fi
		if ! git -C "$SRC" apply --check "$patch" >/dev/null 2>&1; then
			die "patch does not apply to $SRC; rebase $patch onto $UPSTREAM_REF, or set PATCH_VERSION/UPSTREAM_REF to matching versions"
		fi
		if ! git -C "$SRC" apply "$patch" >/dev/null 2>&1; then
			die "cannot apply $patch to $SRC; check the checkout state and retry, or rebase the patch onto $UPSTREAM_REF"
		fi
	fi
	if ! git -C "$SRC" diff --check >/dev/null 2>&1; then
		die "patch introduced whitespace errors in $SRC; fix $patch or the checkout"
	fi
}

build() {
	if ! mkdir -p "$OUT"; then
		die "cannot create output dir: $OUT; set OUT to a writable directory"
	fi
	if ! (
		cd "$SRC/crates/natives"
		CARGO_BUILD_JOBS=2 \
		CMAKE_POLICY_VERSION_MINIMUM=3.5 \
		PCRE2_SYS_STATIC=1 \
		RUSTC_BOOTSTRAP=1 \
		RUSTFLAGS='-C target-cpu=generic' \
		"$NAPI" build \
			--manifest-path Cargo.toml \
			--package-json-path "$SRC/packages/natives/package.json" \
			--platform \
			--no-js \
			--dts index.d.ts \
			-o "$OUT" \
			--profile local
	); then
		die "build failed: napi exited with an error; see the output above and check the toolchain"
	fi
}

strip() {
	if ! llvm-strip --strip-unneeded "$ADDON"; then
		die "strip failed: cannot strip $ADDON"
	fi
}

stamp() {
	if ! bun "$SRC/scripts/stamp-native-version.ts" "$ADDON"; then
		die "stamp failed: cannot write the native version to $ADDON"
	fi
}

verify() {
	local info exports src_version addon_version dynamic
	if [[ ! -f "$ADDON" ]]; then
		die "addon not found after build: $ADDON; check that napi build wrote pi_natives.android-arm64.node into OUT"
	fi
	if ! info=$(file -b "$ADDON"); then
		die "cannot inspect addon: $ADDON"
	fi
	if [[ "$info" != *"ARM aarch64"* ]]; then
		die "addon is not ARM aarch64: $info; build on Android arm64 with the Android/Bionic toolchain"
	fi
	if ! dynamic=$(readelf -d "$ADDON" 2>/dev/null); then
		die "cannot read addon dynamic section: $ADDON"
	fi
	case "$dynamic" in
		*"libc.so.6"*) die "addon is linked against glibc (libc.so.6) instead of Bionic libc; rebuild with the Termux/Android Bionic toolchain" ;;
	esac
	case "$dynamic" in
		*"[libc.so]"*) ;;
		*) die "addon is not linked against Bionic libc (no [libc.so]); build for Termux/Android with the Bionic toolchain" ;;
	esac
	if ! src_version=$(bun -e 'process.stdout.write(require(process.argv[1]).version)' "$SRC/packages/natives/package.json"); then
		die "cannot read source natives version: $SRC/packages/natives/package.json; check the source checkout"
	fi
	if ! addon_version=$(bun -e 'process.stdout.write(require(process.argv[1]).__piNativesBuildVersion())' "$ADDON"); then
		die "cannot load addon or read __piNativesBuildVersion(): $ADDON; wrong ABI/architecture or missing export; the addon may be stale or incorrectly built"
	fi
	if [[ "$addon_version" != "$src_version" ]]; then
		die "version mismatch: source $src_version vs addon $addon_version; stamp the addon with scripts/stamp-native-version.ts or rebuild"
	fi
	if ! exports=$(bun -e 'const a = require(process.argv[1]); console.log(`loaded ${Object.keys(a).length} exports; version=${a.__piNativesBuildVersion()}`)' "$ADDON"); then
		die "cannot load addon with bun: $ADDON; wrong ABI/architecture or unresolved Bionic symbols"
	fi
	printf '%s\n' "$exports"
}

main() {
	local answer
	parse_args "$@"
	if ((YES == 0)) && [[ ! -t 0 ]]; then
		die "confirmation requires a terminal; pass --yes for non-interactive builds"
	fi
	cd "$ROOT"
	printf 'build.sh: build plan\n'
	printf '  repo:  %s\n' "$UPSTREAM_REPO"
	printf '  ref:   %s\n' "$UPSTREAM_REF"
	printf '  patch: %s\n' "$PATCH"
	printf '  src:   %s\n' "$SRC"
	printf '  out:   %s\n' "$OUT"
	preflight
	require_bionic
	if ((YES == 0)); then
		printf 'build.sh: clone/build can take a long time.\nProceed? [y/N] ' >&2
		if ! read -r answer; then
			die "no confirmation input; pass --yes for non-interactive builds"
		fi
		case "$answer" in
			y|Y) ;;
			*)
				printf '\n' >&2
				die "aborted by user; nothing was built"
				;;
		esac
	fi
	fetch_source
	apply_patch
	build
	strip
	stamp
	verify
	printf '%s\n' "$(readlink -f "$ADDON")"
}

main "$@"
