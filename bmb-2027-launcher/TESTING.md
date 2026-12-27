# ランチャーのテストチェックリスト

## 結果の書き方

テストの結果は、この文書には書き込まず、テストした OS ごとのファイルに書き出す。
同時にテストしても衝突せず、あとで 3 つを並べて比べられる。

| テストした環境 | 結果のファイル（Markdown で書く） |
|---|---|
| Windows | `test_result_windows.txt` |
| macOS | `test_result_macos.txt` |
| Linux | `test_result_linux.txt` |

- 書き込むのは自分の OS のファイルだけにする。WSL の Ubuntu での結果は Windows のファイルに書く。
- 再テストのときは、ファイルを最新の結果で書き直す（git には入れないので、
  残したい以前の結果は書き直す前に別名で保存する）。
- この文書を書き換えるのは、項目の追加・削除や手順の誤りを直すときだけ。
  チェックボックスは空欄のままにし、日付や結果の注記も書かない（毎回使うテンプレートのため）。

結果のファイルには、次の見出しをこの順で書く。

1. **テスト環境**: 日付、OS と機種、メモリ、GPU、Docker の版、ランチャーの版
   （`VERSION.txt`。未公開なら commit と未コミットの変更の有無）、イメージの ID か digest
2. **テスト方法**: 差し替えたもの（ダイアログ、ブラウザ、設定ファイルなど）と、見ていないもの
3. **修正が必要な問題**: 1 件ごとに、症状、原因、再現手順、修正案（ファイルと関数）、
   修正案を試したか、ほかの OS にも当てはまりそうか
4. **判断が必要なこと**: 不具合とは言えないが、講師が決めること
5. **結果**: 項目ごとに「内容・区分・結果」の表。区分は次のどちらかにする
   - **実機**: 実際の Docker と OS で動作を確認した
   - **模擬**: 一部を差し替えて、ロジックだけを確認した（実機確認の代わりにならない）
6. **未確認**: 実施しなかった項目と、その理由

テストした人は、ランチャーのソースを直さずに結果だけを書く。修正は 3 つの結果がそろってから
まとめて行う。

1. 3 つの「修正が必要な問題」を集め、同じ原因のものを 1 つにまとめる。
2. 1 つの OS で見つかった問題も、ほかの 2 つの OS の同じ処理を確認し、必要なら一緒に直す。
3. 修正の内容と理由を `../LOG.md` に書く。
4. 直した環境で試せない修正は、下の「修正後の再確認」に加える。確認できたら消す。

## 修正後の再確認

2026-12-26 の修正（ABiS 版と同じもの）のうち、BMB 版では実機でまだ確認していないもの。

- [ ] Docker を止めた状態で `0_Check_Environment` を実行すると、Windows、macOS では「Docker Desktop を起動します。
      最大 3 分ほどかかります」と OK だけのダイアログが出て、OK で起動し、最後までチェックされる。
      Linux では `Enter` で起動する（sudo のパスワードを聞かれることがある）。
- [ ] イメージをダウンロード済みなら、本体ディスクの空きが 20〜100 GB でも空き容量の警告が出ない。
      Docker の仮想ディスク（Windows、macOS）の空きが 70 GB 未満でも【要対応】が出ない。
- [ ] ダウンロード済みで問題も注意もないとき、`0_Check_Environment` の最後の案内が「ダウンロード済みです」と
      `2_Start_Lin4Neuro` になる。
- [ ] 更新後に前の版の削除を断り、もう一度 `1_Download_Image` を実行すると「以前の版 1 個」と出て、承諾すると消える。
- [ ] Windows: PowerShell 7 から `9_Update_launcher.bat` を起動しても更新できる。
- [ ] `2_Use_Terminal` を閉じたとき「What's next: Try Docker Debug」が出ない。

## GPU 版 - 実機が必要

- [ ] **Windows**（NVIDIA GPU、WSL 2 バックエンド）: `0_Check_Environment` の `[GPU]` が
      「コンテナから: 使えます」。`2_Start_Lin4Neuro_GPU` で起動し、デスクトップの
      ターミナルで `nvidia-smi` と `find_cuda_exe eddy_cuda eddy_cpu`（`eddy_cuda` が出る）。
