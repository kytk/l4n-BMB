# BMB Lin4Neuro ランチャーの入手方法（macOS）

ランチャーは**ターミナルから入手してください**。ブラウザでダウンロードすると、
macOS のセキュリティ機能（Gatekeeper）によってランチャーを開くのに工夫がいるようになります。

## 手順

1. **ターミナルを開きます。**
   `command` + `space` で Spotlight を開き、「ターミナル」または `terminal` と
   入力して `return` を押します。

2. **次の 1 行をコピーしてターミナルに貼り付け、`return` を押します。**

   ```
   set -o pipefail; curl -fsSL https://www.lin4neuro.net/bmb-2027-launcher/bmb-2027-launcher-macos.tar.gz | tar xz -C ~ && open ~/bmb-2027-launcher-macos
   ```

   ホームフォルダに `bmb-2027-launcher-macos` フォルダができ、Finder で開きます。

3. **Finder に表示されたファイルをダブルクリックして使います。**

   | ファイル | 使うとき |
   |---|---|
   | `0_Check_Environment.command` | 講習の前に、PC が条件を満たしているか確認する |
   | `1_Download_Image.command` | 講習の前に、解析環境をダウンロードする（約 16 GB） |
   | `2_Start_Lin4Neuro.command` | 講習のたびに、解析環境を起動する |
   | `2_Use_Terminal.command` | 解析環境の起動中に、コマンドで作業するためのターミナルを開く |
   | `3_Stop_Lin4Neuro.command` | 講習のたびに、解析環境を終了する |
   | `4_Configure_Docker.command` | 環境チェックで「メモリが足りない」「Rosetta が使われていない」と出たときに、Docker の設定を変更する（もう一度実行すると元に戻せます） |
   | `9_Update_launcher.command` | ランチャー自体を新しい版に更新する |

   ターミナルはもう閉じてかまいません。

   `2_Use_Terminal` で開いたターミナルを閉じても、実行中のコマンドは続きます。もう一度
   `2_Use_Terminal` を実行すると、同じ画面に戻れます。
   （`3_Stop_Lin4Neuro` を実行すると、実行中のコマンドも止まります。）

**フォルダを見つけやすくするには**：Finder のサイドバーの「よく使う項目」に
`bmb-2027-launcher-macos` フォルダをドラッグしておくと便利です。

## 外付けドライブを共有フォルダに使うとき

データは大きいため、共有フォルダ（share）を外付けドライブに置く方も多いと思います。
exFAT 形式のドライブでは、macOS 26.6 以降で、解析の途中でファイルが作れない・上書きできない
ことがあります（例: FSL の `bet -B` で `cant open file`、`short read, file may be truncated`、
`echo 1 > ファイル名` で `No such file or directory` と表示される）。
Docker Desktop のファイル共有の方式（VirtioFS）と exFAT の組み合わせで起きる問題で、
次のどちらかで防げます。
ドライブの形式は `0_Check_Environment` の「[外付けドライブ]」の欄で確認できます。
APFS / Mac OS 拡張形式のドライブや、Mac の内蔵ディスクなら、この節の作業は不要です。

### 方法 1: Docker のファイル共有を gRPC FUSE に切り替える（おすすめ）

ドライブはそのまま使えます。共有フォルダの読み書きが少し遅くなります。

1. Lin4Neuro を起動している場合は、`3_Stop_Lin4Neuro` で終了します。
2. `4_Configure_Docker` をダブルクリックします。
3. 項目の一覧で「ファイル共有 : VirtioFS → gRPC FUSE」を選んで「次へ」を押し、
   確認で「Yes」を選びます。Docker Desktop が自動で再起動します。
   （ほかの項目はそのままにするなら、選択を外してください。）

元に戻すときは、`4_Configure_Docker` をもう一度実行し、
「ファイル共有を元に戻す」を選びます。
（Docker Desktop の Settings → General → 「Choose file sharing implementation」で
gRPC FUSE を選んでも同じです。）

方法 1 では `._` で始まるファイルは引き続き作られます。Lin4Neuro の中でフォルダが開けない
ときは、`._` で始まるファイルを削除してください。

### 方法 2: ドライブを APFS で初期化する

APFS では問題が起きず、`._` で始まるファイルも作られなくなります。

**初期化するとドライブの中身はすべて消えます。** 必要なファイルは先に別の場所へ
コピーしておいてください。

1. 「アプリケーション」→「ユーティリティ」→「ディスクユーティリティ」を開きます。
2. メニューの「表示」→「すべてのデバイスを表示」を選びます。
3. 左の一覧で、外付けドライブの**いちばん上の階層**（メーカー名などが表示されているもの）を選び、
   「消去」を押します。
4. 次のように設定して「消去」を押します。
   - 名前: 半角英数字（例: `BMB`）
   - フォーマット: **APFS**（「暗号化」や「大文字/小文字を区別」が付いていないもの）
   - 方式: **GUID パーティションマップ**
5. 終わったら、データをドライブにコピーし直します。

APFS 形式のドライブは Windows では読み書きできません。

## FreeSurfer のライセンス

`recon-all` などの FreeSurfer のコマンドを使うには、ライセンスファイルが必要です。
[FreeSurfer の登録ページ](https://surfer.nmr.mgh.harvard.edu/registration.html)で登録し（無料）、
届いた `license.txt` を**共有フォルダの直下**に置いてください。

## ランチャーを新しくするとき

`9_Update_launcher.command` をダブルクリックしてください。公開されている最新の版を調べ、新しい版が
あれば、確認のうえで更新します。共有フォルダと解析環境（イメージ）は変更しません。
「解析環境も新しくなりました」と表示されたら、続けて `1_Download_Image.command` を実行してください。

フォルダに `9_Update_launcher.command` がない場合（以前の版）や、更新がうまくいかない場合は、
入手したときと同じ 1 行をもう一度実行してください。ランチャーのファイルが上書きされます。
`bmb_check_result.txt`（環境チェックの結果）はそのまま残ります。

## うまくいかないとき

### 「開けません」「Apple は検証できませんでした」と表示される

ブラウザでダウンロードしたファイルを使っている可能性があります。
ターミナルで次の 1 行を実行してから、もう一度ダブルクリックしてください。

```
xattr -dr com.apple.quarantine ~/bmb-2027-launcher-macos
```

フォルダをホーム以外の場所（ダウンロード フォルダなど）に置いている場合は、
`~/bmb-2027-launcher-macos` の部分をそのフォルダに置き換えてください。
ターミナルに `xattr -dr com.apple.quarantine ` まで入力し（最後に半角スペース）、
Finder からフォルダをターミナルにドラッグすると、場所が自動で入力されます。

### `curl: (6) Could not resolve host` と表示される

インターネットにつながっていません。接続を確認してからもう一度実行してください。

### `The requested URL returned error: 404` と表示される

コマンドの一部が欠けている可能性があります。1 行全体をもう一度コピーして
貼り付けてください。それでも同じ表示が出る場合は、筑波大学の根本清貴先生 (kiyotaka_at_nemotos.net) に連絡してください。
