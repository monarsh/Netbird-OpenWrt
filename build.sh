#!/bin/bash
# Build netbird and luci-app-netbird with the official OpenWrt SDKs.
# Usage: ./build.sh [release/arch ...]      e.g. ./build.sh 25.12.7/x86_64
# Needs: Go >= 1.26, make, gcc, xz, zstd, curl, gawk, unzip, rsync, file, python3.
set -euo pipefail
TOP=$(cd "$(dirname "$0")" && pwd)
WORK=${WORK:-$TOP/work}
NETBIRD_GO=${NETBIRD_GO:-$(readlink -f "$(command -v go)")}
BASE=https://downloads.openwrt.org/releases
ALL="19.07.5/aarch64_generic 19.07.5/aarch64_cortex-a53 19.07.5/x86_64
21.02.7/aarch64_generic 21.02.7/aarch64_cortex-a53 21.02.7/x86_64
23.05.6/aarch64_generic 23.05.6/aarch64_cortex-a53 23.05.6/x86_64
25.12.7/aarch64_generic 25.12.7/aarch64_cortex-a53 25.12.7/x86_64"

target() {
	case $1 in
	*/x86_64) echo x86/64 ;;
	19.07*/aarch64_generic) echo armvirt/64 ;;
	*/aarch64_generic) echo rockchip/armv8 ;;
	19.07*/aarch64_cortex-a53 | 21.02*/aarch64_cortex-a53) echo mediatek/mt7622 ;;
	*/aarch64_cortex-a53) echo mediatek/filogic ;;
	*) echo "unknown target: $1" >&2; exit 1 ;;
	esac
}

# The SDK ships links to tools of the OpenWrt build server. Point them to
# the tools of this host.
fix_host_tools() {
	local f n t
	for f in "$1"/staging_dir/host/bin/*; do
		n=${f##*/}
		if [ -L "$f" ]; then
			case $(readlink "$f") in /*) ;; *) continue ;; esac
		else
			[ "$(stat -c %s "$f")" -lt 200 ] || continue
			case $(head -c 200 "$f" | tr -d '\0') in /*) ;; *) continue ;; esac
		fi
		case $n in
		ldconfig) t=/bin/true ;;
		python) t=$(command -v python3) ;;
		*) t=$(command -v "$n" || true) ;;
		esac
		rm -f "$f"
		[ -z "$t" ] || ln -s "$t" "$f"
	done
	touch "$1/staging_dir/host/.prereq-build"
}

# Some networks refuse the "?/file" address that the SDK makes from
# PKG_SOURCE_URL. The SDK compares this file with PKG_HASH.
fetch_source() {
	local mk=$TOP/net/netbird/Makefile ver url f
	ver=$(sed -n 's/^PKG_VERSION:=//p' "$mk")
	url=$(sed -n 's/^PKG_SOURCE_URL:=//p' "$mk")
	url=${url%\?}; url=${url//'$(PKG_VERSION)'/$ver}
	f=$WORK/src/netbird-$ver.tar.gz
	[ -f "$f" ] && return
	curl -fsSL --retry 4 -o "$f.$$" "$url"
	mv "$f.$$" "$f"
}

build() {
	local id=$1 rel=${1%%/*} arch=${1#*/} url sum file sdk out p
	url=$BASE/$rel/targets/$(target "$id")
	mkdir -p "$WORK/dl" "$WORK/src" "$WORK/sdk"
	read -r sum file < <(curl -fsSL --retry 4 "$url/sha256sums" | grep openwrt-sdk- | tr -d '*')
	[ -f "$WORK/dl/$file" ] || curl -fsSL --retry 4 -o "$WORK/dl/$file" "$url/$file"
	echo "$sum  $WORK/dl/$file" | sha256sum -c --quiet
	sdk=$WORK/sdk/${file%.tar.*}
	[ -d "$sdk" ] || tar xf "$WORK/dl/$file" -C "$WORK/sdk"
	fix_host_tools "$sdk"
	rm -rf "$sdk/package/netbird" "$sdk/package/luci-app-netbird"
	cp -r "$TOP/net/netbird" "$TOP/luci-app-netbird" "$sdk/package/"
	fetch_source
	rm -rf "$sdk/dl"; ln -s "$WORK/src" "$sdk/dl"
	export FORCE_UNSAFE_CONFIGURE=1
	# The SDK selects all packages and kernel modules by default.
	sed -i '/^config PACKAGE_/,/^$/d' "$sdk/Config-build.in"
	printf '%s\n' '# CONFIG_ALL is not set' '# CONFIG_ALL_KMODS is not set' \
		'# CONFIG_ALL_NONSHARED is not set' \
		CONFIG_PACKAGE_netbird=m CONFIG_PACKAGE_luci-app-netbird=m > "$sdk/.config"
	make -C "$sdk" defconfig
	for p in netbird luci-app-netbird; do
		make -C "$sdk" "package/$p/clean" V=s
		make -C "$sdk" "package/$p/compile" V=s NETBIRD_GO="$NETBIRD_GO"
	done
	out=$TOP/dist/openwrt-$rel/$arch
	rm -rf "$out"; mkdir -p "$out"
	find "$sdk/bin" -type f \( -name 'netbird[_-]*.[ia]pk' -o -name 'luci-app-netbird[_-]*.[ia]pk' \) -exec cp {} "$out/" \;
	[ "$(ls "$out" | wc -l)" = 2 ] || { echo "wrong package count in $out" >&2; exit 1; }
}

bundle() {
	local ver name
	ver=$(sed -n 's/^PKG_VERSION:=//p' "$TOP/net/netbird/Makefile")-$(sed -n 's/^PKG_RELEASE:=//p' "$TOP/net/netbird/Makefile")
	name=netbird-$ver-openwrt-${1/\//-}.tar.gz
	mkdir -p "$TOP/bundles"
	tar czf "$TOP/bundles/$name" -C "$TOP/dist/openwrt-$1" .
}

for id in ${*:-$ALL}; do
	mkdir -p "$WORK/log"; log=$WORK/log/${id//\//-}.log
	# Bash ignores "set -e" inside "if" and "||", so get the status separately.
	set +e; (set -e; build "$id"; bundle "$id") >"$log" 2>&1; rc=$?; set -e
	[ $rc = 0 ] || { echo "FAILED $id (see $log)"; exit 1; }
	echo "OK $id"
done
