# XCStrings Delta

[English](README.md) | 简体中文

[![CI](https://github.com/lyy12377/xcstrings-delta/actions/workflows/ci.yml/badge.svg)](https://github.com/lyy12377/xcstrings-delta/actions/workflows/ci.yml)
· [API 文档](docs/API.md)
· [Git 与项目模式](docs/GIT.md)
· [格式参数支持表](docs/FORMAT_PARSER.md)
· [验证记录](docs/VALIDATION.md)
· [更新日志](CHANGELOG.md)
· [MIT License](LICENSE)

面向 Xcode String Catalog（`.xcstrings`）的静态增量校验工具与 CI 门禁——无需 Xcode，即可检测变更引入的新增翻译缺失、格式参数不匹配及静默覆盖退化。

项目由同一套 MoonBit 分析内核驱动，提供三种使用形态：

- **MoonBit 纯核心库（`lyy12377/xcstrings_delta`）**：仅依赖 `moonbitlang/core`，纯内存分析，无文件系统与 Node.js 运行时依赖。
- **只读 JS CLI**：跨平台运行（macOS、Linux、Windows），支持单文件检查、目录扫描与只读 Git 增量比对。
- **本地 Review Studio**：零外部依赖的本地浏览器审查界面，支持交互式比对、内存编辑与 JSON/Markdown 报告导出。

## 为什么需要 XCStrings Delta？

在已有存量本地化资源的 Apple 工程中引入静态检查，常见方案存在两类典型问题：

| 方案 | 局限 |
| --- | --- |
| **全量门禁** | 存量告警导致全量门禁难以落地，历史问题清零前所有 PR 均会被阻断。 |
| **基于计数差的门禁** | 存在正负抵消（error masking）：同一 PR 修复 2 处历史缺失并引入 2 处新错误时，错误总数仍为 `3 → 3`，门禁误放行。 |
| **结构身份增量比对** | 按 `(key, locale, path, rule, argIndex)` 标识每条诊断，仅阻断 `introduced` 新增错误，同时完整保留存量问题可见性。 |

以仓库内置样本（`fixtures/base.xcstrings` 对比 `fixtures/head.xcstrings`，目标语言 `zh-Hans`）为例，两版**错误总数均为 3**，但 `diff` 会准确识别并阻断 2 处新增错误：

| 字符串键 | Head 版本变化 | 比对状态 | 是否阻断 CI |
| --- | --- | --- | --- |
| `files.count` | 第 `#1` 位参数由 `%lld` 变为 `%@` | `introduced` | 是 |
| `new.title` | 新增键，缺少 `zh-Hans` 翻译记录 | `introduced` | 是 |
| `old.gap` | Base 与 Head 均缺少 `zh-Hans` 记录 | `existing` | 否 |
| `fixed.title` | 补齐了 `zh-Hans` 翻译记录 | `resolved` | 否 |
| `retired.title` | 键已从目录中删除 | `retired`（`key removed`） | 否 |

## 核心能力

- **增量比对与门禁**
  - `diff` 模式将每条诊断归类为 `introduced`、`existing`、`resolved` 或 `retired`（附带明确退出原因）；`check` 模式盘点当前全部 `current` 诊断。
  - 输出确定性的文本、JSON v1、JSON v2 与 Markdown 审查摘要，并提供严格的进程退出码契约。
- **Git 与多目录支持**
  - 支持提交对比（`--base`、`--head`、`--merge-base`）、暂存区对比（`--staged`）及项目目录递归扫描（`check --project`）。
  - 通过 `git cat-file` 直接读取不可变 blob，在 Git 识别的重命名间延续问题历史，不修改工作区或签出分支。
- **格式校验与覆盖保证**
  - 支持 String Catalog `1.0` / `1.1`，遍历主串、`plural`、`device` 与 `substitution` 嵌套分支，自动排除 `shouldTranslate: false` 与 `extractionState: "stale"`。
  - 支持位置重排（`%2$lld`、`%1$@`）、转义 `%%` 及静态/动态宽度与精度；显式建模未知项（`skips`），不做隐式推断。
  - 支持 `--fail-on coverage-loss`，在原本可验证的参数串退化为 `unverified`（静默覆盖退化）时触发阻断。
  - 在 `json-v2` 与 `markdown` 中提供 CLDR 46 复数分类检查（`en`、`zh-Hans`、`ja`、`ru`、`pl`、`ar`）、单层命名替换静态绑定诊断及可选 `--source-policy key-candidate`。
- **多形态交付**
  - 可作为纯 MoonBit 库嵌入、作为 Node.js CLI 接入 CI，或通过本地 Review Studio 进行交互式审查。

## 快速开始

### CLI（最小增量比对）

在仓库根目录构建 JS CLI，并将产物路径存入变量 `DELTA_CLI`：

```bash
moon build --target js
DELTA_CLI=_build/js/debug/build/cmd/main/main.js
```

先执行无新增变更的比对（3 条 `existing` 错误，`blocking=0`，退出码 `0`）：

```bash
node "$DELTA_CLI" diff fixtures/head.xcstrings fixtures/head.xcstrings --locale zh-Hans
```

再比对 `base` 与 `head`（当前错误数 3，`blocking=2`，退出码 `1`）：

```bash
node "$DELTA_CLI" diff fixtures/base.xcstrings fixtures/head.xcstrings --locale zh-Hans
```

```text
diff  current errors=3  blocking=2
  "zh-Hans"  errors=3  blocking=2
introduced error "zh-Hans" "files.count" [] argument_type #1  Expected %lld, found %@
resolved error "zh-Hans" "fixed.title" [] missing_locale  No direct localization
introduced error "zh-Hans" "new.title" [] missing_locale  No direct localization
existing error "zh-Hans" "old.gap" [] missing_locale  No direct localization
retired error "zh-Hans" "retired.title" [] missing_locale  No direct localization (key removed)
```

### MoonBit 核心库

直接运行仓库自带的可执行示例：

```bash
moon run examples/basic
```

或在业务代码中以内存文本方式调用公开根包 `@delta`：

```moonbit
fn gate(base : String, head : String) -> Bool raise @delta.InputError {
  let analysis = @delta.analyze_diff(
    base,
    head,
    { locales: ["zh-Hans", "ko"] },
    fail_on_coverage_loss=true,
  )
  println(analysis.render_text())
  analysis.blocks()
}
```

`@delta.check` / `@delta.diff` 返回 v1 `Report`；`@delta.analyze` / `@delta.analyze_diff` 提供 v2 覆盖明细、复数与替换诊断及 Markdown 渲染。详见 [docs/API.md](docs/API.md)。

## 安装与环境要求

### 环境要求

| 工具 | 版本要求 | 说明 |
| --- | --- | --- |
| [MoonBit](https://www.moonbitlang.com/download/) | `moonc >= 1.0.0-rc3` | 可用 `moon version --all` 或 `node scripts/check-toolchain.mjs` 校验 |
| [Node.js](https://nodejs.org/) | `22.3+` | 运行 JS CLI 所需（CI 在 Node.js 24 上测试） |
| Git | 支持 `--no-lazy-fetch` 的现代版本 | 仅 Git `diff` 模式需要 |
| Python | `3.9+` *（可选）* | 用于启动本地 Studio 静态服务或运行 `scripts/consumer.py` |

### MoonBit 库（`lyy12377/xcstrings_delta`）

`moon.mod` 中声明的模块名与候选版本为 `lyy12377/xcstrings_delta@0.3.0`。在消费方项目中分别配置 `moon.mod` 与 `moon.pkg`：

```text
// moon.mod
import {
  "lyy12377/xcstrings_delta@0.3.0",
}
```

```text
// moon.pkg
import {
  "lyy12377/xcstrings_delta" @delta,
}
```

在未发布或离线接入场景下，可将本仓库克隆至同级目录，并通过 MoonBit 工作区引入：

```bash
moon work init xcstrings-delta your-app
```

待作者发布 `0.3.0` 至 `mooncakes.io` 后可直接通过注册表解析。完整消费示例与接口契约见 [docs/API.md](docs/API.md)。

### CLI

```bash
git clone https://github.com/lyy12377/xcstrings-delta.git
cd xcstrings-delta
moon build --target js
DELTA_CLI=_build/js/debug/build/cmd/main/main.js
```

也可以跳过显式构建步骤，通过 `moon run cmd/main --target js -- <参数>` 直接运行。

### 本地 Review Studio

构建静态产物（内部以 `moon build web/core --target js --release` 编译）并启动本地服务：

```bash
node web/build.mjs
python -m http.server 8000 --bind 127.0.0.1 --directory _build/studio
```

打开 [http://127.0.0.1:8000](http://127.0.0.1:8000)。

## 核心场景示例

以下 CLI 命令均假设已设置 `DELTA_CLI=_build/js/debug/build/cmd/main/main.js`。

### 1. Git PR 增量门禁与暂存区预检

仅比对当前分支自 `origin/main` 共同祖先以来的 `.xcstrings` 变更，并输出 Markdown 审查摘要（CI 需提前获取基准提交历史）：

```bash
node "$DELTA_CLI" diff \
  --base origin/main --merge-base \
  --locale zh-Hans --locale ja \
  --format markdown
```

提交前仅校验已暂存（`INDEX`）的变更（暂存后的未暂存工作区修改不影响结果）：

```bash
node "$DELTA_CLI" diff --staged --locale zh-Hans --format json
```

每个修改或重命名的目录独立比较（Git 识别的重命名延续原文件问题历史）；新增/复制目录的问题全部标为 `introduced`；删除目录的问题标为 `retired`（`catalog removed`）。项目级 JSON 结构详见 [docs/GIT.md](docs/GIT.md)。

### 2. 拦截静默覆盖退化（`--fail-on coverage-loss`）

在 `fixtures/coverage/` 样本中，`"%lld 个文件"` 被修改为 `"%.2Q 个文件"`。因 `%Q` 不在受支持格式白名单内，解析器记录 skip 而非猜测类型。

默认 `diff` 报告 `0` 个错误并以 `0` 退出：

```bash
node "$DELTA_CLI" diff \
  fixtures/coverage/base.xcstrings fixtures/coverage/head.xcstrings \
  --locale zh-Hans
```

```text
diff  current errors=0  blocking=0
  "zh-Hans"  errors=0  blocking=0
Partial coverage: 1 skipped checks
skip head "zh-Hans" "files.count" [] target: unsupported: unknown conversion
```

启用 `--fail-on coverage-loss` 后，工具捕获 `checked_pass → unverified` 的覆盖退化并返回退出码 `1`：

```bash
node "$DELTA_CLI" diff \
  fixtures/coverage/base.xcstrings fixtures/coverage/head.xcstrings \
  --locale zh-Hans --fail-on coverage-loss
```

```text
diff  current errors=0  blocking=0
  "zh-Hans"  errors=0  blocking=0
Partial coverage: 1 skipped checks
skip head "zh-Hans" "files.count" [] target: unsupported: unknown conversion
Gate  legacy errors=0  coverage loss=1  blocking=1
lost "zh-Hans" "files.count" [] argument_signature: target: unsupported: unknown conversion
```

配合 `--format json-v2` 时，`decision.coverageBlocking` 为 `1`，`decision.coverageReasons` 给出精确的语言、键、分支路径及未验证原因。

### 3. 使用本地 Review Studio 交互复核

启动服务并访问 [http://127.0.0.1:8000](http://127.0.0.1:8000) 后可进行：

- 切换三组内置案例：错误总数不变但含新增回归、零错误覆盖退化、俄语缺失复数分支（附带 CLDR 整数示例 `1`、`2`、`5` 对照 `one` / `few` / `many`）。
- 加载本地 `.xcstrings` 文件（纯内存读取，无网络外发）、修改 Head JSON 内存副本、切换覆盖退化阻断策略，并导出 JSON v2 或 Markdown 报告。

## CLI 参考

### 命令总览

```text
check FILE                                               --locale TAG [...] [选项]
check --project DIR                                      --locale TAG [...] [选项]
diff BASE HEAD                                           --locale TAG [...] [选项]
diff --base REF [--head REF] [--merge-base] [--repo DIR] --locale TAG [...] [选项]
diff --staged [--repo DIR]                               --locale TAG [...] [选项]
--help | -h
```

### 参数表

| 分组 | 参数 | 默认值 | 说明 |
| --- | --- | --- | --- |
| **模式选择** | `--project DIR` | — | 仅 `check`。递归扫描 `DIR` 下的 `.xcstrings` 文件（跳过 `.git` 与符号链接，拒绝符号链接根目录）。 |
| **模式选择** | `--base REF` | — | 仅 `diff`。作为基准的 Git 提交或引用。 |
| **模式选择** | `--head REF` | `HEAD` | 仅 `diff --base`。作为目标的 Git 提交或引用。 |
| **模式选择** | `--merge-base` | 关闭 | 仅 `diff --base`。以 `git merge-base <base> <head>` 作为左侧基准。 |
| **模式选择** | `--staged` | 关闭 | 仅 `diff`。对比 `HEAD`（首次提交前为 `EMPTY`）与暂存区（`INDEX`）。 |
| **模式选择** | `--repo DIR` | `.` | 仅 Git `diff`。指定 Git 仓库目录。 |
| **核心选项** | `--locale TAG` | *（必填）* | 目标语言标签。可重复传入；区分大小写精确匹配，自动去重并排序，不可与 `sourceLanguage` 相同。 |
| **核心选项** | `-h`、`--help` | — | 仅支持单独传入。打印用法并退出 `0`。 |
| **输出与门禁** | `--format FMT` | `text` | 输出格式：`text`、`json`（v1）、`json-v2` 或 `markdown`。 |
| **输出与门禁** | `--fail-on coverage-loss` | 关闭 | 仅限 `diff` 搭配 `text` / `json-v2` / `markdown`。存在任意 `lost` 检查时退出 `1`。 |
| **输出与门禁** | `--source-policy key-candidate` | 关闭 | 仅限 `json-v2` / `markdown`。在 `candidates` 中报告无显式源记录但键含参数的条目，不影响正式覆盖与门禁决策。 |

**参数约束**：位置文件参数、`--project`、`--base` 与 `--staged` 互斥；除 `--locale` 外重复传入同一选项返回退出码 `2`；`diff` 两端必须具有相同的 `sourceLanguage`（允许 `version` `1.0` 与 `1.1` 混用）；包含空格的路径需加引号。

### 检查规则

| 规则 / 类别 | 级别 | 触发条件 |
| --- | --- | --- |
| `missing_locale` | `error` | 有效字符串键缺少目标语言的直接翻译记录。 |
| `argument_missing` / `argument_extra` / `argument_type` | `error` | 目标分支与显式源分支的格式参数签名不一致（见[支持表](docs/FORMAT_PARSER.md)）。 |
| `empty_value` | `warning` | 目标 `stringUnit.value` 为空或纯空白。 |
| `review_state` | `warning` | `stringUnit.state` 缺失或不为 `"translated"`。 |
| `skips`（`partial: true`） | `info` | 显式记录无法验证的位置（缺少显式源、分支无对应、空白文案、不支持的格式语法、未知变体）。 |
| 增强诊断（`json-v2` / `markdown`） | `info` / `warning` | CLDR 46 复数分类完整性、单层命名替换静态绑定及可选 `candidates`（见 [API 文档](docs/API.md)）。 |

### 退出码与机器可读输出契约

| 退出码 | 含义 |
| --- | --- |
| `0` | 通过——无阻断项（报告中仍可能包含警告、`existing` 历史错误或 `skips`）。 |
| `1` | 阻断——`check` 检出当前错误、`diff` 检出 `introduced` 错误，或 `--fail-on coverage-loss` 检出 `lost` 覆盖退化。 |
| `2` | 用法或输入错误（参数非法、Git 失败、读取或 UTF-8 解码失败、JSON 语法错误或重复键、不支持的 schema、源语言不一致等）。 |

**标准流契约**：
- `json` 与 `json-v2` 模式下，退出 `0` 或 `1` 时 `stdout` 严格输出单个 JSON 对象，`stderr` 为空。
- 退出 `2` 时 `stdout` 严格为空，错误诊断输出至 `stderr`。
- 单文件 JSON 不包含译文正文和文件路径；键名与项目相对路径会出现在报告中，公开日志前请按需评估敏感性。

## 设计边界与支持范围

### 非目标（Non-Goals）

- **纯静态结构分析**：不评估译文语义准确性，也未在 macOS/Xcode 与 Foundation 格式化运行时逐项对照。
- **不做隐式回退推断**：不推测系统运行时的语言回退链；缺失直接记录直接报告，超出支持白名单的格式显式记入 `skips`。
- **只读原则**：不自动推断字符串键重命名，不执行自动翻译、文件改写、`git checkout` 或 `git add`。

### 当前支持范围

- **目录格式**：String Catalog `1.0` / `1.1`，分支嵌套深度上限 `32`，单次 Git 命令输出上限 `128 MiB`。
- **CLDR 46 复数分类**：精确匹配 `en`、`zh-Hans`、`ja`、`ru`、`pl`、`ar` 六种语言标签。
- **命名替换**：支持单层静态绑定（需正整数 `argNum` 与受支持的 `formatSpecifier`），嵌套或含糊绑定保持 `unverified`。
- **本地 Studio**：单文件上限 `32 MiB`；编辑区定位按钮仅在该目标 JSON 字符串字面量在 Head 中唯一出现时启用。

## 开发与验证

核心本地验证命令：

```bash
moon check --deny-warn
moon test
moon build --target js
node scripts/smoke.mjs
```

<details>
<summary>完整本地验证清单（与 CI 对齐）</summary>

与 [.github/workflows/ci.yml](.github/workflows/ci.yml) 一致的完整验证矩阵：

```bash
moon version --all
node scripts/check-toolchain.mjs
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
node scripts/coverage-integration.mjs
node web/build.mjs
npm ci --prefix web --ignore-scripts
npm --prefix web test
moon fmt
moon info
git diff --exit-code
moon package --list
python scripts/consumer.py
```

- **外部开源样本回归**（联网下载固定版本的 CotEditor 与 Pearcleaner `.xcstrings` 核对结果并自动清理临时文件）：
  ```bash
  node scripts/regression.mjs
  ```
- **浏览器测试**：默认使用已安装的 Chrome；改用 Microsoft Edge 时设置环境变量 `DELTA_BROWSER=msedge`。
- 验收索引与历史回归记录见 [docs/ACCEPTANCE.md](docs/ACCEPTANCE.md) 与 [docs/VALIDATION.md](docs/VALIDATION.md)。

</details>

## 参考规范与许可证

- 参考文档：[Apple Xcode String Catalog](https://developer.apple.com/documentation/xcode/localizing-and-varying-text-with-a-string-catalog)、[Apple String Format Specifiers](https://developer.apple.com/library/archive/documentation/Cocoa/Conceptual/Strings/Articles/formatSpecifiers.html)。
- CotEditor 与 Pearcleaner 的公开 `.xcstrings` 仅通过 `scripts/regression.mjs` 中的固定版本链接用于外部回归，未包含于本仓库。
- **本项目许可证**：[MIT License](LICENSE)。
- **依赖与数据许可**：
  - [MoonBit 标准库](https://github.com/moonbitlang/core)：Apache-2.0。
  - [Playwright Core](https://github.com/microsoft/playwright/blob/main/LICENSE)（仅用于 `web/` 浏览器测试的开发依赖，位于发布库包之外）：Apache-2.0。
  - 复数示例表生成自 [Unicode CLDR 46](https://github.com/unicode-org/cldr/blob/release-46/common/supplemental/plurals.xml)：Unicode-3.0（[docs/UNICODE-LICENSE.txt](docs/UNICODE-LICENSE.txt)）。
