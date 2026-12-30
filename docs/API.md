# 公共 API 与 JSON v1

[返回 README](../README.md) · [编译器生成的接口](../pkg.generated.mbti) · [可执行示例](../examples/basic/main.mbt)

## 在外部项目使用

模块名为 `lyy12377/xcstrings_delta`。以下依赖版本对应仓库 `moon.mod` 的候选 `0.3.0`。本地验证不依赖注册表。先准备一个空目录，将仓库克隆到其中，再建立同级的 `consumer/`。目录结构如下。

```text
demo/
  xcstrings-delta/
  consumer/
    moon.mod
    moon.pkg
    main.mbt
```

在 `consumer/moon.mod` 声明依赖。

```text
name = "demo/consumer"
version = "0.1.0"
import {
  "lyy12377/xcstrings_delta@0.3.0",
}
```

在 `consumer/moon.pkg` 选择根包和别名。

```text
import {
  "lyy12377/xcstrings_delta" @delta,
}
pkgtype(kind: "executable")
```

将 [main.mbt](../examples/basic/main.mbt) 复制到 `consumer/`，在 `demo/` 执行下面的命令。若使用解压后的模块包，将其根目录命名为 `xcstrings-delta` 即可。

```sh
moon work init xcstrings-delta consumer
cd consumer
moon run .
moon run . --target js
```

示例应依次打印阻断数 0 和 1，并打印 `coverage-loss: 1`。在线安装需要先确认对应版本已由作者发布。

## 调用约定

| 接口 | 行为 |
|---|---|
| `check(text, options)` | 解析一份目录，返回 `Report`。每条问题状态为 `current` |
| `diff(base_text, head_text, options)` | 独立检查两份目录后按身份比较，返回 `Report` |
| `report.blocks()` | 若 `summary.blocking_errors > 0` 则返回 `true` |
| `render_text(report)` | 返回适合 CI 日志的多行字符串 |
| `render_json(report)` | 返回一个紧凑 JSON 对象的字符串，不带换行 |

库无文件访问和控制台输出。传入完整 JSON 文本和 `Options::{ locales: ["fr", "ko"] }`。语言标记不可为空、包含空白或等于源语言。精确匹配，不做 BCP 47 规范化。两份目录允许版本不同，源语言必须相同。调用方应只读使用报告中的集合，以免汇总和数组不再一致。

两个检查函数都可能抛出 `InputError`。调用方可以捕获唯一的 `Invalid(String)` 分支。错误文本标明 `base`、`head` 或选项及出错位置。单文件使用 `head`。非法 JSON、重复字段、版本不支持、已知字段类型不符、缺少必需字段或分支超过 32 层都会中止检查。

```moonbit
fn review(text : String) -> Unit {
  try {
    let report = @delta.check(text, { locales: ["ko"] })
    for issue in report.issues {
      if issue.rule == "missing_locale" {
        println(issue.key)
      }
    }
  } catch {
    @delta.Invalid(message) => println(message)
  }
}
```

## 判断和比较

一次比较只处理同一逻辑目录。键、语言、分支片段序列、规则名和参数号共同标识问题。文件名、文案内容和类型详情不进入身份。例如第 1 位参数期望 `lld`，实际值从 `@` 变成 `f`，仍属 `existing`，报告显示新类型。

| 状态 | 判断 | 输出详情取自 |
|---|---|---|
| introduced | 只有新版本检出 | 新版 |
| existing | 两版都有同身份的问题 | 新版 |
| resolved | 新版仍可执行相应检查，该问题已消失 | 旧版 |
| retired | 键移除或排除、语言或分支移除、参数不再可检查 | 旧版，附退出原因 |

规则分别判断。新增一个空白翻译可以解决直接缺项，同时新增空值警告。旧的参数错误若因译文变空而无法重查，则退出比较。源文案必须是当版同路径的显式值。仅检查目标实际存在的叶子，不要求语言间复数类别一致。

参数从 1 开始自动编号，或在同一字符串中统一使用显式编号。位置是无前导零的正整数，上限 2147483647。源和目标可独立选用编号方式。相同位置可以同型复用。比如 `User %@, %lld files` 可以译为 `%2$lld 个文件，来自 %1$@`。按[参数类型表](FORMAT_PARSER.md)比较规范类型。静态宽度和精度不占参数，动态字段各消耗一个整数。裸百分号、命名替换调用、混合编号、编号溢出及冲突会跳过整对叶子，防止部分扫描产生误报。命名替换中的独立子分支仍会遍历。

## 项目接口（0.2.0 新增）

`one_sided(text, options, deleted=false)` 验证新增资源并返回 introduced 报告。删除时传 `deleted=true`，只分析 base 侧，返回带原因的 retired 报告。无须伪造空输入。

用 `CatalogReport::{ change, base_path, head_path, report }` 包装每个独立结果。将同模式、同一组语言的结果传入 `aggregate(mode, base, head, options, catalogs)`，返回排序后的 ProjectReport。调用方提供模式、可选版本标识和相对路径，库检查语言集合是否一致，不访问 Git 或验证路径。用 `project.render(json=true)` 生成[项目 JSON](GIT.md)，或传 false 生成文本。通过 `project.summary.blocking_errors` 判断是否阻断。

## 单文件报告结构

MoonBit 字段采用下划线命名，JSON 使用下表的字段名。

