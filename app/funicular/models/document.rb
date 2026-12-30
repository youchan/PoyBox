# サーバの /api/documents に対応するクライアント側モデル（Object REST Mapper）。
# 属性・エンドポイント・バリデーションは /api/schema/document から読み込まれる。
class Document < Funicular::Model
  # "仕事/議事録" → ["仕事", "仕事/議事録"]
  def self.directory_ancestors(directory)
    path = nil
    directory.to_s.split("/").map { |name| path = path ? "#{path}/#{name}" : name }
  end

  # ドキュメントが入っているディレクトリと、その親をすべて並べる
  def self.directories(documents)
    documents.map { |document| directory_ancestors(document.directory) }.flatten.uniq.sort
  end

  # directory の直下か、その下の階層に入っているか。空ならすべてのドキュメントが当てはまる
  def in_directory?(directory)
    directory.empty? || self.directory == directory || self.directory.start_with?("#{directory}/")
  end
end
