# Lenovo Legion Y7000P IAH7（2022 款）黑苹果 EFI（OpenCore）

联想拯救者 Legion Y7000P IAH7（2022 款）的 OpenCore 引导配置，以及为适配本机核显而维护的 WhateverXe 本地补丁源码。

- 目标系统：macOS 26.7.2（Tahoe，Build `25G332`，Darwin `25.6.0`，x86_64）
- 引导：OpenCore 1.0.8
- 仓库内容：`EFI/` 已清理的可引导配置（**三码已脱敏**）+ `src/WhateverXe/` 补丁源码下游
- 状态更新：2026-11-28

> `EFI/OC/config.plist` 中的 `SystemSerialNumber` / `MLB` / `SystemUUID` / `ROM` 均为占位值，直接使用前必须替换为自己生成的三码（见「使用说明」）。

---

## 1. 本机配置

| 项 | 规格 |
|---|---|
| 机型 | Lenovo Legion Y7000P IAH7（2022 款，机器型号 82RC） |
| CPU | Intel Core i5-12500H（Alder Lake-P，4P + 8E；BIOS 关闭超线程，12 逻辑核） |
| 核显 | Intel Iris Xe Graphics，ADL-P GT2 80EU，`8086:46A6`（rev `0x0C`） |
| 独显 | NVIDIA GeForce RTX 3050 Ti Laptop（macOS 下不驱动） |
| 内屏 | eDP 直连 DDI A，实测扫描输出 3840×2160 @165Hz（UI 1920×1080） |
| 固件 | VBT `$VBT ALDERLAKE-P` v242，GGC `0xFEC1` |
| 硬盘 | 致态 ZHITAI TiPlus7100 2TB NVMe（PEGP 根端口，PCIe 4.0 x4；兼容性较差，需 APST/ASPM 双抑制才稳定） |
| 有线网卡 | Realtek RTL8111（`en1`） |
| 无线网卡 | Killer Wi-Fi 6E AX1690i（Intel AX411），`8086:51F0`，子系统 `1692`（`en0`） |
| 蓝牙 | 与无线同模块（Intel Wireless Bluetooth，`USB 8087:0033`） |
| 音频 | Realtek ALC 系列，`layout-id = 11` |
| 键盘 | 内置 PS/2 键盘（`VoodooPS2Keyboard`） |
| 触控板 | 当前走 PS/2（`VoodooPS2Trackpad`）；I2C HID 通道已停用 |
| 显示输出 | 仅内屏（eDP）；HDMI / USB-C DP-alt 当前不可用 |

---

## 2. 当前完成度

| 功能 | 状态 | 说明 |
|---|---|---|
| 核显加速 | ✅ | WhateverXe 0.8.6（本地补丁 A/B）+ WhateverXe Graphics 0.4.5；Metal 2，`AppleIntelFramebuffer` 实例正常，4K@165Hz |
| 内屏显示 / 亮度 | ✅ | 内屏扫描输出正常；`SSDT-PNLF`（`_UID=19`）+ `BrightnessKeys`，亮度键可用 |
| 外接显示 | ❌ | `-wex-panel-only` 单输出布线的代价 |
| 睡眠 / 唤醒 | ⏸️ | 暂缓调试：致态 TiPlus7100 固态硬盘兼容性问题较大，见遗留问题 1 |
| 有线网络 | ✅ | `RealtekRTL8111` |
| Wi-Fi | ✅ | `AirportItlwm` 2.4.0-alpha（`laobamac/itlwm`），原生 Wi-Fi 接口，`0x51F0` 精确匹配；默认 802.11ac，未开 802.11ax |
| 蓝牙 | ✅ | `IntelBluetoothFirmware` 2.5.3 / `IntelBTPatcher` 2.5.3 / `BlueToolFixup` 2.7.3 全部加载，控制器 `State: On`，协议含 LEA/AACP；`THIRD_PARTY_DONGLE` 为 IntelBluetoothFirmware 伪造 Apple VID 的既定表现。待补 AirPods「连接→播放→HFP 切换」实测 |
| 音频 | ✅ | `AppleALC` 1.9.8 + `SimpleHDA` 1.0.1（`layout-id = 11`，即 config 中的 `0b000000`）；内建扬声器、内建麦克风、线路输入均可用，44.1 kHz；无 HDMI/DP 音频（内屏-only 预期）。两 kext 功能重叠，若出现偶发无声优先单变量排查 |
| 电池 / EC / 风扇 | ✅ | `SMCBatteryManager`、`YogaSMC`，配合 `SSDT-EC` 与 DSDT `BAT0._STA` 补丁；`SSDT-RTCAWAC` 用于 RTC/AWAC 计时修正 |
| USB | ✅ | `USBToolBox` + 本机 `UTBMap`，`XHCI-unsupported` |
| 键盘 / 触控板 | ⚠️ | PS/2 键盘可用；触控板仅 PS/2 基础功能（多点触控缺失） |
| NVMe 稳定性 | ⚠️ | `NVMeFix` + `apst` 全零注入 + 两端 `pci-aspm-default=0`（PEGP 根端口与盘均注入）可维持长时间运行，但熄屏 / 重 I/O 场景仍会复现 `Command timeout`（`CSTS=0x1`），见遗留问题 5 |
| GPU / WindowServer 稳定性 | ⚠️ | Quick Look 预览大媒体可触发 GPU reset 风暴 → WindowServer 看门狗 panic，见遗留问题 6 |
| 独显 | — | RTX 3050 Ti 无驱动，属平台预期；社区存在 NullMoth 方案，本路线未采用 |
| 热重启 / 关机稳定性 | ⚠️ | 见遗留问题 4、7 |

