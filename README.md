# DeepSeek Harness 自动构建镜像

参考 [smanx/docker-build](https://github.com/smanx/docker-build) 的模式：定时检查
[deepseek-ai/deepseek-harness](https://github.com/deepseek-ai/deepseek-harness/tags) 的
最新 tag，只要有新 tag（且 GHCR 上还没有对应镜像），就自动 `docker buildx` 打包并推送到
本仓库所属的 GitHub Container Registry（GHCR），即：

```
ghcr.io/<你的GitHub账号>/deepseek-harness:<上游tag>
ghcr.io/<你的GitHub账号>/deepseek-harness:latest
```

## 工作原理

- GitHub Actions 每 6 小时定时运行（也可在 Actions 页面手动 `Run workflow` 立即触发）；
- 读取上游最新 tag（如 `dsh-v0.1.2-alpha.1`）；
- 检查 GHCR 是否已存在该 tag 的镜像（`docker manifest inspect`），存在则跳过（不会重复构建）；
- 不存在则用 `buildx` 构建 `linux/amd64` + `linux/arm64` 双架构镜像，同时打上该 tag 和 `latest` 推送；
- 推送使用 GitHub Actions 自带的 `GITHUB_TOKEN`，**不需要任何额外密钥**（无需 DockerHub 账号）。

## 镜像内容

镜像基于官方 Node 运行时安装官方 npm 发行物 `@deepseek-ai/dsh`（DeepSeek Harness 的官方 CLI 包），
`DSH_VERSION` 构建参数默认取「上游 git tag 去掉 `dsh-v` 前缀」对应的 npm 版本；若该版本尚未发布到
npm（如 alpha 预览 tag 先于 npm 发布），则自动回退到 npm `latest`。镜像入口命令为 `dsh`，

```bash
docker run --rm ghcr.io/<你的GitHub账号>/deepseek-harness:latest dsh --help
```

如需修改构建细节（如内置 Python、指定 Node 大版本），直接改 `Dockerfile` 后重新运行 workflow 即可。

## 文件说明

| 文件 | 作用 |
|---|---|
| `Dockerfile` | 镜像构建定义（多阶段，npm 官方发行物）|
| `.github/workflows/build-deepseek-harness.yml` | 自动构建工作流：定时检查 tag → 有更新才构建推送 |