<p align="center"><img src="assets/header.svg" alt="omp Termux Patch"></p>

<p align="center"><b>Termux patch for <a href="https://github.com/can1357/oh-my-pi">oh-my-pi</a></b><br>
本仓库只提供 Termux 补丁与构建/安装脚本，不维护 oh-my-pi 本身。<br>
This repo only provides the Termux patch and build/install scripts; it does not maintain oh-my-pi itself.</p>

<p align="center">Language: <a href="#zh">中文</a> | <a href="#en">English</a></p>

<p align="center">
  <a href="https://www.npmjs.com/package/@oh-my-pi/pi-coding-agent"><img src="https://img.shields.io/npm/v/@oh-my-pi/pi-coding-agent?style=flat&colorA=222222&colorB=CB3837" alt="npm version"></a>
  <a href="https://github.com/Xieansecn/oh-my-pi-termux/actions/workflows/build-android-node.yml"><img src="https://img.shields.io/github/actions/workflow/status/Xieansecn/oh-my-pi-termux/build-android-node.yml?style=flat&colorA=222222&colorB=3FB950" alt="build status"></a>
  <a href="LICENSE"><img src="https://img.shields.io/github/license/Xieansecn/oh-my-pi-termux?style=flat&colorA=222222&colorB=58A6FF" alt="license"></a>
  <a href="https://www.typescriptlang.org"><img src="https://img.shields.io/badge/TypeScript-3178C6?style=flat&colorA=222222&logo=typescript&logoColor=white" alt="TypeScript"></a>
  <a href="https://www.gnu.org/software/bash/"><img src="https://img.shields.io/badge/Shell-4EAA25?style=flat&colorA=222222&logo=gnu-bash&logoColor=white" alt="Shell"></a>
  <a href="https://bun.sh"><img src="https://img.shields.io/badge/runtime-Bun-f472b6?style=flat&colorA=222222" alt="Bun"></a>
</p>

> [!NOTE]
> **适用范围 / Scope**
>
> 仅限原生 Termux / Android arm64 / Bionic libc；不适用于 Linux glibc、macOS、Windows、proot，也不支持跨 ABI 复用。
>
> Native Termux / Android arm64 / Bionic libc only. Not for Linux glibc, macOS, Windows, proot, or cross-ABI reuse.

**快速跳转 / Quick jump**

