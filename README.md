# 华为畅享20 Pro（DVC-AN20）APatch Root 资料库

> 一台华为老机型的曲折 Root 实录：从拆机短接 BROM、解锁 BL、Magisk 官方/Alpha 反复翻车，到最终靠 **APatch 内核补丁方案** 稳定 Root，并解决了模块挂载、90Hz 高刷锁定和防变砖救砖问题。
>
> 本仓库用于**存档折腾成果、方便同机型机友查找资料与复现**。所有结论均来自真机反复实测与当前系统读取的真实参数。

## 一、设备与最终运行环境（实测参数）

| 项目 | 实测值 |
| --- | --- |
| 机型 | 华为畅享 20 Pro（型号 `DVC-AN20`，设备代号 `HWDVC-M`） |
| 处理器平台 | MediaTek MT6873（天玑 800 5G） |
| 系统底层 | HarmonyOS 3.0.0.165（`DVCM-AN20 3.0.0.165(C00E165R2P4)`），Android 10（API 29），`EmotionUI_13.0.0` 属性 |
| 内核版本 | `4.14.141+`（满足 APatch 所需的 `CONFIG_KALLSYMS=y` 与 `CONFIG_KALLSYMS_ALL=y`） |
| Root 方案 | **APatch `11307`**（管理器版本名 `6ccd02f`），KernelPatch **`0.14.0`**，`apd 11307` |
| SELinux | Enforcing（强制模式）保持开启，`su -c id` 返回 `uid=0(root)` |
| 屏幕刷新率 | 硬件原生最高 **90Hz**（非 120Hz），已通过模块全局锁定 90Hz（SurfaceFlinger `refresh-rate: 90.000001 fps`） |

## 二、一句话核心结论（没耐心看长文先看这里）

1. 这台机器分区表第 **48 行是 `boot`**（约 24MB / 25,165,824 字节），第 **49 行是独立的 `ramdisk` 分区**（2MB / 2,097,152 字节），**没有 `init_boot`**。
2. **第 49 行千万不要刷任何 Magisk / Alpha 修补出来的 ramdisk**：实测只要第 49 行换成 Alpha/Magisk 的 `init`（哪怕第 48 行同时刷配套 boot），都会**无限重启**。第 49 行必须刷回**纯原厂 `ramdisk`**。
3. 华为这台机器的 `/system/bin/init` 是**静态链接 init，忽略 `LD_PRELOAD`**，导致 Magisk 的 `magiskinit` 只创建 `/sbin` tmpfs 和符号链接，**`magiskd` 永不启动**，因此传统 Magisk（含 Alpha）路线在这台机器上走不通。
4. **最终可用组合**：用 **APatch 11307 修补纯原厂 `boot` 镜像**（内核补丁，绕过静态 init 限制），只把修补后的 boot 刷入第 **48 行**；同时第 **49 行**刷入**纯原厂 `ramdisk`**。刷入通道用 **刷机匣（MTK 深度刷机 / BROM / 使用设备分区表 / DA 通道）**，`fastboot flash boot` 在本机必报 `Command not allowed`。
5. APatch 在本机存在 `post-fs-data` 策略写入失败（`prmem Pool cap met`）的兼容特性：模块不能直接依赖“解压到 `modules_update` 自动转正”或 `post-fs-data.sh` 写入复杂 SELinux 规则，安装新模块与编写脚本要按本文档说明适配。

## 三、仓库目录导航

- [`docs/01-Root全过程复盘.md`](docs/01-Root全过程复盘.md)：从解锁 BL、Magisk 翻车到 APatch 成功的完整时间线与失败根因。
- [`docs/02-刷入与回滚救砖指南.md`](docs/02-刷入与回滚救砖指南.md)：复现刷入步骤、三条防变砖保险、纯原厂恢复方法。
- [`docs/03-模块与90Hz高刷适配笔记.md`](docs/03-模块与90Hz高刷适配笔记.md)：`post-fs-data` 失效绕过、官方 `magic_mount` 元模块在 EROFS 只读根分区下的挂载方法、全局 90Hz 锁死原理。
- [`docs/04-资源与工具下载索引.md`](docs/04-资源与工具下载索引.md)：APatch 官方仓库、文档、相关模块与参考文章链接汇总。
- [`checksums/SHA256SUMS.txt`](checksums/SHA256SUMS.txt)：实测备份镜像的精确字节数与 SHA256 校验值。
- [`scripts/`](scripts)：真机正在运行的自制模块脚本源码（看门狗救砖、90Hz 守护、Root 属性伪装、0.5 倍动画）。

## 四、镜像文件与 SHA256 校验

镜像二进制文件不放 Git 历史仓库（避免仓库体积膨胀），统一放在本仓库的 **Releases 发布页**提供下载（若作者尚未上传 Release，可先按 `docs/02` 用自己的原厂 boot 在 APatch 管理器内自行修补，最安全也推荐）。

| 文件名 | 用途 | 字节大小 | SHA256 |
| --- | --- | --- | --- |
| `boot_apatch_11307.img` | 已修补好的 APatch 第 48 行 boot（Root 成功版） | 25,165,824 | `6A8A10B34F0A3A2EA5245BB9C7DA0A3D6CCEFF699516A96F81AF42C97C1C3D94` |
| `ramdisk_orig_stock.img` | 第 49 行纯原厂 ramdisk（必须配套使用） | 2,097,152 | `6B0DF9866AC80208D00649BC1884E672130ACFAD16213B579EB3F487D2961C31` |
| `boot_orig_stock.img` | 纯原厂 boot（救砖/回滚恢复用） | 25,165,824 | `61918630364D6C7B5382B6652E4D6BF7C665B6B702A890EBF28970CC842A011F` |

> **安全提示**：APatch 修补后的 boot 镜像内嵌了修补时设置的 SuperKey 校验哈希。若你下载了别人修补的 boot 镜像刷入，请了解 SuperKey 的安全含义，并在可行时优先选择**自己用 APatch 官方 APK 修补自己提取的原厂 boot**，密钥完全掌握在自己手里。

## 五、红线警告（刷机前必读）

- **严禁跨机型刷入**本仓库镜像（仅限 `DVC-AN20` 且内核/固件版本核对一致后使用）。
- **严禁**用 `fastboot flash boot` 刷入（本机 fastboot 直接拒绝：`Command not allowed`）。
- **严禁**往第 49 行 `ramdisk` 刷入非原厂 ramdisk。
- **谨慎改动 `vbmeta` 系列分区**（`vbmeta`、`vbmeta_system`、`vbmeta_vendor`、`vbmeta_cust`）：本机实测乱刷 vbmeta 会触发开机 LK 红字验证报错。
- 解锁 BL、进 BROM、刷机均可能清除数据或损坏系统，**动手前先完整备份重要资料与原厂 boot/ramdisk**。刷机风险自负，仅供学习交流。

## 六、官方与相关链接

- APatch 官方仓库：https://github.com/bmax121/APatch
- APatch 官方 Releases（APK 唯一推荐下载处）：https://github.com/bmax121/APatch/releases/latest
- KernelPatch 核心：https://github.com/bmax121/KernelPatch
- APatch 官方文档：https://apatch.dev/
- APatch 官方救砖说明：https://apatch.dev/zh_CN/rescue-bootloop.html
