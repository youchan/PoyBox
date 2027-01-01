# サーバ側のドキュメント。1件が1つの Markdown ファイルで、DB には何も保存しない。
#
#   POYBOX_DOCUMENTS/仕事/議事録/キックオフ.md
#                    ~~~~~~~~~~~ ~~~~~~~~~~
#                    directory   title
#
# id はルートからのパスから .md を除いたもの（"仕事/議事録/キックオフ"）。タイトルやディレクトリを変えると id も変わる。
# エディタや Git で直接変えたファイルも、読むたびにそのまま反映される。
class Document
  include ActiveModel::API

  # クライアントに見せる属性。ここに無いものはスキーマにも JSON にも出ない。
  ATTRIBUTES = {
    "id" => { type: "string", readonly: true },
    "title" => { type: "string", readonly: false },
    "directory" => { type: "string", readonly: false },
    "body" => { type: "text", readonly: false },
    "body_html" => { type: "text", readonly: true },
    "updated_at" => { type: "datetime", readonly: true }
  }.freeze

  WRITABLE = ATTRIBUTES.reject { |_name, definition| definition[:readonly] }.keys.freeze

  EXTENSION = ".md"
  MAX_NAME_BYTES = 255 # Linux や macOS のファイル名の上限

  # 名前の重複チェックと書き込みの間に、別のリクエストが割り込まないようにする
  LOCK = Mutex.new

  attr_reader :id, :title, :directory, :body, :updated_at

  validates :title, presence: true, length: { maximum: 200 }
  validates :directory, length: { maximum: 200 }
  validate :names_must_fit_in_file_system, :directory_must_be_usable, :title_must_be_unique, :body_must_be_writable

  class << self
    def root = PoyBox.documents_path

    # 更新の新しい順。. で始まるもの（.git など）とシンボリックリンクは対象にしない
    def all
      Dir.glob("**/*#{EXTENSION}", base: root)
         .filter_map { |file| find(file.delete_suffix(EXTENSION)) }
         .sort_by { |document| [-document.updated_at.to_r, document.id] }
    end

    # 無ければ nil。id は URL から来るので、ルートの外を指すものはここで弾く
    def find(id)
      id = id.dup.force_encoding(Encoding::UTF_8)
      return unless safe_id?(id)

      file = file_for(id)
      return unless File.lstat(file).file?

      allocate.tap { |document| document.send(:load_file, id, file) }
    rescue SystemCallError
      nil
    end

    def file_for(id) = File.join(root, "#{id}#{EXTENSION}")

    # ファイル名やディレクトリ名に使えない文字を、見た目の近い全角文字などに置き換える。
    # 先頭の . も置き換えるので、".." や ".git" にはならない
    def normalize_name(name)
      name.to_s.scrub.unicode_normalize(:nfc).gsub(/[[:cntrl:]]/, " ").tr("/\\\\", "／＼").strip.sub(/\A\./, "．")
    end

    # ディレクトリは任意で、空文字は指定なし。"仕事/議事録" のように / で区切ると階層になる。
    # 余分な / や空白を取り除いて、同じディレクトリが別の書き方で増えないようにする
    def normalize_directory(directory)
      directory.to_s.scrub.tr("／", "/").split("/").map { |name| normalize_name(name) }.reject(&:empty?).join("/")
    end

    # ルートから directory までの各階層のパス
    def directory_paths(directory)
      directory.split("/").each_with_object([]) { |name, paths| paths << File.join(paths.last || root, name) }
    end

    private

    def safe_id?(id)
      return false unless id.valid_encoding?

      names = id.split("/", -1)
      names.any? && names.none? { |name| name.empty? || name.start_with?(".") || name.match?(/[\0\\]/) } &&
        directory_paths(names[0...-1].join("/")).none? { |path| File.symlink?(path) }
    end
  end

  def initialize(attributes = {})
    @title = @directory = @body = ""
    super
  end

  # アプリの外で作ったファイルの名前は、そのまま送り返されてきたら書き換えない
  def title=(value)
    @title = self.class.normalize_name(value) unless value == @title
  end

  def directory=(value)
    @directory = self.class.normalize_directory(value) unless value == @directory
  end

  # ブラウザの入力欄は改行を LF に揃えて送ってくる。それだけの違いなら CRLF のファイルを変えない
  def body=(value)
    value = value.to_s
    @body = value unless value == @body.gsub("\r\n", "\n")
  end

  def body_html = Markdown.to_html(body)

  def save
    LOCK.synchronize { valid? && write }
  end

  def destroy
    LOCK.synchronize do
      File.delete(self.class.file_for(id))
      remove_empty_directories(@saved_directory)
    end
  end

  # 一覧では body_html を使わないので、list: true で変換を省く
  def as_json(options = nil)
    names = ATTRIBUTES.keys
    names -= ["body_html"] if options && options[:list]
    names.to_h { |name| [name, public_send(name).as_json] }
  end

  private

  def load_file(id, file)
    *directories, @title = id.split("/")
    @directory = @saved_directory = directories.join("/")
    content = File.binread(file).force_encoding(Encoding::UTF_8)
    @unreadable = !content.valid_encoding?
    @body = @saved_body = content.scrub
    @updated_at = File.mtime(file).utc
    @id = id
  end

  def new_id = directory.empty? ? title : "#{directory}/#{title}"

  def moved? = id != new_id

  def write
    file = self.class.file_for(new_id)
    FileUtils.mkdir_p(File.dirname(file))

    if id && moved?
      File.rename(self.class.file_for(id), file)
      remove_empty_directories(@saved_directory)
      FileUtils.touch(file)
    end
    write_body(file) if id.nil? || body != @saved_body

    load_file(new_id, file)
    true
  end

  # 途中で失敗しても元のファイルを壊さないよう、別名で書いてから置き換える
  def write_body(file)
    writing = File.join(File.dirname(file), ".poybox-#{SecureRandom.hex(8)}.tmp")
    File.binwrite(writing, body)
    File.chmod(File.stat(file).mode, writing) if File.exist?(file)
    File.rename(writing, file)
  ensure
    FileUtils.rm_f(writing)
  end

  # 中身が無くなったディレクトリは、親に向かって消していく
  def remove_empty_directories(directory)
    self.class.directory_paths(directory).reverse_each { |path| Dir.rmdir(path) }
  rescue SystemCallError
    # ほかのファイルが残っている
  end

  def names_must_fit_in_file_system
    if "#{title}#{EXTENSION}".bytesize > MAX_NAME_BYTES
      errors.add(:title, "ファイル名にするには長すぎます（日本語だけなら84文字まで）")
    end
    if directory.split("/").any? { |name| name.bytesize > MAX_NAME_BYTES }
      errors.add(:directory, "ディレクトリ名が長すぎます（日本語だけなら1階層85文字まで）")
    end
  end

  # 同じ名前のファイルがあると作れない。シンボリックリンクはルートの外に出られるので使わない
  def directory_must_be_usable
    return if errors.any?

    blocked = self.class.directory_paths(directory).any? do |path|
      File.symlink?(path) || (File.exist?(path) && !File.directory?(path))
    end
    errors.add(:directory, "この名前はディレクトリとして使えません") if blocked
  end

  def title_must_be_unique
    return if errors.any? || !moved?

    file = self.class.file_for(new_id)
    return unless File.exist?(file) || File.symlink?(file)
    # 大文字と小文字を区別しないファイルシステムで、大文字小文字だけを変えるとき
    return if id && File.identical?(file, self.class.file_for(id))

    errors.add(:title, :taken, message: "同じディレクトリに同じタイトルのドキュメントがあります")
  end

  def body_must_be_writable
    return unless @unreadable && body != @saved_body

    errors.add(:body, "UTF-8 ではないファイルなので、ここでは編集できません")
  end
end