- 中文：[环境要求](#zh-requirements) · [产物](#zh-artifact) · [补丁版本](#zh-patches) · [安装](#zh-install) · [本地构建](#zh-build) · [GitHub Actions](#zh-actions) · [License](#zh-license)
- English: [Requirements](#en-requirements) · [Artifact](#en-artifact) · [Patch versions](#en-patches) · [Install](#en-install) · [Build](#en-build) · [GitHub Actions](#en-actions) · [License](#en-license)

<a id="zh"></a>

## 中文

<a id="zh-requirements"></a>

### 环境要求

- 原生 Termux，Android arm64。
- omp CLI、natives 包与 addon 三者版本一致。
- Bun >= 1.4.4（已在 1.4.5 验证）。
- 安装 addon 需要 `file`。

<a id="zh-artifact"></a>

### 产物

本仓库不提交二进制。请从 GitHub Actions 下载 `pi_natives.android-arm64.node`，或在本地构建。`native/` 下的 JS 适配层随仓库提供，由 `patch.sh` 安装。

<a id="zh-patches"></a>

### 补丁版本

默认使用 `patches/android-bionic-build-v19.8.14.patch`；旧版 `patches/android-bionic-build-v19.8.13.patch`、`patches/android-bionic-build-v19.8.11.patch`、`patches/android-bionic-build-v19.8.6.patch`、`patches/android-bionic-build-v19.8.2.patch`、`patches/android-bionic-build-v19.8.1.patch`、`patches/android-bionic-build-v19.6.1.patch`、`patches/android-bionic-build-v19.4.11.patch`、`patches/android-bionic-build-v19.4.8.patch`、`patches/android-bionic-build-v19.4.7.patch`、`patches/android-bionic-build-v19.4.5.patch`、`patches/android-bionic-build-v19.4.4.patch`、`patches/android-bionic-build-v19.4.0.patch`、`patches/android-bionic-build-v19.3.0.patch` 与 `patches/android-bionic-build-v19.2.1.patch` 仍保留。

<a id="zh-install"></a>

### 安装

1. 安装 bun 和 omp
```bash
pkg install bun
bun add -g @oh-my-pi/pi-coding-agent@19.8.14
```

2. 下载本仓库 Actions 构建的`pi_natives.android-arm64.node`解压到`$HOME`。

3. 克隆本仓库并 Patch
```bash
cd ~
git clone https://github.com/Xieansecn/oh-my-pi-termux.git
cd oh-my-pi-termux
./patch.sh "$HOME/pi_natives.android-arm64.node"
```

CLI、natives 包与 addon 的版本戳必须一致。`patch.sh` 是仓库根目录脚本，只安装，不构建。查看用法：`./patch.sh --help`。

<a id="zh-build"></a>

### 本地构建

本地构建需要 Rust 1.100、`@napi-rs/cli@3.7.2`，以及 `pkg install git binutils llvm file`；`napi` 不在 `PATH` 时用 `NAPI` 指定。

```bash
./build.sh
```

可用环境变量覆盖：`UPSTREAM_REPO`、`UPSTREAM_REF`、`PATCH_VERSION`、`SRC`、`NAPI`、`OUT`。`PATCH_VERSION` 默认取 `UPSTREAM_REF` 去掉前缀 `v`。例如 `UPSTREAM_REF=v19.2.1 ./build.sh` 会使用保留的旧补丁。脚本结束会打印产物的绝对路径。查看用法与环境变量默认值：`./build.sh --help`。无参数执行会先确认是否构建（默认 N）；非交互环境需加 `--yes`，例如 `./build.sh --yes`。

<a id="zh-actions"></a>

### GitHub Actions 工作流

手动触发 `workflow_dispatch`。

- `patch_version`：必选，`19.8.14`（默认）、`19.8.13`、`19.8.11`、`19.8.6`、`19.8.2`、`19.8.1`、`19.6.1`、`19.4.11`、`19.4.8`、`19.4.7`、`19.4.5`、`19.4.4`、`19.4.0`、`19.3.0` 或 `19.2.1`。
- `upstream_ref`：留空时按 `v<patch_version>` 推导；非空时必须与之一致。

| 输入 | 默认值 |
| --- | --- |
| `upstream_repo` | `can1357/oh-my-pi` |
| `src_dir` | `src` |
| `out_dir` | `src/packages/natives/native/android-build` |

工作流固定 Android NDK r30、API 24 与 16 KiB 对齐，仅上传 `pi_natives.android-arm64.node`。

<a id="zh-license"></a>

### 许可证（License）

MITNC-1.0（MIT + NO CLAUDE），见 [LICENSE](LICENSE)。

---

<a id="en"></a>

## English

<a id="en-requirements"></a>

### Requirements

- Native Termux on Android arm64.
- Matching omp CLI, natives package, and addon versions.
- Bun >= 1.4.4 (verified on 1.4.5).
- Installing the addon needs `file`.

<a id="en-artifact"></a>

### Artifact

Binaries are not committed. Download `pi_natives.android-arm64.node` from GitHub Actions, or build it locally. The `native/` JS adapter ships with the repo and is installed by `patch.sh`.

<a id="en-patches"></a>

### Patch versions

The default is `patches/android-bionic-build-v19.8.14.patch`; the older `patches/android-bionic-build-v19.8.13.patch`, `patches/android-bionic-build-v19.8.11.patch`, `patches/android-bionic-build-v19.8.6.patch`, `patches/android-bionic-build-v19.8.2.patch`, `patches/android-bionic-build-v19.8.1.patch`, `patches/android-bionic-build-v19.6.1.patch`, `patches/android-bionic-build-v19.4.11.patch`, `patches/android-bionic-build-v19.4.8.patch`, `patches/android-bionic-build-v19.4.7.patch`, `patches/android-bionic-build-v19.4.5.patch`, `patches/android-bionic-build-v19.4.4.patch`, `patches/android-bionic-build-v19.4.0.patch`, `patches/android-bionic-build-v19.3.0.patch`, and `patches/android-bionic-build-v19.2.1.patch` are retained.

<a id="en-install"></a>

### Install

1. Install bun and omp

```bash
pkg install bun
bun add -g @oh-my-pi/pi-coding-agent@19.8.14
```

2. Download `pi_natives.android-arm64.node` built by this repo's Actions and extract it to `$HOME`.

3. Clone this repo and Patch

```bash
cd ~
git clone https://github.com/Xieansecn/oh-my-pi-termux.git
cd oh-my-pi-termux
./patch.sh "$HOME/pi_natives.android-arm64.node"
```

The version stamps of the CLI, natives package, and addon must match. `patch.sh` is a repo-root script that installs only; it does not build. For usage, run `./patch.sh --help`.

<a id="en-build"></a>

### Build

Building needs Rust 1.100, `@napi-rs/cli@3.7.2`, and `pkg install git binutils llvm file`; set `NAPI` if `napi` is not on `PATH`.

```bash
./build.sh
```

Optional environment overrides: `UPSTREAM_REPO`, `UPSTREAM_REF`, `PATCH_VERSION`, `SRC`, `NAPI`, `OUT`. `PATCH_VERSION` defaults to `UPSTREAM_REF` without the leading `v`. For example, `UPSTREAM_REF=v19.2.1 ./build.sh` uses the retained old patch. The script prints the absolute artifact path when done. For usage and environment defaults, run `./build.sh --help`. Without `--yes`, it asks for confirmation before cloning or building (default No); non-interactive runs must pass `--yes`, e.g. `./build.sh --yes`.

<a id="en-actions"></a>

### GitHub Actions

Trigger manually with `workflow_dispatch`.

- `patch_version`: required, `19.8.14` (default), `19.8.13`, `19.8.11`, `19.8.6`, `19.8.2`, `19.8.1`, `19.6.1`, `19.4.11`, `19.4.8`, `19.4.7`, `19.4.5`, `19.4.4`, `19.4.0`, `19.3.0`, or `19.2.1`.
- `upstream_ref`: when empty, derived as `v<patch_version>`; when set, it must match.

| Input | Default |
| --- | --- |
| `upstream_repo` | `can1357/oh-my-pi` |
| `src_dir` | `src` |
| `out_dir` | `src/packages/natives/native/android-build` |

The workflow pins Android NDK r30, API 24, and 16 KiB alignment, and uploads only `pi_natives.android-arm64.node`.

<a id="en-license"></a>

### License

MITNC-1.0 (MIT + NO CLAUDE), see [LICENSE](LICENSE).

---

_made for Termux on Android_

- [oh-my-pi](https://github.com/can1357/oh-my-pi)
- [omp.sh](https://omp.sh)
- [npm package](https://www.npmjs.com/package/@oh-my-pi/pi-coding-agent)
- [Upstream changelog](https://github.com/can1357/oh-my-pi/blob/main/packages/coding-agent/CHANGELOG.md)
- [Termux repo](https://github.com/Xieansecn/oh-my-pi-termux)
- [Workflow](https://github.com/Xieansecn/oh-my-pi-termux/actions/workflows/build-android-node.yml)
- [MITNC-1.0 LICENSE](LICENSE)
