#!/bin/bash
# open_terminal.sh - Open a bash shell inside the running BMB Lin4Neuro container.
# Usage: open_terminal.sh   (called by 2_Use_Terminal.sh)
#
# The shell runs in the container that 2_Start_Lin4Neuro_* started ("docker
# exec"); no container is created here, so the share folder and GPU mode are
# whatever that start chose. If nothing is running, the participant is sent
# back to 2_Start_Lin4Neuro_*: starting from here would need the share-folder
# question as well.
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

# shellcheck source=common.sh
. "$(dirname "$0")/common.sh"

write_title "BMB Lin4Neuro - ターミナル"

# ---------------------------------------------------------------------------
# [1] Docker engine and container
# ---------------------------------------------------------------------------
if ! test_docker_installed; then
  finish "Docker がインストールされていません。" 1
fi
if ! test_docker_running; then
  if test_docker_permission_denied; then
    explain_docker_group
    finish "Docker を使う権限がありません。" 1
  fi
  finish "Docker が起動していません。先に「2_Start_Lin4Neuro_GPU.sh」または「2_Start_Lin4Neuro_CPU.sh」を実行してください。" 1
fi

if [ "$(get_container_state)" != "running" ]; then
  finish "Lin4Neuro が起動していません。先に「2_Start_Lin4Neuro_GPU.sh」または「2_Start_Lin4Neuro_CPU.sh」を実行してください。" 1
fi

if [ ! -t 0 ] || [ ! -t 1 ]; then
  finish "ターミナルから実行してください: bash 2_Use_Terminal.sh" 1
fi

# ---------------------------------------------------------------------------
# [2] Open the shell
# ---------------------------------------------------------------------------
if ! docker exec "$CONTAINER_NAME" sh -c 'command -v tmux' >/dev/null 2>&1; then
  finish "解析環境 (イメージ) が古いため、ターミナルを開けません。「3_Stop_Lin4Neuro.sh」で終了し、「1_Download_Image.sh」で更新してから起動し直してください。" 1
fi
print_terminal_notes

# DOCKER_CLI_HINTS=false: no "What's next: Try Docker Debug" after the shell ends.
DOCKER_CLI_HINTS=false docker exec -it \
  -u "$TERMINAL_USER" \
  -w "$CONTAINER_SHARE" \
  -e "DISPLAY=${CONTAINER_DISPLAY}" \
  "$CONTAINER_NAME" tmux -u new-session -A -D -s "$TMUX_SESSION"
SHELL_CODE=$?

# The shell has ended: either "exit" or the container went away under it
# (3_Stop_Lin4Neuro.sh). In the latter case docker exec returns 137 while the
# container is still reported as running for a fraction of a second, so after
# a signal exit (>= 128; also Ctrl+C as the last command) the state is polled
# for a few seconds. A plain "exit" is not delayed.
container_gone() {
  _tries=1
  [ "$SHELL_CODE" -ge 128 ] && _tries=10
  while [ "$_tries" -gt 0 ]; do
    [ "$(get_container_state)" != "running" ] && return 0
    _tries=$((_tries - 1))
    [ "$_tries" -gt 0 ] && sleep 0.5
  done
  return 1
}

if container_gone; then
  printf '\n'
  finish "Lin4Neuro が終了したため、ターミナルも終了しました。" 0
fi
finish "ターミナルを終了しました。Lin4Neuro は起動したままです。" 0
