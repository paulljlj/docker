param(
    [string]$sqlPath = "education_retention.backup.sql",
    [string]$containerName = "pg-temp",
    [string]$pgPassword = "pass",
    [string]$dumpName = "education_retention.custom.backup",
    [int]$port = 5432,
    [switch]$Cleanup
)

$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$hostSql = Join-Path $scriptDir $sqlPath
$hostDump = Join-Path $scriptDir $dumpName

if (-not (Get-Command docker -ErrorAction SilentlyContinue)) {
    Write-Error "Docker 未安装或不可用。请先安装 Docker 或选择其他方案。"
    exit 2
}

if (-not (Test-Path $hostSql)) {
    Write-Error "找不到 SQL 文件: $hostSql"
    exit 3
}

Write-Host "使用 SQL: $hostSql"
Write-Host "启动容器: $containerName (image: postgres:15)"

# 启动容器
docker run --name $containerName -e POSTGRES_PASSWORD=$pgPassword -d -p $port:5432 postgres:15 | Out-Null
if ($LASTEXITCODE -ne 0) {
    Write-Error "启动容器失败，检查 Docker 日志。"
    if ($Cleanup) { docker rm -f $containerName | Out-Null }
    exit 4
}

# 等待 PostgreSQL 可用
Write-Host "等待 PostgreSQL 就绪..."
$maxAttempts = 30
for ($i = 0; $i -lt $maxAttempts; $i++) {
    Start-Sleep -Seconds 2
    $res = docker exec $containerName pg_isready -U postgres 2>&1
    if ($LASTEXITCODE -eq 0) {
        break
    }
}
if ($LASTEXITCODE -ne 0) {
    Write-Error "Postgres 容器未在预期时间内就绪。"
    if ($Cleanup) {
        docker stop $containerName | Out-Null
        docker rm $containerName | Out-Null
    }
    exit 5
}

# 复制 SQL 到容器并执行
Write-Host "复制 SQL 到容器并执行导入..."
docker cp "$hostSql" "${containerName}:/education_retention.sql"
if ($LASTEXITCODE -ne 0) {
    Write-Error "docker cp 失败"
    if ($Cleanup) {
        docker stop $containerName | Out-Null
        docker rm $containerName | Out-Null
    }
    exit 6
}

docker exec -u postgres $containerName psql -d postgres -f /education_retention.sql
if ($LASTEXITCODE -ne 0) {
    Write-Error "psql 执行失败"
    if ($Cleanup) {
        docker stop $containerName | Out-Null
        docker rm $containerName | Out-Null
    }
    exit 7
}

# 生成自定义格式备份
Write-Host "使用 pg_dump 生成自定义格式 .backup..."
docker exec -u postgres $containerName pg_dump -U postgres -d postgres -Fc -f "/$dumpName"
if ($LASTEXITCODE -ne 0) {
    Write-Error "pg_dump 失败"
    if ($Cleanup) {
        docker stop $containerName | Out-Null
        docker rm $containerName | Out-Null
    }
    exit 8
}

# 复制备份到主机
Write-Host "复制生成的备份文件到： $hostDump"
docker cp "${containerName}:/$dumpName" "$hostDump"
if ($LASTEXITCODE -ne 0) {
    Write-Error "复制备份文件失败"
    if ($Cleanup) {
        docker stop $containerName | Out-Null
        docker rm $containerName | Out-Null
    }
    exit 9
}

Write-Host "备份已生成： $hostDump"

if ($Cleanup) {
    Write-Host "清理容器..."
    docker stop $containerName | Out-Null
    docker rm $containerName | Out-Null
}

Write-Host "完成。"
exit 0
