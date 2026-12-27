# SPDX-License-Identifier: GPL-2.0-only
#
# ZTE ZXHN G7615TV2 (China Telecom FTTR Wi-Fi 6 master gateway, HW V2.0, vid=162):
#  - ZX279133 (133s, dual Cortex-A53), 512 MiB DDR (32 MiB PON se-ddr @0x91000000,
#    32 MiB Wi-Fi WOE offload @0x93000000), 256 MiB SPI-NAND (128 KiB eraseblock).
#  - Flash layout measured identical to the verified G7615V2 CT build:
#    front 23 MiB RO (u-boot 3M / others 2M / parameter tags 2M / wlan 2M /
#    usercfg 8M / dbus 6M), the reclaimed OEM kernel1/kernel2/framework/
#    framework1/plugin_data region becomes kernel 16 MiB @0x01700000 +
#    dynamic UBI 216 MiB @0x02700000, top 1 MiB SPI-NAND BBT stays read-only.
#  - 1x 2.5G (RTL8226B/RTL8221B C45 @ MDIO0 PHY1, alternate ZX279051 BOM =
#    ethernet-phy-id0000.84b9) via ZX279201 companion switch + 3x 1G + dual USB.
#  - Upstream Combo PON (GN28L96/GN28L97) on SoC I2C0, MT7916 DBDC Wi-Fi 6,
#    downstream FTTR mini-OLT (ZX279201 + UX3326) on I2C1 as on G7615V2.
#  - Untested board: only the RAM boot + on-device verification can confirm the
#    panel 2.5G PHY and the FTTR downstream path; nothing is written to flash
#    by the initramfs image.

define Device/zte_g7615tv2_ct
  $(Device/zte-xgpon-onu-nand-ubi)
  DEVICE_VENDOR := ZTE
  DEVICE_MODEL := ZXHN G7615TV2
  DEVICE_DTS := zx279133-zte-g7615tv2-ct
  KERNEL_SIZE := 16384k
  DEVICE_PACKAGES += \
	kmod-zte-zx279201 \
	kmod-mt7915e \
	kmod-mt7916-firmware \
	wpad-openssl \
	zte-wlan-caldata \
	zte-fttrd \
	luci-app-zte-fttr \
	$(ZTE_WIFI_MESH_PACKAGES)
  SUPPORTED_DEVICES := zte,g7615tv2-ct zte,zxhn-g7615tv2-ct
endef
TARGET_DEVICES += zte_g7615tv2_ct
