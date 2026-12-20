#!/bin/sh
# Web版を書き出す。ファイル名に版（git のコミット）を入れ、ブラウザに古い版が残らないようにする。
#
# 使い方: tools/build_web.sh [Godotの実行ファイル]
# 出力:  build/web/
#   verna-<版>.html / .js / .wasm / .pck ... 書き出し本体（版ごとに名前が変わる）
#   index.html   ... version.json をキャッシュを使わずに読み、最新の版のページへ移るだけ
#   version.json ... 最新の版のページ名
set -eu
GODOT="${1:-godot}"
cd "$(dirname "$0")/.."
BUILD="$(git rev-parse --short HEAD)"
if ! git diff --quiet HEAD -- . ':!data/build.json'; then
	BUILD="${BUILD}-dirty"
fi
NAME="verna-${BUILD}"

printf '{"build": "%s"}\n' "$BUILD" > data/build.json
rm -rf build/web
mkdir -p build/web
"$GODOT" --headless --path . --export-release "Web" "build/web/${NAME}.html"

printf '{"build": "%s", "page": "%s.html"}\n' "$BUILD" "$NAME" > build/web/version.json
cat > build/web/index.html <<HTML
<!DOCTYPE html>
<html lang="ja">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>Verna Battle Prototype</title>
<style>body{margin:0;height:100vh;display:flex;align-items:center;justify-content:center;background:#4a4a4a;color:#ddd;font-family:sans-serif}</style>
</head>
<body>
<p id="msg">読み込み中…</p>
<script>
// version.json はキャッシュを使わずに読み、いちばん新しい版のページへ移る（?credits などはそのまま渡す）
fetch("version.json", {cache: "no-store"})
	.then(function (r) { return r.json(); })
	.then(function (v) { location.replace(v.page + location.search); })
	.catch(function () {
		document.getElementById("msg").textContent = "読み込めませんでした。ページを再読み込みしてください。";
	});
</script>
</body>
</html>
HTML
echo "built ${NAME}"
