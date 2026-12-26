# BMB Lin4Neuro ランチャーの入手方法（Linux）

Linux 版はターミナルで使います（ダイアログは出ません）。
Docker Engine（Docker Desktop ではなく）がインストールされ、
自分のユーザーが `docker` グループに入っていることが前提です。

## 手順

1. **ターミナルで次の 1 行を実行します。**

   ```
   set -o pipefail; curl -fsSL https://www.lin4neuro.net/bmb-2027-launcher/bmb-2027-launcher-linux.tar.gz | tar xz -C ~ && cd ~/bmb-2027-launcher-linux
   ```

   ホームフォルダに `bmb-2027-launcher-linux` フォルダができます。

2. **スクリプトを `bash` で実行して使います。**

   | ファイル | 使うとき |
   |---|---|
   | `bash 0_Check_Environment.sh` | 最初に、PC が条件を満たしているか確認する（GPU が使えるかも確認します） |
   | `bash 1_Download_Image.sh` | 最初に、解析環境をダウンロードする（約 16 GB）。更新するときも同じ |
   | `bash 2_Start_Lin4Neuro_GPU.sh [共有フォルダ]` | 解析のたびに、解析環境を GPU 版で起動する（NVIDIA の GPU があるとき） |
   | `bash 2_Start_Lin4Neuro_CPU.sh [共有フォルダ]` | 解析のたびに、解析環境を CPU 版で起動する（GPU がないとき） |
   | `bash 2_Use_Terminal.sh` | 解析環境の起動中に、コンテナの中のシェルを開く |
   | `bash 3_Stop_Lin4Neuro.sh` | 解析環境を終了する |
   | `bash 9_Update_launcher.sh` | ランチャー自体を新しい版に更新する |

   共有フォルダを省略すると、起動のときに入力を求められます。

   `2_Use_Terminal` で開いたターミナルを閉じても、実行中のコマンドは続きます。もう一度
   `2_Use_Terminal` を実行すると、同じ画面に戻れます。
   （`3_Stop_Lin4Neuro` を実行すると、実行中のコマンドも止まります。）

## GPU 版を使うには

次の 2 つが必要です。`0_Check_Environment.sh` の `[GPU]` の欄で確認できます。

- NVIDIA のドライバ（R570 以上）
- [NVIDIA Container Toolkit](https://docs.nvidia.com/datacenter/cloud-native/container-toolkit/latest/install-guide.html)。
  インストールしたあと、次を実行します:

  ```
  sudo nvidia-ctk runtime configure --runtime=docker
  sudo systemctl restart docker
  ```

## 注意

Lin4Neuro は起動のたびに、共有フォルダの中身の所有者を UID 1000 に変更します。
自分の UID が 1000 でない場合（`id -u` で確認）、共有フォルダのファイルを
自分のユーザーで編集できなくなります。共有フォルダには専用のフォルダ
（例: `~/bmb-share`）を使ってください。

## FreeSurfer のライセンス

`recon-all` などの FreeSurfer のコマンドを使うには、ライセンスファイルが必要です。
[FreeSurfer の登録ページ](https://surfer.nmr.mgh.harvard.edu/registration.html)で登録し（無料）、
届いた `license.txt` を**共有フォルダの直下**に置いてください。

## ランチャーを新しくするとき

`bash 9_Update_launcher.sh` を実行してください。公開されている最新の版を調べ、新しい版が
あれば、確認のうえで更新します。共有フォルダと解析環境（イメージ）は変更しません。
「解析環境も新しくなりました」と表示されたら、続けて `bash 1_Download_Image.sh` を実行してください。

フォルダに `9_Update_launcher.sh` がない場合（以前の版）や、更新がうまくいかない場合は、
入手したときと同じ 1 行をもう一度実行してください。ランチャーのファイルが上書きされます。
`bmb_check_result.txt`（環境チェックの結果）はそのまま残ります。
