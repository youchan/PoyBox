# PoyBox

Cosense ライクなドキュメント管理ツール。Markdown のドキュメントをぽいぽいと放り込む。

- サーバ: Sinatra + ActiveRecord（SQLite）
- クライアント: [Funicular](https://github.com/picoruby/funicular)（PicoRuby.wasm）

## 動かす

Ruby 4.0.10 と Node.js（クライアントのコンパイルに使う）が必要。

```sh
bundle install
bundle exec rake db:migrate
bundle exec rackup
```

http://localhost:9292 を開く。`app/funicular/` を編集したら、リロードするだけで再コンパイルされる。
サーバ側のコードを編集したら、再起動が必要。

テストは `bundle exec rake test`。

## 構成

| 場所 | 役割 |
| --- | --- |
| `app/server.rb` | REST API、スキーマ、アセットの配信 |
| `app/models/document.rb` | サーバ側のモデルと、クライアントに公開する属性 |
| `app/funicular/models/` | クライアント側のモデル（Object REST Mapper） |
| `app/funicular/components/` | 画面 |
| `app/funicular/initializer.rb` | スキーマの読み込みとルーティング |
| `lib/funicular_bundle.rb` | `app/funicular/` を `app.mrb` にコンパイル |

クライアントの `Document` は、起動時に `/api/schema/document` から属性・エンドポイント・
バリデーションを受け取る。属性を増やすときは、マイグレーションと `Document::ATTRIBUTES` を変えればいい。

## まだ無いもの

- 認証。公開する前に必要
- Markdown の HTML 表示、リンク、検索
