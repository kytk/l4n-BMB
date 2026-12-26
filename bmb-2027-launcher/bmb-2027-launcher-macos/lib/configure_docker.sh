#!/bin/bash
# configure_docker.sh - Show Docker Desktop's VM settings on macOS and change
# or undo them item by item. Counterpart of 4_Configure_WSL on Windows.
# Docker Desktop for Mac has sliders for all of this, but a script saves
# walking participants through the settings screens. It manages only:
#   MemoryMiB                          half of RAM under 16 GB, else RAM - 8 GB, at most 32 GB (as on Windows)
#   SwapMiB                            raised to DOCKER_SWAP_MIB if smaller
#   UseVirtualizationFrameworkRosetta  true on Apple Silicon (much faster amd64)
#   FileSharingTypeMac                 grpcfuse, never preselected. On macOS
#                                      26.6 and later, VirtioFS cannot open an
#                                      existing file on exFAT for writing
#                                      (ENOENT); gRPC FUSE can. See
#                                      docker-abis-2027/LOG.md section 20.
# The virtual disk size is only reported: shrinking it deletes every image,
# and whether an edited DiskSizeMiB is grown in place has not been tested.
#
# Each item is offered either as a change or, if this script changed it
# before, as an undo. The value a key had before its first change is kept as
# a "Key=value" line in DOCKER_SETTINGS_ORIGINAL ("Key=" if it was absent);
# undoing restores it and drops the line, and the file goes with the last one.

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
TARGET_MEM_GB="$(docker_memory_target_gb "$RAM_GB")"

CUR_MEM="$(printf '%s\n' "$CURRENT" | docker_settings_value MemoryMiB)"
CUR_SWAP="$(printf '%s\n' "$CURRENT" | docker_settings_value SwapMiB)"
CUR_CPUS="$(printf '%s\n' "$CURRENT" | docker_settings_value Cpus)"
CUR_DISK="$(printf '%s\n' "$CURRENT" | docker_settings_value DiskSizeMiB)"
CUR_VZ="$(printf '%s\n' "$CURRENT" | docker_settings_value UseVirtualizationFramework)"
CUR_ROSETTA="$(printf '%s\n' "$CURRENT" | docker_settings_value UseVirtualizationFrameworkRosetta)"
CUR_SHARING="$(printf '%s\n' "$CURRENT" | docker_settings_value FileSharingTypeMac)"
EXFAT_DRIVES="$(unsupported_volumes | tr '\n' ' ' | sed 's/ *$//')"

mib_text() { if [ -n "$1" ]; then printf '%s GB' "$(( ($1 + 512) / 1024 ))"; else printf '(未設定)'; fi; }
rosetta_text() { case "$1" in true) printf '有効' ;; false) printf '無効' ;; *) printf '(未設定)' ;; esac; }
sharing_text() { case "$1" in grpcfuse) printf 'gRPC FUSE' ;; virtiofs) printf 'VirtioFS' ;; "") printf 'VirtioFS (既定)' ;; *) printf '%s' "$1" ;; esac; }

# Value saved before this script's first change of <Key>; status 1 if none.
saved_value() {
  [ -f "$DOCKER_SETTINGS_ORIGINAL" ] || return 1
  grep -q "^$1=" "$DOCKER_SETTINGS_ORIGINAL" || return 1
  sed -n "s/^$1=//p" "$DOCKER_SETTINGS_ORIGINAL" | head -1
}

write_step "現在の設定"
write_info "搭載メモリ   : ${RAM_GB} GB"
write_info "メモリ       : $(mib_text "$CUR_MEM")"
write_info "スワップ     : $(mib_text "$CUR_SWAP")"
write_info "CPU          : ${CUR_CPUS:-(未設定)}"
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
# [3] Build the list of items
# ---------------------------------------------------------------------------
# Parallel arrays (bash 3.2 has no associative arrays).
ITEM_LABEL=()    # text shown in the list
ITEM_SET=()      # "Key=value" written to the settings when chosen
ITEM_UNDO=()     # true: restores a saved value
DEFAULTS=()      # labels selected when the list opens

