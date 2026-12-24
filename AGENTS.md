# AGENTS

本文件只面向开发/维护代理；用户说明只写入 `README.md`。

## 文档边界

- `README.md` 面向用户，中英双语：上半中文、下半英文，顶部带快速跳转导航块；只写用户可见内容（适用范围、环境要求、产物、补丁版本、安装、本地构建、GitHub Actions、License）。
- `AGENTS.md` 只写中文开发/维护规则；双语内容只存在于 README。
- 不在 README 写开发/代理规则，也不在这里重复安装步骤。修改 README 时保持中英两半与导航块同步。

## 默认值与版本

- 默认 upstream ref 为 `v19.8.14`，默认补丁为 `patches/android-bionic-build-v19.8.14.patch`。
- 补丁按版本保留；旧版本（`v19.8.13`、`v19.8.11`、`v19.8.6`、`v19.8.2`、`v19.8.1`、`v19.6.1`、`v19.4.11`、`v19.4.8`、`v19.4.7`、`v19.4.5`、`v19.4.4`、`v19.4.0`、`v19.3.0`、`v19.2.1`）仍在跟踪，新增版本时不得删除旧补丁。
- 补丁命名恒为 `patches/android-bionic-build-v<version>.patch`；addon 文件名恒为产品常量 `pi_natives.android-arm64.node`。
- 默认值只能来自已验证的 Termux 事实或产品常量；不要要求用户输入仓库/运行环境可判定的值。
- 有意义的输入必须可显式覆盖；用环境变量覆盖，并在赋值处一行注释来源与覆盖方式。
- 禁止隐藏回退；禁止静默指向错误平台、libc 或 ABI。

## 根目录脚本

- 根目录只保留 `build.sh` 和 `patch.sh`；不新增第二个安装或构建脚本。
- 两个脚本都支持 `-h/--help`，拒绝未知选项与多余位置参数，所有用户可见输出为英文。
- 流程用函数式小函数加 `main` 组织；除顶部常量外不使用可变全局状态。
- 失败统一用一行 `die` 报错并非零退出；安装失败条目先行尾标 `failed`，随后 `die`。
- `build.sh` 只产出 `.node`，不安装；`patch.sh` 只安装，不构建。
- 两个脚本都执行 Bionic 守卫：原生 Termux/Android arm64、`PREFIX`、`uname`、`getprop` ABI、`/system/bin/linker64`、Bun ELF interpreter；不满足时只输出一行错误退出。
- Bionic 守卫只在 `lib/bionic.sh` 维护，两个脚本 source 它。
- 两个脚本的包解析/版本读取 bun 调用（`resolve_dirs`、`check_versions`、`verify`）不得重定向 stderr，保留原始错误便于排查；Bionic 守卫内的重定向有意保留，以保证守卫失败只输出一行错误。

## build.sh

- 默认构建 `v19.8.14`；补丁版本由 `UPSTREAM_REF` 去掉前缀 `v` 推导，可用 `PATCH_VERSION` 显式覆盖。
- 产品默认值（upstream repo/ref、仓库本地缓存与源码目录、NAPI 解析、输出目录）可用显式环境变量覆盖；addon 文件名是产品常量。
- 支持 `-h/--help`，用法列出全部环境变量覆盖项及默认值；启动时打印多行配置摘要（`repo`/`ref`/`patch`/`src`/`out`），逐行对齐；复用已有 checkout 时打印实际 HEAD/ref，补丁已应用时打印提示。
- 无 `--yes` 时先交互确认（默认 N）；stdin 非终端必须显式传 `--yes`；确认前不得有克隆或构建副作用。
- `omp` 19.3.0 要求 Bun >= 1.4.4，当前本机已验证 Bun 1.4.5。
- 校验产物为 ARM aarch64、Bionic `libc.so`（不得含 `libc.so.6`）、版本戳匹配源码、可被 Bun 加载；最后打印产物绝对路径。
- 构建只生成 `.node`。

## patch.sh

