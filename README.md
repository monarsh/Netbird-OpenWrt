# NetBird for OpenWrt (LuCI) and Teltonika RutOS (VuCI)

## OpenWrt devices

| Device | Architecture |
|---|---|
| NanoPi R2S, NanoPi R5S-LTS | `aarch64_generic` |
| CreatLentem CLT-R30B1 (112M) | `aarch64_cortex-a53` |
| x86_64 | `x86_64` |

OpenWrt releases: 19.07.5, 21.02.7, 23.05.6, 25.12.7.

Get the bundle for your release and architecture from the GitHub releases page.
On the router, `opkg print-architecture` or `apk --print-arch` shows the architecture.
Always use that result: FriendlyElec firmware 19.07.5 for the NanoPi R2S uses
`aarch64_cortex-a53`, not `aarch64_generic`.

## Install

Extract the bundle on the router. Then run the commands for your release.

OpenWrt 19.07, 21.02, 23.05:

    opkg update
    opkg install ./netbird_*.ipk ./luci-app-netbird_*.ipk

FriendlyElec firmware can show `Cannot satisfy the following dependencies: kmod-ipt-nat6`.
Its kernel contains this module, but `opkg` does not know it. If the next lines show
`Configuring netbird`, the installation is complete. `ip6tables -t nat -L` must show no error.

OpenWrt 25.12:

    apk update
    apk add --allow-untrusted ./netbird-*.apk ./luci-app-netbird-*.apk

Then open LuCI > Services > NetBird.

## Teltonika RUTM series (RutOS 7.27)

One bundle, `netbird-*-rutos-7.27-rutm.tar.gz`, is for all RUTM models.
It is tested with the RutOS 7.27.1 files in a virtual machine, not on a real router.
Do not use it on RUT, RUTX or other series.

1. Copy the bundle to `/tmp` on the router. Connect with SSH as `root`.
2. Run these commands:

       cd /tmp && tar xzf netbird-*-rutm.tar.gz
       opkg install ./netbird_*.ipk ./vuci-app-netbird-api_*.ipk ./vuci-app-netbird-ui_*.ipk

3. Open the web page > Services > VPN > NetBird. Set Enable and click Save & Apply.
4. Open the login address on the page, or enter a setup key.

NetBird uses about 48 MB of storage and 55 MB of memory. The packages have no
Teltonika signature. A firmware upgrade removes them: install them again after it.

## Build

`./build.sh` builds all sets. `./build.sh 25.12.7/x86_64` builds one set.
The script puts packages in `dist/` and archives in `bundles/`.
It needs Go 1.26 or later on the build host.

`rutos/build.sh` builds the RUTM bundle. It also needs Node.js 20 or later.

## Versions

This project uses semantic versioning. See `releases.md` for production releases
and `handover.md` for the current state.
