# configure_wsl.ps1 - Show the memory of the WSL 2 VM that runs Docker, and set
# or undo it from a menu.
# With the WSL 2 backend, Docker Desktop has no memory setting of its own; the
# VM is sized by %USERPROFILE%\.wslconfig (see the WSL section of common.ps1).
# This script sets memory and swap there, keeps a backup of the participant's
# own file, and restarts WSL so that the change takes effect.
#
# Encoding: UTF-8 WITH BOM (see the note in common.ps1).

. (Join-Path $PSScriptRoot 'common.ps1')

Write-Title 'BMB Lin4Neuro - WSL のメモリ設定'

# ---------------------------------------------------------------------------
# [1] Preconditions
# ---------------------------------------------------------------------------
if (-not (Get-Command wsl -ErrorAction SilentlyContinue)) {
    Exit-WithPause -Message 'WSL が見つかりません。先に Docker Desktop をインストールしてください。' -Code 1
}

$ramGB = Get-InstalledRamGB
if (-not $ramGB) {
    Exit-WithPause -Message 'このパソコンのメモリ容量を取得できませんでした。筑波大学の根本清貴先生 (kiyotaka_at_nemotos.net) にご連絡ください。' -Code 1
}

# With the Hyper-V backend .wslconfig has no effect on Docker; its memory is
# set in Docker Desktop's own Settings -> Resources instead. The backend can
# only be told while the engine runs, so an engine that is down is assumed to
# be WSL 2 (the default, and the only choice on Windows Home).
$dockerWasRunning = Test-DockerRunning
if ($dockerWasRunning -and (Test-DockerUsesWsl) -eq $false) {
    Show-Dialog -Icon 'Info' -Message @"
この Docker Desktop は WSL 2 ではなく Hyper-V で動いています。

この場合、メモリは Docker Desktop の画面で設定します:
Settings -> Resources -> Advanced -> Memory を $(Get-WslMemoryTargetGB -RamGB $ramGB) GB 以上にして、
Apply & restart を押してください。
"@ | Out-Null
    Exit-WithPause -Message '変更はしていません。' -Code 0
}

# Restarting WSL would cut off a running tutorial session.
if ($dockerWasRunning -and (Get-ContainerState) -eq 'running') {
    Show-Dialog -Icon 'Warning' -Message @"
Lin4Neuro が起動中です。

設定を反映するために WSL を再起動すると、Lin4Neuro も止まります。
先に「3_Stop_Lin4Neuro」で終了してから、もう一度実行してください。
"@ | Out-Null
    Exit-WithPause -Message '変更はしていません。' -Code 0
}

# ---------------------------------------------------------------------------
# [2] Current state
# ---------------------------------------------------------------------------
$config    = Read-WslConfig
$managed   = Test-WslConfigManaged
$targetMem = Get-WslMemoryTargetGB -RamGB $ramGB

function Format-WslValue {
    param([string]$Key, [string]$DefaultText)
    if ($config.ContainsKey($Key) -and $config[$Key]) { return $config[$Key] }
    return "未設定 (既定: $DefaultText)"
}

Write-Step '現在の設定'
Write-Info ("搭載メモリ : {0} GB" -f $ramGB)
if (Test-Path -LiteralPath $Script:WslConfigPath) {
    Write-Info ("設定ファイル: {0}" -f $Script:WslConfigPath)
} else {
    Write-Info ("設定ファイル: なし ({0})" -f $Script:WslConfigPath)
}
Write-Info ("  memory     : {0}" -f (Format-WslValue 'memory'     ("搭載メモリの半分 = 約 {0} GB" -f [math]::Floor($ramGB / 2))))
Write-Info ("  swap       : {0}" -f (Format-WslValue 'swap'       ("搭載メモリの 1/4 = 約 {0} GB" -f [math]::Floor($ramGB / 4))))
Write-Info ("  processors : {0}" -f (Format-WslValue 'processors' 'すべての CPU'))
if ($managed) { Write-Info '(このランチャーで変更した設定です)' }
Write-Host ''

# ---------------------------------------------------------------------------
# [3] What each menu item would do
# ---------------------------------------------------------------------------
# The menu always shows the same items, one of which is picked per run; an item
# that is already set says so. Undoing is an item of its own, not what a second
# run does. Same interface as 4_Configure_Docker on macOS.

