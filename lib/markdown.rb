# ドキュメントの Markdown を HTML に変換する。
#
# 本文はユーザー入力で、変換結果は innerHTML でそのまま画面に入る。安全にしているのは
# unsafe: false（javascript: などの危険な URL を消す）と escape: true（生の HTML を
# タグとして通さず、文字として表示する）の2つなので、変えるときは test/markdown_test.rb も見ること。
module Markdown
  RENDERER = Commonmarker.new(
    options: {
      render: {
        unsafe: false,
        escape: true,
        hardbreaks: true # 改行をそのまま改行として見せる
      },
      extension: {
        table: true,
        strikethrough: true,
        autolink: true,
        tasklist: true,
        cjk_friendly_emphasis: true # 「**強調**です」のように、空白なしで続く日本語でも強調が効く
      }
    }
  )

  def self.to_html(text)
    RENDERER.to_html(text)
  end
end
