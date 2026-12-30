# 验证记录

## 0.3.0 候选

[九条验收对照](ACCEPTANCE.md)。本地工具链为 Windows x64、moon 0.1.20261218、moonc v1.0.0-rc3+59b6157b9、Node.js 24.22.0、Python 3.9.6、Git 2.54.0.windows.1。

- 默认 WASM 与 JS 后端各通过 40 项测试。原 smoke 及 35 次 Git CLI 检查保持通过。
- 附加 wasm-gc 检查、构建及 40 项测试通过。用独立消费模块从实际 ZIP 调用三后端，原样例、覆盖样例的两种策略和俄语样例的 4 份 JSON v2 与 CLI 逐字段一致。

- 原 fixtures 两版各有 3 项错误，比较时新增 2 项阻断。覆盖样例的参数错误为 0，`lost=1`。默认和严格策略的真实进程退出分别为 0 和 1。反向比较 `gained=1`。删除和排除独立统计。
- `node scripts/coverage-integration.mjs` 测试 v1 与文本兼容、非法输入、严格策略的选项错误、目录以及 Git 提交和暂存。联合案例在两个同键资源中各有一次覆盖退化和恢复，仍然严格阻断。
- Windows Edge 真实浏览器测试复核两组 CLI 报告、文件选择、语言、键盘、Head 编辑、错误与重置、下载和窄屏。Chrome 是 CI 的默认测试浏览器。
- 六语种复数覆盖了完整类别、未知地区标签和设备分支。Studio 的俄语例子可选择数字 2 定位 `few`，补回分支后警告消失。命名替换测试覆盖复用、冲突、未知、嵌套和扫描预算。CLI 和 Studio 的 Markdown 严格报告一致，恶意标签转义测试包括 HTML、管道、链接和换行。
- 干净克隆执行了 README 和 CI 检查列表。独立消费者从新生成的 75 文件 ZIP 抽取根包并运行默认和 JS 后端，验证同名候选及旧版 ZIP 残留均不影响验证结果。归档排除 Studio 和浏览器开发依赖。
- 公开注册表索引 `883b5fd2320e710d8c5cb56433ea52037de0c3f9` 中未找到模块同名记录。作者发布前需再查重。当前候选待作者发布。

### 固定资料复测

候选版本重新联网运行 `node scripts/regression.mjs` 的同一组 8 份固定资料，5 组缺语言断言全部通过。逐条核对 10 次单文件增强报告，正式覆盖为 783/2,859 项，未验证 2,076 项，与历史分母相同。其中 8 项含主串命名替换引用、16 项含替换分支的 `%arg`，这 24 项均找到局部静态绑定依据，仍保持为正式参数比较的未验证项。其余 2,052 项缺少显式源。启用 `key-candidate` 后独立得到 186 条候选记录。固定资料未用于推断准确率或验证 Foundation 行为。

