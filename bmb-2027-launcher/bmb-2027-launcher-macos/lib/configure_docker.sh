#!/bin/bash
# configure_docker.sh - Show Docker Desktop's VM settings on macOS and change
# them from a menu. Counterpart of 4_Configure_WSL on Windows.
# Docker Desktop for Mac has sliders for all of this, but a script saves
# walking participants through the settings screens. It manages only:
#   MemoryMiB                          recommended: half of RAM under 16 GB, else RAM - 8 GB,
#                                      at most 32 GB (as on Windows); or chosen from a list
#   SwapMiB                            raised to DOCKER_SWAP_MIB if smaller
#   UseVirtualizationFrameworkRosetta  true on Apple Silicon (much faster amd64)
#   FileSharingTypeMac                 virtiofs or grpcfuse, as chosen. On macOS
#                                      26.6 and later, VirtioFS cannot open an
#                                      existing file on exFAT for writing
#                                      (ENOENT); gRPC FUSE can. See
#                                      docker-abis-2027/LOG.md section 20.
# The virtual disk size is only reported: shrinking it deletes every image,
# and whether an edited DiskSizeMiB is grown in place has not been tested.
#
# The menu always shows the same items, one of which is picked per run; an
# item that is already set says so instead of disappearing or turning into an
# undo (feedback on the ABiS launcher, 2026-12-27). Undoing is an item of its own.
#
# The value a key had before its first change is kept as a "Key=value" line in
# DOCKER_SETTINGS_ORIGINAL ("Key=" if it was absent). Later changes of the same
# key leave that line alone. "Undo" restores all of them and removes the file.

# shellcheck source=common.sh
. "$(dirname "$0")/common.sh"

# 4 GB: assumed to be the top of the swap slider in Settings -> Resources
# (to be confirmed on a real Mac, see TESTING.md).
DOCKER_SWAP_MIB=4096
DOCKER_DISK_ADVICE_GB=100  # below this, advise raising the limit in the GUI

write_title "BMB Lin4Neuro - Docker の設定"

# ---------------------------------------------------------------------------
# [1] Preconditions
# ---------------------------------------------------------------------------
if [ ! -d "/Applications/Docker.app" ]; then
  exit_with_pause "Docker Desktop がインストールされていません。" 1
fi
if [ ! -f "$DOCKER_SETTINGS" ]; then
  show_dialog "Docker Desktop の設定ファイルが見つかりません:

$DOCKER_SETTINGS

Docker Desktop を一度起動してから、もう一度実行してください。
それでも見つからない場合は、Docker Desktop が古い可能性があります。
その場合は Docker Desktop の Settings -> Resources で設定してください。" ok caution >/dev/null
  exit_with_pause "変更はしていません。" 1
fi

CURRENT="$(docker_settings_get)"
if [ -z "$CURRENT" ]; then
  exit_with_pause "設定ファイルを読み取れませんでした。筑波大学の根本清貴先生 (kiyotaka_at_nemotos.net) にご連絡ください。" 1
fi

# Restarting Docker Desktop would cut off a running tutorial session.
DOCKER_WAS_RUNNING="false"
if test_docker_running; then
  DOCKER_WAS_RUNNING="true"
  if [ "$(get_container_state)" = "running" ]; then
    show_dialog "Lin4Neuro が起動中です。

設定を反映するために Docker Desktop を再起動すると、Lin4Neuro も止まります。
先に「3_Stop_Lin4Neuro」で終了してから、もう一度実行してください。" ok caution >/dev/null
    exit_with_pause "変更はしていません。" 0
  fi
elif test_docker_desktop_process; then
  DOCKER_WAS_RUNNING="true"   # starting up; it will be restarted all the same
fi

# ---------------------------------------------------------------------------
# [2] Current state
# ---------------------------------------------------------------------------
RAM_GB="$(installed_ram_gb)"
if [ "$RAM_GB" -lt 4 ]; then   # sysctl failed: never write a target of 0 GB
  exit_with_pause "搭載メモリの量を取得できませんでした。変更はしていません。" 1