| 字段 | 内容 |
|---|---|
| `schemaVersion` | 整数 1 |
| `mode`, `sourceLanguage`, `locales` | check 或 diff、源语言、按字典序排列的唯一目标语言数组 |
| `partial` | 任一侧有跳过项即为 true。与是否阻断相互独立 |
| `summary.currentErrors` | 单文件为当前错误数，比较时为新增和延续的错误数之和 |
| `summary.blockingErrors` | 单文件为当前错误数，比较时仅计新增错误 |
| `summary.statuses`, `summary.byLocale[tag]` | 全局及各目标语言的 Counts。含两个错误数和五个状态计数，状态计数包含警告 |
| `issues` | 按语言、键、路径、规则、参数号、状态排序的问题数组 |
| `skips` | 含 side、key、locale、path、reason。按语言、键、路径、侧别、原因排序 |

一条问题的实际格式如下。应使用结构字段处理结果，提示文案可能调整。

```json
{
  "status": "introduced",
  "severity": "error",
  "rule": "argument_type",
  "key": "files.count",
  "locale": "zh-Hans",
  "path": [],
  "argIndex": 1,
  "message": "Expected %lld, found %@",
  "expected": "lld",
  "actual": "@",
  "reason": null
}
```

`path` 由外到内排列，例如 `[["substitution","files"],["plural","other"],["device","iphone"]]`。主串用空数组。未知变体的跳过路径使用 `["variation",名称]`。键名与片段分开保存，点号、斜线和换行等不会产生身份冲突。没有参数时 `argIndex` 为 null。没有对应详情时 `expected`、`actual`、`reason` 为 null。状态警告的 `actual` 保留原始状态，缺失状态为 null。

| 规则 | 严重性 | 触发条件 |
|---|---|---|
| missing_locale | error | 没有目标语言的直接记录 |
| argument_missing | error | 参数只在源文案中出现 |
| argument_extra | error | 参数只在目标文案中出现 |
| argument_type | error | 同号参数类型不一致 |
| empty_value | warning | 目标为空或纯空白 |
| review_state | warning | 目标状态缺失或不为 translated |

报告不写入文件路径和译文正文。键名可能就是原文，公开日志前仍应检查数据是否适合披露。

## 增强分析与 JSON v2

```moonbit
fn coverage_gate(base : String, head : String) -> Bool raise @delta.InputError {
  let report = @delta.analyze_diff(
    base, head, { locales: ["zh-Hans"] }, fail_on_coverage_loss=true,
  )
  println(report.render_json())
  report.blocks()
}
```

- `analyze(text, options)` 提供当前参数检查状态，`analyze_diff(base, head, options)` 逐身份比较。两者的 `report` 为原始结构。旧函数、`Options`、JSON v1 和默认文本接口继续可用。
- `analyze_one_sided(text, options, deleted=...)` 处理资源新增和移除。`aggregate_analysis` 汇总 `CatalogAnalysis`，按文件输出完整报告。聚合要求策略及语言列表一致。
- 检查身份由逻辑资源、键、精确语言、分支片段数组与 `argument_signature` 组成。Git 重命名使用 Base 路径标识同一资源。不同资源的同键不合并。
- `coverage.base` 和 `coverage.head` 分别给出 `checkedPass`、`checkedFail`、`unverified`、`outOfScope`。分母 `applicable` 为前三者之和，单侧 check 的 Base 为 null。旧 `partial` 仍表示任一侧存在 skip，包括未知结构等非叶子项。
- 当两侧都有活跃叶子，已执行转未验证为 `lost`，反向为 `gained`。持续状态为 `still_checked` 或 `still_unverified`。新增叶子为 `added` 或 `new_unverified`。移除或排除为 `removed` 或 `excluded`。check 只给 `current`。多个参数错误仍对应一条检查记录。
- 每条 `coverage.checks` 记录包含双侧状态、位置、显式源依据、可用签名、未验证原因。位置是结构路径。签名以参数编号排序。项目根级提供汇总，明细在各 `catalogs[].report`。单文件 `resource` 为 null。
- `decision` 给出 `legacyBlockingErrors`、`coverageBlocking`、`blocking`、`exitCode` 和 `coverageReasons`。普通策略只统计旧错误，显式严格策略增加每条 `lost`。非法输入继续抛出 `InputError`。

### 复数、替换和候选源

- `plurals` 含 Head 已存在的 cardinal 复数节点、目标类别、缺失项和额外类别。`missingOther` 和 `missing` 为警告依据，`extra` 为提示。未知标签的 `categories` 为 null。不同语言允许不同类别。数字示例包含小数时，以字符串保留可见小数位。Studio 中整数演示只提供整数样例。
- `substitutions` 提供 Base 和 Head 的静态诊断。引用和 `%arg` 的 `offsets` 为当前叶子中从 0 起数的 UTF-16 位置。绑定信息与正式 `argument_signature` 覆盖分开，只有两边外层签名均有明确证据时才比较槽位。详见[语法范围](FORMAT_PARSER.md#增强报告的命名替换检查)。
- `key_candidate=true` 启用 `candidates`。仅分析无显式源记录、无复杂目标分支、且键自身含受支持参数的叶子。候选保留双侧标记和签名，对原问题、覆盖分母、修复计数或阻断没有影响。CLI 使用 `--source-policy key-candidate`，可与 `json-v2`、`markdown` 组合。
- `Analysis::render_markdown` 和 `ProjectAnalysis::render_markdown` 导出审查摘要。调用方用同一分析的 `blocks()` 决定退出状态。