---

## 3. 遗留未解决问题

1. **睡眠与唤醒未通过（当前暂缓推进）**
   已知现象：S3 可进入、可被键盘唤醒，但唤醒后内屏无背光（系统本身存活）。当前基线以 `sleep` / `displaysleep` 全禁用规避，尚未验证过一次完整的熄屏往返。
   暂缓原因：本机致态 ZHITAI TiPlus7100 固态硬盘存在较大的兼容性问题（PCIe 链路电源状态相关，需依赖 `apst` 全零注入与 `pci-aspm-default=0` 两端注入维持稳定），睡眠/唤醒调试会直接冲击该条链路，风险与不确定性高，因此暂不推进唤醒背光与 S3 往返的调试。
   另：11-27 19:49 的一次熄屏测试在**链路重建之前**就发生了 NVMe 命令超时 panic（见第 5 条），因此 0.8.6 的 eDP 唤醒修复至今**未获得验证机会**。
   S0ix / Deep Idle 路线已确认不可行：本机固件不支持 S0 低电量待机（Windows `powercfg /a` 与 macOS `ACPI PNP0D80` 计数双重佐证），相关 kext、SSDT、boot-arg 已从本仓库移除。

2. **外接 HDMI / USB-C 输出不可用**
   内屏-only 布线的既定代价。要恢复多输出，必须让该 FB 构建的 TC 钩子可用（`WEXDisplay13TCHooksReady=Yes`），在此之前不要直接删掉 `-wex-panel-only`。

3. **I2C 触控板不可用**
   本机 I2C HID 触控板在睡眠/关机路径上会导致内核 panic（`VoodooI2CPrecisionTouchpadHIDEventDriver::enterPrecisionTouchpadMode` 空指针、以及关机 teardown 阶段的 `IOHIDDevice::didTerminate` 空指针），降 `IOProbeScore` 只是把崩溃点从睡眠挪到关机，因此 `VoodooI2CHID` 已整体从配置中移除，触控板退回 PS/2。

4. **热重启偶发 `Non-monotonic time` panic**
   仅热重启（warm reset）后概率出现，冷启动可恢复；`CpuTscSync` 1.1.2 已带官方建议的 `TSC_sync_margin=0`。规避方式：用「关机→开机」代替「重新启动」。

5. **NVMe 命令超时（B 类，未根除）**
   现象：睡眠/熄屏瞬间落盘或大范围 I/O 时出现 `nvme: 3rd party NVMe controller. Command timeout. Read … CSTS=0x1`，整机定格、SSH 失联、Caps Lock 无响应，只能强制关机；11-27 已复现两次（一次 panic 未能落盘，日志断在最后一条写入）。
   已做：`apst` 全零注入 + PEGP 根端口与盘两端 `pci-aspm-default=0`，可把复现频率压到很低但**未根除**。
   说明：仓库内的 `NVMeFix` 是第三方个人分支的 1.1.4 自编译版（官方止于 1.1.3，bundle id 未改、无签名），留用但不解决 `Command timeout`；该盘为 HMB 盘，疑与盘侧固件/电源管理相关，后续可用 `smartmontools` 只读 SMART 排查（不改配置）。