- `ADDON` 是唯一必填输入，来自 `ADDON` 或位置参数；两者同时给出且值不同则报错；在 `cd` 前解析为绝对路径。
- 参数解析先于 Bionic 守卫；支持 `-h/--help`，未知选项与多余位置参数均报错退出；未提供 addon 时一行提示 addon 必填并指向 `--help`。
- 参数解析后、Bionic 守卫前预检 `bun` 与 `file`；缺失时一行报错并给安装提示。
- addon 不存在、为目录、为空、无法加载或缺少 `__piNativesBuildVersion()` 时分别报错；加载失败提示 wrong file or wrong ABI 并保留 bun 原始 stderr。
- `OMP_BIN` 从 `PATH` 派生；CLI 与 natives 包按能力解析，不按路径子串判断。
- JS 补丁随仓库放在 `native/`；安装目标是解析出的 natives 包内的 `native/`。
- 版本校验要求 CLI == natives == addon 的 `__piNativesBuildVersion()`；不一致时打印三个版本并提示重装或更换 addon。
- 安装仍不备份、不回滚、不做 smoke 测试。
- 解析安装目录后逐行输出安装上下文，一行一项，固定格式：`patch.sh: addon <绝对路径>`、`patch.sh: source dir <NATIVE_DIR>`、`patch.sh: cli root <CLI_ROOT>`、`patch.sh: natives root <PKG_ROOT>`、`patch.sh: install dir <INSTALL_DIR>`。
- 每个安装条目输出一行 `patch.sh: <源> -> <目标绝对路径>: Success`；全部安装成功后最后单独输出一行 `Success`。
- 失败条目先输出 `patch.sh: <源> -> <目标绝对路径>: failed`，随后一行 `die` 报错并非零退出。

## Tag 与发布

- Tag 命名沿用现有约定：`v<upstream-version>-termux`；修订版追加 `-rN`。
- 只有 GitHub Actions 构建成功且产物验收通过后才创建/推送 tag。
- 不覆盖、不移动已有 tag。

## GitHub Actions

- 使用 `workflow_dispatch` 手动触发；仅 `patch_version`、`upstream_repo`、`upstream_ref`、`src_dir`、`out_dir` 可覆盖。
- `upstream_repo` 接受 `owner/repo` 或 GitHub URL；先归一化为 `owner/repo` 再传给 `actions/checkout`。
- `patch_version` 是 choice，决定补丁文件；`upstream_ref` 为空时取 `v<patch_version>`，非空时必须一致。目标 triple 是产品常量，不是输入。
- 固定 Bun 1.4.5、Rust 1.100.0、NDK r30、API 24 与 16 KiB ELF 对齐；来源信息写入 run summary。
- 在 GitHub-hosted Linux 上用 NDK 交叉编译；不调用 `build.sh`。
- 只上传 `pi_natives.android-arm64.node`；不打包 npm 包、不安装、不发布 release。

## Android/Bionic 补丁维护

