# open_terminal.ps1 - Open a bash shell inside the running BMB Lin4Neuro container.
# Called by 2_Use_Terminal.bat, in a Windows Terminal tab if Windows Terminal
# is installed, otherwise in the console window of the .bat.
#
# The shell runs in the container that 2_Start_Lin4Neuro_* started ("docker
# exec"); no container is created here, so the share folder and GPU mode are
# whatever that start chose. If nothing is running, the participant is sent
# back to 2_Start_Lin4Neuro_*: starting from here would need the share-folder
# dialog as well.
#
# The shell is a login shell as "brain" (startup.sh runs as root and only
# then switches with "su - brain", so the default user of docker exec is
# root). ~/.profile sources ~/.bashrc, which sets up FreeSurfer, FSL and HCP
# Pipelines exactly as in the desktop's terminal. DISPLAY points at the
# container's X server, so fsleyes / wb_view / freeview started here appear
# on the noVNC desktop.
#
# The shell runs in tmux (session TMUX_SESSION, /etc/tmux.conf in the image),
# whose server lives in the container: closing the window ends only the docker
# client, and running this again returns to the same screen with its jobs
# still going (-A: attach if the session exists). -D detaches any other
# client, because docker leaves the tmux client of a closed window behind.
#
# Encoding: UTF-8 WITH BOM (see the note in common.ps1).

. (Join-Path $PSScriptRoot 'common.ps1')

Write-Title 'BMB Lin4Neuro - ターミナル'

# ---------------------------------------------------------------------------
# [1] Docker engine and container
# ---------------------------------------------------------------------------
# No offer to start Docker Desktop: if it is not running, neither is the
# container, and 2_Start_Lin4Neuro_* starts both.
if (-not (Test-DockerInstalled)) {
    Exit-WithPause -Message 'Docker Desktop がインストールされていません。' -Code 1
}
if (-not (Test-DockerRunning) -or (Get-ContainerState) -ne 'running') {
    Exit-WithPause -Message 'Lin4Neuro が起動していません。先に「2_Start_Lin4Neuro_GPU」または「2_Start_Lin4Neuro_CPU」を実行してください。' -Code 1
}

# ---------------------------------------------------------------------------
# [2] Open the shell
# ---------------------------------------------------------------------------
docker exec $Script:ContainerName sh -c 'command -v tmux' 2>&1 | Out-Null
if ($LASTEXITCODE -ne 0) {
    Exit-WithPause -Message '解析環境 (イメージ) が古いため、ターミナルを開けません。「3_Stop_Lin4Neuro」で終了し、「1_Download_Image」で更新してから起動し直してください。' -Code 1
}
Write-TerminalNotes

# The shell's output is UTF-8. A Japanese Windows console is on code page 932
# by default, which turns Japanese file names and messages from the container
# into mojibake. This changes only this console window. Write-Host above is
# not affected either way (it writes UTF-16 to the console).
$utf8 = New-Object System.Text.UTF8Encoding $false
& chcp.com 65001 | Out-Null
try {
    [Console]::OutputEncoding = $utf8
    [Console]::InputEncoding  = $utf8
} catch {
    # No real console (e.g. run from an IDE): chcp above is enough, go on.
}

# No "What's next: Try Docker Debug" after the shell ends.
$env:DOCKER_CLI_HINTS = 'false'

# A native command: PowerShell hands it this console as it is, so -it gets a
# real terminal (colours, Tab completion, Ctrl+C, window resizing).
docker exec -it `
    -u $Script:TerminalUser `
    -w $Script:ContainerShare `
    -e "DISPLAY=$($Script:ContainerDisplay)" `
    $Script:ContainerName tmux -u new-session -A -D -s $Script:TmuxSession
$shellCode = $LASTEXITCODE

# The shell has ended: either "exit" or the container went away under it
# (3_Stop_Lin4Neuro). In the latter case docker exec returns 137 while the
# container is still reported as running for a fraction of a second, so after
# a signal exit (>= 128; also Ctrl+C as the last command) the state is polled
# for a few seconds. Only a stopped container or an error keeps the window
# open; a plain "exit" closes it at once, as in any terminal.
$tries = if ($shellCode -ge 128) { 10 } else { 1 }
$containerGone = $false
while ($tries -gt 0) {
    if ((Get-ContainerState) -ne 'running') { $containerGone = $true; break }
    $tries--
    if ($tries -gt 0) { Start-Sleep -Milliseconds 500 }
}
if ($containerGone) {
    Exit-WithPause -Message 'Lin4Neuro が終了したため、ターミナルも終了しました。' -Code 0
}
if ($shellCode -ne 0) {
    Exit-WithPause -Message ("ターミナルを終了しました (終了コード {0})。Lin4Neuro は起動したままです。" -f $shellCode) -Code 0
}
exit 0
