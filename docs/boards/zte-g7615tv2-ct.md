# ZTE ZXHN G7615TV2（中国电信 FTTR 主网关，vid=162）适配说明

- **机型**：ZTE ZXHN G7615TV2，中国电信版，带下行 FTTR 光口
- **Target Profile**：`zte_g7615tv2_ct`
- **状态**：**未实机验证**。已本地全量编译通过，`.itb` memory-boot 待测；未写入任何闪存
- **DTS**：`target/linux/zte/files/arch/arm64/boot/dts/zte/zx279133-zte-g7615tv2-ct.dts`
- **Profile**：`target/linux/zte/image/boards/community/zte_g7615tv2_ct.mk`

---

## 一、这台机器和 G7615V2 差在哪

以下都是在真机上测出来的（`/proc/cmdline`、`/proc/cpuinfo`、`/proc/mtd`、`/sys/class/mtd/mtdN/offset`、`/proc/modules`、`/sys/class/net`）：

| 项目 | G7615V2（已验证） | G7615TV2（本机） |
| :--- | :--- | :--- |
| `vid` | 77 / `0x4d` | **162 / `0xa2`** |
| `root=` | `/dev/mtdblock12`（联通）/ `mtdblock13`（电信） | **`/dev/mtdblock13`**（rootfs2） |
| 6 MiB 槽名称 | `preplugin`（联通）/ `dbus`（电信） | **`dbus`** |
| 分区偏移/尺寸 | 前 23 MiB RO、kernel 16M @`0x1700000`、ubi 216M @`0x2700000`、BBT 1M @`0xff00000` | **逐字节一致** |
| SoC / 内存 / 闪存 | ZX279133 / 512 MiB / 256 MiB SPI-NAND | 一致 |
| 已加载硬件驱动 | `rtl8226b` `zx279051` `UX3326` `mt7916` `GN28L96` | 一致（同一 BOM 家族） |
| 网口 | 2.5G + 3×1G + mini-olt + pon0/omci | 一致（`mini-olt` 存在 → 下行 FTTR 在跑） |

结论：**分区表、U-Boot env 语义、mtdparts 都不用改**，DTS 相对 `zx279133-zte-g7615v2.dts` 只改 4 处：

1. `model = "ZTE ZXHN G7615TV2 (CT)"`
2. `compatible = "zte,g7615tv2-ct", "zte,zxhn-g7615tv2-ct", "zte,zx279133"`
3. `bdinfo@0/board_info_id = <0xa2>`（原 `0x4d`）
4. `bdinfo@0/board_info_name = "G7615TV2", "V2.0"`
5. 6 MiB 分区 label 用 `dbus`（电信叫法）

> 关于 `vid`：DTS 里**没有** `vid=` 字段，`vid=162` 只存在于原厂 U-Boot 的 `bootargs`；DTS 侧的对应物是 `bdinfo` 的 `board_info_id`，而全树只有 `board_info_name` 被 `zte-pon-tools` 用作 `hw_ver` 兜底，`board_info_id` 目前无代码读取。所以**不存在“改 vid 才能启动”这回事**，填 `0xa2` 只是为了元数据准确。

---

## 二、编译

```bash
cp feeds.conf.default feeds.conf
./scripts/feeds update -a && ./scripts/feeds install -a

echo 'CONFIG_TARGET_zte=y'                              >  .config
echo 'CONFIG_TARGET_zte_zx279133=y'                     >> .config
echo 'CONFIG_TARGET_zte_zx279133_DEVICE_zte_g7615tv2_ct=y' >> .config
make defconfig && make -j$(nproc)
```

产物：`bin/targets/zte/zx279133/`

```
zwrt-zte-zx279133-zte_g7615tv2_ct-initramfs.itb              # 内存引导
zwrt-zte-zx279133-zte_g7615tv2_ct-squashfs-sysupgrade.bin    # 落盘
```

### 两个必须提前处理的坑

1. **root 下编译**要 `export FORCE_UNSAFE_CONFIGURE=1`，否则 `tools/tar` 的 configure 拒绝：`you should not run configure as root`。
2. **PATH 不能含相对路径**。WSL 会继承 Windows PATH，其中的相对项会让 `package/install` 阶段的 `find -execdir` 报 `The relative path ... is insecure` 并中断。编译前先 `export PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin`。

参考环境：WSL2 Ubuntu 22.04（7 GB 内存 + 8 GB swap），`make -j8`，全量约 2 小时。

---

## 三、刷机

流程与 `docs/flashing/ttl-flash-g7615v2.md` 完全一致（**先内存启动验证、后改 U-Boot env**），只把文件名换成本机的 `.itb`，另外这个机型镜像名前缀是 `zwrt-`，U-Boot 里手敲容易错，建议 TFTP 根目录改短名（如 `tv2.itb`）：

```text
setenv ipaddr 192.168.1.1
setenv serverip 192.168.1.100
setenv initrd_high 0x8f800000
ping 192.168.1.100
tftpboot 0x88000000 tv2.itb
bootm 0x88000000#config-1
```

无法回退的红线不变：`mtd0`（u-boot，133s 已熔断）绝对不可写；前 23 MiB 与尾部 1 MiB BBT 只读；第 2 步内存启动阶段**绝不 `saveenv`**。

---

## 四、上机后需要确认的项

| # | 项目 | 命令 | 期望 |
| :--- | :--- | :--- | :--- |
| 1 | 分区表 | `cat /proc/mtd` | kernel 16M、ubi 216M，前 6 项名称对 |
| 2 | 2.5G PHY 型号 | `mdio 19000000.mdio mmd 1:7 raw 2` | `0x84b9` = ZX279051，需把 `ethernet-phy@1` 改成 `"ethernet-phy-id0000.84b9"` 重编；其他 = RTL8226B/8221B 不用改 |
| 3 | 网口 | `ip link show` | 2.5G（lan1）+ lan2..lan4 |
| 4 | WiFi | `iwinfo` | radio0/radio1 正常，校准来自 `wlan` 分区 |
| 5 | 上行 PON | `zte-ponctl status` | 未注册属正常，需重填 LOID/SN/VLAN |
| 6 | 下行 FTTR | `ip link show mini-olt` | 本树已带 `kmod-zte-zx279201` + `zte-fttrd` + `luci-app-zte-fttr`，**能不能带子猫待实测** |

### 已知能力边界

- 上行 Combo PON（XG-PON / GPON / XGS-PON / 1G-EPON / 10G-EPON）自动适配，与原厂一致
- POTS 语音口不适配
- 下行 FTTR：原厂 `UX3326` + `ZX279201` mini-OLT，本树有驱动与 `zte-fttrd`，但从没有 TV2 实机记录，**不要预设可用**

---

## 五、收益对照

| 能力 | 原厂 | ZWRT |
| :--- | :--- | :--- |
| 2.5G + 3×1G + WiFi6 | ✅ | ✅ |
| PON 注册 | ✅ | ✅（需重填 LOID/SN/VLAN） |
| 下行 FTTR 带子猫 | ✅ | ⚠️ 待实测 |
| POTS 语音 | ✅ | ❌ |
| LuCI / 插件 / Docker | ❌ | ✅ |
| 运营商 TR069 远程管理 | ✅ | ❌（这正是目的） |
