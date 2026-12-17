# 0.1.0 验证记录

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
moon info
git diff --exit-code
moon package --list
python scripts/consumer.py
```

最后一步需要 Python 3.9 或更高版本，仅使用标准库。脚本从实际发布压缩包建立临时工作区，创建独立的消费模块，在默认和 JS 后端调用公开 API。它不会登录或上传模块。

两个后端分别运行同一套 20 项测试。公开接口测试覆盖解析、分支配对、参数身份、Unicode 空白、真实换行和表情、状态迁移、格式及顺序。白盒测试检查排除原因和删除反例。CLI 进程测试直接读取原始预期子集，检查结构、字节稳定性、错误流、退出码、中文路径、空格、UTF-8 BOM、非法编码、深度限制和各类参数错误。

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

## 从测试中修正的行为

- 默认字符串比较可能优先按长度排列。报告改用显式字典序，分支逐段比较，参数号按整数排序。
- 可选值默认编码可能产生单元素数组。报告显式将可选字段编码成标量或 null。
- 全角空格触发了漏检。叶子现在按字符检查 Unicode 空白。
- 深层 JSON 数组可以被标准库安全解析，随后因根节点类型被拒绝。测试核对退出码和错误位置，独立验证分支深度上限。
