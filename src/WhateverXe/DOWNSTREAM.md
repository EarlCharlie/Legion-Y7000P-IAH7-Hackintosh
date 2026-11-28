# 本目录说明（本地下游源码）

本目录是 [`b00t0x/WhateverXe`](https://github.com/b00t0x/WhateverXe) 的下游拷贝，用于构建本机（Legion 82RC / ADL-P `8086:46A6` / eDP 内屏）可用的 `WhateverXe.kext`。

## 上游基线

| 项 | 值 |
|---|---|
| 仓库 | `https://github.com/b00t0x/WhateverXe` |
| Tag | `0.8.6` |
| Commit | `30f6604585988a80a6cc5e469f17c8b4da1a27d2` |
| 版本 | `org.b00t0x.WhateverXe 0.8.6` |

目录内保留上游完整源码树（含 `README.md`、`CHANGELOG.md`、`docs/`、`tests/`、`LICENSE.txt`），上游文档与本文件冲突时以上游为准。

## 本地改动

`patches/` 下两份补丁已应用到当前源码树（可直接对照 `git diff` 上游 0.8.6）：

| 补丁 | 文件 | 改动 | 为何必需 |
|---|---|---|---|
| A | `WhateverXe/kern_vbt.hpp` | `panelFacts()` 由「出现多条内屏记录即放弃」改为「逐条记录独立资格判定，取唯一满足 `PanelPower::nativePPS0()` 前提的记录」 | 本机 VBT（`$VBT ALDERLAKE-P`，v242）有两条 `type=0x1806` 内屏记录（eDP→DDI A 合格、DP_B→DDI B 不合格）。上游遇到两条即返回，导致 `panel.valid=0`，Panel13 契约位缺失，FB 拒绝启动 |
| B | `WhateverXe/kern_xe.cpp` | `display13BoardWiring()` 新增 `-wex-panel-only`：清空 dp / typeC / hdmi / dsi 与整张 DDC 表，只保留 panel 位，并写入 `WEXPanelOnlyWiring` 属性 | 本机 VBT 的 TC1/TC2 DP-alt 记录会把布线描述成多输出，而该 FB 构建的 TC 钩子装不上（`WEXDisplay13TCHooksReady=No`），多输出分支不可达；`supportedWiring()` 因此直接拒绝启动 |

代价与约束：

- 补丁 B 使外接 HDMI / USB-C 输出不可用（内屏-only 布线），**不要**在未重做 TC 钩子的情况下删掉 `-wex-panel-only`。
- 上游 0.8.4–0.8.6 的改动集中在启动准入之后的运行时恢复层，未触及上述两个门禁文件，因此升级上游不会自动带上 A/B。

## 来源核对（与 `yangchengwu-1/thinkbook-14p-2022-hackintosh` 的关系）

经比对，本目录的两个补丁与该仓库的关系如下：

| 内容 | 结论 |
|---|---|
| 补丁 A（VBT 双内屏资格判定） | 本机自研，该仓库无对应代码（其 `patches/` 未触碰 `kern_vbt.hpp`） |
| 补丁 B 的 `-wex-panel-only` 思路 | **源自该仓库**（`WhateverXe-0.8.1-adlh-edp.patch` / `-0.8.3-adlp-edp.patch`），本目录为针对 0.8.6 的重写版（增加 `board.valid` 判定、`dsi` 清零与 `WEXPanelOnlyWiring` 属性） |
| 早期 S0ix 材料（`SSDT-DEEPIDLE` / `SSDT-LIDWAKE` / `SSDT-NameS3-disable`、`-wex-s0-csb-resync`） | 亦源自该仓库；本机固件不支持 S0ix，相关文件与参数已从本仓库移除 |

因此代码上游锚定 `b00t0x/WhateverXe`，`yangchengwu-1/thinkbook-14p-2022-hackintosh` 作为思路来源在致谢中列出。

## 构建

需要 macOS + Xcode Command Line Tools + Python 3.9+，并在本目录放置 `MacKernelSDK/` 与 `Lilu.kext/`：

```bash
./build.sh              # 缺依赖时会提示获取方式
```

等价手动步骤：

```bash
cp -RL <Lilu 1.7.3 源码>/Lilu.kext .    # hde64.h 是符号链接，必须 -L 解引用
cp -R  <MacKernelSDK>/MacKernelSDK .
python3 tools/build.py --release
```

产物在 `build/WhateverXe.kext`，部署到 `EFI/OC/Kexts/` 后需冷启动（关机→开机）生效。

## 许可

继承上游 `LICENSE.txt`（WhateverXe / WhateverGreen 及其上游项目）。
