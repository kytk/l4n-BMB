# start_lin4neuro.ps1 - Start the BMB Lin4Neuro container and open it in a browser.
# A fresh container is created each time (--rm); all work must be saved in the
# share folder, which is chosen again on every start.
#
# -Gpu: the GPU version (2_Start_Lin4Neuro_GPU.bat); without it, the CPU
# version (2_Start_Lin4Neuro_CPU.bat). Same image, GpuDockerArgs added.
#
# Encoding: UTF-8 WITH BOM (see the note in common.ps1).

param([switch]$Gpu)

. (Join-Path $PSScriptRoot 'common.ps1')

$mode        = if ($Gpu) { 'gpu' } else { 'cpu' }
$modeText    = if ($Gpu) { 'GPU 版' } else { 'CPU 版' }
$startScript = if ($Gpu) { '2_Start_Lin4Neuro_GPU' } else { '2_Start_Lin4Neuro_CPU' }

Write-Title "BMB Lin4Neuro - 起動 ($modeText)"

# ---------------------------------------------------------------------------
# [1] Docker engine
# ---------------------------------------------------------------------------
Write-Step 'Docker を確認しています...'
if (-not (Confirm-DockerReady)) {
    Exit-WithPause -Message 'Docker の準備ができていません。上のメッセージをご確認ください。' -Code 1
}

# ---------------------------------------------------------------------------
# [2] Container image
# ---------------------------------------------------------------------------
# Deliberately no pull here: a silent 20 GB download would leave the
# participant staring at a frozen window. Downloading is a separate, explicit
# step (1_Download_Image).
Write-Step "イメージ $($Script:ImageName) を確認しています..."
if (-not (Test-ImageExists)) {
    Show-Dialog -Icon 'Warning' -Message @"
チュートリアル用のイメージがまだこのパソコンにありません:

  $($Script:ImageName)

先に「1_Download_Image」を実行してください。
ダウンロード量は $($Script:ImageSizeText)、所要時間は $($Script:ImageTimeText) です。
"@ | Out-Null
    Exit-WithPause -Message 'イメージが見つかりません。' -Code 1
}
Write-Ok 'イメージを確認しました。'

# ---------------------------------------------------------------------------
# [3] Existing container
# ---------------------------------------------------------------------------
$state = Get-ContainerState

if ($state -eq 'running') {
    # Already up - most likely the participant double-clicked twice because
    # startup felt slow. Do not create anything, just reconnect.
    $runningMode = Get-ContainerMode
    Write-Ok 'Lin4Neuro はすでに起動しています。接続し直します。'
    if ($runningMode -and $runningMode -ne $mode) {
        if ($runningMode -eq 'gpu') {
            Write-Warn '起動しているのは GPU 版です (GPU を使えます)。'
        } else {
            Write-Warn '起動しているのは CPU 版です (GPU は使えません)。'
        }
        Write-Info ("{0}に切り替えるには、「3_Stop_Lin4Neuro」を実行してから「{1}」を実行し直してください。" -f $modeText, $startScript)
    }
    Write-Info '別の共有フォルダを使いたい場合は、先に「3_Stop_Lin4Neuro」を実行してください。'
    if (-not (Wait-ForHealthy)) {
        Show-ContainerLog
        Exit-WithPause -Message 'デスクトップが応答しません。「3_Stop_Lin4Neuro」を実行してから起動し直してください。' -Code 1
    }
    Open-Lin4Neuro
    Exit-WithPause -Code 0
}

if ($state) {
    # A stopped container with our name exists. With --rm this should not
    # happen, but an abnormal exit can leave one behind - and it would block
    # "docker run --name bmb" with a name conflict.
    Remove-LeftoverContainer
}