- 新 upstream 版本必须基于目标 tag 重新 rebase 补丁，并在使用前通过 `git apply --check`。
- `v19.4.4` 补丁基于 tag `v19.4.4` rebase，必须对其通过 `git apply --check`；核对点：保留 `rust-version` 1.100 降级与 `trim-paths` 移除，`dbus_rt` 仍仅 Linux 编译并把 `desktop`/`clipboard` 在 Android 关闭，`arboard` 仅作非 Android 依赖，Android 按 Linux 走 PTY 路径并使用本地 `CLOSE_RANGE_CLOEXEC` 常量。上游 19.4.0 新增的 workspace 依赖（`aho-corasick`、`prost`、`tokenizers`）保持原样；上游 19.4.4 新增的 workspace 依赖（`uuid`、`two-face`）保持原样。
- `v19.4.5` 补丁基于 tag `v19.4.5` rebase，必须对其通过 `git apply --check`；核对点：沿用 `v19.4.4` 的 Bionic 约束（`rust-version` 1.100 降级、`trim-paths` 移除、`dbus_rt` 仅 Linux、`arboard` 仅作非 Android 依赖、Android 按 Linux 走 PTY 路径并使用本地 `CLOSE_RANGE_CLOEXEC` 常量、不引入 Linux/glibc 假设）；19.4.5 未新增 workspace 依赖，`aho-corasick`、`prost`、`tokenizers`、`uuid`、`two-face` 保持原样；上游 `loader-state.js` 改为单 addon 文件名并移除 variant 机制，`native/loader-state.js` 必须与打过补丁的上游 JS 保持一致（含 `"android-arm64"` 平台项与 `nativeCacheHolders` 导出）；上游 desktop 模块改动仍被 Android cfg 关闭。
- `v19.4.7` 补丁基于 tag `v19.4.7` rebase，必须对其通过 `git apply --check`；核对点：沿用 `v19.4.5` 的全部 Bionic 约束与 `native/` JS 适配层（`loader-state.js`、`desktop-adapter.js`、`desktop.js` 无变更）；19.4.7 未新增 workspace 依赖；上游新增的 `ConsoleInputReader`（`console_input.rs`）在非 Windows 平台返回 `None`，`overlayfs.rs` mountinfo 逻辑与 desktop 模块改动仍按原有 Linux/非 Android cfg 隔离。
- `v19.4.8` 补丁基于 tag `v19.4.8` rebase，必须对其通过 `git apply --check`；核对点：沿用 `v19.4.7` 的全部 Bionic 约束与 `native/` JS 适配层（`loader-state.js`、`desktop-adapter.js`、`desktop.js` 无变更）；19.4.8 未新增 workspace 依赖；上游新增的 `chromium` 模块（`chromium.rs`）在非 Windows/macOS/Linux 平台走空实现 stub，`lsof` 模块改动仍被非 Android cfg 隔离，`proctree.rs` 线程列表与子进程回退逻辑保留 Android `ProcessIdentity` 分支。
- `v19.4.11` 补丁基于 tag `v19.4.11` rebase，必须对其通过 `git apply --check`；核对点：沿用 `v19.4.8` 的全部 Bionic 约束（`rust-version` 1.100 降级、`trim-paths` 移除、`dbus_rt` 仅 Linux、`arboard` 仅作非 Android 依赖、`Vproc::has_work` 移除 `const`、Android PTY/proc/vfs/inotify/rsync/socket/tty 适配）；19.4.11 未新增 workspace 依赖（仅 `xutf` 升至 `2.4.1`）；上游新增的 `sys/spawn/unix/warm.rs`（`SCM_RIGHTS` 控制消息使用 `as _` 适配 Bionic 类型）与 `tools/setsid.rs` 不引入 Linux/glibc 假设；上游 `loader-state.js` 的 `isOlderReleaseVersion` 增加预发布后缀剥离，`native/loader-state.js` 已同步与打过补丁的上游 JS 一致（`desktop-adapter.js`、`desktop.js` 无变更）。
- `v19.6.1` 补丁基于 tag `v19.6.1` rebase，必须对其通过 `git apply --check`；核对点：沿用 `v19.4.11` 的全部 Bionic 约束（`rust-version` 1.100 降级、`trim-paths` 移除、`dbus_rt` 仅 Linux、`arboard` 仅作非 Android 依赖、Android PTY/proc/vfs/inotify/rsync/socket/tty 适配）；`Vproc::has_code` 与 `Vproc::has_work` 均移除 `const`；上游新增的 vendored `crates/vendor/candle-metal-kernels`（仅 macOS 依赖）保持原样；上游 `rawproc.rs` 的 Unix 双 fork `spawn_breakaway` 兼容 Bionic；`native/` JS 适配层（`loader-state.js`、`desktop-adapter.js`、`desktop.js`）无变更且与打过补丁的上游 JS 一致。
- `v19.8.1` 补丁基于 tag `v19.8.1` rebase，必须对其通过 `git apply --check`；核对点：沿用 `v19.6.1` 的全部 Bionic 约束（`rust-version` 1.100 降级、`trim-paths` 移除、`dbus_rt` 仅 Linux、`arboard` 仅作非 Android 依赖、Android PTY/proc/vfs/inotify/rsync/socket/tty 适配）；上游新增的 `crates/builtins/src/oom.rs` 在非 Linux 平台为空操作，无需 Android 适配；`arboard` 仍移入 `cfg(not(target_os = "android"))` 依赖；上游 `desktop-adapter.js`/`desktop-adapter.d.ts`/`desktop.js` 变更后，Android 仍需在 `adaptDesktopSession` 接受 `undefined` 并在 `createDesktopSession` 报告平台不支持，`native/` JS 适配层与打过补丁的上游 JS 一致。
- `v19.8.2` 补丁基于 tag `v19.8.2` rebase，必须对其通过 `git apply --check`；上游 `crates/` 与 `packages/natives/native/` 无变更，仅 workspace 版本与 `Cargo.lock` 升至 `19.8.2`；沿用 `v19.8.1` 的全部 Bionic 约束与 `native/` JS 适配层（无变更）。
- `v19.8.6` 补丁基于 tag `v19.8.6` rebase，必须对其通过 `git apply --check`；沿用 `v19.8.2` 的全部 Bionic 约束；上游 `crates/natives/src/held_files/ofd_locks.rs` 仍由 `#[cfg(target_os = "linux")]` 隔离；上游 `packages/natives/native/loader-state.js` 新增 macOS `clearQuarantine`，`native/loader-state.js` 已同步与打过补丁的上游 JS 一致（`desktop-adapter.js`、`desktop.js` 无变更）。
- `v19.8.11` 补丁基于 tag `v19.8.11` rebase，必须对其通过 `git apply --check`；沿用 `v19.8.6` 的全部 Bionic 约束；`Cargo.toml` 版本升至 `19.8.11`、`rust-version` 保持降级至 `1.100`，`Cargo.lock` 保留上游 19.8.11 结果；上游新增 `crates/iso/src/linux_reflink.rs` 的 `imp` 受 `#[cfg(target_os = "linux")]` 隔离；新增 `crates/vfs/src/testing.rs` 公开测试 provider、`crates/voice/src/live/socket.rs` 与 `crates/natives/src/live.rs` 通话音频绑定不引入 Linux/glibc 假设；`packages/natives/native/` 无变更，`native/loader-state.js`、`desktop-adapter.js`、`desktop.js` 与打过补丁的上游 JS 保持一致。
- `v19.8.13` 补丁基于 tag `v19.8.13` rebase，必须对其通过 `git apply --check`；沿用 `v19.8.11` 的全部 Bionic 约束；`Cargo.toml` 版本升至 `19.8.13`、`rust-version` 保持降级至 `1.100`；`packages/natives/native/` 无变更，`native/loader-state.js`、`desktop-adapter.js`、`desktop.js` 与打过补丁的上游 JS 保持一致。
- `v19.8.14` 补丁基于 tag `v19.8.14` rebase，必须对其通过 `git apply --check`；沿用 `v19.8.13` 的全部 Bionic 约束；`Cargo.toml` 版本为 `19.8.14`、`rust-version` 保持降级至 `1.100`；`packages/natives/native/` 无变更，`native/loader-state.js`、`desktop-adapter.js`、`desktop.js` 与打过补丁的上游 JS 保持一致。
- 本地最低检查：Cargo 1.100 的 `cargo metadata` 能接受打过补丁的配置；不得引入 Linux/glibc 假设。
- 当前 `v19.3.0` 补丁的具体处理：移除 Cargo 不稳定的 `trim-paths` profile 键；为 `env_var_value` 补充 Android cfg；Android 按 Linux 走 PTY 路径并使用本地 `CLOSE_RANGE_CLOEXEC` 常量。这些是未来 rebase 的核对点，不是 changelog。

## 产物验收

- 产物必须是 ARM aarch64，链接 Bionic `libc.so` 而非 `libc.so.6`，`__piNativesBuildVersion()` 等于 npm 包版本，并能在 Bun 下加载。
- 确认 run summary 中的 patch blob SHA 与仓库提交的补丁一致。
