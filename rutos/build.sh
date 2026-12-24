#!/bin/bash
# Build the RutOS packages for one Teltonika series: rutos/build.sh rutm|rutx
# Needs: Go >= 1.26, Node.js >= 20, npm, curl, patch, ar, tar, gzip.
set -euo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
TOP=$(dirname "$HERE")
CACHE=${WORK:-$TOP/work}/src
GO=${NETBIRD_GO:-go}
SERIES=${1:-}
case $SERIES in
	# MediaTek MT7621, without a floating point unit.
	rutm) ARCH=mips32r2el-1004kc-nf GOENV=(GOARCH=mipsle GOMIPS=softfloat) ;;
	# Qualcomm IPQ40xx, Cortex-A7.
	rutx) ARCH=cortexa7hf-neon-vfpv4 GOENV=(GOARCH=arm GOARM=7) ;;
	*) echo "Usage: $0 rutm|rutx" >&2; exit 2 ;;
esac
RELEASE=1
UI_VERSION=1.0.0

mk() { sed -n "s/^$1:=//p" "$TOP/net/netbird/Makefile"; }
VERSION=$(mk PKG_VERSION)

BUILD=$(mktemp -d)
trap 'chmod -R u+w "${BUILD:?}"; rm -rf "${BUILD:?}"' EXIT
mkdir -p "$CACHE" "$TOP/bundles" "$BUILD/root" "$BUILD/out" "$BUILD/ui"

tarball=$CACHE/netbird-$VERSION.tar.gz
if [ ! -f "$tarball" ]; then
	url=$(mk PKG_SOURCE_URL); url=${url%\?}
	curl -fsSL --retry 4 -o "$tarball.$$" "${url//'$(PKG_VERSION)'/$VERSION}"
	mv "$tarball.$$" "$tarball"
fi
echo "$(mk PKG_HASH)  $tarball" | sha256sum -c --quiet
tar xzf "$tarball" -C "$BUILD"
SRC=$BUILD/netbird-$VERSION
for p in "$TOP"/net/netbird/patches/*.patch "$HERE"/patches/*.patch; do
	patch -s -d "$SRC" -p1 < "$p"
done

# ipk NAME VERSION ARCH SECTION DEPENDS DESCRIPTION: packs $BUILD/root/NAME.
ipk() {
	local d=$BUILD/root/$1 b=$BUILD/ipk/$1 s
	mkdir -p "$b/control"
	cat > "$b/control/control" <<EOF
Package: $1
Version: $2
Description: $6
Section: $4
Priority: optional
Maintainer: OpenWrt-RutOS-Netbird-LuCI-VuCI
License: BSD-3-Clause
Architecture: $3
Depends: $5
EOF
	for s in postinst prerm postrm; do
		printf '#!/bin/sh\n. "${IPKG_INSTROOT}/lib/functions.sh"\ndefault_%s $0 $@\n' "$s" > "$b/control/$s"
		[ ! -f "$HERE/scripts/$1.$s" ] || cat "$HERE/scripts/$1.$s" >> "$b/control/$s"
		echo 'exit 0' >> "$b/control/$s"
		chmod 755 "$b/control/$s"
	done
	[ ! -d "$d/etc/config" ] || (cd "$d" && find etc/config -type f -printf '/%p\n') > "$b/control/conffiles"
	local t=(tar --owner=0 --group=0 --numeric-owner --sort=name --mtime=@0)
	"${t[@]}" -C "$b/control" -czf "$b/control.tar.gz" .
	"${t[@]}" -C "$d" -czf "$b/data.tar.gz" .
	echo 2.0 > "$b/debian-binary"
	(cd "$b" && ar rcD "$BUILD/out/$1_$2_$3.ipk" debian-binary control.tar.gz data.tar.gz)
}

cp -r "$HERE/netbird" "$BUILD/root/netbird"
mkdir -p "$BUILD/root/netbird/usr/bin"
(cd "$SRC" && env CGO_ENABLED=0 GOOS=linux "${GOENV[@]}" "$GO" build -trimpath \
	-ldflags "-s -w -X github.com/netbirdio/netbird/version.version=$VERSION" \
	-o "$BUILD/root/netbird/usr/bin/netbird" ./client)
ipk netbird "$VERSION-r$RELEASE" $ARCH net \
	"base-files, ca-bundle, iptables, ip6tables, ipset, kmodgroup-ipt-ipset, kmodgroup-ipt-nat, kmodgroup-ipt-nat6, kmodgroup-tun, kmodgroup-wireguard" \
	"WireGuard-based mesh VPN client"

cp -r "$HERE/vuci-app-netbird-api" "$BUILD/root/"
ipk vuci-app-netbird-api "$UI_VERSION-r$RELEASE" all web/api \
	"netbird, luajit, vuci-api-core" "NetBird API for the RutOS web interface"

(cd "$HERE/vuci-app-netbird-ui" && cp -r files src package.json package-lock.json vite.config.js "$BUILD/ui/")
(cd "$BUILD/ui" && npm ci --no-audit --no-fund && npm run build)
page=$BUILD/root/vuci-app-netbird-ui
cp -r "$BUILD/ui/files" "$page"
view=services/Netbird_$(cat "$BUILD"/ui/dest/* | md5sum | cut -c1-6)
mkdir -p "$page/www/views/services"
gzip -9nc "$BUILD/ui/dest/Netbird.js" > "$page/www/views/$view.js.gz"
sed -i "s|@VIEW@|$view|" "$page/usr/share/vuci/menu.d/netbird.json"
ipk vuci-app-netbird-ui "$UI_VERSION-r$RELEASE" all web/ui \
	"vuci-app-netbird-api, vuci-ui-core" "NetBird page for the RutOS web interface"

name=netbird-$VERSION-$RELEASE-rutos-7.27-$SERIES.tar.gz
tar czf "$TOP/bundles/$name" -C "$BUILD/out" .
ls -l "$BUILD/out"
echo "OK bundles/$name"
