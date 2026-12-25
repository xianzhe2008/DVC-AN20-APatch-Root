# 01 · 华为畅享20 Pro（DVC-AN20）Root 全过程复盘

本文复盘这台机器从尝试 Magisk 到最终改用 APatch 成功的完整过程与根因。整理给后来的同机型玩家少走弯路。

## 1. 背景与硬件特点

- 机型：华为畅享 20 Pro（`DVC-AN20`），联发科 MT6873（天玑 800），内核 `4.14.141+`。
- 系统版本：HarmonyOS 3.0.0.165，Android 10 底层（SDK 29）。
- 解锁与深度刷机前提：
  - 华为早已关闭官方 BL 解锁码申请，这台机器早期解锁 BL 依赖联发科 BootROM（BROM）漏洞路径（`mtkclient` Kamakiri 等），部分阶段**需要拆后盖短接主板测试点**进入 BROM，或使用带 DA 授权的刷机工具（如刷机匣的 MTK 深度刷机通道）。
  - 手机系统为 HarmonyOS 3，没有标准 GSI 友好环境，`fastboot flash boot` 会返回 `Command not allowed`。

## 2. 最大的硬件结构差异：boot 和 ramdisk 分成了两个独立分区

普通玩机经验里，“Ramdisk = Yes”的机器只要用 Magisk 修补 `boot.img`（或在部分特殊机型上修补 `init_boot.img`）刷入就行。但这台华为机器的分区表很特殊（通过刷机匣“读取设备分区表”实测）：

- 第 **48** 行：标签 `boot`，起始地址 `869793792`，大小 **24 MB**（实际镜像 `25,165,824` 字节）。
- 第 **49** 行：标签 `ramdisk`，起始地址 `894959616`，大小 **2 MB**（实际镜像 `2,097,152` 字节）。
- 后面是 `vbmeta_system`、`vbmeta_vendor`、`vbmeta_odm`、`vbmeta_cust` 等多个 vbmeta 分区，以及 `hw_product`、`eng_vendor` 等华为/MTK 特有分区。
- **没有 `init_boot` 分区**（非 Android 13 那种 init_boot 结构）。

也就是说，它的 ramdisk 不在 boot 镜像内部，而是独立放在第 49 行分区里。这是后面无数怪现象的物理根源。

## 3. Magisk / Magisk Alpha 路线为什么会失败

我们先后尝试了官方 Magisk、Magisk Alpha（版本 28104 / `03e03479-alpha`）以及紫罗兰工具箱的“脱机修补/自动 Root”：

### 现象 A：Alpha 修补工具或部分提取镜像报 `Unsupported/Unknown image format`
- 工具箱提取或别人分享来的 boot 镜像，有的是分区原始 dump，有的不是标准 header 可识别的 boot 格式；喂给 Magisk Alpha 修补会报：
  `! Unsupported/Unknown image format` / `! Installation failed`。

### 现象 B：乱改 vbmeta 或刷错 boot 后开机红字报错
- 修改 vbmeta 或刷入带 Magisk 的镜像后，开机出现华为 LK 阶段的**红字验证失败提示**（解锁设备警告叠加镜像验证异常），反复折腾多次。
- 教训：**`vbmeta` / `vbmeta_system` / `vbmeta_vendor` / `vbmeta_cust` 不要轻易动**，能不动就不动。

### 现象 C：只要第 49 行 ramdisk 刷入 Alpha/Magisk 修补镜像，必无限重启
- 多次交叉测试：无论第 48 行 boot 是否同时换成 Alpha 配套 boot，**只要第 49 行 `ramdisk` 放进 Alpha/Magisk 的 `init`（magiskinit），开机就在 Logo 处反复重启**（有时闪几下 Logo 直接掉进恢复模式）。
- 结论：**第 49 行必须保持纯原厂 `ramdisk`**，这条是铁律。

### 现象 D：为什么 magiskinit 跑了，Root 还是死的？
- 抓取开机后的挂载表和 `/sbin` 目录发现：`magiskinit` **其实执行过了**——能看到它创建的 `/sbin` tmpfs、`/sbin/.magisk`，以及 `/sbin` 下的 `magisk`、`magiskinit`、`su` 软链接。
- 但 `magiskd` 守护进程始终没有起来。
- 根因：华为这套系统使用**静态链接编译的 `/system/bin/init`**，它**忽略动态链接器环境变量 `LD_PRELOAD`**。Magisk 传统挂载注入机制在 init 启动早期依赖环境变量注入钩子去加载 `magiskinit` 完整逻辑和二次 SELinux 策略；在华为静态 init 下钩子没接上，最终只留下 `/sbin` 目录骨架，守护进程和 sepolicy 都没接管。
- 官方 Magisk 29+ 对 sepolicy 注入方式的改动与这种“静态 init + 独立 ramdisk”组合天然不兼容。

## 4. 刷机通道踩坑：为什么普通 fastboot 和刷机匣默认功能都不顺

- `fastboot flash boot xxx.img` → 必报 `Command not allowed`（华为 Fastboot 锁死刷写白名单）。
- 刷机匣点普通“读信息”/“读取分区”时：由于华为 super 动态分区格式，会报 `Invalid superblock magic` 卡住。
- 刷机匣的 `usb3.bat` 若被外部脚本循环拉起，会不停弹 UAC/黑框闪烁；改名为 `usb3.bat.disabled` 可解决频闪。
- 刷机匣刷写大 payload 有时显示 `100/100` 后卡在末尾转圈——刷完不重启、转圈久时不要硬拔线，先核对分区勾选和 DA 日志。
- **最终走通的刷入方式**：刷机匣 → **MTK/联发科 → 深度刷机** → 端口选 **BROM**（进不去 BROM 时拆机短接测试点）→ **使用设备分区表** → 勾选对应分区（第 48 行 `boot`、第 49 行 `ramdisk`）→ “选择文件”指定镜像 → 点“刷入”。利用的是 DA 通道直接按设备分区表刷写，绕开华为 Fastboot 限制。

## 5. 柳暗花明：改用 APatch 内核补丁方案

既然 `LD_PRELOAD` 静态 init 路线被华为堵死，那不走 init/ramdisk 注入、直接打**内核层补丁**的 **APatch**（KernelPatch）就是天然对症的方案。

已验证成功的最终操作组合：
1. 在 APatch 管理器（本机用 `11307` 版）里选择“安装 → 修补 boot”，选择**纯原厂 `boot_orig_stock.img`**，设定自己的 **SuperKey**，得到修补后的 `boot` 镜像。
2. 用刷机匣深度刷机 DA 通道：
   - 第 **48 行 `boot`** ← 刷入 APatch 修补后的镜像；
   - 第 **49 行 `ramdisk`** ← **刷回纯原厂 `ramdisk_orig_stock.img`**（清掉此前所有 Magisk/Alpha ramdisk 残留，这步非常关键！）。
3. 刷完重启开机：APatch 显示“内核补丁 **工作中 0.14.0 (11307) · Full**”，可执行 su 路径 `/system/bin/su`，SELinux 保持强制模式，Root 彻底稳定！

## 6. 一句话总结给后来人

**这台机器 Root 的关键词不是“换哪个 Magisk 版本”，而是：第 48 行刷 APatch 内核补丁 boot，第 49 行刷纯原厂 ramdisk，走刷机匣 DA 通道。** 别的混搭路线在这台机器上基本都是浪费时间。
