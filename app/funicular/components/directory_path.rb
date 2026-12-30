# "仕事/議事録" を「仕事 / 議事録」と表示する。それぞれがそのディレクトリの一覧へのリンクになる。
class DirectoryPath < Funicular::Component
  def render
    span(class: "directory-path") do
      Document.directory_ancestors(props[:directory]).each_with_index do |path, index|
        span { " / " } if index > 0
        link_to(routes.root_path(directory: path)) { path.split("/").last }
      end
    end
  end
end
