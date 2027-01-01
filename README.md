# PoyBox

Cosense ライクなドキュメント管理ツール。Markdown のドキュメントをぽいぽいと放り込む。

- ドキュメント: `.md` ファイル
- サーバ: Sinatra。メタデータ用に ActiveRecord（SQLite）
- クライアント: [Funicular](https://github.com/picoruby/funicular)（PicoRuby.wasm）

## 動かす

Ruby 4.0.10 と Node.js（クライアントのコンパイルに使う）が必要。

```sh
bundle install
export POYBOX_DOCUMENTS=~/Documents/poybox   # ドキュメントの置き場所（必須。無ければ作る）
bundle exec rake db:migrate
bundle exec rackup
```

http://localhost:9292 を開く。`app/funicular/` を編集したら、リロードするだけで再コンパイルされる。
サーバ側のコードを編集したら、再起動が必要。`git pull` のあとは `bundle exec rake db:migrate` も実行する。

テストは `bundle exec rake test`。

## 構成

| 場所 | 役割 |
| --- | --- |
| `app/server.rb` | REST API、スキーマ、アセットの配信 |
| `app/models/document.rb` | サーバ側のモデル（ファイルの読み書き）と、クライアントに公開する属性 |
| `app/funicular/models/` | クライアント側のモデル（Object REST Mapper） |
| `app/funicular/components/` | 画面 |
| `app/funicular/initializer.rb` | スキーマの読み込みとルーティング |
| `lib/markdown.rb` | Markdown を安全な HTML に変換する（commonmarker） |
| `lib/funicular_bundle.rb` | `app/funicular/` を `app.mrb` にコンパイル |

クライアントの `Document` は、起動時に `/api/schema/document` から属性・エンドポイント・
バリデーションを受け取る。公開する属性は `Document::ATTRIBUTES` に書く。

## ドキュメントの保存

ドキュメントは1件ずつ、環境変数 `POYBOX_DOCUMENTS` のディレクトリに `.md` ファイルとして保存する。
ファイル名がタイトル、フォルダがディレクトリ、中身が本文になる。

```
$POYBOX_DOCUMENTS/買い物メモ.md
$POYBOX_DOCUMENTS/仕事/議事録/キックオフ.md
```

- エディタや Git でファイルを直接足したり変えたりしてもいい。画面を読み込み直すと反映される
- 同じディレクトリに同じタイトルは置けない
- ファイル名に使えない文字は置き換える（`/` は `／`、`\` は `＼`、先頭の `.` は `．`）
- タイトルは `.md` を足して255バイトまで。日本語だけなら84文字
- `.` で始まるファイルやフォルダ（`.git` など）と、シンボリックリンクは無視する
- タイトルやディレクトリを変えると、ファイルが移動して URL も変わる
- 更新日時はファイルの更新日時

DB（`db/*.sqlite3`、場所は `POYBOX_DATABASE` で変えられる）はメタデータ用で、いまは何も保存していない。
以前の `documents` テーブルは、`rake db:migrate` でファイルに書き出したあとも控えとして残る。

ディレクトリ（`directory`）は任意で、空文字なら指定なし。`仕事/議事録` のように `/` で区切ると階層になる。
一覧はドキュメントの `directory` から組み立てるので、空のフォルダは出ない。中身が無くなったフォルダは消える。
トップページにはディレクトリの有無に関係なく全部並び、`/?directory=仕事` でそのディレクトリ以下に絞り込む。

本文は Markdown のまま保存し、サーバが `body_html` に変換して返す。本文に書いた HTML タグは
実行されず、文字として表示される。

## まだ無いもの

- 認証。公開する前に必要
- 編集中にファイルが外で変わったときの検出。あとから保存したほうで上書きされる
- ドキュメント同士のリンク、検索
