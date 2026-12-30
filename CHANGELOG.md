# Release notes

## 0.3.0（候选）

- 跟踪逐叶子的参数检查覆盖及迁移，包括通过后变得不可验证。
- 添加 JSON v2、增强库接口、可选 diff 覆盖门禁，以及文件、目录和 Git 集成验证。
- 添加同核本地 Studio，支持内置示例、本地文件、内存编辑、严格门禁及 JSON 导出。
- 增加 moonc 最低版本检查，从模块元数据生成并验证独立消费包。
- 增加六种目标语言的 CLDR 46 复数类别、单层命名替换静态绑定、显式候选源和 Markdown 审查摘要。

## 0.2.0

- Compare committed Git snapshots, a merge base or the staged index, including the first commit. Scan a directory with `check --project`. See [project reports](docs/GIT.md).
- Parse static and dynamic width and precision, positional fields and documented type families. Previously skipped formats may now report errors or resolve existing findings. Named references and catalog substitution arguments still yield explicit skips. See the [compatibility table](docs/FORMAT_PARSER.md).
- Keep the single-file CLI, Report v1 and public signatures. Add one-sided and aggregate report APIs, deterministic parser tests and real Git integration tests on both CI runners.

## 0.1.0

Initial release candidate for teams adopting localization checks in an existing codebase.

- Compare two Xcode catalogs with `diff` to reject newly introduced errors while tracking unresolved, fixed and retired findings. Use `check` for a full inventory.
- Select multiple exact target locales. Inspect direct records and follow device, plural and substitution branches without imposing the source language's plural categories.
- Detect missing, extra and incompatible format arguments. Recognize escaped percent signs, positional reordering and same-type reuse.
- Export deterministic schema v1 JSON or a text report with explicit coverage gaps. Read-only CLI exit codes are 0 for pass, 1 for blocking findings and 2 for invalid input.
- Use the public MoonBit package directly without a Node dependency. The CLI uses Node.js 24 and the MoonBit JS backend.

See the [quick start](README.md), [API contract](docs/API.md) and [validation notes](docs/VALIDATION.md). This version does not implement a complete Apple format parser, runtime locale fallback, translation or automatic fixes.