# Current values: those in the file, or the WSL defaults (memory half the RAM,
# swap a quarter). An unreadable value counts as 0, so that it is offered for
# replacement rather than silently kept.
$currentBytes = if ($config['memory']) { ConvertFrom-WslSize $config['memory'] } else { $ramGB * 1GB / 2 }
$currentGB    = if ($currentBytes) { ConvertTo-RoundedGB $currentBytes } else { 0 }
$swapBytes    = if ($config['swap']) { ConvertFrom-WslSize $config['swap'] } else { $ramGB * 1GB / 4 }
$swapGB       = if ($swapBytes) { ConvertTo-RoundedGB $swapBytes } else { 0 }
$currentText  = if ($config['memory']) { "$($config['memory'])" } else { "WSL の既定 = 約 $currentGB GB" }
$swapText     = if ($config['swap'])   { "$($config['swap'])" }   else { "WSL の既定 = 約 $swapGB GB" }

# Recommended set. Neither value is ever lowered here.
$recommended = @{}
$names       = @()
if ($currentGB -lt $targetMem)        { $recommended['MemoryGB'] = $targetMem;        $names += 'メモリ' }
if ($swapGB -lt $Script:WslSwapGB)    { $recommended['SwapGB']   = $Script:WslSwapGB; $names += 'スワップ' }

$menuRecommended = if ($names.Count) {
    'おすすめの設定にする (変更: {0})' -f ($names -join '・')
} else {
    'おすすめの設定にする (設定済み)'
}
$menuMemory = "メモリの量を変える (現在: $currentText)"
$menuUndo   = if ($managed) { '元の設定に戻す' } else { '元の設定に戻す (このランチャーで変更した項目はありません)' }

# Ask for the amount of memory; returns whole GB, or $null if cancelled.
# From 16 GB of RAM, offered up to RAM - 4 GB; below that, only up to the
# recommended amount, because Windows needs the rest.
function Select-MemoryGB {
    if ($ramGB -lt 16) { $min = 4; $max = $targetMem } else { $min = 8; $max = $ramGB - 4 }
    $choices = @(4, 6, 8, 12, 16, 20, 24, 32, 48, 64, 96 | Where-Object { $_ -ge $min -and $_ -le $max })
    $choices = @($choices + $targetMem | Sort-Object -Unique)
    $labels  = @(foreach ($gb in $choices) {
        $label = "$gb GB"
        if ($gb -eq $targetMem) { $label += ' (おすすめ)' }
        if ($gb -eq $currentGB) { $label += ' (現在の設定)' }
        $label
    })
    $picked = Select-FromList -Items $labels -Default ([array]::IndexOf($choices, $targetMem)) -CancelText '戻る' -Message @"
Docker に割り当てるメモリの量を選んでください。
(搭載メモリ: $ramGB GB、現在の設定: $currentText)
"@
    if ($null -eq $picked) { return $null }
    return [int]$choices[$picked]
}

# ---------------------------------------------------------------------------
# [4] Let the participant choose
# ---------------------------------------------------------------------------
# Loops until there is something to change: an item that needs nothing, or
# "back" in the second dialog, returns to the menu.
$changes = @{}      # arguments for Set-WslConfig
$undo    = $false
$note    = ''       # extra text for the confirmation
while (-not $undo -and $changes.Count -eq 0) {
    $picked = Select-FromList -Items @($menuRecommended, $menuMemory, $menuUndo) -Message '行う操作を 1 つ選んでください。'
    if ($null -eq $picked) {
        Exit-WithPause -Message '変更はしていません。' -Code 0
    } elseif ($picked -eq 0) {
        if ($recommended.Count -eq 0) {
            Show-Dialog -Message 'すでにおすすめの設定になっています。' | Out-Null
        } else {
            $changes = $recommended
        }
    } elseif ($picked -eq 1) {
        $gb = Select-MemoryGB
        if ($null -eq $gb) {
            # back to the menu
        } elseif ($gb -eq $currentGB) {
            Show-Dialog -Message "メモリはすでに $gb GB です。" | Out-Null
        } else {
            $changes = @{ MemoryGB = $gb }
            if ($gb -gt $targetMem) {
                $note = "おすすめ ($targetMem GB) より多い量です。Windows に残るメモリが`n少なくなるため、ほかのアプリは終了して使ってください。`n`n"
            }
        }
    } else {
        if ($managed) {
            $undo = $true
        } else {
            Show-Dialog -Message 'このランチャーで変更した項目はありません。' | Out-Null
        }
    }
}

