# サーバが変換した HTML（Document#body_html）を表示する。
#
# Funicular のタグは文字列を必ずテキストとして扱うので、ここだけ innerHTML に直接入れる。
# サーバで安全にした HTML 以外を渡さないこと。
# html が変わると Funicular がコンポーネントごと作り直すので、マウント時に入れるだけでいい。
class MarkdownBody < Funicular::Component
  def component_mounted
    refs[:content][:innerHTML] = props[:html].to_s
  end

  def render
    div(ref: :content, class: "markdown")
  end
end