- [ ] Windows、GPU なしの PC: `0_Check_Environment` は警告なし（「CPU 版を使ってください」）。
      `2_Start_Lin4Neuro_GPU` はダイアログで理由を示し、「はい」で CPU 版として起動する。
- [ ] Windows、Hyper-V バックエンド: Hyper-V が原因と表示される。
- [ ] Windows、R570 より前のドライバ: 環境チェックで警告が出る。
- [ ] `bmb_20_diffusion.sh --gpu` と cuDIMOT が GPU 版のコンテナで動く。
- [ ] Linux: `0_Check_Environment.sh` の `[GPU]` に GPU 名・ドライバ・Container Toolkit の版、
      「コンテナから : 使えます」が出る。
- [ ] Linux: `2_Start_Lin4Neuro_GPU.sh` で GPU を確認 → 起動 → healthy になり、コンテナ内の
      `nvidia-smi -L` が GPU を表示する。`/dev/shm` は 4 GB。
- [ ] GPU 版の起動中に `2_Start_Lin4Neuro_CPU.sh`: 作り直さずに再接続し、
      「起動しているのは GPU 版です」と切り替え方を案内する。
- [ ] GPU がコンテナから使えないとき（`--gpus device=99` にして再現）: 理由を説明し、
      y で CPU 版として起動する（`DeviceRequests` なし、コンテナ内に `nvidia-smi` なし）。
- [ ] Linux、NVIDIA Container Toolkit なし: `nvidia-ctk` の手順が案内される。

以下は ABiS 版から引き継いだ記録とチェックリスト（ファイル名は BMB 版に読み替えてある）。
`2_Start_Lin4Neuro` は Windows と Linux では `2_Start_Lin4Neuro_GPU` / `_CPU` のこと。


実施済みの自動チェックには `[auto]` を付けている。これらは Linux 上で macOS 専用の
コマンドをスタブに置き換えて実行したもので、確認できているのはロジックと構文であり、
実際のダイアログではない。それ以外はすべて実機での確認が必要。

## 確認済み [auto]

- 6 つの `.ps1` ファイルがすべてパースできる（PowerShell 7 のパーサー）。
- Node.js 上での `docker_settings.js`: get、set、undo（元と同じ JSON に戻る）、
  他のキーやネストしたキーが保持されること、不正な値は拒否されファイルが変更されない
  こと。`osascript` / `docker` / `pgrep` / `sysctl` / `open` をスタブにした
  `configure_docker.sh`（JSON は実際に編集）: 変更、元に戻す、キャンセル、
  設定ファイルなし、Rosetta 有効、Virtualization framework オフ（Rosetta には
  触れない）、Lin4Neuro 起動中（拒否）、Docker 未起動（再起動しない）。
  `0_Check_Environment` が設定の行を出力すること。
- 項目ごとに選ぶ形にした `configure_docker.sh`（2026-12-21、同じスタブ環境、Node.js で JSON を編集）:
  おすすめ（メモリ・スワップ・Rosetta）を一括変更 → gRPC FUSE だけ追加
  （`FileSharingTypeMac=grpcfuse`、`~/.bmb-docker-settings` に `FileSharingTypeMac=virtiofs` が追記）→
  gRPC FUSE だけ元に戻す → キャンセル（変化なし）→ 全部元に戻す（保存ファイルが消え、設定の値が最初と一致）。
  `test_share_folder`: exFAT でも止まらず、VirtioFS なら切り替えの案内、gRPC FUSE なら
  「gRPC FUSE です」と出る。APFS では何も出ない。macOS 実機では未確認。
- `.wslconfig` の編集（`common.ps1` の `Set-WslConfig` / `Restore-WslConfig` /
  `Read-WslConfig` を Linux 上の PowerShell 7 で実行）: 新規作成とその取り消し
  （ファイルが削除される）。`[boot]`、`[experimental]`、コメントアウトされたキー、
  空白入りの `memory = 4GB`、重複した `memory=` 行を含む既存ファイル - 他の行は
  保持され、重複はまとめられ、2 回目の実行では何も変わらず、元に戻すとバイト単位で
  復元される。`[wsl2]` のない UTF-16 のファイルは読み込まれ、BOM なし UTF-8 で
  書き直される。
