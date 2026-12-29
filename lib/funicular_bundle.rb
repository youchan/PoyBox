require "fileutils"
require "open3"

# app/funicular/ を app.mrb にコンパイルする。
#
# gem の Funicular::Compiler#compile は Rails.env を参照するので、Rails なしでは動かない。
# ファイルの読み込み順と組み込みクラス名との衝突チェックは gem のものを使い、
# mrbc の呼び出しだけをここで行う。Node.js が必要。
class FunicularBundle
  class CompileError < StandardError; end

  def initialize(source_dir:, output:, env:)
    @source_dir = source_dir
    @output = output
    @env = env
    @mutex = Mutex.new
  end

  # 最新の app.mrb のパスを返す。ソースのほうが新しければコンパイルし直す。
  def path
    @mutex.synchronize { compile if stale? }
    @output
  end

  private

  def stale?
    return true unless File.exist?(@output)

    # ファイルの削除はディレクトリの mtime に出るので、ディレクトリも含めて見る
    watched = [@source_dir, *Dir.glob(File.join(@source_dir, "**", "*"))]
    watched.map { |file| File.mtime(file) }.max >= File.mtime(@output)
  end

  def compile
    files = Funicular::Compiler.source_files(@source_dir)
    collisions = Funicular::Compiler.builtin_collisions(files)
    raise CompileError, collisions.join("\n") unless collisions.empty?

    FileUtils.mkdir_p(File.dirname(@output))
    env_file = "#{@output}.env.rb"
    File.write(env_file, "ENV['FUNICULAR_ENV'] = #{@env.dump}\n")

    # 失敗したときに古い app.mrb を壊さないよう、別名で作ってから置き換える
    building = "#{@output}.building"
    command = [ENV.fetch("NODE", "node"), Funicular::Compiler::MRBC_JS]
    command << "-g" unless @env == "production"
    log, status = Open3.capture2e(*command, "-o", building, env_file, *files)
    raise CompileError, log unless status.success?

    File.rename(building, @output)
  end
end