# ---------------------------------------------------------------------------
# [3b] GPU version: can a container use the GPU?
# ---------------------------------------------------------------------------
# Tested before the share folder is chosen, so that a machine without a
# working GPU setup finds out at once - and can still start the CPU version.
if ($mode -eq 'gpu') {
    Write-Step 'コンテナから GPU を使えるか確認しています...'
    $gpus = Test-DockerGpu
    if ($gpus.Count -gt 0) {
        foreach ($g in $gpus) { Write-Ok $g }
    } else {
        Write-Fail 'コンテナから GPU を使えません。'
        $answer = Show-Dialog -Buttons 'YesNo' -Icon 'Warning' -Message ((Get-GpuUnavailableText) + @"


GPU を使わずに (CPU 版として) 起動しますか?
"@)
        if ($answer -eq 'Yes') {
            $mode     = 'cpu'
            $modeText = 'CPU 版'
        } else {
            Exit-WithPause -Message 'Lin4Neuro は起動していません。' -Code 1
        }
    }
}

# ---------------------------------------------------------------------------
# [4] Choose the share folder
# ---------------------------------------------------------------------------
# Asked every time: the container is disposable, so the mount is decided fresh
# on each run. This also catches a disconnected external drive here, rather
# than producing a container with an empty share folder.
Write-Step '共有フォルダを選んでください...'
Write-Info '残しておきたいものは、すべてこのフォルダの中に保存してください。'

$sharePath = $null
while (-not $sharePath) {
    $selected = Select-ShareFolder
    if (-not $selected) {
        Exit-WithPause -Message 'キャンセルしました。Lin4Neuro は起動していません。' -Code 0
    }
    if (Test-ShareFolder -Path $selected) {
        $sharePath = $selected
    }
    # Otherwise loop and let them choose again.
}

$dockerSharePath = ConvertTo-DockerPath -Path $sharePath

# ---------------------------------------------------------------------------
# [5] Start the container
# ---------------------------------------------------------------------------
Write-Step 'Lin4Neuro を起動しています...'

$gpuArgs = if ($mode -eq 'gpu') { $Script:GpuDockerArgs } else { @() }
$dockerArgs = @(
    'run', '-d', '--rm',
    '--name', $Script:ContainerName,
    '--platform', 'linux/amd64',
    '--shm-size', $Script:ShmSize
) + $gpuArgs + @(
    '-v', "$($dockerSharePath):$($Script:ContainerShare)",
    '-p', "127.0.0.1:$($Script:HostPort):$($Script:ContainerPort)",
    $Script:ImageName
)

# Show the command so participants can see exactly what is being run, and
# reproduce it by hand later if they want to.
Write-Host ''
$shownArgs = $dockerArgs | ForEach-Object { if ($_ -match '\s') { '"{0}"' -f $_ } else { $_ } }
Write-Host "    docker $($shownArgs -join ' ')" -ForegroundColor DarkGray
Write-Host ''

& docker @dockerArgs | Out-Null

if ($LASTEXITCODE -ne 0) {
    Show-Dialog -Icon 'Error' -Message @"
Lin4Neuro を起動できませんでした。

よくある原因:
  - ポート $($Script:HostPort) を別のプログラムが使っている
  - ディスクの空き容量が足りない
  - 外付けドライブが取り外されている

詳しい内容は、このダイアログの後ろのコンソールウィンドウに表示されています。
"@ | Out-Null
    Exit-WithPause -Message 'docker run に失敗しました。' -Code 1
}
Write-Ok 'コンテナを起動しました。'

# ---------------------------------------------------------------------------
# [6] Wait until the desktop is ready
# ---------------------------------------------------------------------------
if (-not (Wait-ForHealthy)) {
    Show-ContainerLog
    Show-Dialog -Icon 'Error' -Message @"
Lin4Neuro のデスクトップが $($Script:ContainerReadyTimeout) 秒以内に起動しませんでした。

コンソールウィンドウにコンテナのログ (最後の 50 行) を表示しています。
その内容を筑波大学の根本清貴先生 (kiyotaka_at_nemotos.net) に送ってください。
"@ | Out-Null
    Exit-WithPause -Message '起動がタイムアウトしました。' -Code 1
}

# ---------------------------------------------------------------------------
# [7] Open the browser
# ---------------------------------------------------------------------------
Open-Lin4Neuro

Write-Host ''
Write-Ok "Lin4Neuro ($modeText) の準備ができました。"
Write-Info ("共有フォルダは Lin4Neuro の中では {0} です。" -f $Script:ContainerShare)
Write-Warn '作業したファイルは必ず共有フォルダの中に保存してください。'
Write-Warn 'ブラウザを閉じても Lin4Neuro は止まりません。終了するときは「3_Stop_Lin4Neuro」を実行してください。'
Write-Info 'コマンドで作業するときは「2_Use_Terminal」でターミナルを開けます。'
Exit-WithPause -Code 0