- macOS のスクリプトはすべて、macOS 標準の **bash 3.2** でパースできる。
- すべての `.sh` で `shellcheck` の指摘なし。
- `.bat` は Shift-JIS + CRLF、`.ps1` は BOM 付き UTF-8、`.command` と `.sh` は
  BOM なし UTF-8 で実行ビットが立っている。
- macOS のスクリプトを実行したとき日本語メッセージが正しく表示される
  （Linux 上で UTF-8 で確認。Windows のコードページについては後述）。
- 実イメージでの起動フロー: コンテナが起動し、HEALTHCHECK をポーリングし、
  公開ポートで noVNC が応答し、共有フォルダが双方から読み書きできる
  （`uid 1000` が `brain` と一致）。
- 再接続: コンテナが既に動いている場合は何も作り直さず、ブラウザを開き直す。
- 停止フロー: コンテナを停止・削除し、その後 Docker を終了するか尋ねる。
- 何も動いていないときの停止: その旨を表示して正常終了する。
- 環境チェック: レポートは色コードなしのプレーン ASCII で書かれる。Docker VM の
  CPU / メモリ / ディスクとイメージの有無を検出する。
- パスのチェック: 非 ASCII（例: `E:\脳画像\share`）とクラウドフォルダ
  （`OneDrive`、`Dropbox` など）を検出する。単に "box" を含むだけのフォルダ名
  （`Inbox`、`Sandbox`、`VirtualBox`）は検出しない。

## 実機で確認済み（2026-09-23）

- **Windows**: `0_Check_Environment`（エンコーディング修正後の `[WSL2]` セクション、
  エンジン停止時に Docker Desktop を起動する動作を含む）と起動 / 停止フローが
  意図どおり動く。日本語も正しく表示される。
- **macOS（Intel）**: 同上（`.command` ランチャー経由）。
- NTFS の外付けドライブ上の共有フォルダ: コンテナ**内で** `git clone`、`git pull`、
  `git status` がすべて動くので、2025 年の回避策（git 用に別途 WSL を入れる）は
  不要になった。

以下はまだ確認が必要な項目。配布用 zip、Apple Silicon、あるいは意図的に壊した
条件が必要なもの。

## Windows - 実機が必要

- [ ] 外付け SSD について `Get-Volume` が **NTFS** と報告し、exFAT のドライブは
      再フォーマットを促すメッセージで拒否される。
- [ ] `FolderBrowserDialog` が STA エラーなしで開く（PowerShell 5.1）。
- [ ] 空白を含むパス（例: `E:\MRI Data\share`）が正しくマウントされる。
- [ ] Edge が `--app` モード（タブバーなし）で開く。
- [ ] `3_Stop_Lin4Neuro` から Docker Desktop を終了すると WSL2 VM が実際に止まる
      （`wsl -l -v` で `docker-desktop` が Stopped と表示される）。現在はまず
      `docker desktop stop`（Docker Desktop 4.37 以降）を試すので、インストール
      されているバージョンにこのコマンドがあることを確認する。
- [ ] RAM 8 GB または 12 GB、`.wslconfig` なしの PC での `4_Configure_WSL`:
      memory 4 -> 4 / 6 -> 6 GB、swap 2 -> 8 / 3 -> 8 GB を提案し、ファイルを
      書き込み、WSL と Docker Desktop を再起動し、その後 `docker info` が約 4 / 6 GB
      と報告する。`0_Check_Environment` は RAM についてだけ警告し、Docker の
      メモリについては警告しない。「元の設定に戻す」でファイルが削除される。
- [ ] `4_Configure_WSL` のメニューが 3 項目とも常に出て、文字やボタンが切れない
      （画面の拡大率 150 % でも）。ウィンドウがコンソールの後ろに隠れない。
