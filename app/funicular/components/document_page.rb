# ドキュメント1件の表示と編集。ふだんは Markdown を HTML で表示し、「編集」でフォームに切り替わる。
class DocumentPage < Funicular::Component
  def initialize_state
    { saved: nil, draft: nil, directories: [], editing: false, errors: nil, message: nil }
  end

  def component_mounted
    load_document { |document| patch(saved: saved_values(document)) }
  end

  # id だけが変わるとページは作り直されない。保存で id が変わったときは、もう新しい内容を持っている
  def component_updated(prev_props, _prev_state)
    return if prev_props[:id] == props[:id] || (state[:saved] && @document.id == props[:id])

    patch(saved: nil, editing: false, errors: nil, message: nil)
    component_mounted
  end

  def load_document
    Document.find(props[:id]) do |document, error|
      if document
        @document = document
        yield document
      else
        patch(message: error.to_s)
      end
    end
  end

  # サーバに保存されている内容。@document は保存に失敗した入力も持つので、表示にはこちらを使う
  def saved_values(document)
    { title: document.title, directory: document.directory, body: document.body, html: document.body_html }
  end

  def handle_edit(_event)
    # 表示したあとにエディタで変えられているかもしれないので、読み直してから編集を始める
    load_document do |document|
      saved = saved_values(document)
      draft = { title: saved[:title], directory: saved[:directory], body: saved[:body] }
      patch(saved: saved, editing: true, draft: draft, errors: nil, message: nil)
    end
    # 入力候補に使うだけなので、読み込めなくても編集はそのまま続けられる
    Document.all { |documents, _error| patch(directories: Document.directories(documents)) if documents }
  end

  def handle_cancel(_event)
    patch(editing: false, errors: nil, message: nil)
  end

  def handle_update(attributes)
    @document.update(attributes) do |document, error|
      if document
        patch(saved: saved_values(document), editing: false, errors: nil, message: "保存しました")
        # タイトルやディレクトリを変えると id も変わるので、URL を合わせる
        Funicular.router.navigate(routes.document_path(id: document.id)) unless document.id == props[:id]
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
      if state[:saved]
        state[:editing] ? render_form : render_document
      end
      div(role: "status") { state[:message].to_s }
    end
  end

  def render_document
    article do
      h1 { state[:saved][:title] }
      component(DirectoryPath, directory: state[:saved][:directory]) unless state[:saved][:directory].empty?
      component(MarkdownBody, html: state[:saved][:html])
      div(class: "actions") do
        button(type: "button", onclick: :handle_edit) { "編集" }
        button(type: "button", onclick: :handle_destroy) { "削除" }
      end
    end
  end

  def render_form
    component(DirectoryOptions, id: "directories", directories: state[:directories])
    form_for(:draft, on_submit: :handle_update) do |f|
      f.text_field(:title, "aria-label": "タイトル", autocomplete: "off")
      f.text_field(:directory, placeholder: "ディレクトリ（なくてもOK）", "aria-label": "ディレクトリ",
                               list: "directories", autocomplete: "off")
      f.textarea(:body, "aria-label": "本文", rows: 20)
      div(class: "actions") do
        f.submit("保存")
        button(type: "button", onclick: :handle_cancel) { "キャンセル" }
      end
    end
  end
end