fi
TARGET_MEM_GB="$(docker_memory_target_gb "$RAM_GB")"

CUR_MEM="$(printf '%s\n' "$CURRENT" | docker_settings_value MemoryMiB)"
CUR_SWAP="$(printf '%s\n' "$CURRENT" | docker_settings_value SwapMiB)"
CUR_CPUS="$(printf '%s\n' "$CURRENT" | docker_settings_value Cpus)"
CUR_DISK="$(printf '%s\n' "$CURRENT" | docker_settings_value DiskSizeMiB)"
CUR_VZ="$(printf '%s\n' "$CURRENT" | docker_settings_value UseVirtualizationFramework)"
CUR_ROSETTA="$(printf '%s\n' "$CURRENT" | docker_settings_value UseVirtualizationFrameworkRosetta)"
CUR_SHARING="$(printf '%s\n' "$CURRENT" | docker_settings_value FileSharingTypeMac)"
EXFAT_DRIVES="$(unsupported_volumes | tr '\n' ' ' | sed 's/ *$//')"

mib_text() { if [ -n "$1" ]; then printf '%s GB' "$(( ($1 + 512) / 1024 ))"; else printf 'Docker の既定値'; fi; }
rosetta_text() { case "$1" in true) printf '有効' ;; false) printf '無効' ;; *) printf 'Docker の既定値' ;; esac; }
sharing_text() { case "$1" in grpcfuse) printf 'gRPC FUSE' ;; virtiofs) printf 'VirtioFS' ;; "") printf 'VirtioFS (既定)' ;; *) printf '%s' "$1" ;; esac; }

# "name : current -> new" for one key, as shown before and after a change.
change_text() {   # <Key> <new value, empty for Docker's default>
  case "$1" in
    MemoryMiB) printf 'メモリ : %s → %s' "$(mib_text "$CUR_MEM")" "$(mib_text "$2")" ;;
    SwapMiB)   printf 'スワップ : %s → %s' "$(mib_text "$CUR_SWAP")" "$(mib_text "$2")" ;;
    UseVirtualizationFrameworkRosetta)
               printf 'Rosetta : %s → %s' "$(rosetta_text "$CUR_ROSETTA")" "$(rosetta_text "$2")" ;;
    FileSharingTypeMac)
               printf 'ファイル共有 : %s → %s' "$(sharing_text "$CUR_SHARING")" "$(sharing_text "$2")" ;;
    *)         printf '%s → %s' "$1" "${2:-Docker の既定値}" ;;
  esac
}

write_step "現在の設定"
write_info "搭載メモリ   : ${RAM_GB} GB"
write_info "メモリ       : $(mib_text "$CUR_MEM")"
write_info "スワップ     : $(mib_text "$CUR_SWAP")"
write_info "CPU          : ${CUR_CPUS:-Docker の既定値}"
write_info "仮想ディスク : $(mib_text "$CUR_DISK")"
if is_apple_silicon; then
  write_info "Rosetta      : $(rosetta_text "$CUR_ROSETTA")"
fi
write_info "ファイル共有 : $(sharing_text "$CUR_SHARING")"
if [ -f "$DOCKER_SETTINGS_ORIGINAL" ]; then
  CHANGED="$(sed -e 's/=.*//' -e 's/^MemoryMiB$/メモリ/' -e 's/^SwapMiB$/スワップ/' \
                  -e 's/^UseVirtualizationFrameworkRosetta$/Rosetta/' -e 's/^FileSharingTypeMac$/ファイル共有/' \
                  "$DOCKER_SETTINGS_ORIGINAL" | tr '\n' ' ' | sed 's/ *$//')"
  write_info "(このランチャーで変更した項目: ${CHANGED})"
fi
printf '\n'

# The disk is only advised on: see the header comment.
if [ -n "$CUR_DISK" ] && [ "$CUR_DISK" -lt $((DOCKER_DISK_ADVICE_GB * 1024)) ]; then
  write_warn "仮想ディスクの上限が $(mib_text "$CUR_DISK") です。イメージだけで${IMAGE_DISK_TEXT}使います。"
  write_warn "Docker Desktop の Settings -> Resources -> Advanced -> Virtual disk limit を"
  write_warn "${DOCKER_DISK_ADVICE_GB} GB 程度に増やしてください (減らすとイメージがすべて消えます)。"
  printf '\n'
