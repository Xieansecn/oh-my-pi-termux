# AGENTS

本文件只面向开发/维护代理；用户说明只写入 `README.md`。

## 文档边界

- `README.md` 面向用户，中英双语：上半中文、下半英文，顶部带快速跳转导航块；只写用户可见内容（适用范围、环境要求、产物、补丁版本、安装、本地构建、GitHub Actions、License）。
- `AGENTS.md` 只写中文开发/维护规则；双语内容只存在于 README。
- 不在 README 写开发/代理规则，也不在这里重复安装步骤。修改 README 时保持中英两半与导航块同步。

## 默认值与版本

- 默认 upstream ref 为 `v19.3.0`，默认补丁为 `patches/android-bionic-build-v19.3.0.patch`。
- 补丁按版本保留；旧版本（`v19.2.1`）仍在跟踪，新增版本时不得删除旧补丁。
- 补丁命名恒为 `patches/android-bionic-build-v<version>.patch`；addon 文件名恒为产品常量 `pi_natives.android-arm64.node`。
- 默认值只能来自已验证的 Termux 事实或产品常量；不要要求用户输入仓库/运行环境可判定的值。
- 有意义的输入必须可显式覆盖；用环境变量覆盖，并在赋值处一行注释来源与覆盖方式。
- 禁止隐藏回退；禁止静默指向错误平台、libc 或 ABI。

## 根目录脚本

- 根目录只保留 `build.sh` 和 `patch.sh`；不新增第二个安装或构建脚本。
- 流程用函数式小函数加 `main` 组织；除顶部常量外不使用可变全局状态。
- 失败统一用一行 `die` 报错并非零退出。
- `build.sh` 只产出 `.node`，不安装；`patch.sh` 只安装，不构建。
- 两个脚本都执行 Bionic 守卫：原生 Termux/Android arm64、`PREFIX`、`uname`、`getprop` ABI、`/system/bin/linker64`、Bun ELF interpreter；不满足时只输出一行错误退出。

## build.sh

- 默认构建 `v19.3.0`；补丁版本由 `UPSTREAM_REF` 去掉前缀 `v` 推导，可用 `PATCH_VERSION` 显式覆盖。
- 产品默认值（upstream repo/ref、仓库本地缓存与源码目录、NAPI 解析、输出目录）可用显式环境变量覆盖；addon 文件名是产品常量。
- `omp` 19.3.0 要求 Bun >= 1.4.4，当前本机已验证 Bun 1.4.5。
- 校验产物为 ARM aarch64、Bionic `libc.so`（不得含 `libc.so.6`）、版本戳匹配源码、可被 Bun 加载；最后打印产物绝对路径。
- 构建只生成 `.node`。

## patch.sh

- `ADDON` 是唯一必填输入，来自 `ADDON` 或第一个参数；在 `cd` 前解析为绝对路径。
- `OMP_BIN` 从 `PATH` 派生；CLI 与 natives 包按能力解析，不按路径子串判断。
- JS 补丁随仓库放在 `native/`；安装目标是解析出的 natives 包内的 `native/`。
- 版本校验要求 CLI == natives == addon 的 `__piNativesBuildVersion()`。
- 安装保持最小化：不备份、不回滚、不做 smoke 测试、不输出过程信息；成功静默。

## Tag 与发布

- Tag 命名沿用现有约定：`v<upstream-version>-termux`；修订版追加 `-rN`。
- 只有 GitHub Actions 构建成功且产物验收通过后才创建/推送 tag。
- 不覆盖、不移动已有 tag。

## GitHub Actions

- 使用 `workflow_dispatch` 手动触发；仅 `patch_version`、`upstream_repo`、`upstream_ref`、`android_platform`、`src_dir`、`out_dir` 可覆盖。
- `upstream_repo` 接受 `owner/repo` 或 GitHub URL；先归一化为 `owner/repo` 再传给 `actions/checkout`。
- `patch_version` 是 choice，决定补丁文件；`upstream_ref` 为空时取 `v<patch_version>`，非空时必须一致。目标 triple 是产品常量，不是输入。
- 固定 Bun 1.4.5、Rust 1.100.0、NDK r30、API 24 与 16 KiB ELF 对齐；来源信息写入 run summary。
- 在 GitHub-hosted Linux 上用 NDK 交叉编译；不调用 `build.sh`。
- 只上传 `pi_natives.android-arm64.node`；不打包 npm 包、不安装、不发布 release。

## Android/Bionic 补丁维护

- 新 upstream 版本必须基于目标 tag 重新 rebase 补丁，并在使用前通过 `git apply --check`。
- 本地最低检查：Cargo 1.100 的 `cargo metadata` 能接受打过补丁的配置；不得引入 Linux/glibc 假设。
- 当前 `v19.3.0` 补丁的具体处理：移除 Cargo 不稳定的 `trim-paths` profile 键；为 `env_var_value` 补充 Android cfg；Android 按 Linux 走 PTY 路径并使用本地 `CLOSE_RANGE_CLOEXEC` 常量。这些是未来 rebase 的核对点，不是 changelog。

## 产物验收

- 产物必须是 ARM aarch64，链接 Bionic `libc.so` 而非 `libc.so.6`，`__piNativesBuildVersion()` 等于 npm 包版本，并能在 Bun 下加载。
- 确认 run summary 中的 patch blob SHA 与仓库提交的补丁一致。
