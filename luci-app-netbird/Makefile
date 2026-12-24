include $(TOPDIR)/rules.mk

PKG_NAME:=luci-app-netbird
PKG_VERSION:=1.0.0
PKG_RELEASE:=1
PKG_LICENSE:=Apache-2.0

include $(INCLUDE_DIR)/package.mk

define Package/luci-app-netbird
  SECTION:=luci
  CATEGORY:=LuCI
  SUBMENU:=3. Applications
  TITLE:=LuCI support for NetBird
  DEPENDS:=+luci-base +netbird
  PKGARCH:=all
endef

define Package/luci-app-netbird/description
  Status page and settings for the NetBird VPN client.
endef

define Package/luci-app-netbird/conffiles
/etc/config/netbird
endef

define Build/Prepare
endef

define Build/Configure
endef

define Build/Compile
endef

define Package/luci-app-netbird/install
	$(INSTALL_DIR) $(1)/etc/config $(1)/usr/libexec \
		$(1)/usr/share/luci/menu.d $(1)/usr/share/rpcd/acl.d \
		$(1)/www/luci-static/resources/view/netbird
	$(INSTALL_CONF) ./root/etc/config/netbird $(1)/etc/config/netbird
	$(INSTALL_BIN) ./root/usr/libexec/netbird-luci $(1)/usr/libexec/netbird-luci
	$(INSTALL_DATA) ./root/usr/share/luci/menu.d/luci-app-netbird.json $(1)/usr/share/luci/menu.d/
	$(INSTALL_DATA) ./root/usr/share/rpcd/acl.d/luci-app-netbird.json $(1)/usr/share/rpcd/acl.d/
	$(INSTALL_DATA) ./root/www/luci-static/resources/view/netbird/main.js $(1)/www/luci-static/resources/view/netbird/
endef

define Package/luci-app-netbird/postinst
#!/bin/sh
[ -n "$${IPKG_INSTROOT}" ] && exit 0
rm -f /tmp/luci-indexcache /tmp/luci-indexcache.*
rm -rf /tmp/luci-modulecache
killall -HUP rpcd 2>/dev/null
exit 0
endef

$(eval $(call BuildPackage,luci-app-netbird))