add_item() {   # <label> <Key=value> <undo:true|false> <preselect:true|false>
  ITEM_LABEL+=("$1"); ITEM_SET+=("$2"); ITEM_UNDO+=("$3")
  [ "$4" = "true" ] && DEFAULTS+=("$1")
  return 0
}

# Memory
if ORIG="$(saved_value MemoryMiB)"; then
  add_item "メモリを元に戻す : $(mib_text "$CUR_MEM") → $(mib_text "$ORIG")" "MemoryMiB=$ORIG" true false
elif [ -z "$CUR_MEM" ] || [ "$CUR_MEM" -lt $((TARGET_MEM_GB * 1024)) ]; then
  add_item "メモリ : $(mib_text "$CUR_MEM") → ${TARGET_MEM_GB} GB (おすすめ)" "MemoryMiB=$((TARGET_MEM_GB * 1024))" false true
fi

# Swap
if ORIG="$(saved_value SwapMiB)"; then
  add_item "スワップを元に戻す : $(mib_text "$CUR_SWAP") → $(mib_text "$ORIG")" "SwapMiB=$ORIG" true false
elif [ -z "$CUR_SWAP" ] || [ "$CUR_SWAP" -lt "$DOCKER_SWAP_MIB" ]; then
  add_item "スワップ : $(mib_text "$CUR_SWAP") → $(mib_text "$DOCKER_SWAP_MIB") (おすすめ)" "SwapMiB=$DOCKER_SWAP_MIB" false true
fi

# Rosetta (Apple Silicon only)
if ORIG="$(saved_value UseVirtualizationFrameworkRosetta)"; then
  add_item "Rosetta を元に戻す : $(rosetta_text "$CUR_ROSETTA") → $(rosetta_text "$ORIG")" "UseVirtualizationFrameworkRosetta=$ORIG" true false
elif is_apple_silicon && [ "$CUR_ROSETTA" != "true" ]; then
  # Rosetta in Docker needs the Apple Virtualization framework as the VMM
  # (UseVirtualizationFramework) and Rosetta 2 itself on the Mac.
  if [ "$CUR_VZ" = "false" ]; then
    write_warn "Rosetta を使うには Settings -> General -> Virtual Machine Options で"
    write_warn "\"Apple Virtualization framework\" を選ぶ必要があります。この項目は変更しません。"
  elif ! /usr/bin/pgrep -q oahd 2>/dev/null; then
    write_warn "この Mac には Rosetta 2 がインストールされていません。ターミナルで次を実行してから、"
    write_warn "もう一度このスクリプトを実行してください: softwareupdate --install-rosetta"
  else
    add_item "Rosetta : $(rosetta_text "$CUR_ROSETTA") → 有効 (Intel 用イメージが速く動きます。おすすめ)" "UseVirtualizationFrameworkRosetta=true" false true
  fi
fi

# File sharing. Always offered, never preselected: it slows the share folder
# down and is only needed when the share folder is on exFAT (or the like).
if ORIG="$(saved_value FileSharingTypeMac)"; then
  add_item "ファイル共有を元に戻す : $(sharing_text "$CUR_SHARING") → $(sharing_text "$ORIG")" "FileSharingTypeMac=$ORIG" true false
elif [ "$CUR_SHARING" != "grpcfuse" ]; then
  NOTE="exFAT の外付けドライブを共有フォルダに使うとき"
  [ -n "$EXFAT_DRIVES" ] && NOTE="${NOTE}。接続中: ${EXFAT_DRIVES}"
  add_item "ファイル共有 : $(sharing_text "$CUR_SHARING") → gRPC FUSE (${NOTE})" "FileSharingTypeMac=grpcfuse" false false
fi

if [ "${#ITEM_LABEL[@]}" -eq 0 ]; then
  show_dialog "Docker の設定は十分です。変更できる項目はありません。" ok note >/dev/null
  exit_with_pause "変更の必要はありません。" 0
fi