- [ ] 「メモリの量を変える」で選んだ量が、再起動後の `docker info` に反映される。続けて
      別の量に変えられ、「元の設定に戻す」で最初の `.wslconfig` に戻る。
- [ ] 他の設定（例: `[boot] systemd=true`、`networkingMode=mirrored`）を含む既存の
      `.wslconfig` で同じことをする: それらの設定は残り、元に戻すと
      `.wslconfig.bmb-backup` からバイト単位で復元される。
- [ ] デフォルト設定の 16 GB の PC: memory は 8 GB のまま、swap 4 -> 8 GB。
      32 GB: 16 -> 24 GB。64 GB: memory は 32 GB のまま、swap 16 GB も維持され、
      変更は提案されない。
- [ ] Lin4Neuro 起動中は `4_Configure_WSL` が拒否し、`3_Stop_Lin4Neuro` を案内する。
      Ubuntu の WSL ディストリビューションを開いている場合は再起動の警告が出て、
      そのディストリビューションが停止される。
- [ ] Docker Desktop が起動していなかったときの `4_Configure_WSL`: WSL はシャット
      ダウンされ、Docker Desktop は起動**されない**。
- [ ] Hyper-V バックエンド（Windows Pro、"Use WSL 2 based engine" オフ）:
      スクリプトは Settings -> Resources -> Advanced を案内し、何も変更しない。
- [ ] Windows PowerShell 5.1 での `0_Check_Environment` の `[WSL2]` セクション:
      ディストリビューション名が正しく比較される（Docker 起動中は
      `docker-desktop (running)`）。以前は 5.1 で `wsl -l -q` の出力先頭の BOM が
      残っていた。ディストリビューションが 1 つもない場合は、文字化けした
      メッセージではなく `none installed` と表示される。
- [ ] `INSTALL_windows.md` の PowerShell ワンライナーをクリーンな PC の Windows
      PowerShell 5.1 に貼り付けると、`%USERPROFILE%\bmb-2027-launcher-windows` が
      作成されてエクスプローラーで開く。8 つの `.bat` がダブルクリックで
      **SmartScreen や「ファイルを開く - セキュリティの警告」が出ずに**実行できる。
      Windows 10 と Windows 11 で確認し、手元にあれば Smart App Control を有効に
      した Windows 11 でも確認する。
- [ ] インストールされたファイルに対して
      `Get-Item ...\0_Check_Environment.bat -Stream *` を実行すると `:$DATA` だけが
      表示され、`Zone.Identifier` がない。
- [ ] ワンライナーをもう一度実行するとランチャーが上書きされ、
      `bmb_check_result.txt` は残る。
- [ ] URL が誤っている場合、ワンライナーは curl のエラーを表示し、エクスプローラーを
      開か**ない**。
- [ ] ユーザー名に日本語や空白を含む場合でも、ワンライナーと `.bat` が動く。
- [ ] 代替手順: ブラウザでダウンロードした zip も「ブロックの解除」をすれば動く。
- [ ] `bmb-2027-launcher-windows.zip` をエクスプローラーの「すべて展開」で展開すると、
      8 つの `.bat` と `lib` を含む `bmb-2027-launcher-windows` フォルダが 1 つだけ
      でき、その中に同名のフォルダが二重に**できない**。
- [ ] `.bat` のウィンドウタイトルに日本語が正しく表示される（Shift-JIS + CP932）。
- [ ] コンソールのコードページが 932 でない環境（例: 英語版 Windows）で確認する -
      `.bat` の文字が化ける場合、影響するのは代替メッセージだけだが、wiki に
      記載しておく。

## macOS - 実機が必要

- [ ] `INSTALL_macos.md` のワンライナーをクリーンな Mac のターミナルに貼り付けると、
      `~/bmb-2027-launcher-macos` が作成されて Finder で開く。7 つの `.command` が
      ダブルクリックで **Gatekeeper の確認なしに**実行できる（macOS 15 Sequoia 以降）。
- [ ] ワンライナーをもう一度実行するとランチャーが上書きされ、
      `bmb_check_result.txt` は残る。
