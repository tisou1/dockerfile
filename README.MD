# devbox 开发容器

一个个人开发环境镜像，基于 Ubuntu 24.04，使用 [mise](https://mise.jdx.dev/) 统一管理工具链版本。

## 包含内容

- Ubuntu 24.04（apt 源已替换为阿里云镜像，可按需删除该步骤）
- zsh + oh-my-zsh，自带 `zsh-syntax-highlighting`、`zsh-autosuggestions` 插件
- vim、git、curl、unzip、xz-utils、build-essential
- 构建时国内网络加速：apt 使用阿里云源，Rust 工具链和 Cargo 依赖走 rsproxy 镜像（海外环境可移除）
- mise：统一管理 Node.js、Go、Rust 的安装与版本切换
  - 全局默认版本：Node LTS、Go latest、Rust stable（可在 Dockerfile 中固定版本）
- pnpm：通过 [官方安装脚本](https://get.pnpm.io/install.sh) 安装，不由 mise 管理
  - 需要时可以在容器内用 `npm install -g pnpm` 或 `pnpm self-update` 更新
  - 未预装 bun，需要时可在容器内执行 `mise use -g bun@latest`（国内下载可能较慢）

## 目录结构

```text
.
├── Dockerfile
├── .devcontainer/
│   └── devcontainer.json
└── README.MD
```

## 使用 Docker CLI

> 约定：下面用 `devbox` 表示**镜像名**，用 `dev1` 表示**容器名**，方便区分。

### 构建镜像

```bash
docker build -t devbox .
```

### 参数速查

| 参数 | 含义 |
|---|---|
| `-d` | 后台运行容器（detached），不占用当前终端；通常不和 `-it` 一起用 |
| `-it` | `-i` 保持标准输入 + `-t` 分配伪终端，进入交互式 shell 必须带 |
| `--name dev1` | 给容器起名字，后续 `start` / `exec` / `stop` / `rm` 都用这个名字 |
| `--rm` | 容器退出后自动删除容器（不影响镜像和挂载的宿主机代码） |
| `-v "$PWD":/workspace` | 把宿主机当前目录挂载到容器的 `/workspace` |
| `-w /workspace` | 指定容器工作目录；可选，Dockerfile 已有 `WORKDIR /workspace` |
| 末尾的 `zsh` | 覆盖镜像默认的 `CMD ["sleep","infinity"]`，让主进程变成 zsh |
| 不写 `zsh` | 使用默认 `sleep infinity`，容器常驻运行 |

`docker start` 常用参数：

| 参数 | 含义 |
|---|---|
| `-a` / `--attach` | 附着到容器输出，能看到输出并等待进程结束 |
| `-i` / `--interactive` | 保持标准输入连接，可以输入内容 |
| `-ai` | 两个一起用：启动并进入可交互终端（主进程是 zsh 的容器必须这样启动） |

### 首次启动：加不加 `-d` 的区别

#### 方式一：启动后直接进入 zsh（不加 `-d`）

```bash
docker run -it --name dev1 -v "$PWD":/workspace devbox zsh
```

- 前台运行，启动后直接进入交互式 zsh
- 没有 `--rm`：输入 `exit` 退出 zsh 后，容器主进程结束，容器会**停止但保留**（`docker ps -a` 可见），之后还能再次启动
- 如果想退出终端但让容器继续运行：按 `Ctrl+P` 再按 `Ctrl+Q` 脱离
- 想用完即删就加上 `--rm`：

```bash
docker run --rm -it -v "$PWD":/workspace devbox zsh
```

#### 方式二：后台常驻，之后需要时再进入（加 `-d`）

```bash
docker run -d --name dev1 -v "$PWD":/workspace devbox
```

- `-d`：容器在后台运行，命令立即返回当前终端
- 末尾没有 `zsh`，容器执行默认的 `CMD ["sleep","infinity"]` 持续常驻
- 要进入容器时再执行：

```bash
docker exec -it dev1 zsh
```

- `exit` 只退出这次 `exec` 打开的 shell，容器继续在后台运行

### 再次启动与日常操作

假设容器名为 `dev1`：

```bash
docker ps                        # 查看正在运行的容器
docker ps -a                     # 查看所有容器（包括已停止的）

# 容器已停止，且是方式一创建的（主进程是 zsh）
docker start -ai dev1            # 启动并直接重新进入 zsh

# 容器已停止，且是方式二创建的（主进程是 sleep infinity）
docker start dev1                # 后台重新启动
docker exec -it dev1 zsh         # 再进入 zsh

# 容器正在运行
docker exec -it dev1 zsh         # 新开一个进入 zsh 的终端（可多开）

docker stop dev1                 # 停止容器
docker rm -f dev1                # 强制停止并删除容器
```

> 注意：对方式一（主进程是 zsh）的容器执行 `docker start dev1` 通常没用：没有终端连接，zsh 启动后会立刻退出；这种情况要用 `docker start -ai dev1`。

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
2. **启动开发容器**（按需求选一种）
   - 临时用一次、退出即删：`docker run --rm -it -v "$PWD":/workspace devbox zsh`
   - 首次启动就直接进入、退出后保留容器：`docker run -it --name dev1 -v "$PWD":/workspace devbox zsh`
   - 后台常驻：`docker run -d --name dev1 -v "$PWD":/workspace devbox`，之后用 `docker exec -it dev1 zsh` 进入
3. **在容器里开发**
   - 代码放在 `/workspace`（挂载自宿主机），用编辑器或命令行修改
   - 项目有 `.mise.toml` 时执行 `mise install`；需要临时装工具可以用 `apt` / `mise` / `cargo` 等
   - 装完即用，但注意：容器内新装的工具不会自动保留到下次新建的容器
4. **退出与再次进入**
   - 一次性容器（`--rm`）：`exit` 后自动删除，代码仍在宿主机，下次重新 `docker run`
   - 直接进入的容器（主进程是 zsh）：`exit` 后容器停止但保留，用 `docker start -ai dev1` 重新进入
   - `-d` 常驻容器（主进程是 sleep infinity）：`exit` 只退出 shell，容器继续运行；用 `docker exec -it dev1 zsh` 重新进入，若已停止先 `docker start dev1`
5. **修改环境后更新镜像**
   - 改 Dockerfile → 重新 `docker build -t devbox .`
   - 旧容器不会自动切换新镜像，需要 `docker rm -f dev1` 后用新镜像重建
6. **清理**
   ```bash
   docker rm -f dev1        # 删除容器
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
- **常驻命名容器**：第一次用 `docker run -d --name dev1 ...`（或 `docker run -it --name dev1 ... zsh`）创建，之后反复 `docker start` / `docker exec` 进入，**不会每次新建容器**。容器里的临时改动、shell 历史和正在运行的服务在停止/重启后依然保留，直到容器被 `docker rm` 删除。

只有改了 Dockerfile 时才需要：

```bash
docker build -t devbox .
docker rm -f dev1   # 旧容器基于旧镜像，需要删掉
docker run -d --name dev1 -v "$PWD":/workspace devbox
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
