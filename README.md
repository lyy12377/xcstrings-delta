# XCStrings Delta

[![CI](https://github.com/lyy12377/xcstrings-delta/actions/workflows/ci.yml/badge.svg)](https://github.com/lyy12377/xcstrings-delta/actions/workflows/ci.yml) · [API 与报告格式](docs/API.md) · [示例](examples/basic/main.mbt) · [回归记录](docs/VALIDATION.md) · [版本说明](CHANGELOG.md) · [MIT](LICENSE)

A MoonBit library and read-only CLI for detecting new translation gaps and argument mismatches in Xcode string catalogs.

把两份同一用途的 `.xcstrings` 文件交给 `diff`，就能在合并前拦下新增的漏译和参数错误。历史问题仍然可见，维护者可以逐步补齐。要盘点当前版本的全部问题，运行 `check`。

**两版都有 3 项错误，为什么要阻断这次提交？** 仓库中的样本展示了只看总数会漏掉的变化。

| 键 | 发生了什么 | 比较结果 | 阻断 |
|---|---|---|---|
| `files.count` | 第 1 个参数从 `%lld` 变为 `%@` | introduced | 是 |
| `new.title` | 新键缺少简中记录 | introduced | 是 |
| `old.gap` | 两版都缺少简中记录 | existing | 否 |
| `fixed.title` | 补齐了简中记录 | resolved | 否 |
| `retired.title` | 整个键已删除，无法再检查 | retired | 否 |

## 三步上手

1. 安装 [MoonBit](https://www.moonbitlang.com/download/) 和 [Node.js](https://nodejs.org/) 24，准备 Git。库只依赖 MoonBit 标准库。CLI 用 JS 后端读取本地 UTF-8 文件，可在 Windows 和 Linux 上执行，无需 Xcode。

2. 克隆并构建。以下命令均在仓库根目录执行。

```sh
git clone https://github.com/lyy12377/xcstrings-delta.git
cd xcstrings-delta
moon build --target js
```

3. 先让新版与自身比较。3 项历史错误仍会列出，阻断数为 0，进程返回 0。

```sh
moon run cmd/main --target js -- diff fixtures/head.xcstrings fixtures/head.xcstrings --locale zh-Hans
```

再比较旧版与新版。下面的命令**预期返回 1**，表示检测到新增错误。

```sh
moon run cmd/main --target js -- diff fixtures/base.xcstrings fixtures/head.xcstrings --locale zh-Hans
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

## CLI

```text
check FILE     --locale TAG [--locale TAG ...] [--format text|json]
diff BASE HEAD --locale TAG [--locale TAG ...] [--format text|json]
```

目标语言至少一个，区分大小写、精确匹配、自动去重。不要选择源语言。比较时两份文件须使用相同的源语言。路径包含空格时请加引号。工具只读文件，基线版本由调用方选择。

```sh
node _build/js/debug/build/cmd/main/main.js --help
node _build/js/debug/build/cmd/main/main.js check fixtures/head.xcstrings --locale zh-Hans --format json
node _build/js/debug/build/cmd/main/main.js check fixtures/head.xcstrings --locale zh-HK --locale ko
```

| 退出码 | 含义 |
|---|---|
| 0 | 无阻断。仍可能存在警告、历史错误或跳过项 |
| 1 | `check` 有当前错误，或 `diff` 有新增错误 |
| 2 | 用法、读文件、编码、JSON、目录结构或源语言错误 |

默认输出文本。JSON 模式的标准输出仅含一个报告对象。输入失败时标准输出为空，错误写入标准错误。接入 CI 时直接使用进程退出码，保留 JSON 供排查。需要完整覆盖时，请同时检查 `partial` 和 `skips`。

## 规则与边界

| 范围 | 0.1.0 行为 |
|---|---|
| 目录 | 接受版本 1.0、1.1。排除 `shouldTranslate=false` 和 `extractionState="stale"` |
| 直接记录 | 每个活跃键每种目标语言最多报一次 `missing_locale`。不推断系统回退 |
| 分支 | 遍历主串、复数、设备和命名替换，支持嵌套。以目标实际分支为准 |
| 参数 | 支持 `%@`、`%d`、`%lld`、`%f`、位置编号和 `%%`。少参、多参和类型变化为错误 |
| 审阅 | 空值或纯空白报 `empty_value`。缺失状态及非 `translated` 状态报 `review_state`。两者均为警告 |
| 跳过 | 源文案缺失、分支不配对、空值、复杂格式或未知变体会列入 `skips`。不拿键名替代源文案 |

缺少直接记录未必导致运行时失败。工具不判断翻译语义，不验证全语言复数规则或替换引用关系，不推断重命名，不自动翻译、改写文件或调用 Git。未进行 Xcode 运行时验证。

## 在 MoonBit 中调用

运行 `moon run examples/basic` 查看独立示例。把根包导入为 `@delta` 后，可以直接使用内存中的文本。

```moonbit
fn gate(base : String, head : String) -> Bool raise @delta.InputError {
  let report = @delta.diff(base, head, { locales: ["zh-Hans", "ko"] })
  println(@delta.render_text(report))
  report.blocks()
}
```

[API 文档](docs/API.md) 提供外部模块接入、错误处理和 JSON 字段说明。示例和 CLI 都只调用公开根包。

## 开发与验证

```sh
moon check --deny-warn
moon build
moon test
moon check --target js --deny-warn
moon build --target js
moon test --target js
node scripts/smoke.mjs
moon run examples/basic
```

[GitHub Actions](.github/workflows/ci.yml) 在 Ubuntu 和 Windows 上运行离线样本、两个后端的测试及示例，并检查格式、公开接口和打包清单。可选的 `node scripts/regression.mjs` 会联网下载固定版本的公开文件，核对结果后清理临时副本。详见[复现说明](docs/VALIDATION.md)。

## 来源与贡献

工程按项目设计独立实现，核心逻辑、参数扫描和 CLI 控制流程使用 MoonBit。Node 适配仅限系统交互，测试脚本负责调用和断言。原始离线样本由项目提供，开发中使用了 Codex 辅助编写实现、测试和文档。欢迎通过最小化样本提交问题，避免附带未公开的完整翻译文件。

项目采用 [MIT 许可证](LICENSE)。[MoonBit 标准库](https://github.com/moonbitlang/core) 采用 Apache-2.0。格式设计参考 Apple 的[字符串目录说明](https://developer.apple.com/documentation/xcode/localizing-and-varying-text-with-a-string-catalog)与[格式说明符文档](https://developer.apple.com/library/archive/documentation/Cocoa/Conceptual/Strings/Articles/formatSpecifiers.html)。CotEditor、Pearcleaner 仅用于外部回归，仓库只保留版本链接和预期计数。