- [ ] 代替手順: Safari でダウンロードし Finder で展開した tar.gz はブロックされ、
      `INSTALL_macos.md` にある `xattr -dr com.apple.quarantine` の行を実行すると
      動く。
- [ ] `/Volumes/...` 以下の外付けドライブ上のフォルダが中身ごとマウントされる
      （Docker Desktop のファイル共有）。
- [ ] exFAT（と NTFS、FAT32）の外付けドライブのフォルダを選ぶと止まらずに起動し、
      ターミナルに「共有フォルダのドライブは exFAT 形式です」と、gRPC FUSE への
      切り替えの案内が出る（gRPC FUSE に切り替え済みなら「gRPC FUSE です」）。
      APFS と Mac OS 拡張のドライブ、内蔵ディスク（`~/`）のフォルダでは何も出ない。
- [ ] `0_Check_Environment` の「[外付けドライブ]」に各ドライブの形式が出て、
      exFAT のドライブには【注意】が付く。gRPC FUSE に切り替え済みなら【注意】ではなく
      「共有フォルダに使えます」の行になる。
- [ ] `4_Configure_Docker` のメニューに「おすすめの設定にする」「メモリの量を変える」
      「Rosetta を有効にする」「ファイル共有の方式を変える」「元の設定に戻す」が
      常に出る。設定済みの項目には「設定済み」と出て、選ぶとその旨を表示してメニューに戻る。
      「ファイル共有の方式を変える」には exFAT の説明が付き、exFAT のドライブを
      つないでいると「接続中: ...」と出る。長い項目名が途中で切れずに読める。
- [ ] 「メモリの量を変える」で量を選ぶと、その値が GUI と `docker info` に反映される。
      続けて別の量に変えられる（元に戻す動作にはならない）。
- [ ] macOS 26.6 以降 + exFAT: gRPC FUSE を選ぶと `settings-store.json` の
      `FileSharingTypeMac` が `grpcfuse` になり、Docker Desktop が再起動する。
      Settings → General の表示も gRPC FUSE になる。その後 exFAT の共有フォルダで
      `touch t; echo 1 > t` と `bet -B` が通る。BMB のステップ（`bmb_1x` など）を
      1 つ流して、VirtioFS + APFS と比べた所要時間を記録する。
- [ ] 「元の設定に戻す」で、ランチャーで変更した項目がすべて最初の値に戻り、
      `~/.bmb-docker-settings` が消える。
- [ ] メニューの「キャンセル」で何も変わらずに終わる。次の画面の「戻る」でメニューに戻る。
- [ ] 変更後の再起動で「反映されていない項目があります」が出ない（出たら、
      `settings-store.json` の値と `docker info` のメモリを記録する）。
- [ ] Apple Silicon: イメージがエミュレーションで動く。
      "Use Rosetta for x86_64/amd64 emulation" の有無で速度を記録する。
- [ ] ダウンロード中ずっと `caffeinate` で Mac がスリープしない。
- [ ] Chrome または Edge が `--app` モードで開く。どちらも入っていない場合は
      Safari で普通に URL が開く。
- [ ] `osascript -l JavaScript lib/docker_settings.js get "<settings-store.json>"`
      で値が表示され、ファイルの内容（MemoryMiB、SwapMiB、UseVirtualizationFrameworkRosetta）と
      一致する。書き込み（`set`）は `4_Configure_Docker` で確認する。
- [ ] Rosetta オフ・メモリがデフォルトの Apple Silicon Mac での
      `4_Configure_Docker` の「おすすめの設定にする」: memory / swap / Rosetta を変更し、Docker Desktop
      を終了して書き込み、再起動する。Settings -> Resources と General に新しい値が
      表示され、`docker info` がそのメモリを報告し、`0_Check_Environment` が警告
      しなくなる。「元の設定に戻す」の実行後は GUI に元の値が表示される。
- [ ] `SwapMiB=4096` が受け付けられる（スライダーの最大値と想定）。8 GB の Mac で
      `MemoryMiB=8192` が受け付けられる。
