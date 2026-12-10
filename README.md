# Docker 镜像同步到华为云 SWR

通过 GitHub Actions 将公开镜像仓库中的镜像拉取并同步到华为云容器镜像服务 SWR，供国内服务器或 CI/CD 流水线使用。镜像列表维护在 `images.txt`，同步逻辑在 `sync.sh`。

## 工作方式

```text
更新 images.txt
    ↓
GitHub Actions（提交触发，或手动运行）
    ↓
拉取源镜像 → 检查 SWR 中是否已有目标 tag → 推送新镜像
```

- 提交 `images.txt`、`sync.sh` 或工作流文件的变更会自动触发同步。
- 也可以在仓库的 **Actions** 页面，选择 **Sync Docker images to Huawei Cloud SWR**，点击 **Run workflow** 手动运行。
- SWR 中已存在同名目标镜像和 tag 时会跳过。要强制更新，先在 SWR 控制台删除对应 tag，再运行工作流。
- 当前仅支持无需登录的公开源镜像；不支持 digest 引用（`@sha256:...`）。

## 第一步：准备华为云 SWR

1. 登录华为云控制台，进入 **容器镜像服务 SWR**，切换到要使用的区域。
2. 在 SWR 中创建一个组织（organization），记下组织名称。
3. 创建专用 IAM 用户和访问密钥（AK/SK），并为该用户授予目标区域 SWR 的镜像查询和推送权限。建议按最小权限授权，不要使用不必要的管理员权限。
4. 确认该区域支持 SWR 访问。仓库地址会按 `swr.<区域>.myhuaweicloud.com` 拼接，例如 `swr.cn-north-4.myhuaweicloud.com`。

长期登录使用华为云 SWR 的 AK/SK 认证：脚本以区域和 AK 组成用户名，并以 SK 对 AK 计算 HMAC-SHA256 登录密钥。不要把 AK、SK 或生成的登录密钥写入仓库文件。

## 第二步：配置 GitHub Secrets

在 GitHub 仓库打开 **Settings → Secrets and variables → Actions → New repository secret**，添加以下 4 个 Repository secrets：

| Secret 名称 | 内容 | 示例/说明 |
| --- | --- | --- |
| `SWR_REGION` | SWR 区域标识 | `cn-north-4` |
| `SWR_AK` | IAM 访问密钥 ID | 在华为云 IAM 凭证中获取 |
| `SWR_SK` | IAM 秘密访问密钥 | 创建 AK 时获取，请妥善保管 |
| `SWR_ORGANIZATION` | 第一步创建的 SWR 组织名称 | 例如 `my-organization` |

Secret 名称必须完全一致。不要将密钥放到 GitHub Variables、`images.txt`、工作流 YAML 或提交记录中。

## 第三步：添加要同步的镜像

编辑仓库根目录的 `images.txt`，每行填写一个公开镜像引用：

```text
# Docker Hub 镜像
nginx:1.28.0
ubuntu:22.04

# 其他公开仓库镜像
ghcr.io/example/my-image:v1
```

空行和 `#` 注释会被忽略。不写 tag 时默认使用 `latest`。修改并提交清单后，GitHub Actions 会自动开始同步。

目标仓库路径为：

```text
swr.<区域>.myhuaweicloud.com/<组织>/<源镜像路径（斜杠替换为连字符）>:<tag>
```

例如，`ghcr.io/example/my-image:v1` 会同步为：

```text
swr.cn-north-4.myhuaweicloud.com/my-organization/example-my-image:v1
```

源镜像路径中的 registry 主机名会被移除，路径分隔符 `/` 会转换为 `-`，以便将不同来源的镜像放在组织下的独立仓库中。

## 第四步：运行并检查结果

1. 打开 GitHub 仓库的 **Actions** 页面。
2. 选择 **Sync Docker images to Huawei Cloud SWR**，查看运行状态和日志。
3. 在华为云 SWR 控制台选择相同区域和组织，确认目标镜像及 tag 已出现。
4. 在可访问 SWR 的机器上登录并拉取，例如：

   ```bash
   docker pull swr.cn-north-4.myhuaweicloud.com/my-organization/nginx:1.28.0
   ```

将命令中的区域、组织、镜像名和 tag 替换为自己的目标路径。

## 常见问题

- **登录失败**：核对 `SWR_REGION`、`SWR_AK`、`SWR_SK` 是否属于同一华为云账号，且 IAM 用户仍有效。
- **推送被拒绝**：确认组织存在，IAM 用户拥有目标区域 SWR 的镜像推送权限。
- **找不到目标区域仓库**：确认 `SWR_REGION` 是华为云区域标识（如 `cn-north-4`），而不是显示名称。
- **镜像已存在但没有更新**：这是默认判重行为。删除 SWR 中对应 tag 后重新运行工作流。
- **源镜像拉取失败**：检查镜像名/tag 是否正确。当前脚本不配置私有源仓库的登录凭据。
- **工作流未触发**：确认工作流已启用，且变更涉及 `images.txt`、`sync.sh` 或 `.github/workflows/sync.yml`。
