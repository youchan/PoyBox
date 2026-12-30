require_relative "app/server"

# カラムが足りないまま動かすと、画面側で原因の分かりにくいエラーになる
if PoyBox.migrations.needs_migration?
  abort "データベースが古いままです。bundle exec rake db:migrate を実行してから、もう一度起動してください"
end

run PoyBox::Server
