# あしあと

ふたりの記念日・思い出アルバム・全国制覇・やりたいことを記録する、スマホ用のWebアプリ（PWA）です。
データと写真は Supabase に保存され、ふたりのスマホで共有されます。

## はじめの準備（1回だけ）
1. https://supabase.com でアカウントを作り、New project を作る（Free プランで OK）
2. 左メニュー「SQL Editor」で `setup.sql` の中身を全部貼り付けて「Run」
3. 「Authentication」→「Sign In / Providers」→「Email」で **Confirm email をオフ** にする（確認メールなしで登録できるようにする）
4. 「Project Settings」→「API Keys」で Project URL と Publishable key をコピーし、`config.js` に書く
5. GitHub Pages で公開し、ふたりのスマホでそれぞれ開いて「ホーム画面に追加」

## ふたりで使う
- それぞれメールアドレスとパスワードで登録・ログイン
- 一人が「スペースを作る」→ 表示された 6 文字の招待コードを相手に伝える
- もう一人は「招待コード」に入れて参加

## 注意
- Supabase の Free プランは、1週間まったく使われないと一時停止します。止まったら Supabase の管理画面から再開できます。
- 写真は合計 1GB まで（1枚あたり約 200〜400KB に縮小して保存）

地図データ：国土地理院「地球地図日本」（jpn-atlas より加工）