- [ ] Intel Mac: Rosetta の項目は出ず、「おすすめ」は memory / swap のみ。
- [ ] Docker Desktop を新規インストールした Mac で、仮想ディスク上限の既定値
      （`settings-store.json` の `DiskSizeMiB` と GUI の表示）を記録する。wiki
      （02_2_macOS_Docker.md「Docker Desktop の設定」）に書いた
      Settings -> Resources -> Advanced -> Virtual disk limit の場所と表記が
      実際の画面と一致すること、100 GB に増やした後 `0_Check_Environment` の
      「Docker が使えるディスク容量」が増えていることを確認する。
- [ ] Lin4Neuro 起動中は `4_Configure_Docker` が拒否する。
- [ ] 変更後に起動した Docker Desktop が編集したキーをリセットしない
      （つまり、起動時に本当に `settings-store.json` を読んでいる）。
- [ ] `3_Stop_Lin4Neuro` で「Docker Desktop を終了: はい」を選ぶと Docker Desktop が
      終了し（`docker desktop stop`、だめなら
      `osascript -e 'quit app id "com.docker.docker"'` にフォールバック）、
      「まだ動いています」ではなく「終了しました」と表示される。

## 2_Use_Terminal - 実機が必要

- [ ] Lin4Neuro が起動していないとき: 「先に 2_Start_Lin4Neuro を実行」と出て終わる
      (Docker が止まっているときも同じ)。
- [ ] 起動中: プロンプトが `brain@...:~/share` で、`which recon-all fslmaths wb_command`
      が desktop の端末と同じ結果になる（`HCPPIPEDIR` は `bmb_*.sh` などが設定するので、空でよい）。
- [ ] `fsleyes &` の窓が noVNC のデスクトップに出る (`DISPLAY=:1`)。
- [ ] GPU 版の起動中: シェルで `nvidia-smi` が GPU を表示する。
- [ ] `exit` で閉じても Lin4Neuro は止まらない。
- [ ] 2 つ目を開くと同じ画面がそちらに移り、1 つ目は `[detached ...]` と出て終わる (tmux の `-A -D`)。
- [ ] マウスホイールで過去の出力をさかのぼれる。文字の選択は Windows / Linux は Shift、
      macOS の Terminal.app は fn を押しながらドラッグ (コピーして貼り付けられること)。
- [ ] tmux のない古いイメージでは「イメージが古いため」と出て終わる。
- [ ] シェルを開いたまま `3_Stop_Lin4Neuro`: シェルが終わり「Lin4Neuro が終了したため」と出る。
- [ ] ウィンドウを閉じても (docker クライアントに SIGHUP) フォアグラウンドのジョブは動き続け、
      `2_Use_Terminal` をもう一度開くと同じ画面に戻る。
- [ ] 同じことを Docker Desktop (Windows / macOS) で確認する。
- [ ] Windows Terminal がある Windows 10: wt の新しいウィンドウで開き、元のコンソールは閉じる。
- [ ] Windows Terminal がない Windows 10 (conhost): そのまま動く。Tab 補完・色・
      Ctrl+C・ウィンドウサイズの変更 (`tput cols`) が効く。
- [ ] Windows: 日本語のファイル名 (`touch 日本語.txt; ls`) と日本語の出力が化けない
      (`chcp 65001`)。
- [ ] Windows: ランチャーのフォルダのパスに空白・日本語があっても wt 経由で起動できる。
- [ ] macOS: Terminal.app で開き、`exit` のあと「このウィンドウは閉じてかまいません」と出る。

## 9_Update_launcher - 実機が必要

`VERSION.txt` の `version:` を古い日付（例: `2026.01.01`）に書き換えると、公開中の版への
更新を試せる。公開中の版にも `9_Update_launcher` が入っている必要がある。

- [ ] Windows（PowerShell 5.1）と macOS: 古い版から更新すると、確認のダイアログの後に
      ファイルが置き換わり、`README.txt` とタイトルの版が新しくなる。
- [ ] Windows: `.bat` 自身も置き換わる更新で、終了時に「バッチ ファイルが見つかりません」
      などのエラーが出ずにウィンドウが閉じる。
