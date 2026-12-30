# 格式参数解析器 V2

解析目标是比较参数签名。不会调用格式化函数，也不预测实际渲染、截断、编码或 ABI 安全性。

依据是 Apple 的 [NSString 与 CFString 转换表](https://developer.apple.com/library/archive/documentation/Cocoa/Conceptual/Strings/Articles/formatSpecifiers.html)、[printf(3)](https://developer.apple.com/library/archive/documentation/System/Conceptual/ManPages_iPhoneOS/man3/printf.3.html) 及公开的 [CoreFoundation 格式解析代码](https://github.com/opensource-apple/CF/blob/master/CFString.c)。后者分别处理 widthArgNum、precArgNum 和主参数位置。这里采用静态子集，未在各版 Apple 系统上做运行时验证。

## 语法与兼容性

V1 只接受 `%%`、`%@`、`%d`、`%lld`、`%f` 和显式位置。V2 按「位置、标志、宽度、精度、长度、转换」扫描。下表列出全部允许的长度和转换组合。空表示无修饰。报告中 expected 和 actual 表示规范类型，省略百分号。

| 转换 | 允许的长度 | 参数签名 |
|---|---|---|
| d i | 空、hh、h、l、ll、q、z、t、j | 长度 + d |
| u o x X | 同上 | 长度 + u |
| D | 空 | d |
| U O | 空 | u |
| f F e E g G a A | 空、L | f 或 Lf |
| @ c C s S p | 空 | 各自独立 |
| * 宽度或精度 | 无 | d |
| %% | 无 | 不占位 |

q 归一为 ll。保留有符号与无符号、不同长度、对象、两种字符、两种字符串和指针之间的区别。即使某个平台将它们提升到相同宽度，也不推断兼容。`%d` 与 `%lld` 不兼容。`%d` 和 `%i`、`%x` 和 `%u`、`%e` 和 `%f` 分别共享类型，输出样式可能改变。动态宽度、精度和 d 值采用同一整数类型，比较时不强制角色相同。参数缺失、多余或类型不同分别报告 argument_missing、argument_extra、argument_type。

- 支持左对齐 `-`、数值补零 `0`、有符号整数与浮点的 `+`、八进制/十六进制及浮点的 `#`。保守跳过空格标志，避免把 `100% done` 识别成整数。普通文本中建议用 `%%` 表示百分号。紧邻合法转换字母的自然语言仍有歧义。
- 十进制宽度和精度不消耗参数。精度限整数、浮点和 s，单独的小数点表示零精度。`%08d` 和 `%d`、`%.2f` 和 `%.3f` 的签名相同。
- `%*d` 先绑定宽度，`%.*f` 先绑定精度。`%*.*f` 与 `%3$*1$.*2$f` 都绑定 1 为整数宽度、2 为整数精度、3 为 double。对比 `%.2f` 时第 1 位类型错误，第 2、3 位缺失。
- 每侧独立选择顺序或显式位置模式。星号的位置写在星号之后。编号从 1 到 2147483647，无前导零。保留项目原有的稀疏编号与同型复用规则，不验证运行时位置是否连续。宽度和精度数字也检查 Int32 溢出。
- 未列出的组合一律不比较，包括 `%lf`、`%ls`、扩展标志、隐私修饰和写内存的 `%n`。这是一张检查白名单，不代表系统一定拒绝这些输入。

## 覆盖缺口

扫描完成才比较签名。任一侧失败时整对只记录一个带 source 或 target 前缀的 skip，先查源侧。unsupported 表示未支持的语法或组合，invalid 表示截断、编号非法、混用或溢出，conflict 表示同一位置被当作不同类型。独立的翻译状态和空白规则不受影响。

[固定的 CotEditor Document 样本](https://github.com/coteditor/CotEditor/blob/9e153469d18d732a4c36e2a67b4a803608197015/CotEditor/Localizables/Document%20Window/Document.xcstrings) 中，主串可引用多个 `%#@name@`，同一 localization 的 substitutions 按名称保存 argNum、formatSpecifier 和 variations，复数叶子还可能出现 `%arg`。解析器保留引用名称，分别报告 named substitution 和 catalog substitution argument，不把它们当作普通对象或十六进制浮点。仍按实际路径遍历各子分支。尚未从 [String Catalog 文档](https://developer.apple.com/documentation/xcode/localizing-and-varying-text-with-a-string-catalog) 确认通用绑定规则，因此不推断替换参数和外层位置之间的关系。

## 增强报告的命名替换检查

JSON v2 的补充扫描复用常规格式语法，识别 `%#@name@`、`%N$#@name@` 和 `%arg` 及各自的 UTF-16 偏移。每个叶子至多扫描 256 个转换指令的 token。每个 localization 独立解析。以顶层定义的正整数 `argNum` 和单一 `formatSpecifier` 给出处于已知子集的绑定证据。`%arg` 只能使用一层外部定义，嵌套引用与混合隐式槽位保留未验证。

同名引用可复用同一类型，未定义的重复引用集中报告并保留所有偏移。静态冲突包括引用位置与定义不符、同槽位定义类型不兼容、显式普通参数与替换相冲突。两端主串均可明确映射时，复用常规签名比较，允许名称变化和显式位置重排。诊断为静态信息或警告。旧版 skips 和正式覆盖保持保守，局部存在有效绑定不能证明所有变体在 Xcode 或 Foundation 都可运行。
