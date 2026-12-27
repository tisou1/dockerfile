# 个人开发环境镜像：Ubuntu 24.04 + zsh/oh-my-zsh + mise（管理 Node/Go/Rust）+ pnpm 官方脚本
#
# 构建：
#   docker build -t devbox .
# 交互使用：
#   docker run --rm -it devbox zsh
# 后台常驻后进入：
#   docker run -d --name devbox devbox
#   docker exec -it devbox zsh

FROM ubuntu:24.04

# 非交互模式：apt-get 安装过程中不弹出确认提示
ARG DEBIAN_FRONTEND=noninteractive

# 让 RUN 中的管道错误也能中断构建（例如 curl 失败时不会静默继续）
SHELL ["/bin/bash", "-o", "pipefail", "-c"]

ENV LANG=C.UTF-8

# （可选）换阿里云镜像源。
# 注意：Ubuntu 24.04 起 apt 源改为 deb822 格式，配置在
# /etc/apt/sources.list.d/ubuntu.sources，而不是 /etc/apt/sources.list。
# 如果构建环境在海外，直接删掉这一段即可。
# 用 http 而不是 https：基础镜像里还没有 ca-certificates，https 会校验失败
RUN sed -i \
      -e 's#http://archive.ubuntu.com/ubuntu/#http://mirrors.aliyun.com/ubuntu/#g' \
      -e 's#http://security.ubuntu.com/ubuntu/#http://mirrors.aliyun.com/ubuntu/#g' \
      /etc/apt/sources.list.d/ubuntu.sources

# 1) 系统基础依赖
#    ca-certificates/curl：下载安装脚本和工具
#    git/unzip/xz-utils：拉取仓库、解压 Node 等工具链压缩包
#    zsh/vim：默认 shell 和编辑器
#    build-essential：编译 Rust、原生 Node 模块等
RUN apt-get update \
 && apt-get install -y --no-install-recommends \
      ca-certificates \
      curl \
      git \
      zsh \
      vim \
      unzip \
      xz-utils \
      build-essential \
 && rm -rf /var/lib/apt/lists/*

# 2) 安装 mise，用它统一管理 Node / Go / Rust 版本
#    如需固定 mise 版本保证构建可复现，可改为：
#    curl -fsSL https://mise.run | MISE_VERSION=v2025.x.x sh
RUN curl -fsSL https://mise.run | sh

# mise 本体和 shims 加入 PATH：
# - ~/.local/bin 是 mise 本体
# - ~/.local/share/mise/shims 让非交互命令（如 docker exec devbox node -v）也能找到工具
ENV PATH="/root/.local/bin:/root/.local/share/mise/shims:${PATH}"

# 3) 安装 oh-my-zsh 和常用插件
#    直接 git clone 代替官方 curl | sh 安装脚本，避免非交互环境下 chsh 报错
RUN git clone --depth 1 https://github.com/ohmyzsh/ohmyzsh.git /root/.oh-my-zsh \
 && cp /root/.oh-my-zsh/templates/zshrc.zsh-template /root/.zshrc \
 && git clone --depth 1 https://github.com/zsh-users/zsh-syntax-highlighting.git \
      /root/.oh-my-zsh/custom/plugins/zsh-syntax-highlighting \
 && git clone --depth 1 https://github.com/zsh-users/zsh-autosuggestions.git \
      /root/.oh-my-zsh/custom/plugins/zsh-autosuggestions \
 && sed -i 's/^plugins=(git)/plugins=(git zsh-syntax-highlighting zsh-autosuggestions)/' /root/.zshrc

# 4) 用 mise 安装全局工具链
#    想固定版本时把 lts/latest/stable 换成具体版本号，例如：
#    node@22  go@1.24  rust@1.84
#
#    Rust 工具链改走 rsproxy 国内镜像：static.rust-lang.org 直连极慢/超时。
#    海外环境可通过 --build-arg 覆盖，或删除下面 ARG/ENV 并使用官方源。
ARG RUSTUP_DIST_SERVER=https://rsproxy.cn
ARG RUSTUP_UPDATE_ROOT=https://rsproxy.cn/rustup
ENV RUSTUP_DIST_SERVER=${RUSTUP_DIST_SERVER} \
    RUSTUP_UPDATE_ROOT=${RUSTUP_UPDATE_ROOT}
RUN mise use --global node@lts \
 && mise use --global go@latest \
 && mise use --global rust@stable

# 5) 用 pnpm 官方安装脚本安装 pnpm（不由 mise 管理）
#    脚本会把 pnpm 装到 /root/.local/share/pnpm/bin
RUN curl -fsSL https://get.pnpm.io/install.sh | sh -
ENV PNPM_HOME="/root/.local/share/pnpm"
ENV PATH="/root/.local/share/pnpm/bin:${PATH}"

# 6) Cargo 依赖也走 rsproxy 稀疏索引（海外环境可删除 /root/.cargo/config.toml）
RUN mkdir -p /root/.cargo \
 && printf '[source.crates-io]\nreplace-with = "rsproxy-sparse"\n\n[source.rsproxy-sparse]\nregistry = "https://rsproxy.cn/index/"\n\n[net]\ngit-fetch-with-cli = true\n' > /root/.cargo/config.toml

# 7) 让交互式 zsh 启用 mise（进入项目时自动识别 .mise.toml 并切换版本）
RUN printf '\n# mise\neval "$(mise activate zsh)"\n' >> /root/.zshrc

WORKDIR /workspace

# 容器默认保持运行，方便 docker start / docker exec；
# 需要交互 shell 时用 docker run --rm -it devbox zsh 覆盖此命令
CMD ["sleep", "infinity"]
