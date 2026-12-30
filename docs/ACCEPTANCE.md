# 验收索引

命令从源码仓库根目录执行。远端状态以实际提交对应的 [GitHub Actions](https://github.com/lyy12377/xcstrings-delta/actions/workflows/ci.yml) 为准。

| 项 | 证据 |
| --- | --- |
| 1 · MoonBit 与最低版本 | 根包规则、覆盖与门禁在 MoonBit。运行 `moon version --all` 和 `node scripts/check-toolchain.mjs`。CI 独立检查 moonc。 |
| 2 · 公共仓库与历史 | [仓库](https://github.com/lyy12377/xcstrings-delta) 和 [main 历史](https://github.com/lyy12377/xcstrings-delta/commits/main/)。迭代前的公开基线 `dc709f0` 有 23 次提交。 |
| 3 · 功能及契约 | [API](API.md) 和 [Git](GIT.md)。`rules.mbt` 产生证据，`coverage.mbt` 比较身份，`report_v2.mbt` 聚合并渲染决策。 |
| 4 · 文档复现 | [README 快速开始](../README.md#快速开始)涵盖工具链、CLI、库和 Studio。 |
| 5 · CI | [工作流](../.github/workflows/ci.yml)包括双系统、双后端、CLI、Git、示例、Studio、格式、接口及独立消费。 |
| 6 · 可运行示例 | `moon run examples/basic` 在默认和 JS 后端运行。[`fixtures/coverage`](../fixtures/coverage/) 展示零参数错误但覆盖退化。 |
| 7 · 核心测试 | `moon test`、`moon test --target js`、`node scripts/coverage-integration.mjs`、`npm --prefix web test`。结果见 [验证记录](VALIDATION.md)。 |
| 8 · Mooncakes | **待作者发布**。候选 `lyy12377/xcstrings_delta@0.3.0`。通过 `moon package --list` 和 `python scripts/consumer.py` 生成并独立消费实际 ZIP。 |
| 9 · 许可证 | [MIT](../LICENSE) 保留版权。核心只依赖 MoonBit 标准库。随包附带 [Unicode-3.0](UNICODE-LICENSE.txt)。Studio 测试依赖和示例来源见 [README](../README.md#参考资料与许可证)。 |
