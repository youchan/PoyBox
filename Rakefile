require "rake/testtask"

namespace :db do
  desc "マイグレーションを実行する"
  task :migrate do
    require_relative "config/environment"
    PoyBox.migrations.migrate
  end
end

Rake::TestTask.new do |t|
  t.pattern = "test/**/*_test.rb"
end

task default: :test
