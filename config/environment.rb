ENV["APP_ENV"] ||= "development"

require "bundler/setup"
require "fileutils"
require "securerandom"
Bundler.require(:default, ENV["APP_ENV"].to_sym)

module PoyBox
  class ConfigurationError < StandardError; end

  ROOT = File.expand_path("..", __dir__)

  def self.database_path
    ENV["POYBOX_DATABASE"] || File.join(ROOT, "db", "#{ENV['APP_ENV']}.sqlite3")
  end

  # ドキュメントの置き場所。うっかり別の場所に書き始めないよう、既定値は持たない
  def self.documents_path
    path = ENV["POYBOX_DOCUMENTS"].to_s
    raise ConfigurationError, "環境変数 POYBOX_DOCUMENTS に、ドキュメントを置くディレクトリを指定してください" if path.empty?

    File.expand_path(path)
  end

  def self.migrations
    ActiveRecord::MigrationContext.new(File.join(ROOT, "db", "migrate"))
  end
end

ActiveRecord.default_timezone = :utc
ActiveRecord::Base.establish_connection(adapter: "sqlite3", database: PoyBox.database_path)

require_relative "../lib/funicular_bundle"
require_relative "../lib/markdown"
require_relative "../app/models/document"
