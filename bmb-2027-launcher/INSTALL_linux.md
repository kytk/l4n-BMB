# BMB Lin4Neuro ランチャーの入手方法（Linux）

Linux 版はターミナルで使います（ダイアログは出ません）。
Docker Engine（Docker Desktop ではなく）がインストールされ、
自分のユーザーが `docker` グループに入っていることが前提です。

## 手順

1. **ターミナルで次の 1 行を実行します。**

   ```
   set -o pipefail; curl -fsSL https://REPLACE-ME/bmb-2027-launcher/bmb-2027-launcher-linux.tar.gz | tar xz -C ~ && cd ~/bmb-2027-launcher-linux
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

## ランチャーを新しくするとき

同じ 1 行をもう一度実行してください。ランチャーのファイルが上書きされます。
`bmb_check_result.txt`（環境チェックの結果）はそのまま残ります。
