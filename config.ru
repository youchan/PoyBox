require_relative "app/server"

begin
  FileUtils.mkdir_p(PoyBox.documents_path)
rescue PoyBox::ConfigurationError, SystemCallError => e
  abort e.message
end

# DB にしかないドキュメントがまだあるかもしれないので、ファイルに書き出すまで動かさない
if PoyBox.migrations.needs_migration?
  abort "データベースが古いままです。bundle exec rake db:migrate を実行してから、もう一度起動してください"
end

run PoyBox::Server
