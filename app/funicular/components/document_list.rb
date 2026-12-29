# トップページ。上のフォームからぽいっと放り込むと、下の一覧に増える。
class DocumentList < Funicular::Component
  def initialize_state
    { documents: nil, draft: blank_draft, draft_number: 0, errors: nil, message: nil }
  end

  def component_mounted
    Document.all do |documents, error|
      error ? patch(message: error.to_s) : patch(documents: documents)
    end
  end

  def blank_draft
    { title: "", body: "" }
  end

  def handle_create(attributes)
    Document.create(attributes) do |document, error|
      if document
        patch(
          documents: [document] + (state[:documents] || []),
          draft: blank_draft,
          draft_number: state[:draft_number] + 1,
          errors: nil,
          message: nil
        )
      elsif error.is_a?(Funicular::Model::Errors)
        patch(errors: error)
      else
        patch(message: error.to_s)
      end
    end
  end

  def render
    div do
      # フォーカス中の入力欄は再描画で値が変わらないので、key を変えてフォームごと作り直す
      form_for(:draft, on_submit: :handle_create, key: "draft-#{state[:draft_number]}") do |f|
        f.text_field(:title, placeholder: "タイトル", "aria-label": "タイトル", autocomplete: "off")
        f.textarea(:body, placeholder: "Markdown で本文", "aria-label": "本文", rows: 6)
        f.submit("ぽいっ")
      end
      div(class: "error") { state[:message] } if state[:message]
      render_documents
    end
  end

  def render_documents
    documents = state[:documents]
    return if documents.nil?

    ul(class: "documents") do
      documents.each do |document|
        li(key: document.id) do
          link_to(routes.document_path(document)) { document.title }
        end
      end
    end
  end
end
