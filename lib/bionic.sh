readonly BIONIC_ERR='requires native Termux/Android arm64 with Bionic libc (not Linux/glibc, macOS, proot, or non-arm64)'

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
