# update_launcher.ps1 - Replace this launcher folder with the published version.
#
# Downloads the zip the INSTALL_windows.md one-liner uses, compares its
# VERSION.txt with the one here, asks, and copies the new files over. curl.exe
# writes no Mark of the Web, so SmartScreen stays quiet.
#
# This script may replace itself: PowerShell reads a .ps1 completely before
# running it. cmd.exe does not do that with a .bat - see 9_Update_launcher.bat.
#
# Encoding: UTF-8 WITH BOM (see the note in common.ps1).

. (Join-Path $PSScriptRoot 'common.ps1')

$dir  = Split-Path -Parent $PSScriptRoot
$work = Join-Path ([System.IO.Path]::GetTempPath()) ('bmb-launcher-update-' + [guid]::NewGuid().ToString('N'))
$new  = Join-Path $work 'new'

# The value of a "name: value" line of a VERSION.txt, or ''.
function Get-VersionField {
    param([string]$Path, [string]$Name)
    $m = Select-String -LiteralPath $Path -Pattern "^${Name}:\s*(.*\S)" -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($m) { return $m.Matches[0].Groups[1].Value }
    return ''
}

# Leave the script; the download is removed first.
function Exit-Update {
    param([string]$Message, [int]$Code = 0)
    Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue
    Exit-WithPause -Message $Message -Code $Code
}

# Files below a folder, relative to it. Built from the names, not by cutting
# FullName: the temporary folder may be given in its short form (KIYOTA~1).
function Get-RelativeFiles {
    param([string]$Path, [string]$Prefix = '')
    foreach ($item in Get-ChildItem -LiteralPath $Path -Force -ErrorAction Stop) {
        $rel = if ($Prefix) { Join-Path $Prefix $item.Name } else { $item.Name }
        if ($item.PSIsContainer) { Get-RelativeFiles (Join-Path $Path $item.Name) $rel } else { $rel }
    }
}

# Copy one file from $new to $dir. Files that did not change are left alone,
# so that a .bat still open in another window is rewritten only if it has to be.
function Install-LauncherFile {
    param([string]$RelPath)
    $src = Join-Path $new $RelPath
    $dst = Join-Path $dir $RelPath
    if ((Test-Path -LiteralPath $dst) -and
        (Get-FileHash -LiteralPath $src -ErrorAction Stop).Hash -eq (Get-FileHash -LiteralPath $dst -ErrorAction Stop).Hash) { return }
    New-Item -ItemType Directory -Force -Path (Split-Path -Parent $dst) -ErrorAction Stop | Out-Null
    Copy-Item -LiteralPath $src -Destination $dst -Force -ErrorAction Stop
}

Write-Title 'BMB Lin4Neuro - ランチャーの更新'

# Without VERSION.txt this is the development folder, not an installed copy;
# updating would overwrite the sources.
if ($Script:LauncherVersion -eq 'dev') {
    Exit-WithPause -Message 'VERSION.txt がないため、更新できません (開発用のフォルダ、またはファイルの不足)。' -Code 1
}

# ---------------------------------------------------------------------------
# [1] Download and check
# ---------------------------------------------------------------------------
Write-Step '公開されている最新の版を確認しています...'
try {
    New-Item -ItemType Directory -Path $work -ErrorAction Stop | Out-Null
} catch {
    Exit-Update -Message '一時フォルダを作成できませんでした。' -Code 1
}

# By full path: Git for Windows and others put their own curl on PATH.
# The output name is relative, so that a Japanese user name in the path of the
# temporary folder never reaches curl's command line.
$curl = Join-Path $env:SystemRoot 'System32\curl.exe'
if (-not (Test-Path -LiteralPath $curl)) {
    Exit-Update -Message 'curl.exe が見つかりません。Windows 10 (1803) 以降が必要です。' -Code 1
}
Push-Location -LiteralPath $work
& $curl -fsSL --connect-timeout 20 --max-time 300 -o launcher.zip $Script:UpdateUrl
$curlExit = $LASTEXITCODE
Pop-Location
if ($curlExit -ne 0) {
    Exit-Update -Message 'ダウンロードできませんでした。インターネット接続を確認して、もう一度実行してください (ランチャーは変更していません)。' -Code 1
}

$newVersion = ''
try {
    $ProgressPreference = 'SilentlyContinue'
    Expand-Archive -LiteralPath (Join-Path $work 'launcher.zip') -DestinationPath $new -ErrorAction Stop
    if (Test-Path -LiteralPath (Join-Path $new 'lib\common.ps1')) {
        $newVersion = Get-VersionField (Join-Path $new 'VERSION.txt') 'version'
    }
} catch { }
if ($newVersion -notmatch '^\d{4}\.\d{2}\.\d{2}(\.\d+)?$') {
    Exit-Update -Message 'ダウンロードしたファイルが正しくありません。時間をおいて、もう一度実行してください (ランチャーは変更していません)。' -Code 1
}

Write-Info "いまの版  : $($Script:LauncherVersion)"
Write-Info "公開中の版: $newVersion"
# [version] compares part by part: .10 is newer than .9, no suffix is oldest.
if ([version]$newVersion -le [version]$Script:LauncherVersion) {
    Exit-Update -Message 'ランチャーは最新です。更新の必要はありません。'
}

# ---------------------------------------------------------------------------
# [2] Confirm
# ---------------------------------------------------------------------------
$answer = Show-Dialog -Buttons 'YesNo' -Icon 'Question' -Message @"
ランチャーの新しい版があります。

  いまの版: $($Script:LauncherVersion)
  新しい版: $newVersion

更新しますか?
(共有フォルダと解析環境は変更しません)
"@
if ($answer -ne 'Yes') {
    Exit-Update -Message '更新しませんでした。'
}

# ---------------------------------------------------------------------------
# [3] Replace the files
# ---------------------------------------------------------------------------
Write-Step 'ランチャーを更新しています...'
$oldImage = Get-VersionField (Join-Path $dir 'VERSION.txt') 'image'
try {
    $files = @(Get-RelativeFiles $new)
    foreach ($f in $files) {
        if ($f -ne 'VERSION.txt') { Install-LauncherFile $f }
    }

    # Scripts that the new version no longer has (renamed or dropped). Only the
    # launcher's own names: anything else in the folder is the participant's.
    $own = @(Get-ChildItem -LiteralPath $dir -File | Where-Object { $_.Name -match '^\d_.*\.bat$' } | ForEach-Object { $_.Name })
    $own += @(Get-ChildItem -LiteralPath (Join-Path $dir 'lib') -File | ForEach-Object { Join-Path 'lib' $_.Name })
    foreach ($f in $own) {
        if ($files -notcontains $f) { Remove-Item -LiteralPath (Join-Path $dir $f) -Force -ErrorAction Stop }
    }

    # VERSION.txt goes last: if anything fails before it, the old version
    # number is still there and running the update again repairs the folder.
    Install-LauncherFile 'VERSION.txt'
} catch {
    Write-Warn "$_"
    Exit-Update -Message 'ファイルを更新できませんでした。フォルダに書き込めるか、ディスクに空きがあるかを確認して、もう一度実行してください。' -Code 1
}

$newImage = Get-VersionField (Join-Path $dir 'VERSION.txt') 'image'
if ($newImage -ne $oldImage) {
    Write-Warn "解析環境も新しくなりました ($newImage)。"
    Write-Warn '続けて 1_Download_Image.bat を実行してください。'
}
Exit-Update -Message "ランチャーを $newVersion に更新しました。"