fi

# ---------------------------------------------------------------------------
# [3] What each menu item would do
# ---------------------------------------------------------------------------
# Recommended set. Memory and swap are only ever raised here.
RECOMMENDED=""   # "Key=value" assignments, space separated
if [ -z "$CUR_MEM" ] || [ "$CUR_MEM" -lt $((TARGET_MEM_GB * 1024)) ]; then
  RECOMMENDED="$RECOMMENDED MemoryMiB=$((TARGET_MEM_GB * 1024))"
fi
if [ -z "$CUR_SWAP" ] || [ "$CUR_SWAP" -lt "$DOCKER_SWAP_MIB" ]; then
  RECOMMENDED="$RECOMMENDED SwapMiB=$DOCKER_SWAP_MIB"
fi

# Rosetta needs the Apple Virtualization framework as the VMM
# (UseVirtualizationFramework) and Rosetta 2 itself on the Mac.
ROSETTA_BLOCKED=""   # why it cannot be turned on
if is_apple_silicon && [ "$CUR_ROSETTA" != "true" ]; then
  if [ "$CUR_VZ" = "false" ]; then
    ROSETTA_BLOCKED="Rosetta を使うには、先に Docker Desktop の
Settings -> General -> Virtual Machine Options で
「Apple Virtualization framework」を選んでください。"
  elif ! /usr/bin/pgrep -q oahd 2>/dev/null; then
    ROSETTA_BLOCKED="この Mac には Rosetta 2 がインストールされていません。
ターミナルで次を実行してから、もう一度このスクリプトを実行してください。

softwareupdate --install-rosetta"
  else
    RECOMMENDED="$RECOMMENDED UseVirtualizationFrameworkRosetta=true"
  fi
fi

if [ -n "$RECOMMENDED" ]; then
  # Name only what will really be changed.
  NAMES=""
  case "$RECOMMENDED" in *MemoryMiB=*) NAMES="${NAMES}・メモリ" ;; esac
  case "$RECOMMENDED" in *SwapMiB=*)   NAMES="${NAMES}・スワップ" ;; esac
  case "$RECOMMENDED" in *Rosetta=*)   NAMES="${NAMES}・Rosetta" ;; esac
  M_RECOMMENDED="おすすめの設定にする (変更: ${NAMES#・})"
else
  M_RECOMMENDED="おすすめの設定にする (設定済み)"
fi
M_MEMORY="メモリの量を変える (現在: $(mib_text "$CUR_MEM"))"
if [ "$CUR_ROSETTA" = "true" ]; then
  M_ROSETTA="Rosetta を有効にする (設定済み)"
elif [ -n "$ROSETTA_BLOCKED" ]; then
  M_ROSETTA="Rosetta を有効にする (準備が必要です)"
else
  M_ROSETTA="Rosetta を有効にする (現在: $(rosetta_text "$CUR_ROSETTA"))"
fi
# Say in the menu itself when this item is needed, and name the drives.
EXFAT_NOTE="exFAT の外付けドライブを共有フォルダに使うとき"
M_SHARING="ファイル共有の方式を変える (現在: $(sharing_text "$CUR_SHARING")) : ${EXFAT_NOTE}"
[ -n "$EXFAT_DRIVES" ] && M_SHARING="${M_SHARING}。接続中: ${EXFAT_DRIVES}"
if [ -s "$DOCKER_SETTINGS_ORIGINAL" ]; then
  M_UNDO="元の設定に戻す"
else
  M_UNDO="元の設定に戻す (このランチャーで変更した項目はありません)"
fi

MENU=("$M_RECOMMENDED" "$M_MEMORY")
is_apple_silicon && MENU+=("$M_ROSETTA")   # no such setting on an Intel Mac
MENU+=("$M_SHARING" "$M_UNDO")

