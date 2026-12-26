#!/bin/bash
# open_terminal.sh - Open a bash shell inside the running BMB Lin4Neuro container.
# Called by 2_Use_Terminal.command, in the Terminal.app window it opened.
#
# The shell runs in the container that 2_Start_Lin4Neuro started ("docker
# exec"); no container is created here, so the share folder is whatever that
# start chose. If nothing is running, the participant is sent back to
# 2_Start_Lin4Neuro: starting from here would need the share-folder dialog as
# well.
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
# No offer to start Docker Desktop: if it is not running, neither is the
# container, and 2_Start_Lin4Neuro starts both.
if [ ! -d "/Applications/Docker.app" ] || ! test_docker_installed; then
  exit_with_pause "Docker Desktop がインストールされていません。" 1
fi
if ! test_docker_running || [ "$(get_container_state)" != "running" ]; then
  exit_with_pause "Lin4Neuro が起動していません。先に「2_Start_Lin4Neuro」を実行してください。" 1
fi

# ---------------------------------------------------------------------------
# [2] Open the shell
# ---------------------------------------------------------------------------
if ! docker exec "$CONTAINER_NAME" sh -c 'command -v tmux' >/dev/null 2>&1; then
  exit_with_pause "解析環境 (イメージ) が古いため、ターミナルを開けません。「3_Stop_Lin4Neuro」で終了し、「1_Download_Image」で更新してから起動し直してください。" 1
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
# (3_Stop_Lin4Neuro). In the latter case docker exec returns 137 while the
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

printf '\n'
if container_gone; then
  write_ok "Lin4Neuro が終了したため、ターミナルも終了しました。"
else
  write_ok "ターミナルを終了しました。Lin4Neuro は起動したままです。"
fi
write_info "このウィンドウは閉じてかまいません。"
exit 0
