# 只读项目检查

在仓库根目录运行 `moon build --target js`。下列命令也可以在其他目录用构建产物的绝对路径调用。

```sh
node _build/js/debug/build/cmd/main/main.js diff --base main --locale fr
node _build/js/debug/build/cmd/main/main.js diff --base v1 --head v2 --locale fr --locale ko --format json
node _build/js/debug/build/cmd/main/main.js diff --repo ../App --base origin/main --merge-base --locale zh-Hans
node _build/js/debug/build/cmd/main/main.js diff --staged --locale ko
node _build/js/debug/build/cmd/main/main.js check --project ./App --locale fr
```

| 模式 | 左侧 | 右侧 |
|---|---|---|
| `--base REF` | 指定提交 | HEAD 或 `--head REF` |
| 再加 `--merge-base` | Git 选出的共同祖先 | 同上 |
| `--staged` | HEAD，尚无提交时为 EMPTY | INDEX，即已暂存内容 |
| `check --project DIR` | 无 | 目录当前内容，包括未跟踪及未暂存文件 |

只在 Git 模式使用 `--repo DIR`。默认从当前目录向上查找，并比较仓库全树。每种模式都需要至少一个 `--locale`，可选 `--format text|json|json-v2|markdown`。文件参数、目录模式、提交模式与暂存模式互斥。没有独立的工作区 diff。浅克隆应预先准备所需历史和对象。缺少共同祖先时检查失败。

## 读取和配对

需要支持 `--no-lazy-fetch` 的现代 Git。Node 用参数数组调用本机 Git，以 `rev-parse --verify --end-of-options REF^{commit}` 解析提交。使用 [git diff 的 raw 格式](https://git-scm.com/docs/git-diff#_raw_output_format)，开启 `--raw -z --no-abbrev -M -C`，暂存模式附加 `--cached`。记录同时提供两端的模式、对象 ID 和路径。MoonBit 读完一条记录后再按区分大小写的 `.xcstrings` 后缀筛选。内容通过 `cat-file blob` 按对象 ID 获取，不依赖签出、路径转义、工作区内容或外部 diff 驱动。

| change | 处理 |
|---|---|
| modified、renamed | 同一逻辑资源，调用单文件 diff |
| added、copied | 只分析新侧，所有问题为 introduced |
| deleted | 只分析旧侧，所有问题为 retired，原因是 catalog removed |
| checked | 目录扫描，按单文件 check 返回 current |

跨后缀重命名按进入或离开资源集合处理，保留原始双侧路径。复制源不会贡献旧问题。Git 识别不到重命名时按它返回的删除和新增处理，历史错误可能再次阻断。复制检测采用 Git 的普通 `-C`，未识别的副本同样视作新增。未合并资源、类型变更、符号链接、子模块、无效 UTF-8、不可读的对象以及损坏的目录均中止整个报告。单次 Git 输出上限为 128 MiB。只处理变化记录，不检查未改动的坏文件。

项目扫描使用显式目录栈，按相对路径排序，路径分隔符统一为 `/`。跳过任意层的 `.git`（忽略大小写）及文件和目录符号链接，拒绝根目录为链接。其余目录包括构建目录和被 Git 忽略的目录也参与检查。读取或枚举失败会中止。扫描期间请避免同时修改目录树。

## 项目 JSON v1

空变更示例，哈希仅为示意。

```json
{
  "schemaVersion": 1, "kind": "project", "mode": "git-diff",
  "base": "abc…", "head": "def…", "locales": ["fr"], "partial": false,
  "summary": {
    "catalogCount": 0, "skipCount": 0, "currentErrors": 0, "blockingErrors": 0,
    "statuses": {"currentErrors":0,"blockingErrors":0,"current":0,"introduced":0,"existing":0,"resolved":0,"retired":0},
    "byLocale": {"fr":{"currentErrors":0,"blockingErrors":0,"current":0,"introduced":0,"existing":0,"resolved":0,"retired":0}}
  },
  "catalogs": []
}
```

- `mode` 为 git-diff、git-staged 或 project-check。提交用完整哈希，首次暂存用 EMPTY，索引用 INDEX，目录模式的 base 和 head 均为 null。
- 每个 catalogs 元素含 change、basePath、headPath 和完整的 [Report v1](API.md)。缺失路径为 null。按新路径排序，无新路径用旧路径。跨文件不合并问题。
- catalogCount 是本次实际分析的逻辑资源数。skipCount 是各报告 skips 长度之和，包含 diff 两侧，详情保留在各自报告。任一跳过使 partial 为 true。
- statuses 和 byLocale 包含警告。currentErrors 只统计 current、introduced、existing 的错误，blockingErrors 只统计 current 或 introduced 的错误。
- 阻断返回 1，否则返回 0。使用错误或读取、Git、解析失败返回 2，标准输出为空。成功生成 JSON 时 stdout 只有一个对象。相对路径和键可能包含敏感信息。

## 项目 JSON v2 与门禁

`--format json-v2` 增加每文件的 [覆盖报告](API.md#增强分析与-json-v2) 和根级 `coverage`、`decision` 汇总。对同一逻辑资源先逐身份计算变化，再汇总文件结果。一处恢复不会抵消其他位置的退化。识别出的重命名在报告中保留 `basePath`、`headPath` 和覆盖记录的原逻辑资源路径。

Git diff 与暂存 diff 可加 `--fail-on coverage-loss`。严格策略的文本报告列出触发位置，JSON v2 在 `decision.coverageReasons` 返回结构化触发位置。目录 check 只报告当前覆盖，不能启用比较门禁。JSON v1 不接受覆盖门禁。
