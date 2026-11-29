#!/usr/bin/env bash
set -euo pipefail

die() {
	printf 'patch.sh: %s\n' "$*" >&2
	exit 1
}

readonly BIONIC_ERR='requires native Termux/Android arm64 with Bionic libc (not Linux/glibc, macOS, proot, or non-arm64)'

ROOT="$(cd "$(dirname "$0")" && pwd -P)"
readonly ROOT

usage() {
	cat <<'EOF'
Usage: patch.sh [--help] [ADDON]

Install the Termux Android arm64 addon (pi_natives.android-arm64.node) and the
JS adapters from native/ into the installed @oh-my-pi/pi-natives package.

Arguments:
  ADDON               Path to the downloaded pi_natives.android-arm64.node
                      (same as the ADDON environment variable)

Options:
  -h, --help          Show this help and exit

Examples:
  ./patch.sh ~/Download/pi_natives.android-arm64.node
  ADDON=~/Download/pi_natives.android-arm64.node ./patch.sh

Requires native Termux on Android arm64 with Bionic libc. The addon must match
the installed CLI and natives versions.
EOF
}

abs_path() {
	local p
	if ! p=$(readlink -f -- "$1" 2>/dev/null); then
		case "$1" in
			/*) p="$1" ;;
			*) p="$(pwd -P)/$1" ;;
		esac
	fi
	printf '%s\n' "$p"
}

parse_args() {
	local arg pos="" env_addon="${ADDON:-}" pos_abs="" env_abs=""
	for arg in "$@"; do
		case "$arg" in
			-h|--help)
				usage
				exit 0
				;;
			-*)
				die "unknown option: $arg; try: patch.sh --help"
				;;
			*)
				if [[ -n "$pos" ]]; then
					die "unexpected argument: $arg; only one addon path is allowed; try: patch.sh --help"
				fi
				pos="$arg"
				;;
		esac
	done
	if [[ -n "$pos" ]]; then
		pos_abs=$(abs_path "$pos")
	fi
	if [[ -n "$env_addon" ]]; then
		env_abs=$(abs_path "$env_addon")
	fi
	if [[ -n "$pos_abs" && -n "$env_abs" && "$pos_abs" != "$env_abs" ]]; then
		die "ADDON and the positional argument disagree: '$env_addon' vs '$pos'; pass the addon path once (see --help)"
	fi
	ADDON="${pos_abs:-$env_abs}"
	if [[ -z "$ADDON" ]]; then
		die "addon path required; pass the .node file or set ADDON (see --help)"
	fi
}

# The Bionic guard needs these tools; check them first for an actionable error.
need_tools() {
	local tool missing=()
	for tool in bun file; do
		if ! command -v "$tool" >/dev/null 2>&1; then
			missing+=("$tool")
		fi
	done
	if ((${#missing[@]})); then
		die "missing required tools: ${missing[*]}; install Bun from https://bun.sh and file with: pkg install file"
	fi
}

# omp is derived from PATH; no user input needed. Capability checks replace path assumptions.
need_omp() {
	local omp
	if ! omp=$(command -v omp 2>/dev/null); then
		die "omp not found in PATH; install @oh-my-pi/pi-coding-agent (bun add -g @oh-my-pi/pi-coding-agent)"
	fi
	if ! OMP_BIN=$(readlink -f "$omp" 2>/dev/null); then
		die "cannot resolve omp path: $omp; reinstall @oh-my-pi/pi-coding-agent and make sure omp is on PATH"
	fi
	if [[ ! -f "$OMP_BIN" || ! -x "$OMP_BIN" ]]; then
		die "omp is not executable: $OMP_BIN; reinstall @oh-my-pi/pi-coding-agent and make sure omp is on PATH"
	fi
}

# JS patch files ship in this repo, so the source dir is fixed; no user input needed.
need_native() {
	NATIVE_DIR="$ROOT/native"
	if [[ ! -d "$NATIVE_DIR" ]]; then
		die "native dir not found: $NATIVE_DIR; run patch.sh from a complete checkout of this repository"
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

# Resolve both packages from omp by capability; no user input or path substring needed.
resolve_dirs() {
	local cli_pkg natives_pkg
	# Keep bun stderr visible so resolution failures stay diagnosable.
	if ! cli_pkg=$(bun -e 'const {createRequire}=require("node:module"); process.stdout.write(createRequire(process.argv[1]).resolve("@oh-my-pi/pi-coding-agent/package.json"))' "$OMP_BIN"); then
		die "cannot resolve @oh-my-pi/pi-coding-agent from omp; reinstall @oh-my-pi/pi-coding-agent and @oh-my-pi/pi-natives (bun add -g @oh-my-pi/pi-coding-agent)"
	fi
	if ! natives_pkg=$(bun -e 'const {createRequire}=require("node:module"); process.stdout.write(createRequire(process.argv[1]).resolve("@oh-my-pi/pi-natives/package.json"))' "$OMP_BIN"); then
		die "cannot resolve @oh-my-pi/pi-natives from omp; reinstall @oh-my-pi/pi-natives via @oh-my-pi/pi-coding-agent"
	fi
	CLI_ROOT="${cli_pkg%/package.json}"
	PKG_ROOT="${natives_pkg%/package.json}"
	INSTALL_DIR="$PKG_ROOT/native"
	if [[ ! -d "$INSTALL_DIR" ]]; then
		die "natives install dir not found: $INSTALL_DIR; reinstall @oh-my-pi/pi-natives"
	fi
}

check_inputs() {
	local f
	if [[ ! -e "$ADDON" ]]; then
		die "addon not found: $ADDON; download pi_natives.android-arm64.node and pass its path (see --help)"
	fi
	if [[ -d "$ADDON" ]]; then
		die "addon path is a directory: $ADDON; pass the downloaded pi_natives.android-arm64.node file (see --help)"
	fi
	if [[ ! -f "$ADDON" ]]; then
		die "addon is not a regular file: $ADDON; pass the downloaded pi_natives.android-arm64.node file (see --help)"
	fi
	if [[ ! -s "$ADDON" ]]; then
		die "addon is empty: $ADDON; download pi_natives.android-arm64.node again (see --help)"
	fi
	for f in loader-state.js desktop-adapter.js desktop.js; do
		if [[ ! -f "$NATIVE_DIR/$f" ]]; then
			die "missing $f in source native dir: $NATIVE_DIR/$f; run patch.sh from a complete checkout of this repository"
		fi
	done
}

check_versions() {
	local cli_version pkg_version addon_version
	# Keep bun stderr visible so version read failures stay diagnosable.
	if ! cli_version=$(bun -e 'process.stdout.write(require(process.argv[1]).version)' "$CLI_ROOT/package.json"); then
		die "cannot read installed CLI version from $CLI_ROOT/package.json; reinstall @oh-my-pi/pi-coding-agent"
	fi
	if ! pkg_version=$(bun -e 'process.stdout.write(require(process.argv[1]).version)' "$PKG_ROOT/package.json"); then
		die "cannot read installed natives version from $PKG_ROOT/package.json; reinstall @oh-my-pi/pi-natives via @oh-my-pi/pi-coding-agent"
	fi
	if ! addon_version=$(bun -e 'const a=require(process.argv[1]); if (typeof a.__piNativesBuildVersion !== "function") { console.error("missing __piNativesBuildVersion() export"); process.exit(1); } process.stdout.write(a.__piNativesBuildVersion())' "$ADDON"); then
		die "cannot load addon or read __piNativesBuildVersion(): $ADDON; wrong file or wrong ABI; expected a loadable Android arm64 pi_natives.android-arm64.node (see --help)"
	fi
	if [[ "$cli_version" != "$pkg_version" || "$pkg_version" != "$addon_version" ]]; then
		die "version mismatch: CLI $cli_version, natives $pkg_version, addon $addon_version; reinstall matching versions or use a matching addon"
	fi
}

put_file() {
	local src="$1" dst="$2" mode="$3" err
	if err=$(install -m "$mode" "$src" "$dst" 2>&1); then
		printf 'patch.sh: %s -> %s: Success\n' "$src" "$dst"
	else
		printf 'patch.sh: %s -> %s: failed\n' "$src" "$dst"
		err="${err//$'\n'/ }"
		die "install failed: $src -> $dst${err:+: $err}"
	fi
}

install_all() {
	local f
	put_file "$ADDON" "$INSTALL_DIR/pi_natives.android-arm64.node" 755
	for f in loader-state.js desktop-adapter.js desktop.js; do
		put_file "$NATIVE_DIR/$f" "$INSTALL_DIR/$f" 644
	done
	printf 'Success\n'
}

main() {
	parse_args "$@"
	need_tools
	require_bionic
	need_omp
	need_native
	cd "$ROOT"
	resolve_dirs
	printf 'patch.sh: addon        %s\n' "$ADDON"
	printf 'patch.sh: source dir   %s\n' "$NATIVE_DIR"
	printf 'patch.sh: cli root     %s\n' "$CLI_ROOT"
	printf 'patch.sh: natives root %s\n' "$PKG_ROOT"
	printf 'patch.sh: install dir  %s\n' "$INSTALL_DIR"
	check_inputs
	check_versions
	install_all
}

main "$@"
