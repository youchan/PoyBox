source "https://rubygems.org"

ruby file: ".ruby-version"

gem "sinatra", "~> 4.2"
gem "puma", "~> 8.0"
gem "rackup", "~> 2.3"
gem "rake", "~> 13.4"

gem "activerecord", "~> 8.1", require: "active_record"
gem "sqlite3", "~> 2.10"

# Markdown → HTML（Rust の comrak を使う。対応環境ならビルド済みの gem が入る）
gem "commonmarker", "~> 3.1"

# Ruby で書くブラウザ側アプリ（PicoRuby.wasm）。破壊的変更が続いているのでバージョンを固定する。
# gem の依存に rails が入っているので bundle には含まれるが、PoyBox では読み込まない。
gem "funicular", "0.6.0"

group :test do
  gem "minitest", "~> 6.0"
  gem "rack-test", "~> 2.2"
end
