# Production releases

## v1.0.0

First production release. NetBird 0.85.2 (package release 3) and `luci-app-netbird` 1.0.0-1.

**Packages**

- OpenWrt 19.07.5, 21.02.7, 23.05.6 (`.ipk`) and 25.12.7 (`.apk`).
- `aarch64_generic`: NanoPi R2S, NanoPi R5S-LTS.
- `aarch64_cortex-a53`: CreatLentem CLT-R30B1 (112M).
- `x86_64`.
- LuCI page: Services > NetBird.

**Fixes**

- NetBird reaches the server on routers with mwan3. Before, it showed `context deadline exceeded`.
- NetBird uses nftables on OpenWrt 23.05 and 25.12. Before, 25.12 with mwan3 showed
  `Extension MASQUERADE revision 0 not supported`.

**Known limits**

- The nftables fix passed on an x86_64 virtual machine. It is not confirmed on ARM hardware.
- A full connection to peers is not tested.
- An exit node together with mwan3 is not tested.
