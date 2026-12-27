# devbox 开发容器

一个个人开发环境镜像，基于 Ubuntu 24.04，使用 [mise](https://mise.jdx.dev/) 统一管理工具链版本。

## 包含内容

- Ubuntu 24.04（apt 源已替换为阿里云镜像，可按需删除该步骤）
- zsh + oh-my-zsh，自带 `zsh-syntax-highlighting`、`zsh-autosuggestions` 插件
- vim、git、curl、unzip、xz-utils、build-essential
- 构建时国内网络加速：apt 使用阿里云源，Rust 工具链和 Cargo 依赖走 rsproxy 镜像（海外环境可移除）
- mise：统一管理 Node.js、Go、Rust 的安装与版本切换
  - 全局默认版本：Node LTS、Go latest、Rust stable（可在 Dockerfile 中固定版本）

## 目录结构

```text
.
├── Dockerfile
├── .devcontainer/
│   └── devcontainer.json
└── README.MD
```

## 使用 Docker CLI

### 构建镜像

```bash
docker build -t devbox .
```

### 交互式启动（推荐）

```bash
docker run --rm -it -v "$PWD":/workspace devbox zsh
```

- `-v "$PWD":/workspace` 把当前目录挂载进容器
- 末尾的 `zsh` 覆盖默认的 `sleep infinity`，直接进入 zsh

### 后台常驻 + 进入容器

```bash
# 启动一个常驻容器
docker run -d --name devbox -v "$PWD":/workspace devbox

# 进入容器（交互式 zsh）
docker exec -it devbox zsh

# 容器停止后重新启动
docker start devbox
```

### 在容器内使用 mise

```bash
# 查看已安装的工具
mise ls

# 为当前项目固定版本（写入 .mise.toml）
mise use node@22 go@1.24 rust@1.84

# 按 .mise.toml 安装项目所需版本
mise install
```

## 使用 VS Code Dev Container

1. 安装 VS Code 扩展 **Dev Containers**
2. 用 VS Code 打开本项目（或任意需要该环境的项目，把 `.devcontainer/` 放到项目根目录）
3. 执行命令面板 **Dev Containers: Reopen in Container**
4. 等镜像构建完成后，编辑器、终端和调试环境都会运行在容器内：
   - 工作目录自动挂载到 `/workspace`
   - 终端默认使用 zsh
   - 自动安装 ESLint、Go、Rust 扩展
   - 自动映射 3000 端口

如果项目里有 `.mise.toml`，可以在 `.devcontainer/devcontainer.json` 中加上：

```json
"postCreateCommand": "mise install"
```

这样每次容器创建后会自动安装项目声明的工具版本。

### 不用编辑器时

也可以使用 Dev Container CLI：

```bash
npm install -g @devcontainers/cli
devcontainer up --workspace-folder .
devcontainer exec --workspace-folder . zsh
```

## 自定义

- **固定工具版本**：修改 Dockerfile 中的 `node@lts` / `go@latest` / `rust@stable`
- **固定 mise 版本**：修改 mise 安装命令，加上 `MISE_VERSION=v2025.x.x`
- **取消阿里云源**：删除 Dockerfile 中替换 `ubuntu.sources` 的 `RUN` 段；海外环境也可以删除 Rust 的 `RUSTUP_DIST_SERVER` / `RUSTUP_UPDATE_ROOT` 和 `/root/.cargo/config.toml` 配置
- **非 root 用户**：当前默认 root，如需普通用户可在 Dockerfile 中创建用户并调整 `ENV PATH` 与 `.zshrc` 路径
