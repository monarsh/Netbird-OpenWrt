# Handover

## Current state

- Version: `v1.0.0` (production), prepared on 2026-12-24. The owner asked for it.
  It is published only after the owner runs the release workflow. Check the GitHub
  releases page for the actual state.
- `v1.0.0-beta.1` was never published. GitHub had no pre-release, draft or tag to delete.
- Pre-release `v1.1.0-beta.1` (Teltonika RUTM and RUTX) is prepared on `main`, not published.
  To publish `v1.0.0` without this work, start the workflow with the commit
  `0556744a370b4e9e97279393a2f09fde94efee4d`. The newest commit is for `v1.1.0-beta.1`.
- The repository is now `monarsh/OpenWrt-RutOS-Netbird-LuCI-VuCI`. In the session
  that did this work, only the old name `monarsh/netbird-openwrt` had access.
- NetBird 0.85.2, package release 3. `luci-app-netbird` 1.0.0-1.
- 12 package sets: OpenWrt 19.07.5, 21.02.7, 23.05.6, 25.12.7 for
  `aarch64_generic`, `aarch64_cortex-a53`, `x86_64`.

## Rules from the owner

1. Use semantic versioning.
2. Publish each fix or change as a pre-release with a tag (for example `v1.0.1-beta.1`).
3. Release a production version only when the owner asks for it.
4. A production version concludes its pre-releases. Write its notes in `releases.md`.
5. After each fix or change: update this file, commit, and push to `main`.
6. GitHub Actions: use a GitHub-hosted runner while the repository is public, and a
   self-hosted runner if it is private. It is public since 2026-12-24.
7. Reply to the owner in Simplified Technical English: answer first, then the
   reason, then the steps. Maximum 15 lines, 20 words in a sentence.

## How to publish

Claude sessions cannot create tags or releases in this repository. They can push to `main`.

1. Add a section `## Changes in <version>` to this file. For a production version,
   add `## <version>` to `releases.md`.
2. Push to `main`.
3. The owner opens Actions > Release > Run workflow and enters the version.
   An optional commit ID builds an older commit.

The workflow builds all sets, creates the tag and publishes the release.

## Files

- `.github/workflows/release.yml`: build and release on GitHub-hosted runners.
- `net/netbird/`: package, init script, patch.
- `luci-app-netbird/`: LuCI page and its backend `/usr/libexec/netbird-luci`.
- `build.sh`: downloads the official SDKs and builds the packages.
- `rutos/`: packages for Teltonika RUTM and RUTX. `rutos/build.sh 7.27/rutm|7.27/rutx|7.19/rutm`
  builds one bundle without the Teltonika SDK.
  - `patches/`: only for RutOS. `netbird/`: init script, `netbird-connect`, `netbird-status`.
  - `vuci-app-netbird-api/`: Lua API. `vuci-app-netbird-ui/`: Vue page. `scripts/`: install scripts.

## Changes in v1.1.0-beta.1

1. New: packages for the Teltonika RUTM (RutOS 7.27 and 7.19) and RUTX (RutOS 7.27)
   series, with a page in Services > VPN > NetBird.
2. The release workflow builds the RutOS bundles and accepts an optional commit ID.

Limits:

- Tested in virtual machines with the RutOS files (RUTM 7.19 and 7.27.1, RUTX 7.27.2), not on real routers.
- The packages have no Teltonika signature. Install them with SSH.
- A RutOS firmware upgrade removes the packages. Install them again after it.

## Changes in v1.0.0-beta.1

These changes are in `v1.0.0`.

1. First packages and LuCI page.
2. Fix: `context deadline exceeded` on routers with mwan3. The default NetBird mark
   `0x1bd00` with the mwan3 mask `0x3f00` is `0x3d00`, a mwan3 blackhole rule.
   The init script sets `NB_FWMARK_BASE=0x1000000`.
3. Fix: `Extension MASQUERADE revision 0 not supported` on 25.12 with mwan3.
   mwan3 installs `iptables-nft`, and NetBird then selects iptables. The patch
   `100-prefer-nftables.patch` adds `NB_PREFER_NFTABLES`. The init script sets it
   on systems with fw4.

## RutOS facts

