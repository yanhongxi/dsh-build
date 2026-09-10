# DeepSeek Harness 镜像（自动构建版）
#
# 构建上下文：上游 git tag（如 dsh-v0.1.2-alpha.1）→ 自动打包 Docker 镜像。
# 本 Dockerfile 采用「官方 npm 发行物」方式：直接安装官方包 @deepseek-ai/dsh
# （DeepSeek Harness 的官方 CLI 发行物，和官方 release-publish 发布的是同一产物），
# 简单、跨架构、与上游 tags 一一对应；若某 tag 对应的 npm 版本尚未发布，
# 则自动回退到 npm latest（见 workflow 中的版本解析逻辑）。
#
# 用法：
#   docker build --build-arg DSH_VERSION=0.1.1-rc.2 -t deepseek-harness .
#   docker run --rm deepseek-harness dsh --help

# 多阶段：构建阶段（安装 npm 包）
FROM node:22-slim AS build

ARG DSH_VERSION=latest
ENV DSH_VERSION=${DSH_VERSION}

# 安装官方发行物；失败（版本不存在）时回退 latest
RUN if [ "$DSH_VERSION" != "latest" ]; then \
      npm install -g @deepseek-ai/dsh@${DSH_VERSION} 2>/dev/null || \
      (echo ">>> npm 暂无版本 ${DSH_VERSION}，回退 latest" && npm install -g @deepseek-ai/dsh@latest); \
    else \
      npm install -g @deepseek-ai/dsh@latest; \
    fi

# 运行时阶段
FROM node:22-slim AS runtime

# 基础工具（用户可能挂载脚本/数据），保持精简
RUN apt-get update \
    && apt-get install -y --no-install-recommends ca-certificates git curl \
    && rm -rf /var/lib/apt/lists/*

COPY --from=build /usr/local/lib/node_modules /usr/local/lib/node_modules

# 关键修复：构建阶段里 /usr/local/bin/dsh 是 npm -g 创建的「符号链接」
# （指向 ../lib/node_modules/@deepseek-ai/dsh/lib/bin.js）。
# Docker 的 COPY 会跟随符号链接、把内容复制成普通文件，导致 Node 解析
# import 时以 /usr/local/bin/ 为基准，找不到 @deepseek-ai/dsh-app-boot
# （报 ERR_MODULE_NOT_FOUND: Cannot find package '@deepseek-ai/dsh-app-boot'
#   imported from /usr/local/bin/dsh）。
# 因此这里不 COPY 该文件，而是按 npm 全局安装的布局重建符号链接。
RUN ln -s ../lib/node_modules/@deepseek-ai/dsh/lib/bin.js /usr/local/bin/dsh

ENV PATH=/usr/local/bin:$PATH

# 构建期冒烟测试：bin 链接/依赖解析一旦损坏，镜像构建直接失败，
# 坏镜像不会被推送到 GHCR（替代此前“构建成功但运行报错”的情况）。
RUN dsh --help >/dev/null && echo ">>> dsh smoke test OK"

WORKDIR /workspace

ENTRYPOINT ["dsh"]
CMD ["--help"]