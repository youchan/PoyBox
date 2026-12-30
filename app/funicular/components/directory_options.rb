# ディレクトリ入力欄の候補。入力欄の list に id を渡して使う。
class DirectoryOptions < Funicular::Component
  def render
    datalist(id: props[:id]) do
      props[:directories].each { |directory| option(key: directory, value: directory) }
    end
  end
end