# ---------------------------------------------------------------------------
# [4] Let the participant choose
# ---------------------------------------------------------------------------
# choose_one <prompt> <cancel button> <default label> <label>...
# Prints the chosen label, or nothing if cancelled. The labels travel as
# arguments, not inside the script text, so no quoting is needed.
choose_one() {
  osascript - "$@" <<'APPLESCRIPT' 2>/dev/null
on run argv
  set itemsList to items 4 thru -1 of argv
  set picked to choose from list itemsList with title "BMB Lin4Neuro" with prompt (item 1 of argv) default items {item 3 of argv} OK button name "次へ" cancel button name (item 2 of argv)
  if picked is false then return ""
  return item 1 of picked
end run
APPLESCRIPT
}

# Ask for the amount of memory; prints whole GB, or nothing if cancelled.
# From 16 GB of RAM, offered up to RAM - 4 GB; below that, only up to the
# recommended amount, because macOS needs the rest.
choose_memory_gb() {
  if [ "$RAM_GB" -lt 16 ]; then
    _min=4; _max="$TARGET_MEM_GB"
  else
    _min=8; _max=$((RAM_GB - 4))
  fi
  _labels=(); _default=""
  for _gb in $(printf '%s\n' 4 6 8 12 16 20 24 32 48 64 96 "$TARGET_MEM_GB" | sort -nu); do
    if [ "$_gb" -ne "$TARGET_MEM_GB" ]; then
      { [ "$_gb" -lt "$_min" ] || [ "$_gb" -gt "$_max" ]; } && continue
    fi
    _label="${_gb} GB"
    [ "$_gb" -eq "$TARGET_MEM_GB" ] && _label="${_label} (おすすめ)"
    [ "$CUR_MEM" = "$((_gb * 1024))" ] && _label="${_label} (現在の設定)"
    [ "$_gb" -eq "$TARGET_MEM_GB" ] && _default="$_label"
    _labels+=("$_label")
  done
  _picked="$(choose_one "Docker に割り当てるメモリの量を選んでください。
(搭載メモリ: ${RAM_GB} GB、現在の設定: $(mib_text "$CUR_MEM"))" "戻る" "$_default" "${_labels[@]}")"
  printf '%s' "${_picked%% GB*}"
}

# Loops until there is something to change: an item that needs nothing, or
# "back" in the second dialog, returns to the menu.
CHANGES=""     # "Key=value" assignments, space separated
UNDO="false"   # true: CHANGES restores the saved values
NOTE=""        # extra text for the confirmation
while [ -z "$CHANGES" ]; do
  PICKED="$(choose_one "行う操作を 1 つ選んでください。" "キャンセル" "$M_RECOMMENDED" "${MENU[@]}")"
  case "$PICKED" in
    "")
      exit_with_pause "変更はしていません。" 0 ;;

    "$M_RECOMMENDED")
      CHANGES="$RECOMMENDED"
      if [ -z "$CHANGES" ]; then
        MSG="すでにおすすめの設定になっています。"
      fi
      if [ -n "$ROSETTA_BLOCKED" ]; then
        if [ -n "$CHANGES" ]; then
          NOTE="Rosetta は変更しません。${ROSETTA_BLOCKED}

"
        else
          MSG="メモリとスワップは、すでにおすすめの設定になっています。

${ROSETTA_BLOCKED}"
        fi
      fi
      [ -n "$CHANGES" ] || show_dialog "$MSG" ok note >/dev/null ;;

    "$M_MEMORY")
      GB="$(choose_memory_gb)"
      [ -n "$GB" ] || continue
      if [ "$CUR_MEM" = "$((GB * 1024))" ]; then
        show_dialog "メモリはすでに ${GB} GB に設定されています。" ok note >/dev/null
        continue
      fi
      CHANGES="MemoryMiB=$((GB * 1024))"
      if [ "$GB" -gt "$TARGET_MEM_GB" ]; then
        NOTE="おすすめ (${TARGET_MEM_GB} GB) より多い量です。macOS に残るメモリが
少なくなるため、ほかのアプリは終了して使ってください。