6. **GPU / WindowServer 看门狗（A 类，已定位触发入口）**
   现象：GPU 连续 reset（`gpuRestart`）→ WindowServer 120 秒无 checkin → `com.apple.driver.watchdog` panic，随后可能自动重启。
   复现入口：**Quick Look 预览大尺寸媒体**（4K / HEVC）——实测 19/19 次 GPU reset 的提交者均为 `QuickLookUIService`，前置伴随 `MTLCompilerService` 的 Metal 着色器编译压力。
   规避：不要用空格键预览大视频/大图，改用 QuickTime / VLC 打开；批量看图先关闭 Finder 预览面板。
   与第 5 条的区别：A 类 `gpuRestart` 大量出现且可能自动重启；B 类无 `gpuRestart`、只能强制关机。

7. **关机 / 重启路径的稳定性薄弱点**
   - 关机阶段偶发 WindowServer 看门狗 panic（与第 6 条同源）。panic 后行为不固定：11-25 那次停在 panic 画面约 2 小时 44 分未自动重启，11-28 同类 panic 则自动重启。
   - 每次关机都会生成 `shutdown_stall` 采样报告（关机耗时超过 2 秒的轻量快照，不影响关机完成）。
   进行睡眠 / 关机相关测试时需全程有人在旁值守。

8. **Wi-Fi 6E（802.11ax）未启用**
   驱动默认关闭 HE，需要单独加 `itlwm_he=1` 并做速率对照；当前速率瓶颈在宽带出口，未做该实验。

9. **三码为占位值**
   入库版本已脱敏，需自行填写 `SystemSerialNumber` / `MLB` / `SystemUUID` / `ROM`。

10. **独显无驱动**
    RTX 3050 Ti 在 macOS 下无可用驱动，只能保持不加载。社区有 NullMoth 方案（Alder Lake + RTX 30 Laptop 的独显驱动路线），本机路线未采用；如后续需要独显输出，需另开分支评估。

---

## 4. 目录结构

```
EFI/                     可直接部署到 ESP 的引导目录（config 已脱敏）
├── BOOT/BOOTx64.efi
└── OC/
    ├── ACPI/            仅保留实际启用的 7 张 SSDT
    ├── Drivers/
    ├── Kexts/           仅保留配置中引用的 kext
    ├── Resources/       OpenCanopy 主题资源
    ├── Tools/
    └── config.plist     已精简 + 三码占位
src/WhateverXe/          b00t0x/WhateverXe 0.8.6 下游源码（含补丁 A/B 与 build.sh）
history/                 历史调试材料，已被 .gitignore 排除，不入库
```

---

## 5. 使用说明

### 5.1 BIOS 设置

其中超线程与安全启动属**硬性前提**，VT-d 关闭属**推荐基线**：

| 项 | 取值 | 说明 |
|---|---|---|
| VT-d | **关闭（推荐）** | 配置侧已设 `Kernel/Quirks/DisableIoMapper=True`，系统本就禁用 IOMMU/AppleVTD；固件侧一并关闭属于冗余但更确定的选择，同时为将来可能的 NullMoth 路线预留。理论上「BIOS 开启 + 该 quirk」亦可等效，但本机未验证 |
| 超线程（Hyper-Threading） | **关闭** | 开启后卡在 `#[EB\|LOG:EXITBS:START]`（EB 阶段），无法进系统；详见下方说明 |
| 安全启动（Secure Boot） | **关闭** | macOS 引导流程不经过固件签名校验链，必须关闭 |

超线程说明：本机 i5-12500H 为 4P + 8E，关闭 HT 时为 12 逻辑核、可正常进系统；BIOS 开启 HT 后为 16 线程，引导会停在内核启动前（`EXITBS:START`）。该现象与上游 `dortania/bugtracker` issue #336（12500H E-core 问题，至今 Open）一致，加 `ProvideCurrentCpuInfo=True` 无法绕过。

这类卡死的判读要点（本机复盘结论）：

- 属**内核启动前的静默活锁**，不会生成 `.panic` 文件，因此「没有 panic 文件」不代表没有崩溃；
- OpenCore 日志止于 `EXITBS:START`、屏幕 `-v` 输出末行定格不动，是特征而非故障点 —— **末行不变 ≠ 变量无效**，不要据此反复堆叠 quirk；
- 唯一可靠的判据是固件/引导层的前置条件（内存映射策略、MMIO 映射属性、CPU 拓扑），而不是末行文字或 slide 告警数量。

因此本仓库的统一基线是「BIOS 关闭 HT」。

已知的两条绕行路线及其本机结论：

| 路线 | 本机状态 | 说明 |
|---|---|---|
| 开启 HT + `CpuTopologyRebuild` + `-ctrsmt` | **已验证失败（2026-11-28）** | 仍卡在 `#[EB\|LOG:EXITBS:START]`，与未加 kext 时一致，说明上游 issue #336 的 12500H E-core 问题未因此绕过 |
| BIOS 关 E 核只留 HT（4C8T） | 未验证 | 代价是多线程性能下降（4C8T），收益尚未确认 |

