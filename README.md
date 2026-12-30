# XCStrings Delta

[![CI](https://github.com/lyy12377/xcstrings-delta/actions/workflows/ci.yml/badge.svg)](https://github.com/lyy12377/xcstrings-delta/actions/workflows/ci.yml)
· [API 文档](https://github.com/lyy12377/xcstrings-delta/blob/main/docs/API.md)
· [使用示例](https://github.com/lyy12377/xcstrings-delta/blob/main/examples/basic/main.mbt)
· [回归测试](https://github.com/lyy12377/xcstrings-delta/blob/main/docs/VALIDATION.md)
· [更新日志](https://github.com/lyy12377/xcstrings-delta/blob/main/CHANGELOG.md)
· [MIT License](https://github.com/lyy12377/xcstrings-delta/blob/main/LICENSE)

A MoonBit library and read-only CLI for detecting new translation gaps and argument mismatches in Xcode string catalogs.

XCStrings Delta 为维护 Xcode String Catalog 的开发者和审查者检查新增翻译错误，也可阻断原本能比较的格式参数变得无法验证。

项目提供两种检查方式：

- `check`：检查单个 `.xcstrings` 文件或整个项目目录。
- `diff`：比较两个文件、两次提交或暂存区，找出本次修改引入的新问题。

在日常开发和 CI 流程中，可以通过 `diff` 阻止包含新增翻译错误的代码合并，同时保留历史问题的检查结果，方便维护者逐步修复。

## 为什么需要增量检查？

假设修改前后都有 3 项错误，仅比较错误总数，可能会认为这次修改没有引入任何问题。但实际上，旧问题可能已经修复，同时又出现了新的错误。

仓库中的示例展示了这种情况：

| 字符串键 | 具体变化 | 检查结果 | 是否阻断 |
| --- | --- | --- | --- |
| `files.count` | 第 1 个参数从 `%lld` 变为 `%@` | introduced | 是 |
| `new.title` | 新增字符串缺少简体中文翻译记录 | introduced | 是 |
| `old.gap` | 两个版本均缺少简体中文翻译记录 | existing | 否 |
| `fixed.title` | 补齐了简体中文翻译记录 | resolved | 否 |
| `retired.title` | 字符串键已删除，不再具备检查条件 | retired | 否 |

虽然两个版本的错误总数相同，但新版引入了两项错误，因此应当阻止本次合并。

## 快速开始

### 1. 环境准备

安装以下工具：

- [MoonBit](https://www.moonbitlang.com/download/)，用 `moon version --all` 确认 **moonc ≥ 1.0.0-rc3**
- [Node.js](https://nodejs.org/) 24
- Git

项目的核心库仅依赖 MoonBit 标准库。CLI 使用 JavaScript 后端读取本地 UTF-8 文件，可以在 Windows 和 Linux 上运行，无需安装 Xcode。

### 2. 获取源码并构建

```bash
git clone https://github.com/lyy12377/xcstrings-delta.git
cd xcstrings-delta
moon run examples/basic
moon build --target js
```

以下命令均在项目根目录下执行。

库示例依次打印 `blocking=0`、`blocking=1` 和 `coverage-loss: 1`，示例进程退出 `0`。从仓库运行 CLI 或通过 MoonBit 工作区接入本地包。网上可用版本以作者发布后的 Mooncakes 页面为准。

### 3. 运行示例

先将新版文件与自身进行比较：

```bash
moon run cmd/main --target js -- diff fixtures/head.xcstrings fixtures/head.xcstrings --locale zh-Hans
```

由于没有引入新的错误，已有的 3 项错误仍会出现在报告中，但不会阻断检查，进程退出码为 `0`。

接下来，比较旧版和新版文件：

```bash
moon run cmd/main --target js -- diff fixtures/base.xcstrings fixtures/head.xcstrings --locale zh-Hans
```

此时可以检测到新增错误，预期退出码为 `1`。

输出如下：

```text
diff  current errors=3  blocking=2
  "zh-Hans"  errors=3  blocking=2
introduced error "zh-Hans" "files.count" [] argument_type #1  Expected %lld, found %@
resolved error "zh-Hans" "fixed.title" [] missing_locale  No direct localization
introduced error "zh-Hans" "new.title" [] missing_locale  No direct localization
existing error "zh-Hans" "old.gap" [] missing_locale  No direct localization
retired error "zh-Hans" "retired.title" [] missing_locale  No direct localization (key removed)
```

### 4. 检查没有参数错误的覆盖退化

新样例把正确的 `%lld 个文件` 改成当前解析器不支持的 `%.2Q 个文件`。两条命令均返回参数错误 `0`、覆盖退化 `1`。

```bash
moon run cmd/main --target js -- diff fixtures/coverage/base.xcstrings fixtures/coverage/head.xcstrings --locale zh-Hans --format json-v2
moon run cmd/main --target js -- diff fixtures/coverage/base.xcstrings fixtures/coverage/head.xcstrings --locale zh-Hans --format json-v2 --fail-on coverage-loss
```

第一条退出 `0`，`decision.coverageBlocking` 为 `0`。第二条退出 `1`，`decision.coverageBlocking` 为 `1`，`decision.coverageReasons` 给出语言、键、结构路径及未验证原因。将 Head 改回 Base 的写法再比较时，`lost` 为 `0`。

### 5. 打开本地 Studio

```bash
node web/build.mjs
python -m http.server 8000 --bind 127.0.0.1 --directory _build/studio
```

打开 [http://127.0.0.1:8000](http://127.0.0.1:8000)。默认展示错误数 `3 → 3` 和阻断数 `2`。切换到「零错误也可能失去检查」，勾选「阻断覆盖退化」，然后把 Head 编辑器中的 `%.2Q` 改回 `%lld` 并重新检查。「俄语缺少复数分支」可以用整数 1、2、5 对照 `one`、`few`、`many`。页面只在内存读取用户文件，可导出 JSON 或 Markdown。Studio 的 MoonBit JS 构建与 CLI 共用分析和门禁。

## 命令行使用方式

### 基本语法

```text
check FILE     --locale TAG [--locale TAG ...] [--format text|json|json-v2|markdown]
diff BASE HEAD --locale TAG [--locale TAG ...] [--format text|json|json-v2|markdown] [--fail-on coverage-loss]
```

参数说明：

- `FILE`：需要检查的资源文件。
- `BASE`：作为比较基准的旧版文件。
- `HEAD`：需要检查的新版文件。
- `--locale`：指定目标语言，支持同时检查多种语言。
- `--format` 默认为 `text`。`json` 保留 v1 契约。`json-v2` 提供逐项覆盖记录和独立门禁结果。
- `--fail-on coverage-loss` 适用于文件和 Git diff 的 text、JSON v2 或 Markdown 输出。和 check 或 JSON v1 组合返回退出码 2。
- `--source-policy key-candidate` 在 JSON v2 和 Markdown 中单列可能作为源文案的参数化键。正式覆盖和门禁沿用显式源。

使用时需要注意：

- 至少指定一种目标语言，语言标识区分大小写，按完整名称匹配，重复项会自动去除。
- 不要将资源文件的源语言作为目标语言。
- 使用 `diff` 时，两个文件必须具有相同的源语言。
- 文件路径包含空格时，需要使用引号。

### 按项目检查

下面三条命令分别检查当前目录、分支从共同祖先以来的变更、下一次提交将包含的变更。

```bash
node _build/js/debug/build/cmd/main/main.js check --project . --locale zh-Hans
node _build/js/debug/build/cmd/main/main.js diff --base origin/main --merge-base --locale zh-Hans
node _build/js/debug/build/cmd/main/main.js diff --staged --locale zh-Hans --format json
```

`diff --base REF` 默认直接和 HEAD 比，也可用 `--head REF` 指定另一端。Git 模式支持 `--repo DIR`，只读提交或索引中的内容。暂存后再编辑文件不会影响 `--staged` 的结果。CI 需要提前取到比较用的提交。

每个资源独立比较，Git 识别出的重命名沿用原文件的问题历史。项目 JSON 在 `catalogs` 中保留每份完整报告，汇总结果见 `summary.blockingErrors`。详见[项目检查和报告](docs/GIT.md)。

### 使用示例

查看帮助：

```bash
node _build/js/debug/build/cmd/main/main.js --help
```

检查简体中文翻译，并输出 JSON 报告：

```bash
node _build/js/debug/build/cmd/main/main.js check fixtures/head.xcstrings --locale zh-Hans --format json
```

同时检查多个目标语言：

```bash
node _build/js/debug/build/cmd/main/main.js check fixtures/head.xcstrings --locale zh-HK --locale ko
```

### 退出码

| 退出码 | 含义 |
| --- | --- |
| `0` | 没有需要阻断的错误，但可能仍存在警告、历史错误或跳过的检查项 |
| `1` | `check` 检测到当前错误，`diff` 检测到新增错误，或严格 diff 检测到覆盖退化 |
| `2` | 命令用法、Git、文件读取、编码、JSON 格式、资源结构或源语言错误 |

JSON 模式下，标准输出只包含一个报告对象。如果输入文件无法处理，标准输出为空，错误信息会写入标准错误。

在 CI 中，可以直接根据进程退出码判断检查是否通过，并保留 JSON 报告用于后续排查。如果需要确认检查覆盖范围，还应关注报告中的 `partial` 和 `skips` 字段。

## 检查规则与支持范围

当前源码支持以下检查规则：

| 检查范围 | 具体说明 |
| --- | --- |
| 文件格式 | 支持 String Catalog 1.0 和 1.1 版本，排除 `shouldTranslate=false` 和 `extractionState="stale"` 的条目 |
| 翻译记录 | 对于每个有效字符串键，每种目标语言最多报告一次 `missing_locale`，不推断系统的语言回退行为 |
| 语言变体 | 支持主字符串、复数、设备类型和命名替换等分支，包括嵌套结构。检查以目标语言中实际存在的分支为准 |
| 格式化参数 | 检查对象、整数、浮点、字符、字符串及指针参数，支持位置编号、静态和动态宽度与精度。见[支持表](docs/FORMAT_PARSER.md) |
| 翻译状态 | 空值或纯空白内容报告为 `empty_value`；缺少翻译状态或状态不是 `translated` 时报告为 `review_state`。两者均为警告 |
| 跳过的检查项 | 源文案缺失、分支无法匹配、空值、复杂格式或未知变体会记录在 `skips` 中，不使用字符串键名代替源文案 |
| 增强诊断 | JSON v2 和 Markdown 可检查已有复数节点的 CLDR 分类、命名替换的静态绑定，并报告显式启用的候选源。 |

### 已知限制

XCStrings Delta 主要针对国际化资源的静态结构和格式进行检查，目前存在以下限制：

- 缺少直接翻译记录不一定意味着应用运行时会出现错误。
- 不判断翻译内容在语义上是否准确。
- 复数类别仅支持精确匹配的 `en`、`zh-Hans`、`ja`、`ru`、`pl`、`ar`。命名替换支持单层静态绑定，嵌套或不明确的绑定保留未验证。结论未在 macOS/Xcode 和 Foundation 运行时对照。
- 不自动推断字符串键的重命名关系。
- 不执行自动翻译、文件修复、签出或暂存操作。
- Studio 的本地文件读取上限为每份 32 MiB。报告提供结构路径，编辑器可定位只出现一次的目标 JSON 字符串。

## 在 MoonBit 项目中使用

除了 CLI，也可以直接在其他 MoonBit 项目中调用核心库。

运行以下命令查看独立示例：

```bash
moon run examples/basic
```

将项目根包导入为 `@delta` 后，可以直接传入内存中的资源文件文本，无需依赖文件系统。

```moonbit
fn gate(base : String, head : String) -> Bool raise @delta.InputError {
  let report = @delta.diff(base, head, { locales: ["zh-Hans", "ko"] })
  println(@delta.render_text(report))
  report.blocks()
}
```

更多关于外部模块接入、错误处理及 JSON 报告字段的说明，请参考 [API 文档](https://github.com/lyy12377/xcstrings-delta/blob/main/docs/API.md)。

项目中的 CLI 和运行示例均通过公开的根包接口实现。

## 开发与测试

运行以下命令进行代码检查、构建及测试：

```bash
moon check --deny-warn
moon build
moon test
moon check --target js --deny-warn
moon build --target js
moon test --target js
node scripts/smoke.mjs
node scripts/git-integration.mjs
node scripts/check-toolchain.mjs
node scripts/coverage-integration.mjs
moon run examples/basic
node web/build.mjs
npm ci --prefix web --ignore-scripts
npm --prefix web test
moon package --list
python scripts/consumer.py
```

项目通过 [GitHub Actions](https://github.com/lyy12377/xcstrings-delta/blob/main/.github/workflows/ci.yml) 在 Ubuntu 和 Windows 环境中执行自动化检查，包括：

- 离线样本检查；
- 两种后端的构建与测试；
- 独立运行示例；
- 代码格式、公开接口及打包清单检查。

如需使用真实开源项目中的国际化资源进行回归测试，可以额外运行：

```bash
node scripts/regression.mjs
```

该脚本会联网下载指定版本的公开资源文件，核对检查结果，并在测试结束后清理临时文件。

浏览器测试默认使用已安装的 Chrome。使用 Edge 时设置环境变量 `DELTA_BROWSER=msedge`。打包和启动静态服务需要 Python 3.9 或以上版本。验收对照和历史回归见 [验收索引](docs/ACCEPTANCE.md) 与 [验证记录](docs/VALIDATION.md)。

## 来源与贡献

本项目采用独立设计与实现的方式开发。核心检查逻辑、格式化参数解析以及 CLI 控制流程均使用 MoonBit 实现，Node.js 适配层仅负责系统交互，测试脚本负责执行命令和验证结果。

仓库中的原始离线测试样本由本项目提供。

欢迎提交 Issue，反馈实际使用中遇到的问题。建议提供能够复现问题的最小样本，避免上传未公开的完整翻译资源文件。

## 参考资料与许可证

项目实现过程中参考了以下技术文档：

- [Apple：Xcode String Catalog](https://developer.apple.com/documentation/xcode/localizing-and-varying-text-with-a-string-catalog)
- [Apple：String Format Specifiers](https://developer.apple.com/library/archive/documentation/Cocoa/Conceptual/Strings/Articles/formatSpecifiers.html)

CotEditor 和 Pearcleaner 的公开资源文件仅用于外部回归测试，仓库中只保留对应版本链接和预期检查结果。

本项目采用 [MIT License](https://github.com/lyy12377/xcstrings-delta/blob/main/LICENSE)。

项目依赖的 [MoonBit 标准库](https://github.com/moonbitlang/core) 采用 Apache-2.0 许可证。

Studio 使用原生 HTML、CSS 和 JavaScript，无第三方前端资产。浏览器自动化的开发依赖 [Playwright Core](https://github.com/microsoft/playwright/blob/main/LICENSE) 采用 Apache-2.0 许可证，位于库包之外。

复数示例表来自 [Unicode CLDR 46](https://github.com/unicode-org/cldr/blob/release-46/common/supplemental/plurals.xml)。随源码和归档附带 [Unicode-3.0 许可](docs/UNICODE-LICENSE.txt)。
