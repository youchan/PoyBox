ENV["APP_ENV"] ||= "development"

require "bundler/setup"
Bundler.require(:default, ENV["APP_ENV"].to_sym)

module PoyBox
  ROOT = File.expand_path("..", __dir__)

  def self.database_path
    ENV["POYBOX_DATABASE"] || File.join(ROOT, "db", "#{ENV['APP_ENV']}.sqlite3")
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