- [ ] Windows: 更新後の `.bat` が SmartScreen の警告なしに動く。macOS: 更新後の
      `.command` が Gatekeeper の確認なしに動き、実行ビットが付いている。
- [ ] もう一度実行すると「ランチャーは最新です」と表示される。
- [ ] ダイアログで「いいえ」（macOS は No）を選ぶと、何も変わらない。
- [ ] ネットワークなしで実行すると、変更していない旨を表示して終わる。
- [ ] `bmb_check_result.txt` や、参加者がフォルダに置いたファイルが残る。
- [ ] Windows: ユーザー名に日本語や空白を含む場合でも更新できる。

## 両プラットフォーム共通

- [ ] `2_Start_Lin4Neuro` を続けて 2 回実行する: 2 回目は 2 つ目のコンテナを作らず
      再接続する。
- [ ] 外部からコンテナを削除（`docker rm -f bmb`）してから再び起動する:
      残骸が片付けられる。
- [ ] BMB（ポート 6801）と ABiS（ポート 6080）を同時に起動する: 両方のデスクトップが
      開く。片方を `3_Stop_Lin4Neuro` で止めても、もう一方は動き続け、Docker Desktop の
      終了は尋ねられない（Windows、macOS）。残りも止めると、終了を尋ねられる。
- [ ] ポート 6801 を別のプログラムで使用中にして起動する: エラーダイアログに
      そのポートが示される。
- [ ] 外付けドライブを選んだ後に取り外す: 空の共有フォルダができるのではなく、
      失敗がはっきり報告される。
- [ ] デスクトップ内でのチュートリアル全体のスモークテスト: FSLeyes、Freeview、
      wb_view、RStudio、`bet -B`、短い `recon-all -autorecon1`（共有フォルダに FreeSurfer の
      `license.txt` が必要）。
- [ ] イメージが既にあり Docker Hub 側も変わっていない状態で `1_Download_Image`:
      pull が実行され、結果は「イメージは最新版です」となり、削除の提案は出ない。
- [ ] 同じタグで再ビルドしたイメージを push してから `1_Download_Image` を実行する:
      変更されたレイヤーだけがダウンロードされ、前のビルドを削除するか尋ねられる。
      1 回目は断り（`<none>` のイメージが残る）、次に承諾する（`docker images -a` に
      表示されなくなる。Docker 29 は `-a` がないとタグなしのイメージを表示しない）。
- [ ] 同じことを `2_Start_Lin4Neuro` 起動中に行う: 前のビルドの削除は失敗し、
      先に Lin4Neuro を停止するようメッセージが出る。
- [ ] ネットワークなし・イメージありの状態で `1_Download_Image`: メッセージは
      「更新は確認できませんでしたが、イメージは〜にあります」、終了コードは 0 で、`2_Start_Lin4Neuro` は
      引き続き動く。
- [ ] Docker Desktop をちょうど 8 GB に設定する: `0_Check_Environment` は
      「7.9 GB」（または VM が報告する値）と表示し、メモリについて警告**しない**。
      7 GB ではまだ警告する。
- [ ] ディスク使用量の実測（Windows と Mac のそれぞれ）: イメージがない状態から
      `1_Download_Image` を実行し、実行前・ダウンロード中（最大時）・完了後の
      本体ディスクの空きと `docker system df` を記録する。Web の見積もり
      （約 35〜50 GB。containerd image store では大きいほう。Docker Desktop が別に約 3 GB）
      と比べ、最大時でも `MinFreeDiskGB` / `MIN_FREE_DISK_GB`（100 GB）の範囲に
      収まることを確認する。containerd image store（Docker Desktop 4.34 以降の
      新規インストールの既定）を使っているかどうかもあわせて記録する
      （`docker info` の Storage Driver / driver-type）。
- [ ] RAM 64 GB の PC で `.wslconfig` なし（WSL の既定で約 31.3 GB）:
      `0_Check_Environment` がメモリについて警告**しない**（以前は
      「31.3 GB しかありません」と出ていた。判定は 8 GB 以上で OK、RAM 16 GB
      未満の PC では `4_Configure_WSL` / `4_Configure_Docker` の目標値以上で OK）。
