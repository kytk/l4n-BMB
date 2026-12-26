#!/bin/bash
# start_lin4neuro.sh - Start the BMB Lin4Neuro container and open it in a browser.
# Usage: start_lin4neuro.sh --gpu|--cpu [share-folder]
#   called by 2_Start_Lin4Neuro_GPU.sh / 2_Start_Lin4Neuro_CPU.sh. The two
#   versions run the same image; the GPU version adds GPU_DOCKER_ARGS.
# A fresh container is created each time (--rm); all work must be saved in the
# share folder, which is given again on every start.

# shellcheck source=common.sh
. "$(dirname "$0")/common.sh"

MODE="cpu"
case "${1:-}" in
  --gpu) MODE="gpu"; shift ;;
  --cpu) MODE="cpu"; shift ;;
esac
if [ "$MODE" = "gpu" ]; then MODE_TEXT="GPU 版"; else MODE_TEXT="CPU 版"; fi
START_SCRIPT="2_Start_Lin4Neuro_$(printf '%s' "$MODE" | tr '[:lower:]' '[:upper:]').sh"

write_title "BMB Lin4Neuro - 起動 (${MODE_TEXT})"

# ---------------------------------------------------------------------------
# [1] Docker engine
# ---------------------------------------------------------------------------
write_step "Docker を確認しています..."
if ! confirm_docker_ready; then
  finish "Docker の準備ができていません。上のメッセージをご確認ください。" 1
fi

# ---------------------------------------------------------------------------
# [2] Container image (never pulled here - that is 1_Download_Image)
# ---------------------------------------------------------------------------
write_step "イメージ ${IMAGE_NAME} を確認しています..."
if ! test_image_exists; then
  write_block "チュートリアル用のイメージがまだこの PC にありません:
  ${IMAGE_NAME}

先に「1_Download_Image.sh」を実行してください。
ダウンロード量は ${IMAGE_SIZE_TEXT}、所要時間は ${IMAGE_TIME_TEXT} です。"
  finish "イメージが見つかりません。" 1
fi
write_ok "イメージを確認しました。"

# ---------------------------------------------------------------------------
# [3] Existing container
# ---------------------------------------------------------------------------
STATE="$(get_container_state)"

if [ "$STATE" = "running" ]; then
  RUNNING_MODE="$(get_container_mode)"
  write_ok "Lin4Neuro はすでに起動しています。接続し直します。"
  if [ -n "$RUNNING_MODE" ] && [ "$RUNNING_MODE" != "$MODE" ]; then
    if [ "$RUNNING_MODE" = "gpu" ]; then
      write_warn "起動しているのは GPU 版です (GPU を使えます)。"
    else
      write_warn "起動しているのは CPU 版です (GPU は使えません)。"
    fi
    write_info "${MODE_TEXT}に切り替えるには、「3_Stop_Lin4Neuro.sh」を実行してから「${START_SCRIPT}」を実行し直してください。"
  fi
  write_info "別の共有フォルダを使いたい場合は、先に「3_Stop_Lin4Neuro.sh」を実行してください。"
  if ! wait_for_healthy; then
    show_container_log
    finish "デスクトップが応答しません。「3_Stop_Lin4Neuro.sh」を実行してから起動し直してください。" 1
  fi
  open_lin4neuro
  finish "" 0
fi

if [ -n "$STATE" ]; then
  remove_leftover_container
fi

# ---------------------------------------------------------------------------
# [3b] GPU version: can a container use the GPU?
# ---------------------------------------------------------------------------
# Tested before the share folder is asked for, so that a machine without a
# working GPU setup finds out at once - and can still start the CPU version.
if [ "$MODE" = "gpu" ]; then
  write_step "コンテナから GPU を使えるか確認しています..."
  if GPU_LIST="$(test_docker_gpu)" && [ -n "$GPU_LIST" ]; then
    printf '%s\n' "$GPU_LIST" | while IFS= read -r _g; do write_ok "$_g"; done
  else
    write_fail "コンテナから GPU を使えません。"
    explain_gpu_unavailable
    if ask_yes_no "GPU を使わずに (CPU 版として) 起動しますか?"; then
      MODE="cpu"; MODE_TEXT="CPU 版"
    else
      finish "Lin4Neuro は起動していません。" 1
    fi
  fi
