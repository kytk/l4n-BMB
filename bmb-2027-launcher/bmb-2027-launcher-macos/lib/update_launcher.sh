#!/bin/bash
# update_launcher.sh - Replace this launcher folder with the published version.
#
# Downloads the archive the INSTALL_*.md one-liner uses, compares its
# VERSION.txt with the one here, asks, and copies the new files over. curl and
# tar set no quarantine flag, so Gatekeeper stays quiet.
#
# This script replaces itself while it runs. That is safe because bash has read
# all of main() before running it, main() never returns, and install_file puts
# a new file in place (mv) instead of writing into the open one.

# shellcheck source=common.sh
. "$(dirname "$0")/common.sh"

# version_field <VERSION.txt> <name>: the value of a "name: value" line.
version_field() {
  sed -n "s/^$2:[[:space:]]*//p" "$1" 2>/dev/null | tr -d '\r' | head -1
}

# 2026.12.26.3 -> 2026122600000003, so that versions compare as numbers
# (.10 is newer than .9, and a version without a suffix is the oldest).
version_key() {
  printf '%s\n' "$1" | awk -F. '{ printf "%04d%02d%02d%08d", $1, $2, $3, $4 }'
}

# install_file <relative path>: copy one file from $NEW to $DIR. Files that did
# not change are left alone.
install_file() {
  cmp -s "$NEW/$1" "$DIR/$1" && return 0
  mkdir -p "$(dirname "$DIR/$1")" &&
    cp "$NEW/$1" "$DIR/.update.tmp" &&
    case "$1" in *.command|*.sh) chmod 755 "$DIR/.update.tmp" ;; *) chmod 644 "$DIR/.update.tmp" ;; esac &&
    mv -f "$DIR/.update.tmp" "$DIR/$1"
}

# VERSION.txt goes last: if anything fails before it, the old version number is
# still there and running the update again repairs the folder.
install_all() {
  while IFS= read -r _f; do
    [ "$_f" = "VERSION.txt" ] && continue
    install_file "$_f" || return 1
  done <<EOF
$(cd "$NEW" && find . -type f | sed 's|^\./||')
EOF
  # Scripts that the new version no longer has (renamed or dropped). Only the
  # launcher's own names: anything else in the folder is the participant's.
  for _f in "$DIR"/[0-9]_*.command "$DIR"/lib/*; do
    [ -f "$_f" ] || continue
    [ -f "$NEW/${_f#"$DIR"/}" ] || rm -f "$_f" || return 1
  done
  install_file "VERSION.txt"
}

main() {
  write_title "BMB Lin4Neuro - ランチャーの更新"

  DIR="$(cd "$(dirname "$0")/.." && pwd)" || exit_with_pause "ランチャーのフォルダを開けませんでした。" 1
  NAME="$(basename "$UPDATE_URL" .tar.gz)"

  # Without VERSION.txt this is the development folder, not an installed
  # copy; updating would overwrite the sources.
  if [ "$LAUNCHER_VERSION" = "dev" ]; then
    exit_with_pause "VERSION.txt がないため、更新できません (開発用のフォルダ、またはファイルの不足)。" 1
  fi
  command -v curl >/dev/null 2>&1 || exit_with_pause "curl コマンドが見つかりません。curl をインストールしてください。" 1

  WORK="$(mktemp -d)" || exit_with_pause "一時フォルダを作成できませんでした。" 1
  trap 'rm -rf "$WORK"; rm -f "$DIR/.update.tmp"' EXIT
  NEW="$WORK/$NAME"

  write_step "公開されている最新の版を確認しています..."
  if ! curl -fsSL --connect-timeout 20 --max-time 300 -o "$WORK/launcher.tar.gz" "$UPDATE_URL"; then
    exit_with_pause "ダウンロードできませんでした。インターネット接続を確認して、もう一度実行してください (ランチャーは変更していません)。" 1
  fi

  NEW_VERSION=""
  if tar -xzf "$WORK/launcher.tar.gz" -C "$WORK" 2>/dev/null && [ -f "$NEW/lib/common.sh" ]; then
    NEW_VERSION="$(version_field "$NEW/VERSION.txt" version)"
  fi
  if ! printf '%s\n' "$NEW_VERSION" | grep -Eq '^[0-9]{4}\.[0-9]{2}\.[0-9]{2}(\.[0-9]+)?$'; then
    exit_with_pause "ダウンロードしたファイルが正しくありません。時間をおいて、もう一度実行してください (ランチャーは変更していません)。" 1
  fi

  write_info "いまの版  : $LAUNCHER_VERSION"
  write_info "公開中の版: $NEW_VERSION"
  if [ "$(version_key "$NEW_VERSION")" -le "$(version_key "$LAUNCHER_VERSION")" ]; then
    exit_with_pause "ランチャーは最新です。更新の必要はありません。" 0
  fi

  ANSWER="$(show_dialog "ランチャーの新しい版があります。

  いまの版: ${LAUNCHER_VERSION}
  新しい版: ${NEW_VERSION}

更新しますか?
(共有フォルダと解析環境は変更しません)" yesno note)"
  if [ "$ANSWER" != "Yes" ]; then
    exit_with_pause "更新しませんでした。" 0
  fi

  write_step "ランチャーを更新しています..."
  OLD_IMAGE="$(version_field "$DIR/VERSION.txt" image)"
  if ! install_all; then
    exit_with_pause "ファイルを更新できませんでした。フォルダに書き込めるか、ディスクに空きがあるかを確認して、もう一度実行してください。" 1
  fi

  NEW_IMAGE="$(version_field "$DIR/VERSION.txt" image)"
  if [ "$NEW_IMAGE" != "$OLD_IMAGE" ]; then
    write_warn "解析環境も新しくなりました ($NEW_IMAGE)。"
    write_warn "続けて 1_Download_Image.command を実行してください。"
  fi
  exit_with_pause "ランチャーを $NEW_VERSION に更新しました。" 0
}

main "$@"
