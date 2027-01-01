ENV["APP_ENV"] = "test"
ENV["POYBOX_DATABASE"] = ":memory:"

require "tmpdir"
ENV["POYBOX_DOCUMENTS"] = Dir.mktmpdir("poybox-test")

require_relative "../app/server"
require "minitest/autorun"
require "rack/test"

Minitest.after_run { FileUtils.remove_entry(PoyBox.documents_path) }

ActiveRecord::Migration.verbose = false
PoyBox.migrations.migrate

# ドキュメントの置き場所を空にしてから始め、ファイルを直接読み書きする
module DocumentFiles
  def setup
    FileUtils.rm_rf(Dir.children(Document.root).map { |name| File.join(Document.root, name) })
  end

  def write(name, content)
    file = File.join(Document.root, name)
    FileUtils.mkdir_p(File.dirname(file))
    File.binwrite(file, content)
  end

  def read(name) = File.binread(File.join(Document.root, name)).force_encoding("UTF-8")

  def touch(name, seconds_ago)
    time = Time.now - seconds_ago
    File.utime(time, time, File.join(Document.root, name))
  end

  # 隠しファイルも含めた、すべてのファイルとディレクトリ
  def files = Dir.glob("**/*", File::FNM_DOTMATCH, base: Document.root).reject { |f| File.basename(f) == "." }.sort
end
