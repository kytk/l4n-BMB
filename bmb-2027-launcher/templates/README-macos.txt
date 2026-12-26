BMB Lin4Neuro ランチャー (macOS)
========================================

  版       : @VERSION@
  作成日時 : @BUILT@
  イメージ : @IMAGE@

■ 使い方 (ファイルをダブルクリックします)

  0_Check_Environment.command  講習の前に、Mac が条件を満たしているか確認する
  1_Download_Image.command     講習の前に、解析環境をダウンロードする (約 16 GB)
  2_Start_Lin4Neuro.command    講習のたびに、解析環境を起動する
  2_Use_Terminal.command       解析環境の起動中に、コマンドで作業するための
                               ターミナルを開く
  3_Stop_Lin4Neuro.command     講習のたびに、解析環境を終了する
  4_Configure_Docker.command   環境チェックで「メモリが足りない」「Rosetta が
                               使われていない」と出たときや、exFAT の外付け
                               ドライブを共有フォルダに使うときに、Docker の
                               設定を項目ごとに変更する (変更した項目は、もう
                               一度実行すると 1 つずつ元に戻せます)
  9_Update_launcher.command    ランチャー自体を新しい版に更新する

  lib フォルダの中身は直接開かないでください。

  2_Use_Terminal で開いたターミナルを閉じても、実行中のコマンドは続きます。
  もう一度 2_Use_Terminal を実行すると、同じ画面に戻れます。
  (3_Stop_Lin4Neuro を実行すると、実行中のコマンドも止まります)

■ FreeSurfer のライセンス

  recon-all などの FreeSurfer のコマンドを使うには、ライセンスファイルが
  必要です。次のページで登録し (無料)、届いた license.txt を共有フォルダの
  直下に置いてください。
  https://surfer.nmr.mgh.harvard.edu/registration.html

■ ランチャーを新しくするには

  9_Update_launcher.command を実行してください。新しい版があれば、確認の
  うえで更新し、この README.txt の「版」も新しくなります。
  うまくいかないときは、入手したときと同じ 1 行のコマンドを、もう一度
  ターミナルで実行してください。
  配布しているページ:
  @URL@

■ うまくいかないとき

  0_Check_Environment.command を実行し、できあがった
  bmb_check_result.txt を筑波大学の根本清貴先生
  (kiyotaka_at_nemotos.net) に送ってください。
  ランチャーの版もその中に書かれています。