失败测试的对照条件（用于排除"配置不同导致"的可能）：`Kernel/Patch` 仍为 0 条、`ProvideCurrentCpuInfo=True`、`Kernel/Emulate/Cpuid1Data` 保持 `0xA5` 伪装不变，仅在 `Kernel/Add` 增加 `CpuTopologyRebuild.kext`（2.0.2）并在 boot-args 追加 `-ctrsmt`，其余 30 条 kext、ACPI 与设备属性与本基线逐项一致。实验配置已回退删除，`EFI/` 保持「BIOS 关闭 HT」的现状。

VT-d 说明（与超线程不同，非硬性前提）：

- 当前 `DisableIoMapper=True` 已在内核侧关闭 IOMapper/AppleVTD，macOS 拿不到 IOMMU，效果上等同于固件关闭 VT-d；因此「BIOS 关闭 VT-d」是冗余但更确定的基线，而不是唯一可行解。
- 验证现状：`ioreg -c AppleVTD -r` 应**无实例**（说明 IOMMU 确实未启用）。
- 单变量试验：只在 BIOS 打开 VT-d、配置一字不改、冷启动，能正常进系统且 Wi-Fi/有线/NVMe 均正常，即说明该 quirk 仍等效；卡在早期则回退。
- 若要真正启用 AppleVTD（雷电 DMA 保护、DriverKit 设备的 DMA 重映射），需改为 BIOS 开 VT-d + `DisableIoMapper=False` + `DisableIoMapperMapping=True`，属独立课题，不要与本机现有稳定性问题混做。
- VT-d 与本机两类既有故障（NVMe 命令超时、GPU/WindowServer 看门狗）无因果关系：前者是 PCIe 链路电源状态，后者是媒体解码与 Metal 编译压力。

### 5.2 填写三码

`PlatformInfo/Generic` 中四个字段需替换为本机生成值（可用 OpenCore 的 `macserial` 或 GenSMBIOS 生成同机型 `MacBookPro16,2` 的序列号）：

| 字段 | 占位值 | 说明 |
|---|---|---|
| `SystemSerialNumber` | `XXXXXXXXXXXX` | 系统序列号 |
| `MLB` | `XXXXXXXXXXXXXXXXX` | 主板序列号 |
| `SystemUUID` | `00000000-0000-0000-0000-000000000000` | 硬件 UUID |
| `ROM` | 6 字节全零 | 应填有线网卡 MAC（按字节顺序） |

`SystemProductName`（`MacBookPro16,2`）与 `csr-active-config`（`03080000`）为方案要求值，保持不变。

### 5.3 部署

把 `EFI/` 整体复制到 ESP 的 `EFI/` 下，修改配置后必须冷启动（关机→开机）验证。

### 5.4 boot-args 说明

```
-v keepsyms=1 -allow3d -disablegfxfirmware -igfxdvmt -wex-panel-only TSC_sync_margin=0
```

| 参数 | 作用 |
|---|---|
| `-v keepsyms=1` | 详细启动 + panic 符号化，便于排查剩余稳定性问题 |
| `-allow3d` / `-disablegfxfirmware` | WhateverXe 核显加速所需 |
| `-igfxdvmt` | 配合 iGPU `framebuffer-patch-enable=1` + `framebuffer-stolenmem=0x03C00000`（60 MiB）直给 DVMT，不走公式推算 |
| `-wex-panel-only` | 必需，单内屏布线（补丁 B） |
| `TSC_sync_margin=0` | CpuTscSync 官方建议值（无 `-` 前缀，形式正确），缓解 `Non-monotonic time` panic |

### 5.5 重新构建补丁版 WhateverXe

```bash
cd src/WhateverXe
./build.sh                    # 自动获取 MacKernelSDK 与 Lilu 1.7.3（需要 macOS + Xcode CLT）
# 产物 build/WhateverXe.kext 覆盖到 EFI/OC/Kexts/WhateverXe.kext 后冷启动
```

补丁内容、来源核对与升级注意事项见 `src/WhateverXe/DOWNSTREAM.md`。

本仓库内已部署二进制的 SHA256（可用于核对是否为补丁版）：

| 文件 | SHA256 |
|---|---|
| `EFI/OC/Kexts/WhateverXe.kext/Contents/MacOS/WhateverXe` | `efe2a19266ca9a641702646d7bf61e6f89a53ea0a56dc70f5e0c6c6bb19d3250` |
| `EFI/OC/Kexts/AirportItlwm.kext/Contents/MacOS/AirportItlwm` | `34e757cd087673e341f070a7af801db947d8607269b2862f5933bbf81836b06c` |

