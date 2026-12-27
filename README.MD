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

在当前项目目录下执行：

```bash
docker run --rm -it -v "$PWD":/workspace devbox zsh
```

- `-it`：交互式终端，进入 zsh 必须带
- `--rm`：退出后自动删除容器（镜像和挂载的代码不受影响）
- `-v "$PWD":/workspace`：把当前目录挂载进容器的 `/workspace`，按需加，不加也能开 shell
- 末尾的 `zsh`：覆盖默认的 `sleep infinity`，直接进入交互式 zsh

不想挂载目录，只要一个临时环境：

```bash
docker run --rm -it devbox zsh
```

想显式指定工作目录可以加 `-w`（可选：Dockerfile 已设置 `WORKDIR /workspace`，其实可以省略）：

```bash
docker run --rm -it -v "$PWD":/workspace -w /workspace devbox zsh
```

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

## 个人开发环境常规使用流程

用 Dockerfile 做个人开发环境，通常按下面的循环来用：

1. **构建镜像**（第一次，或改过 Dockerfile 之后）
   ```bash
   docker build -t devbox .
   ```
2. **启动开发容器**
   - 日常推荐一次性交互模式：`docker run --rm -it -v "$PWD":/workspace devbox zsh`
   - 需要长期运行/多个终端：`docker run -d --name devbox -v "$PWD":/workspace devbox`，之后用 `docker exec -it devbox zsh` 进入
3. **在容器里开发**
   - 代码放在 `/workspace`（挂载自宿主机），用编辑器或命令行修改
   - 项目有 `.mise.toml` 时执行 `mise install`；需要临时装工具可以用 `apt` / `mise` / `cargo` 等
   - 装完即用，但注意：容器内新装的工具不会自动保留到下次新建的容器
4. **退出与再次进入**
   - 一次性容器：`exit` 后容器自动删除，代码仍在宿主机，下次重新 `docker run`
   - 常驻容器：`exit` 只是退出 shell，之后 `docker start devbox` + `docker exec -it devbox zsh`
5. **修改环境后更新镜像**
   - 改 Dockerfile → 重新 `docker build -t devbox .`
   - 旧容器不会自动切换新镜像，需要 `docker rm -f devbox` 后用新镜像重建
6. **清理**
   ```bash
   docker rm -f devbox      # 删除常驻容器
   docker image rm devbox   # 删除镜像
   ```

核心原则：**环境改动写进 Dockerfile（可复现），代码和数据用挂载保留在宿主机，容器本身可以随时删除重建。**

### 镜像和容器的关系：什么时候需要重建？

不用每次使用 Dockerfile 都重新创建容器，分两层看：

| 层级 | 什么时候需要重新做 |
|---|---|
| **Dockerfile → 镜像** | 只有修改了 Dockerfile 才需要重新 `docker build`；平时直接复用已有镜像 |
| **镜像 → 容器** | 只有想用新镜像或旧容器被删了才需要重新创建 |

两种用法的区别：

- **`docker run --rm -it ... devbox zsh`**：每次执行都会创建一个新容器（退出后自动删除），但**不会重新构建镜像**，直接复用 `devbox:latest`，启动很快。容器里的临时改动（如手动 `apt install` 的工具）不会保留。
- **常驻命名容器**：第一次用 `docker run -d --name devbox ...` 创建，之后一直用 `docker start devbox` / `docker exec -it devbox zsh` 进入，**不会每次新建容器**。容器里的临时改动、shell 历史和正在运行的服务在停止/重启后依然保留，直到容器被 `docker rm` 删除。

只有改了 Dockerfile 时才需要：

```bash
docker build -t devbox .
docker rm -f devbox   # 旧容器基于旧镜像，需要删掉
docker run -d --name devbox -v "$PWD":/workspace devbox
```

注意：`docker build` 更新镜像**不会自动影响已存在的容器**，所以必须重建容器才能用上新镜像。

总结：**Dockerfile 只在 build 时用一次；一次性 `run --rm` 模式每次新建容器，常驻容器可以一直复用。**

如果使用 VS Code，第 2、4 步可以用 Dev Containers 的 **Reopen in Container** 代替，详见下一节。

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
