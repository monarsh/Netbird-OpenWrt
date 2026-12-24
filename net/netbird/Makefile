include $(TOPDIR)/rules.mk

PKG_NAME:=netbird
PKG_VERSION:=0.85.2
PKG_RELEASE:=3

PKG_SOURCE:=$(PKG_NAME)-$(PKG_VERSION).tar.gz
PKG_SOURCE_URL:=https://codeload.github.com/netbirdio/netbird/tar.gz/v$(PKG_VERSION)?
PKG_HASH:=fb661f07545b665e54d50e1f970b3bafa2162f67c0e820f928117b9a28028ff6

PKG_LICENSE:=BSD-3-Clause
PKG_LICENSE_FILES:=LICENSE

# The Go in the 19.07-23.05 feeds is too old for NetBird, so build a static
# binary with the host Go (>= 1.26): make package/netbird/compile NETBIRD_GO=/path/to/go
NETBIRD_GO?=/usr/local/go/bin/go
NETBIRD_GOARCH:=$(if $(filter aarch64,$(ARCH)),arm64,$(if $(filter x86_64,$(ARCH)),amd64))

include $(INCLUDE_DIR)/version.mk
include $(INCLUDE_DIR)/package.mk

# Go binaries must not go through the SDK strip tools; -s -w strips them.
RSTRIP:=:
STRIP:=:

# 19.07 and 21.02 use fw3 (iptables). 23.05 and later use fw4 (nftables).
ifneq ($(filter 19.07% 21.02%,$(VERSION_NUMBER)),)
  NETBIRD_FW_DEPENDS:=+iptables +ip6tables +iptables-mod-extra +iptables-mod-conntrack-extra +kmod-ipt-ipset +kmod-ipt-raw6 +kmod-ipt-nat6
endif

define Package/netbird
  SECTION:=net
  CATEGORY:=Network
  SUBMENU:=VPN
  TITLE:=WireGuard-based mesh VPN client
  URL:=https://netbird.io
  DEPENDS:=@(aarch64||x86_64) +ca-bundle +kmod-wireguard +kmod-tun $(NETBIRD_FW_DEPENDS)
endef

define Package/netbird/description
  NetBird connects devices into a private WireGuard-based mesh network.
endef

define Package/netbird/conffiles
/root/.config/netbird/
endef

define Build/Configure
endef

define Build/Compile
	cd $(PKG_BUILD_DIR) && env -u GOROOT CGO_ENABLED=0 GOOS=linux GOARCH=$(NETBIRD_GOARCH) \
		$(NETBIRD_GO) build -trimpath \
		-ldflags "-s -w -X github.com/netbirdio/netbird/version.version=$(PKG_VERSION)" \
		-o $(PKG_BUILD_DIR)/netbird.bin ./client
endef

define Package/netbird/install
	$(INSTALL_DIR) $(1)/usr/bin $(1)/etc/init.d
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/netbird.bin $(1)/usr/bin/netbird
	$(INSTALL_BIN) ./files/netbird.init $(1)/etc/init.d/netbird
endef

$(eval $(call BuildPackage,netbird))