---

## 6. 参考源码来源

| 项目 | 用途 | 说明 |
|---|---|---|
| [`b00t0x/WhateverXe`](https://github.com/b00t0x/WhateverXe) `0.8.6` | 核显驱动 | **本仓库 `src/WhateverXe/` 的上游**，本地补丁 A/B 见其下游说明 |
| [`b00t0x/WhateverXe-Graphics`](https://github.com/b00t0x/WhateverXe-Graphics) `0.4.5` | 图形栈配套 | 安装 `/Library/Extensions` 下的 TGL Compat / Graphics / Framebuffer 与 GPUBundles |
| [`b00t0x/AMFIAnchor`](https://github.com/b00t0x/AMFIAnchor) | 未签名 kext 豁免 | `AMFIAnchor` + `AMFIAnchorInjector` |
| [`laobamac/itlwm`](https://github.com/laobamac/itlwm) `2.4.0-alpha`（Tahoe） | 无线网卡 | `AirportItlwm.kext`，原生 Wi-Fi 接口 |
| [OpenCore](https://github.com/acidanthera/OpenCorePkg) `1.0.8` | 引导 | `ocvalidate` 校验 |
| Lilu 1.7.3 / VirtualSMC / AppleALC 1.9.8 / BrightnessKeys 1.0.4 / CpuTscSync 1.1.2 | 基础 kext | 均为 acidanthera 等上游项目的 RELEASE 版本 |
| NVMeFix `1.1.4` | NVMe 电源管理 | **第三方个人分支自编译**（官方止于 1.1.3，bundle id 未改、无签名）；留用但不解决 `Command timeout`，见遗留问题 5 |
| [USBToolBox](https://github.com/USBToolBox/kext) `1.2.0` + `UTBMap` | USB 端口映射 | 端口表由本机导出 |
| [YogaSMC](https://github.com/zhen-zen/YogaSMC) `1.5.3` | 联想 EC / 风扇 / 电池 | |
| SimpleHDA `1.0.1`（`laobamac`） | 音频辅助 | Tahoe 下的简化 HDA 路径；与 AppleALC 功能重叠，见遗留问题说明 |
| [`yangchengwu-1/thinkbook-14p-2022-hackintosh`](https://github.com/yangchengwu-1/thinkbook-14p-2022-hackintosh) | **思路来源（非代码上游）** | `-wex-panel-only` 单输出布线思路、以及早期 S0ix 实验材料（SSDT / CSB resync）均出自该仓库；S0ix 部分在本机已判定不可行并移除 |
| Dortania OpenCore Install Guide | SSDT 基线 | `SSDT-EC` / `SSDT-PLUG-ALT` / `SSDT-USBX` / `SSDT-SBUS` / `SSDT-MCHC` / `SSDT-PNLF` |

---

## 7. 注意

- `EFI/OC/Kexts/WhateverXe.kext` 是补丁版二进制，与上游官方发布二进制不同；升级上游时必须重新打补丁 A/B，否则内屏无法点亮。
- 分发/二次使用前请确认已替换三码，避免序列号外泄。

---

## 8. 版权与免责声明

**免责声明**

1. 本仓库的配置、补丁源码与文档均按「现状」（AS IS）提供，不附带任何明示或暗示的担保，包括但不限于适销性、特定用途适用性与不侵权的担保。
2. 使用本仓库内容所造成的任何直接或间接后果——包括但不限于系统无法启动、数据丢失、硬件损坏、保修失效——由使用者自行承担，作者不承担任何责任。
3. 修改 EFI 或 ACPI 表属于高风险操作。请务必提前备份可用的 EFI 与数据，并准备可回退的引导介质。
4. 黑苹果（在非 Apple 硬件上运行 macOS）可能违反 Apple 的软件许可协议，请自行评估合规性；本项目仅用于个人学习与研究，不得用于商业用途或对外提供服务。
5. `macOS`、`Apple`、`MacBookPro` 等名称与商标归 Apple Inc. 所有，本项目与 Apple Inc. 无任何隶属或授权关系。
6. 仓库内引用的第三方 kext、补丁与文档，其版权归各自作者所有，使用与再分发请遵循对应项目的许可证（例如 `src/WhateverXe/LICENSE.txt`）。

**构建说明**

本仓库的配置梳理、补丁源码整理与文档撰写，在构建过程中由 **CodeBuddy**、**Marvis**、**Hy4-Flash**、**Deepseek-V4.1-Flash** 协助完成；所有结论均以本机实测结果为准，最终取舍与风险由使用者自行判断。