fi

# ---------------------------------------------------------------------------
# [4] Share folder: the argument if given, otherwise asked on the terminal
# ---------------------------------------------------------------------------
write_step "共有フォルダを確認しています..."
write_info "残しておきたいものは、すべてこのフォルダの中に保存してください。"

SHARE_PATH=""
CANDIDATE="${1:-}"
[ -n "$CANDIDATE" ] && CANDIDATE="$(expand_tilde "$CANDIDATE")"
while [ -z "$SHARE_PATH" ]; do
  if [ -z "$CANDIDATE" ]; then
    CANDIDATE="$(read_share_folder)"
    if [ -z "$CANDIDATE" ]; then
      finish "キャンセルしました。Lin4Neuro は起動していません。" 0
    fi
  fi
  SHARE_PATH="$(test_share_folder "$CANDIDATE")"
  CANDIDATE=""   # on failure, ask again
done
write_ok "共有フォルダ: $SHARE_PATH"

# ---------------------------------------------------------------------------
# [5] Start the container
# ---------------------------------------------------------------------------
write_step "Lin4Neuro を起動しています..."

EXTRA_ARGS=""
[ "$MODE" = "gpu" ] && EXTRA_ARGS="$GPU_DOCKER_ARGS"

printf '\n%s    docker run -d --rm --name %s --platform %s --shm-size %s %s-v "%s:%s" -p 127.0.0.1:%s:%s %s%s\n\n' \
  "$C_GRAY" "$CONTAINER_NAME" "$PLATFORM" "$SHM_SIZE" "${EXTRA_ARGS:+$EXTRA_ARGS }" "$SHARE_PATH" "$CONTAINER_SHARE" \
  "$HOST_PORT" "$CONTAINER_PORT" "$IMAGE_NAME" "$C_OFF"

# shellcheck disable=SC2086  # EXTRA_ARGS is split on purpose
if ! docker run -d --rm \
      --name "$CONTAINER_NAME" \
      --platform "$PLATFORM" \
      --shm-size "$SHM_SIZE" \
      $EXTRA_ARGS \
      -v "${SHARE_PATH}:${CONTAINER_SHARE}" \
      -p "127.0.0.1:${HOST_PORT}:${CONTAINER_PORT}" \
      "$IMAGE_NAME" >/dev/null; then
  write_block "Lin4Neuro を起動できませんでした。上のエラーメッセージをご確認ください。

よくある原因:
  - ポート ${HOST_PORT} を別のプログラムが使っている
  - ディスクの空き容量が足りない
  - 外付けドライブが取り外されている"
  finish "docker run に失敗しました。" 1
fi
write_ok "コンテナを起動しました。"

# ---------------------------------------------------------------------------
# [6] Wait until the desktop is ready
# ---------------------------------------------------------------------------
if ! wait_for_healthy; then
  show_container_log
  write_block "Lin4Neuro のデスクトップが ${CONTAINER_READY_TIMEOUT} 秒以内に起動しませんでした。
上のコンテナのログ (最後の 50 行) を筑波大学の根本清貴先生
(kiyotaka_at_nemotos.net) に送ってください。"
  finish "起動がタイムアウトしました。" 1
fi

# ---------------------------------------------------------------------------
# [7] Open the browser
# ---------------------------------------------------------------------------
open_lin4neuro

printf '\n'
write_ok "Lin4Neuro (${MODE_TEXT}) の準備ができました。"
write_info "共有フォルダは Lin4Neuro の中では ${CONTAINER_SHARE} です。"
write_warn "作業したファイルは必ず共有フォルダの中に保存してください。"
write_warn "ブラウザを閉じても Lin4Neuro は止まりません。終了するときは「3_Stop_Lin4Neuro.sh」を実行してください。"
write_info "コマンドで作業するときは「2_Use_Terminal.sh」でターミナルを開けます。"
finish "" 0
