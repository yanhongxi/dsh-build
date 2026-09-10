# DeepSeek Harness 自动构建镜像

参考 [smanx/docker-build](https://github.com/smanx/docker-build/pkgs/container/deepseek-harness) 的模式：
定时检查 [deepseek-ai/deepseek-harness](https://github.com/deepseek-ai/deepseek-harness/tags) 的
最新 tag，只要有新 tag（且 GHCR 上还没有对应镜像），就自动 `docker buildx` 打包并推送到
本仓库所属的 GitHub Container Registry（GHCR）。

镜像地址（公开仓库，拉取无需登录）：

```
ghcr.io/yanhongxi/deepseek-harness:latest
ghcr.io/yanhongxi/deepseek-harness:<上游tag>   # 如 dsh-v0.1.5-rc.1
```

## 拉取镜像

### 拉取最新版（推荐）

```bash
docker pull ghcr.io/yanhongxi/deepseek-harness:latest
```

### 按 tag 拉取指定版本

```bash
docker pull ghcr.io/yanhongxi/deepseek-harness:dsh-v0.1.5-rc.1
```

所有历史 tag 见本仓库右侧 **Packages** → `deepseek-harness` 页面的版本列表。

### 按 digest 锁定拉取（版本完全固定，适合部署复现）

```bash
# 多架构索引（amd64 + arm64），当前 dsh-v0.1.5-rc.1 / latest 均指向：
docker pull ghcr.io/yanhongxi/deepseek-harness:latest@sha256:486ec119b9b7df26a3330af5b033b85a99eab6708b04d78108417cd069b1aeb1
```

> digest 会随每次新版本构建变化，最新值见 Packages 页面各版本的 `sha256`。

## 运行

### 验证镜像（冒烟）

```bash
docker run --rm ghcr.io/yanhongxi/deepseek-harness:latest dsh --help
```

### 启动 Web 界面

```bash
# 先看 web profile 自己的参数（端口、鉴权等以它为准）
docker run --rm ghcr.io/yanhongxi/deepseek-harness:latest web --help

# 实际启动（注意：命令最后的 web 是启动参数，缺少它会打印帮助后退出）
docker run -d --name dsh \
  -v dsh-home:/root/.dsh \
  -p 3079:3079 \
  ghcr.io/yanhongxi/deepseek-harness:latest web
```

浏览器访问 `http://<服务器IP>:3079` 即可使用（端口以 `web --help` 输出为准）。

## 工作原理

- GitHub Actions 每 6 小时定时运行（也可在 Actions 页面手动 `Run workflow` 指定 tag 立即触发）；
- 读取上游最新 tag（如 `dsh-v0.1.5-rc.1`），只构建最新版；
- 检查 GHCR 是否已存在该 tag 的镜像（`docker manifest inspect`），存在则跳过（不会重复构建）；
- 不存在则用 `buildx` 构建 `linux/amd64` + `linux/arm64` 双架构镜像，同时打上该 tag 和 `latest` 推送；
- 推送使用 GitHub Actions 自带的 `GITHUB_TOKEN`，**不需要任何额外密钥**（无需 DockerHub 账号）。

## 镜像内容

镜像基于官方 Node 运行时安装官方 npm 发行物 `@deepseek-ai/dsh`（DeepSeek Harness 的官方 CLI 包）。
`DSH_VERSION` 构建参数取「上游 git tag 去掉 `dsh-v` 前缀」对应的 npm 版本；若该版本尚未发布到
npm，则自动回退到 npm `latest`。构建期内置 `dsh --help` 冒烟测试，bin 损坏时构建直接失败，
坏镜像不会推送。

如需修改构建细节（如内置 Python、指定 Node 大版本），直接改 `Dockerfile` 后重新运行 workflow 即可。

## 文件说明

| 文件 | 作用 |
|---|---|
| `Dockerfile` | 镜像构建定义（多阶段，npm 官方发行物）|
| `.github/workflows/build-deepseek-harness.yml` | 自动构建工作流：定时检查 tag → 有更新才构建推送 |
