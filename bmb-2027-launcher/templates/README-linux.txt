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
  bash 3_Stop_Lin4Neuro.sh      解析環境を終了する
  bash 5_Open_Terminal.sh       解析環境の起動中に、コンテナの中のシェルを開く

  GPU 版には NVIDIA のドライバ (R570 以上) と NVIDIA Container Toolkit が必要です。
  lib フォルダの中のスクリプトは直接実行しないでください。

  5_Open_Terminal で開いたターミナルを閉じると、実行中のコマンドの画面には
  戻れません。時間のかかる処理は次のように実行してください:
      nohup <コマンド> > log.txt 2>&1 &

■ ランチャーを新しくするには

  入手したときと同じ 1 行のコマンドを、もう一度ターミナルで実行してください。
  ファイルが上書きされ、この README.txt の「版」が新しくなります。
  配布しているページ:
  @URL@

■ うまくいかないとき

  0_Check_Environment.sh を実行し、できあがった
  bmb_check_result.txt をチュートリアルのチャットに送ってください。
  ランチャーの版もその中に書かれています。
