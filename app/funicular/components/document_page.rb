# ドキュメント1件の表示と編集。
class DocumentPage < Funicular::Component
  def initialize_state
    { draft: nil, errors: nil, message: nil }
  end

  def component_mounted
    Document.find(props[:id]) do |document, error|
      if document
        @document = document
        patch(draft: { title: document.title, body: document.body })
      else
        patch(message: error.to_s)
      end
    end
  end

  def handle_update(attributes)
    @document.update(attributes) do |document, error|
      if document
        patch(errors: nil, message: "保存しました")
      elsif error.is_a?(Funicular::Model::Errors)
        patch(errors: error, message: nil)
      else
        patch(message: error.to_s)
      end
    end
  end

  def handle_destroy(_event)
    return unless Funicular.confirm("このドキュメントを削除しますか？")

    @document.destroy do |_result, error|
      error ? patch(message: error.to_s) : Funicular.router.navigate(routes.root_path)
    end
  end

  def render
    div do
      link_to(routes.root_path) { "← 一覧へ" }
      if state[:draft]
        form_for(:draft, on_submit: :handle_update) do |f|
          f.text_field(:title, "aria-label": "タイトル", autocomplete: "off")
          f.textarea(:body, "aria-label": "本文", rows: 20)
          f.submit("保存")
        end
        button(type: "button", onclick: :handle_destroy) { "削除" }
      end
      div(role: "status") { state[:message].to_s }
    end
  end
end