- All RUTM models use one firmware: MT7621, `mipsle` softfloat, kernel 6.12.
- All RUTX models use one firmware: IPQ40xx, ARMv7 with NEON, kernel 6.6.
- Both have fw3, iptables-legacy, mwan3 and the same web interface files.
- RUTM 7.19 is different from 7.27: OpenWrt package format, architecture `mipsel_24kc`,
  kernel 6.6 without IPv6 NAT, no event `firewall.restart`. `netbird-connect` disables IPv6
  if IPv6 NAT is missing. `rutos/7.19/` adds a hotplug script that sends the event.
  Teltonika changed the format in 7.26. Versions 7.20 to 7.25 are not checked.
- RUT2M (RUT200, RUT241, RUT260) cannot hold NetBird. RutOS 7.20 leaves 4.2 MB of the
  16 MB flash free. The NetBird binary needs 9.4 MB with the strongest xz compression.
  The kernel has no USB storage driver. These routers have 128 MB of memory.
- Only `/etc` and `/usr/local` are writable. `opkg` installs in `/usr/local`.
- The kernel has no `xt_addrtype` and no nftables NAT. `200-no-addrtype.patch` adds
  `NB_NO_ADDRTYPE`. With it, the rule for redirected traffic matches the NetBird
  address of the router only, not its other local addresses.
- NetBird gives the full status to root only. The web server is not root, so
  `netbird-status` writes `/var/run/netbird/status.json` when the page asks.
  The web server can write only to `/var/run/netbird/req`.
- `/etc/init.d/netbird stop` removes the procd triggers. Use `restart` to stop a
  disabled service, or the page cannot start it again.
- `fw3 restart` removes the NetBird rules. RutOS then sends the event
  `firewall.restart`, and the init script restarts NetBird.
- The files of Teltonika have a restrictive licence. Do not put them in this repository.

## Test results

- RutOS 7.27.1 files in a MIPS virtual machine (256 MB, OpenWrt kernel 6.12 without the
  modules that RutOS lacks), with a local NetBird server and one Linux peer:
  - Pass: install, reinstall, uninstall, start at boot, page, wrong input, enable, disable,
    browser login address, setup key, logout, traffic in both directions, firewall restart.
  - NetBird uses about 54 MB of memory.
  - The same tests pass on RUTX: RutOS 7.27.2 files in an ARMv7 virtual machine (256 MB,
    OpenWrt kernel 6.6). NetBird uses about 48 MB of memory there. The browser login
    address and the reinstallation were tested on RUTM 7.27 only.
  - The same tests pass on RUTM 7.19 (OpenWrt kernel 6.6): about 52 MB of memory.
  - NetBird iptables tests pass. Three IPv6 tests cannot run: they need `veth`.
  - Not tested: real routers, a mobile connection, mwan3 with more than one WAN, exit node,
    routes to the LAN, installation from the web page.

- x86_64 virtual machines, all four OpenWrt releases: install and LuCI buttons pass.
- NetBird privileged firewall tests pass on all four. Not run: performance tests,
  and tests that need network namespaces or `veth`, which these kernels lack.
- 25.12 with mwan3 dependencies: the MASQUERADE error occurs without the patch
  setting and does not occur with it.
- ARM packages: the binaries start in an emulator. No test on ARM kernels here.

- NanoPi R2S, FriendlyElec firmware 19.07.5 (kernel 5.10.2, `aarch64_cortex-a53`): release 3
  installs and the service runs. `opkg` reports `kmod-ipt-nat6` as missing, but the kernel
  has IPv6 NAT. Keep this dependency: on official OpenWrt, NetBird needs the module if
  the network has IPv6 addresses. Login and traffic on this router are not confirmed.

## Open items

- The owner must confirm fix 3 on the NanoPi R5S-LTS. Fix 2 works there: login passes.
- The release workflow has not run yet.
- No test of a full connection to peers on OpenWrt. It passes on RutOS.
- The owner must test `v1.1.0-beta.1` on a real RUTM and a real RUTX.
- Exit node with mwan3 is not tested. mwan3 can change the mark, which can cause
  a routing loop.
- Official OpenWrt has no R2S image for 19.07, and R5S and CLT-R30B1 images only
  in 25.12. Other firmware must supply matching `kmod-wireguard` and `kmod-tun`.

## Notes for the build

- The SDKs contain links to tools of the build server. `build.sh` replaces them.
- `rpcd` leaks its pipes to programs that it starts. The LuCI backend must start
  its worker with `start-stop-daemon -b`, or LuCI requests time out.
- `build.sh` downloads the NetBird source itself. The address that the SDK makes gave
  error 403 in a clean build. One set of each OpenWrt release now builds from empty folders.
- NetBird firewall tests need the build tag `privileged`.
