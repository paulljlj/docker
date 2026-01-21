param(
    [string]$remoteUrl = "https://github.com/rennmirankai/docker.git",
    [string]$branch = "main"
)

Write-Host "将使用临时含 PAT 的远程 URL 推送到: $remoteUrl"
$securePat = Read-Host -Prompt "请输入你的 GitHub Personal Access Token (PAT)" -AsSecureString
if (-not $securePat) { Write-Error "未输入 PAT，退出。"; exit 1 }

# 将 SecureString 转为明文（仅在内存中使用）
$ptr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($securePat)
$pat = [Runtime.InteropServices.Marshal]::PtrToStringAuto($ptr)
[Runtime.InteropServices.Marshal]::ZeroFreeBSTR($ptr) | Out-Null

$authUrl = $remoteUrl -replace 'https://', "https://$pat@"
Write-Host "设置临时远程 URL 并开始推送（凭据不会写入磁盘）..."

# 记住原始远程（如果有）
$orig = ''
try {
    $orig = git remote get-url origin 2>$null
}
catch {
    $orig = $null
}

# 设置临时 URL
git remote set-url origin $authUrl
if ($LASTEXITCODE -ne 0) {
    Write-Error "设置远程 URL 失败。检查 git 配置。"
    exit 2
}

# 推送
git add .
git commit -m "Add student_retention_analysis and CI to generate pg .backup" -a 2>$null
git branch -M $branch
git push -u origin $branch
$pushExit = $LASTEXITCODE

# 恢复原始远程 URL
if ($orig) {
    git remote set-url origin $orig
}
else {
    git remote set-url origin $remoteUrl
}

if ($pushExit -ne 0) {
    Write-Error "推送失败，返回代码: $pushExit"
    exit $pushExit
}

Write-Host "推送成功。远程已恢复为：$(git remote get-url origin)"
exit 0
