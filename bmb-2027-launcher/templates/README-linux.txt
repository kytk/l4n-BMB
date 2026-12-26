BMB Lin4Neuro ランチャー (Linux)
========================================

  版       : @VERSION@
  作成日時 : @BUILT@
  イメージ : @IMAGE@

■ 使い方 (ターミナルで実行します)

  bash 0_Check_Environment.sh   最初に、PC が条件を満たしているか確認する
                                (GPU が使えるかも確認します)
  bash 1_Download_Image.sh      解析環境をダウンロード・更新する (約 16 GB)
  bash 2_Start_Lin4Neuro_GPU.sh [共有フォルダ]
                                解析環境を GPU 版で起動する (NVIDIA の GPU があるとき)
  bash 2_Start_Lin4Neuro_CPU.sh [共有フォルダ]
                                解析環境を CPU 版で起動する (GPU がないとき)
  bash 2_Use_Terminal.sh        解析環境の起動中に、コンテナの中のシェルを開く
  bash 3_Stop_Lin4Neuro.sh      解析環境を終了する

  GPU 版には NVIDIA のドライバ (R570 以上) と NVIDIA Container Toolkit が必要です。
  lib フォルダの中のスクリプトは直接実行しないでください。

  2_Use_Terminal で開いたターミナルを閉じても、実行中のコマンドは続きます。
  もう一度 2_Use_Terminal を実行すると、同じ画面に戻れます。
  (3_Stop_Lin4Neuro を実行すると、実行中のコマンドも止まります)

■ ランチャーを新しくするには

  入手したときと同じ 1 行のコマンドを、もう一度ターミナルで実行してください。
  ファイルが上書きされ、この README.txt の「版」が新しくなります。
  配布しているページ:
  @URL@

■ うまくいかないとき

  0_Check_Environment.sh を実行し、できあがった
  bmb_check_result.txt をチュートリアルのチャットに送ってください。
  ランチャーの版もその中に書かれています。