复数表为 Unicode CLDR 46 数据。用 [原始 plurals.xml](https://raw.githubusercontent.com/unicode-org/cldr/release-46/common/supplemental/plurals.xml) 执行 `python scripts/generate-plurals.py PATH_TO_PLURALS_XML`，脚本核对输入摘要再生成表。复查格式用 `moon fmt`。样本保留许可说明见 [Unicode-3.0](UNICODE-LICENSE.txt)。

## 0.2.0 历史验证

[主 CI](https://github.com/lyy12377/xcstrings-delta/actions/workflows/ci.yml) · [样本断言](../fixtures/expected.json) · [固定版本清单](../scripts/pairs.json)

本地验证环境为 Windows x64、moon 0.1.20261207、moonc v1.0.0-rc2+ca74ebe6d 和 Node.js 24.22.0。主 CI 在 Ubuntu 和 Windows 上验证默认后端和 JS 后端，测试所需目录均随源码提供。

## 离线验证

在干净克隆的根目录依次执行。每条命令都应成功。

```sh
moon version --all
node --version
moon fmt
moon check --deny-warn
moon build
moon test
moon check --target js --deny-warn
moon build --target js
moon test --target js
moon run examples/basic
moon run examples/basic --target js
node scripts/smoke.mjs
node scripts/git-integration.mjs
moon info
git diff --exit-code
moon package --list
python scripts/consumer.py
```

最后一步需要 Python 3.9 或更高版本，仅使用标准库。脚本从实际发布压缩包建立临时工作区，创建独立的消费模块，在默认和 JS 后端调用公开 API。它不会登录或上传模块。

两个后端分别运行同一套 31 项测试。公开接口测试覆盖解析、分支配对、参数身份、Unicode 空白、真实换行和表情、状态迁移、格式及顺序。白盒测试检查排除原因和删除反例。CLI 进程测试直接读取原始预期子集，检查结构、字节稳定性、错误流、退出码、中文路径、空格、UTF-8 BOM、非法编码、深度限制和各类参数错误。

| 场景 | 当前错误 | 阻断 | 退出码 |
|---|---:|---:|---:|
| check base | 3 | 3 | 1 |
| check head | 3 | 3 | 1 |
| diff base head | 3 | 2 | 1 |
| diff head head | 3 | 0 | 0 |
| diff 未指定语言 | 无报告 | 无报告 | 2 |

测试脚本显式断言预期失败进程的状态。任何不符都会导致整个测试失败。运行示例还会验证库调用者能直接获取阻断判断。

## 公开文件回归

先执行 `moon build --target js`，然后运行 `node scripts/regression.mjs`。脚本从 [Pearcleaner](https://github.com/alienator88/Pearcleaner) 和 [CotEditor](https://github.com/coteditor/CotEditor) 下载 8 份固定版本文件，打印 SHA-256，调用 CLI 做 10 次单文件检查和 5 次比较。也可以用 `node scripts/regression.mjs PATH` 指定离线目录，每份文件按清单中的名称和侧别命名，如 `CotEditor2-base.xcstrings`、`CotEditor2-head.xcstrings`。

2026-12-17 实测的 `missing_locale` 计数如下。全部与固定预期相符，未对其他规则和整体阻断数作推断。

| 清单名称与文件 | 语言 | 旧版 | 新版 | 新增 | 延续 | 修复 | 退出比较 |
|---|---|---:|---:|---:|---:|---:|---:|
| Pearcleaner0 · Localizable | zh-Hans | 0 | 4 | 4 | 0 | 0 | 0 |
| CotEditor2 · Document | zh-HK | 12 | 0 | 0 | 0 | 12 | 0 |
| CotEditor2 · Document | ko | 12 | 12 | 0 | 12 | 0 | 0 |
| CotEditor3 · Application | zh-Hans | 1 | 0 | 0 | 0 | 1 | 0 |
| CotEditor5 · SyntaxEditor | zh-HK | 0 | 0 | 0 | 0 | 0 | 0 |

## 2026-12-25 的版本对照

在相同的 Windows 10 x64 19045、Ryzen 7 6800H、Git 2.54.0.windows.1 和上列 MoonBit、Node 版本下比较 `65f9777` 和 0.2.0 的 JS debug 构建。主 CI 的两种系统均配置离线检查。本次只在本地 Windows 执行，未触发远程 Actions。

- 基线两个后端各 20/20，单文件 smoke、独立 consumer 和上表 5 组断言通过。新版保留这些检查。原 fixtures 和单文件报告字段均未修改。
- 新版每个后端内含 seed 1729 的 1,000 组合法序列（原串、静态修饰与转义、编号重排与复用）及 1,000 组带非法后缀的输入（各解析两次）。长输入测试覆盖 20,000 段 Unicode 文本和 10,000 条指令。
- 旧 scanner 的拒绝列表中，`%.2f`、`%*d`、`%s` 和 `%d %@ %x` 改为明确的签名断言。两个旧迁移测试用 `%.2Q` 保留不可比场景。原输入另有专门测试，`%lld` 对 `%@` 改为对 `%.2f` 后仍是 existing，`%d` 对 `%.2f` 修正为对 `%d` 后为 resolved。
- Git 脚本在独立临时仓库执行 G01–G26，另测复制、链接、子模块、非法编码和三文件联合变更。按真实变更类型检查重命名，核对工作区内容、索引字节、HEAD 和 refs。联合场景有 1 条新增错误、1 条延续和 1 条修复，阻断数为 1。

### 固定样本和分母

只统计 10 次 check 的活跃目标叶子，唯一标识为样本、版本侧、语言、键和结构路径。两侧版本各算一次，不重复计入 diff、性能循环或 Git。没有目标记录的 missing_locale 不计入叶子。下表合并每组的 base 与 head。两版各行相同。

| 样本 | 语言 | 目标叶子 | 非空同路径源目标对 | 完整 | 格式跳过 | 无显式源 |
|---|---|---:|---:|---:|---:|---:|
| Pearcleaner0 | zh-Hans | 1568 | 12 | 12 | 0 | 1556 |
| CotEditor2 | zh-HK | 412 | 222 | 210 | 12 | 190 |
| CotEditor2 | ko | 400 | 212 | 200 | 12 | 188 |
| CotEditor3 | zh-Hans | 353 | 339 | 339 | 0 | 14 |
| CotEditor5 | zh-HK | 126 | 22 | 22 | 0 | 104 |
| 总计 | | 2859 | 807 | 783 | 24 | 2052 |

两版均有 2,076 项跳过。其中 2,052 项 no explicit source，8 项命名替换，16 项 V1 的 unsupported format 在 V2 明确为 catalog substitution argument。复核了 CotEditor2 的 substitutions、argNum、formatSpecifier 和复数叶子中的 `%arg`。这组数据没有展示完整率提升。

每版各有 41 项 missing_locale 和 1 项 review_state。argument_missing、argument_extra、argument_type 均为 0。逐身份比较无新增、无消失。新增真阳性、误报、未确认均为 0，无法估算准确率。格式覆盖范围的扩大由单元及联合测试验证。

### 性能中位数

| 测量 | V1 | V2 |
|---|---:|---:|
| 热解析全部 1,614 个字符串 | 0.399 ms | 0.634 ms |
| 10 次独立 Node check 总耗时 | 2343.5 ms | 2375.1 ms |
| 一次 Git 比较，4 文件、3 种语言 | 无此模式 | 2011.9 ms |

核心时间使用同一工具链 debug JS 的临时副本导出实际 scan，始终扫描每一对的两条字符串。预热 3 轮，取 9 轮中位数，每轮重复 100 次再除以 100，排除文件和 JSON 解析。CLI 每次启动新进程，含读取和输出，未清空操作系统缓存。取 5 轮中位数，交替版本顺序。Git 使用临时仓库两次提交，统一对 4 个文件检查 zh-Hans、zh-HK 和 ko，5 轮取中位数。两种 CLI 工作量不同，不能直接据此推断加速比。

### 复现对照

在仓库根目录执行，需完整的本地 Git 历史和上述同版编译器。以下 `--save` 下载固定样本到新目录，拒绝覆盖已有文件。已有离线缓存可跳过创建和下载两步。仅对受信任的本机构建运行 compare，编译器改变生成代码布局时脚本会拒绝不匹配的输出。

```sh
git clone --no-hardlinks . ../delta-v1
git -C ../delta-v1 switch --detach 65f9777
cd ../delta-v1
moon build --target js
cd ../xcstrings-delta
moon build --target js
mkdir ../delta-cache
node scripts/regression.mjs --save ../delta-cache
node scripts/regression.mjs ../delta-cache
node scripts/compare.mjs ../delta-cache ../delta-v1/_build/js/debug/build/cmd/main/main.js
```

## 从测试中修正的行为

- 默认字符串比较可能优先按长度排列。报告改用显式字典序，分支逐段比较，参数号按整数排序。
- 可选值默认编码可能产生单元素数组。报告显式将可选字段编码成标量或 null。
- 全角空格触发了漏检。叶子现在按字符检查 Unicode 空白。
- 深层 JSON 数组可以被标准库安全解析，随后因根节点类型被拒绝。测试核对退出码和错误位置，独立验证分支深度上限。
