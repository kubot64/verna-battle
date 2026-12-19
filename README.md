# verna-battle

港湾都市を舞台にしたフリーシナリオRPG（仮）の、戦闘だけの試作です。Godot 4.8 と GDScript で作っています。

いまの中身は企画案の「1週目」の範囲です。味方3人で、ボタンで技と狙う敵を選び、敵と戦って勝ち負けが出るところまで動きます。見た目は文字とボタンだけです。

## 動かし方

1. [Godot 4.8](https://godotengine.org/download/) の標準版（.NETではない方）を入れる。
2. このリポジトリを手元にクローンする。
3. Godot を起動し、プロジェクト一覧の「インポート」でこのフォルダの `project.godot` を選んで開く。
4. 右上の再生ボタン（F5）で実行する。

画面は縦長（基準の幅400）で、スマホでも指で押しやすいボタンの大きさにしています。日本語は同梱の Noto Sans JP で表示します。

### 自動対戦で数値を確かめる

画面を出さずに何戦も回して、勝率と平均ターン数を出せます。エディタで一度開いたあと、プロジェクトのフォルダで次を実行します（`godot` は手元の Godot の実行ファイル名に読み替えてください）。

```sh
godot --headless --path . --script res://tools/simulate.gd -- 500 42 alley_thugs
```

引数は順に、戦闘数、乱数の種、敵の編成IDです。同じ種なら同じ結果が出ます。

### Web版を書き出す

`export_presets.cfg` に「Web」の設定があります（スレッドなし。SharedArrayBuffer のヘッダーが付かないホストでも動きます）。Godot に Web 用のエクスポートテンプレートを入れたうえで、次を実行すると `build/web/` に書き出されます。

```sh
godot --headless --path . --export-release "Web" build/web/index.html
```

## 構成

```
data/                  調整する数値（JSON）
  skills.json          技
  party.json           味方3人の初期値
  enemies.json         敵と、その行動の重み
  encounters.json      敵の編成
  battle_rules.json    防御の効き方、乱数の幅など
  derivations.json     開眼の派生表（3週目から使う）
scripts/data/          JSONを型付きの定義に変えて読み込む
scripts/core/          画面を持たない戦闘の計算
  battle_state.gd      1回の戦闘の状態とターン処理。出来事の列を返す
  battler.gd           味方・敵1体
  turn_order.gd        行動順（素早さ＋乱数）
  damage.gd            ダメージ式
autoload/
  game_data.gd         起動時にJSONを読み込む（GameData）
  run_state.gd         連戦の進み具合と乱数（RunState）
scenes/
  main.tscn            連戦の進行
  battle/              戦闘画面（出来事を1つずつ表示するだけ）
tools/simulate.gd      画面なしの自動対戦
fonts/                 日本語フォント（Noto Sans JP の一部、SIL OFL 1.1）
```

決めごと:

- 戦闘の計算（`scripts/core`）は Node を使わず、画面のことを知らない。
- 計算はそのターンに起きたことを「出来事の列」で返し、画面はそれを表示するだけにする。
- 乱数は `RunState.rng` の1つだけを使う。種を決めれば同じ戦闘を再現できる。
- 数値はコードに書かず、`data/` のJSONに置く。

## 次にやること（企画案の手順）

- 2週目: 技の気力、敵の行動の作り込み、全体攻撃
- 3週目: 熟練、開眼、戦闘後の成長
- 4週目: 共鳴と息
- 5週目: 灯、受け流し、脅威度、30戦の連戦モード
- 6週目: 通して遊び、数値を調整する
