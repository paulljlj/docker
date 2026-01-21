快速说明：使用 Docker 在临时 PostgreSQL 容器中导入 SQL 并生成自定义 `.backup`

文件列表：
- `make_backup.ps1` - PowerShell 一键脚本（主脚本）
- `make_backup.cmd` - Windows CMD 包装器（调用 PowerShell）
- `education_retention.backup.sql` - SQL 建库与测试数据脚本（已存在）

最简单用法（在该目录打开 PowerShell）：

PowerShell（带默认值）：
```powershell
.\make_backup.ps1
```

指定参数（例如更改密码并在完成后清理容器）：
```powershell
.\\make_backup.ps1 -pgPassword "MySecret" -containerName "pg-temp-1" -Cleanup
```

通过 CMD 调用（会转给 PowerShell）：
```cmd
make_backup.cmd
```

脚本行为说明：
- 会拉取 `postgres:15` 镜像并启动临时容器（容器名默认 `pg-temp`，端口映射 `5432`）。
- 将 `education_retention.backup.sql` 复制到容器并执行（导入数据）。
- 使用 `pg_dump -Fc` 生成自定义格式的二进制 `.backup`（默认名 `education_retention.custom.backup`），并复制回本地目录。
- 如指定 `-Cleanup` 参数，会停止并移除容器。

注意事项：
- 需要本机已安装 Docker 并有权限运行（Windows：Docker Desktop）。
- 如果本地 5432 已被占用，可用 `-port` 参数指定其他端口。
- 若无法使用 Docker，请让我为你生成一个 ZIP 包含 SQL 文件，或请有 PostgreSQL 的环境运行脚本。