# ---------------------------------------------------------------------------
# [4] Let the participant choose
# ---------------------------------------------------------------------------
# choose_items <prompt> <count> <label>... <default label>...
# Prints the chosen labels one per line, or CANCEL. The labels travel as
# arguments, not inside the script text, so no quoting is needed.
choose_items() {
  osascript - "$@" <<'APPLESCRIPT' 2>/dev/null
on run argv
  set promptText to item 1 of argv
  set n to (item 2 of argv) as integer
  set itemsList to items 3 thru (n + 2) of argv
  if (count of argv) > n + 2 then
    set defaultsList to items (n + 3) thru -1 of argv
  else
    set defaultsList to {}
  end if
  set picked to choose from list itemsList with title "BMB Lin4Neuro" with prompt promptText default items defaultsList OK button name "次へ" cancel button name "キャンセル" with multiple selections allowed and empty selection allowed
  if picked is false then return "CANCEL"
  set AppleScript's text item delimiters to linefeed
  return picked as text
end run
APPLESCRIPT
}

PICKED="$(choose_items "変更する項目を選んでください。
(⌘ を押しながらクリックすると、複数選べます)" \
  "${#ITEM_LABEL[@]}" "${ITEM_LABEL[@]}" ${DEFAULTS[@]+"${DEFAULTS[@]}"})"

if [ -z "$PICKED" ] || [ "$PICKED" = "CANCEL" ]; then
  exit_with_pause "変更はしていません。" 0
fi

CHANGES=""      # "Key=value" assignments, space separated
NEW_KEYS=""     # keys changed for the first time: their originals get saved
UNDO_KEYS=""    # keys restored: their saved lines get dropped
SUMMARY=""
i=0
while [ "$i" -lt "${#ITEM_LABEL[@]}" ]; do
  if printf '%s\n' "$PICKED" | grep -qxF -- "${ITEM_LABEL[$i]}"; then
    CHANGES="$CHANGES ${ITEM_SET[$i]}"
    if [ "${ITEM_UNDO[$i]}" = "true" ]; then
      UNDO_KEYS="$UNDO_KEYS ${ITEM_SET[$i]%%=*}"
    else
      NEW_KEYS="$NEW_KEYS ${ITEM_SET[$i]%%=*}"
    fi
    SUMMARY="${SUMMARY}  ・${ITEM_LABEL[$i]}
"
  fi
  i=$((i + 1))
done

if [ -z "$CHANGES" ]; then
  exit_with_pause "変更はしていません。" 0
fi

ANSWER="$(show_dialog "Docker Desktop の設定を次のように変更します。

${SUMMARY}
ほかの設定はそのままです。変更した項目は、このスクリプトを
もう一度実行すると 1 つずつ元に戻せます。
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

# New saved-values file: the old lines minus the undone keys, plus the
# current values of the keys changed for the first time. Built aside and
# moved into place only after the settings were written.
SAVED_NEW="${DOCKER_SETTINGS_ORIGINAL}.new"
: > "$SAVED_NEW" || exit_with_pause "元の設定を保存できなかったため、変更を中止しました。" 1
if [ -f "$DOCKER_SETTINGS_ORIGINAL" ]; then
  while IFS= read -r line; do
    [ -n "$line" ] || continue
    case " $UNDO_KEYS " in *" ${line%%=*} "*) continue ;; esac
    printf '%s\n' "$line" >> "$SAVED_NEW"
  done < "$DOCKER_SETTINGS_ORIGINAL"
fi
if [ -n "$NEW_KEYS" ]; then
  # shellcheck disable=SC2086  # the key list is split on purpose
  if ! docker_settings_get $NEW_KEYS >> "$SAVED_NEW"; then
    rm -f "$SAVED_NEW"
    exit_with_pause "元の設定を保存できなかったため、変更を中止しました。" 1
  fi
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
  MEMB="$(docker info --format '{{.MemTotal}}' 2>/dev/null)"
  if [ -n "$MEMB" ]; then
    write_ok "Docker が使えるメモリ: $(bytes_to_gb_text "$MEMB") GB"
  fi
else
  write_info "Docker Desktop を次に起動したときから新しい設定が使われます。"
fi

printf '\n'
exit_with_pause "完了しました。" 0