# ---------------------------------------------------------------------------
# [5] Confirm and write
# ---------------------------------------------------------------------------
if ($undo) {
    $how = if (Test-Path -LiteralPath $Script:WslConfigBackup) {
        '変更前に保存しておいたファイルに戻します。'
    } else {
        '変更前はファイルがなかったので、ファイルを削除します (WSL の既定の設定になります)。'
    }
    $answer = Show-Dialog -Buttons 'YesNo' -Icon 'Question' -Message @"
WSL の設定を、このランチャーで最初に変更する前の状態に戻します。

設定ファイル: $($Script:WslConfigPath)
$how
変更した後にこのファイルへ書き足した内容も消えます。

元に戻しますか?
"@
} else {
    $summary = @()
    if ($changes['MemoryGB']) { $summary += "  ・メモリ : $currentText → $($changes['MemoryGB']) GB" }
    if ($changes['SwapGB'])   { $summary += "  ・スワップ : $swapText → $($changes['SwapGB']) GB" }
    $answer = Show-Dialog -Buttons 'YesNo' -Icon 'Question' -Message @"
Docker (WSL) の設定を次のように変更します。

$($summary -join "`n")

$($note)設定ファイル $($Script:WslConfigPath) を書き換えます。
ほかの設定はそのままです。

変更しますか?
"@
}
if ($answer -ne 'Yes') {
    Exit-WithPause -Message 'キャンセルしました。変更はしていません。' -Code 0
}

if ($undo) {
    try {
        Restore-WslConfig
        Write-Ok '元の設定に戻しました。'
    } catch {
        Exit-WithPause -Message ("元に戻せませんでした: {0}" -f $_.Exception.Message) -Code 1
    }
} else {
    try {
        Set-WslConfig @changes
        Write-Ok '設定を書き換えました。'
        $summary | ForEach-Object { Write-Info $_ }
    } catch {
        Exit-WithPause -Message ("設定ファイルを書き換えられませんでした: {0}" -f $_.Exception.Message) -Code 1
    }
}

# ---------------------------------------------------------------------------
# [6] Restart WSL so that the change takes effect
# ---------------------------------------------------------------------------
$answer = Show-Dialog -Buttons 'YesNo' -Icon 'Warning' -Message @"
設定を反映するには WSL の再起動が必要です。

Docker Desktop と、ほかに起動している WSL (Ubuntu など) も
いったん終了します。WSL の中で作業中のものがあれば先に保存してください。

いま再起動しますか?
(「いいえ」を選んだ場合は、パソコンを再起動すると反映されます)
"@
if ($answer -ne 'Yes') {
    Exit-WithPause -Message '設定は保存しました。パソコンを再起動すると反映されます。' -Code 0
}

Write-Step 'Docker Desktop を終了しています...'
if (Stop-DockerDesktop) {
    # The fallback in Stop-DockerDesktop returns before the processes are
    # gone; give them a moment so they do not restart the VM.
    Start-Sleep -Seconds 5
}

Write-Step 'WSL を再起動しています...'
& wsl --shutdown 2>$null | Out-Null
if ($LASTEXITCODE -ne 0) {
    Exit-WithPause -Message '設定は保存しましたが、WSL を停止できませんでした。パソコンを再起動すると反映されます。' -Code 1
}
# Microsoft's guidance: wait about 8 seconds after the VM stops before
# starting it again, or the old configuration can still be in use.
Start-Sleep -Seconds 8
Write-Ok 'WSL を停止しました。'

if ($dockerWasRunning) {
    Write-Step 'Docker Desktop を起動し直しています...'
    if (-not (Confirm-DockerReady)) {
        Exit-WithPause -Message '設定は保存しました。Docker Desktop を手動で起動してください。' -Code 1
    }
    $memBytes = docker info --format '{{.MemTotal}}' 2>$null
    if ($LASTEXITCODE -eq 0 -and $memBytes) {
        Write-Ok ("Docker が使えるメモリ: {0} GB" -f (ConvertTo-GBText ([double]"$memBytes".Trim())))
        # Was the value taken? The engine reports a little less than assigned,
        # so only a difference of more than 15 % either way counts.
        if ($changes['MemoryGB']) {
            $ratio = [double]"$memBytes".Trim() / ($changes['MemoryGB'] * 1GB)
            if ($ratio -lt 0.85 -or $ratio -gt 1.15) {
                Show-Dialog -Icon 'Warning' -Message @"
設定を書き換えましたが、Docker のメモリに反映されていません。

パソコンを再起動してから「0_Check_Environment」を実行してください。
それでも変わらないときは、bmb_check_result.txt を筑波大学の根本清貴先生
(kiyotaka_at_nemotos.net) に送ってください。
"@ | Out-Null
                Exit-WithPause -Message 'メモリの設定が反映されていません。' -Code 1
            }
        }
    }
} else {
    Write-Info 'Docker Desktop を次に起動したときから新しい設定が使われます。'
}

Write-Host ''
Exit-WithPause -Message '完了しました。' -Code 0
