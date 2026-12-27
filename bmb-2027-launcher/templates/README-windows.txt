BMB Lin4Neuro ランチャー (Windows)
========================================

  版       : @VERSION@
  作成日時 : @BUILT@
  イメージ : @IMAGE@

■ 使い方 (ファイルをダブルクリックします)

  0_Check_Environment.bat  講習の前に、パソコンが条件を満たしているか確認する
  1_Download_Image.bat     講習の前に、解析環境をダウンロードする (約 16 GB)
  2_Start_Lin4Neuro_GPU.bat
                           解析環境を GPU 版で起動する (NVIDIA の GPU があるとき)
  2_Start_Lin4Neuro_CPU.bat
                           解析環境を CPU 版で起動する (GPU がないとき)
  2_Use_Terminal.bat       解析環境の起動中に、コマンドで作業するための
                           ターミナルを開く
  3_Stop_Lin4Neuro.bat     講習のたびに、解析環境を終了する
  4_Configure_WSL.bat      環境チェックで「メモリが足りない」と出たときに、
                           Docker が使えるメモリの量をメニューから変更する
                           (「元の設定に戻す」もメニューにあります)
  9_Update_launcher.bat    ランチャー自体を新しい版に更新する

  lib フォルダの中身は直接開かないでください。

  2_Use_Terminal で開いたターミナルを閉じても、実行中のコマンドは続きます。
  もう一度 2_Use_Terminal を実行すると、同じ画面に戻れます。
  (3_Stop_Lin4Neuro を実行すると、実行中のコマンドも止まります)

■ FreeSurfer のライセンス

  recon-all などの FreeSurfer のコマンドを使うには、ライセンスファイルが
  必要です。次のページで登録し (無料)、届いた license.txt を共有フォルダの
  直下に置いてください。
  https://surfer.nmr.mgh.harvard.edu/registration.html
  ファイル名が license.txt.txt になっていないか確認してください。

■ ランチャーを新しくするには

  9_Update_launcher.bat を実行してください。新しい版があれば、確認の
  うえで更新し、この README.txt の「版」も新しくなります。
  うまくいかないときは、入手したときと同じ 1 行のコマンドを、もう一度
  PowerShell で実行してください。
  配布しているページ:
  @URL@

■ うまくいかないとき

  0_Check_Environment.bat を実行し、できあがった
  bmb_check_result.txt を筑波大学の根本清貴先生
  (kiyotaka_at_nemotos.net) に送ってください。
  ランチャーの版もその中に書かれています。