"
      fi ;;

    "$M_ROSETTA")
      if [ "$CUR_ROSETTA" = "true" ]; then
        show_dialog "Rosetta はすでに有効です。" ok note >/dev/null
      elif [ -n "$ROSETTA_BLOCKED" ]; then
        show_dialog "$ROSETTA_BLOCKED" ok caution >/dev/null
      else
        CHANGES="UseVirtualizationFrameworkRosetta=true"
      fi ;;

    "$M_SHARING")
      # gRPC FUSE slows the share folder down and is only needed when that is
      # on exFAT (or the like), so the default selection is what is in use now.
      S_VIRTIOFS="VirtioFS (Docker の既定。通常はこちら)"
      S_GRPCFUSE="gRPC FUSE (${EXFAT_NOTE})"
      S_NOW="$S_VIRTIOFS"
      [ "$CUR_SHARING" = "grpcfuse" ] && S_NOW="$S_GRPCFUSE"
      MSG="ファイル共有の方式を選んでください。
(現在の設定: $(sharing_text "$CUR_SHARING"))"
      [ -n "$EXFAT_DRIVES" ] && MSG="${MSG}
接続中の外付けドライブ (exFAT など): ${EXFAT_DRIVES}"
      NEW="$(choose_one "$MSG" "戻る" "$S_NOW" "$S_VIRTIOFS" "$S_GRPCFUSE")"
      case "$NEW" in
        "$S_VIRTIOFS") NEW="virtiofs" ;;
        "$S_GRPCFUSE") NEW="grpcfuse" ;;
        *) continue ;;
      esac
      if [ "$NEW" = "${CUR_SHARING:-virtiofs}" ]; then
        show_dialog "ファイル共有はすでに $(sharing_text "$NEW") です。" ok note >/dev/null
        continue
      fi
      CHANGES="FileSharingTypeMac=$NEW" ;;

    "$M_UNDO")
      if [ ! -s "$DOCKER_SETTINGS_ORIGINAL" ]; then
        show_dialog "このランチャーで変更した項目はありません。" ok note >/dev/null
        continue
      fi
      UNDO="true"
      CHANGES="$(tr '\n' ' ' < "$DOCKER_SETTINGS_ORIGINAL")"
      NOTE="このランチャーで最初に変更する前の設定に、まとめて戻します。

" ;;

    *)
      exit_with_pause "選択を読み取れませんでした。変更はしていません。" 1 ;;
  esac
done

