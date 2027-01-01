# トップページ。上のフォームからぽいっと放り込むと、下の一覧に増える。
# 一覧にはディレクトリの有無に関係なく全部並び、/?directory=仕事 でそのディレクトリに絞り込む。
class DocumentList < Funicular::Component
  def initialize_state
    { documents: nil, draft: blank_draft, draft_number: 0, errors: nil, message: nil }
  end

  def component_mounted
    Document.all do |documents, error|
      error ? patch(message: error.to_s) : patch(documents: documents)
    end
  end

  # 絞り込みを変えてもページは作り直されず、props だけが変わる。
  # 入力欄のディレクトリは、自分で書き換えていなければ新しい絞り込みに合わせる
  def component_updated(prev_props, _prev_state)
    previous = prev_props[:directory].to_s
    return if previous == current_directory
    return unless state[:draft][:directory] == previous

    patch(draft: state[:draft].merge(directory: current_directory))
  end

  def current_directory
    props[:directory].to_s
  end

  def blank_draft
    { title: "", directory: current_directory, body: "" }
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
        # 絞り込みの外に放り込んだときは、入れた先を開いて見えるようにする
        unless document.in_directory?(current_directory)
          Funicular.router.navigate(routes.root_path(directory: document.directory))
        end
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
        f.text_field(:directory, placeholder: "ディレクトリ（なくてもOK。例: 仕事/議事録）", "aria-label": "ディレクトリ",
                                 list: "directories", autocomplete: "off")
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

    directories = Document.directories(documents)
    component(DirectoryOptions, id: "directories", directories: directories)
    render_directories(documents, directories)

    ul(class: "documents") do
      documents.select { |document| document.in_directory?(current_directory) }.each do |document|
        li(key: document.id) do
          link_to(routes.document_path(id: document.id), class: "title") { document.title }
          component(DirectoryPath, directory: document.directory) unless document.directory.empty?
        end
      end
    end
  end

  # いまの場所と、そのひとつ下のディレクトリ
  def render_directories(documents, directories)
    depth = current_directory.split("/").length + 1
    prefix = current_directory.empty? ? "" : "#{current_directory}/"
    children = directories.select { |path| path.start_with?(prefix) && path.split("/").length == depth }
    return if children.empty? && current_directory.empty?

    nav(class: "directories", "aria-label": "ディレクトリ") do
      unless current_directory.empty?
        div do
          link_to(routes.root_path) { "すべて" }
          span { " / " }
          component(DirectoryPath, directory: current_directory)
        end
      end
      ul do
        children.each do |path|
          count = documents.count { |document| document.in_directory?(path) }
          li(key: path) do
            link_to(routes.root_path(directory: path)) { "📁 #{path.split("/").last} (#{count})" }
          end
        end
      end
    end
  end
end
