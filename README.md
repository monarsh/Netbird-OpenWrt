# NetBird and LuCI packages for OpenWrt

| Device | Architecture |
|---|---|
| NanoPi R2S, NanoPi R5S-LTS | `aarch64_generic` |
| CreatLentem CLT-R30B1 (112M) | `aarch64_cortex-a53` |
| x86_64 | `x86_64` |

OpenWrt releases: 19.07.5, 21.02.7, 23.05.6, 25.12.7.

Get the bundle for your release and architecture from the GitHub releases page.
On the router, `opkg print-architecture` or `apk --print-arch` shows the architecture.

## Install

Extract the bundle on the router. Then run the commands for your release.

OpenWrt 19.07, 21.02, 23.05:

    opkg update
    opkg install ./netbird_*.ipk ./luci-app-netbird_*.ipk

OpenWrt 25.12:

    apk update
    apk add --allow-untrusted ./netbird-*.apk ./luci-app-netbird-*.apk

Then open LuCI > Services > NetBird.

## Build

`./build.sh` builds all sets. `./build.sh 25.12.7/x86_64` builds one set.
The script puts packages in `dist/` and archives in `bundles/`.
It needs Go 1.26 or later on the build host.

## Versions

This project uses semantic versioning. See `releases.md` for production releases
and `handover.md` for the current state.
