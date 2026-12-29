ENV["APP_ENV"] = "test"
ENV["POYBOX_DATABASE"] ||= ":memory:"

require_relative "../config/environment"
require "minitest/autorun"

class MarkdownTest < Minitest::Test
  def html(text) = Markdown.to_html(text)

  def test_renders_markdown
    assert_equal "<h1>見出し</h1>\n", html("# 見出し")
    assert_includes html("| a |\n|---|\n| 1 |"), "<td>1</td>"
    assert_includes html("- [x] 済"), 'type="checkbox"'
    assert_includes html("~~消す~~"), "<del>消す</del>"
    assert_includes html("https://example.com"), '<a href="https://example.com">'
    assert_includes html("一行目\n二行目"), "一行目<br />"
    assert_includes html("これは**「強調」**です"), "<strong>「強調」</strong>"
    assert_equal "", html("")
  end

  def test_raw_html_is_shown_as_text
    ["<script>alert(1)</script>", "文中の <img src=x onerror=alert(1)>", "<div onclick=x>\n</div>"].each do |text|
      refute_match(/<(script|img|div)/, html(text))
    end
    assert_includes html("```\n<script>\n```"), "&lt;script&gt;"
  end

  def test_dangerous_urls_are_removed
    [
      "[x](javascript:alert(1))", "[x](JaVaScRiPt:alert(1))", "[x](&#106;avascript:alert(1))",
      "[x](java&#10;script:alert(1))", "[x](vbscript:x)", "[x](data:text/html,x)",
      "<javascript:alert(1)>", "![x](javascript:alert(1))", "[x][r]\n\n[r]: javascript:alert(1)"
    ].each do |text|
      refute_match(/(href|src)="\s*(javascript|vbscript|data):/i, html(text), text)
    end
  end

  def test_attributes_cannot_be_broken_out_of
    refute_match(/<[^>]*"\s*onmouseover=/, html('[x](/a "\" onmouseover=alert(1) x=\"")'))
    refute_match(/<[^>]*"\s*onmouseover=/, html("```\"onmouseover=alert(1)\nx\n```"))
  end
end