SUMMARY=""
for a in $CHANGES; do
  SUMMARY="${SUMMARY}  ・$(change_text "${a%%=*}" "${a#*=}")
"
done

ANSWER="$(show_dialog "Docker Desktop の設定を次のように変更します。

${SUMMARY}
${NOTE}ほかの設定はそのままです。
変更するには Docker Desktop をいったん終了し、起動し直します。

変更しますか?" yesno note)"
if [ "$ANSWER" != "Yes" ]; then
  exit_with_pause "キャンセルしました。変更はしていません。" 0
fi

# ---------------------------------------------------------------------------
# [5] Quit Docker Desktop, write, start it again
# ---------------------------------------------------------------------------
# Docker Desktop keeps its settings in memory and writes them back when it
# quits, so the file may only be changed while it is not running.
if test_docker_desktop_process; then
  write_step "Docker Desktop を終了しています..."
  if ! stop_docker_desktop; then
    exit_with_pause "Docker Desktop を終了できませんでした。メニューバーのアイコンから終了して、もう一度実行してください。" 1
  fi
  write_ok "Docker Desktop を終了しました。"
fi

write_step "設定を書き換えています..."

# New saved-values file: the old lines, plus the current values of the keys
# changed for the first time. Built aside and moved into place only after the
# settings were written. An undo restores everything, so it leaves none.
SAVED_NEW="${DOCKER_SETTINGS_ORIGINAL}.new"
: > "$SAVED_NEW" || exit_with_pause "元の設定を保存できなかったため、変更を中止しました。" 1
if [ "$UNDO" = "false" ]; then
  if [ -f "$DOCKER_SETTINGS_ORIGINAL" ]; then
    cat "$DOCKER_SETTINGS_ORIGINAL" >> "$SAVED_NEW"
  fi
  for a in $CHANGES; do
    grep -q "^${a%%=*}=" "$SAVED_NEW" && continue
    LINE="$(docker_settings_get "${a%%=*}")"
    if [ -z "$LINE" ] || ! printf '%s\n' "$LINE" >> "$SAVED_NEW"; then
      rm -f "$SAVED_NEW"
      exit_with_pause "元の設定を保存できなかったため、変更を中止しました。" 1
    fi
  done
fi

# shellcheck disable=SC2086  # the assignments are split on purpose
if ! docker_settings_set $CHANGES; then
  rm -f "$SAVED_NEW"
  exit_with_pause "設定ファイルを書き換えられませんでした。変更はしていません。" 1
fi

if [ -s "$SAVED_NEW" ]; then
  mv -f "$SAVED_NEW" "$DOCKER_SETTINGS_ORIGINAL"
else
  rm -f "$SAVED_NEW" "$DOCKER_SETTINGS_ORIGINAL"   # everything is back to the original
fi
write_ok "設定を書き換えました。"
printf '%s' "$SUMMARY" | while IFS= read -r line; do write_info "$line"; done

if [ "$DOCKER_WAS_RUNNING" = "true" ]; then
  write_step "Docker Desktop を起動し直しています..."
  if ! confirm_docker_ready; then
    exit_with_pause "設定は保存しました。Docker Desktop を手動で起動してください。" 1
  fi
  # Did Docker Desktop take the values? The settings file is internal to it, so
  # this is checked rather than assumed. A key that is now absent proves
  # nothing (Docker may drop values equal to its default).
  NOT_APPLIED=""
  for a in $CHANGES; do
    WANT="${a#*=}"
    [ -n "$WANT" ] || continue
    GOT="$(docker_settings_get "${a%%=*}" | docker_settings_value "${a%%=*}")"
    if [ -n "$GOT" ] && [ "$GOT" != "$WANT" ]; then
      NOT_APPLIED="$NOT_APPLIED ${a%%=*}"
    fi
  done
  MEMB="$(docker info --format '{{.MemTotal}}' 2>/dev/null)"
  if [ -n "$MEMB" ]; then
    write_ok "Docker が使えるメモリ: $(bytes_to_gb_text "$MEMB") GB"
    # The engine reports a little less than assigned (the VM's own overhead),
    # so only a difference of more than 15 % either way counts.
    # shellcheck disable=SC2086  # one assignment per line
    WANT="$(printf '%s\n' $CHANGES | docker_settings_value MemoryMiB)"
    if [ -n "$WANT" ]; then
      GOT=$((MEMB / 1048576))
      if [ "$GOT" -lt $((WANT * 85 / 100)) ] || [ "$GOT" -gt $((WANT * 115 / 100)) ]; then
        case " $NOT_APPLIED " in *" MemoryMiB "*) ;; *) NOT_APPLIED="$NOT_APPLIED MemoryMiB" ;; esac
      fi
    fi
  fi
  if [ -n "$NOT_APPLIED" ]; then
    NOT_APPLIED="$(printf '%s' "$NOT_APPLIED" | sed -e 's/MemoryMiB/メモリ/' -e 's/SwapMiB/スワップ/' \
      -e 's/UseVirtualizationFrameworkRosetta/Rosetta/' -e 's/FileSharingTypeMac/ファイル共有/')"
    show_dialog "設定を書き換えましたが、Docker Desktop に反映されていない項目があります。

 ${NOT_APPLIED}

Docker Desktop の Settings で設定してください。
うまくいかないときは、この画面を筑波大学の根本清貴先生
(kiyotaka_at_nemotos.net) に送ってください。" ok caution >/dev/null
    exit_with_pause "反映されていない項目があります:${NOT_APPLIED}" 1
  fi
else
  write_info "Docker Desktop を次に起動したときから新しい設定が使われます。"
fi

printf '\n'
exit_with_pause "完了しました。" 0
