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
COPY --from=build /usr/local/bin/dsh /usr/local/bin/dsh

ENV PATH=/usr/local/bin:$PATH

WORKDIR /workspace

ENTRYPOINT ["dsh"]
CMD ["--help"]