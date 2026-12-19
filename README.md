# verna-battle

港湾都市を舞台にしたフリーシナリオRPG（仮）の、戦闘だけの試作です。Godot 4.8 と GDScript で作っています。

いまの中身は企画案の「1週目」の範囲に、3週目の予定だった開眼（閃き）を先に足したものです。味方3人で、ボタンで技と狙う敵を選んで戦います。技を使っているうちに、派生した新しい技を閃くことがあり、閃いた技は次の戦闘以降も使えます。同じ敵を続けて狙うと、技がつながって共鳴（連携）することがあります。敵と味方は丸や三角の図形で描き、攻撃・閃き・共鳴に小さな動きを付けています（画像の素材は使っていません）。

### 共鳴（連携）の決まり

- 技には型があります（`data/skills.json` の `chain`）。始動（starter）か中継（relay）のあとに、中継か締め（finisher）が続くとつながります。締めのあとは続きません。
- 同じ敵を狙った味方の技が、そのターンの中で続いたときに判定します。間に敵の行動が入っても途切れません（`resonance_break_on_enemy` で変えられます）。
- 発生率は `resonance_base_rate`（試作なので0.5）に、2人の「息」×0.05を足したものです（上限0.9）。息は2人で共鳴するたびに1上がり、連戦のあいだ残ります。
- つながった2つ目以降の技は、威力1.2倍で敵の防御を無視します。

### 開眼（閃き）の決まり

- 派生は `data/derivations.json` にあります。元の技（from）を `need_mastery` 回以上使ったあと、その技を使うたびに確率 `base_rate` で新しい技（to）を閃きます。
- 確率は相手の格（`rank`）で変わります。格下なら0.2倍、同格なら1倍、格上なら最大3倍です。今のごろつきは味方と同格、ドブネズミは格下なので、ごろつき相手のほうが閃きやすくなっています。
- 開眼は1戦闘につき1人1回までで、閃いた技はその場で出ます。
- 試作なので確率は高めです。全体を上げ下げするときは `data/battle_rules.json` の `awaken_rate_scale` を変えます。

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
  derivations.json     開眼の派生表
scripts/data/          JSONを型付きの定義に変えて読み込む
scripts/core/          画面を持たない戦闘の計算
  battle_state.gd      1回の戦闘の状態とターン処理。出来事の列を返す
  battler.gd           味方・敵1体
  turn_order.gd        行動順（素早さ＋乱数）
  damage.gd            ダメージ式
  awakening.gd         開眼（閃き）の判定
  resonance.gd         共鳴（連携）の判定
  party_progress.gd    連戦を通して残る、覚えた技と熟練
autoload/
  game_data.gd         起動時にJSONを読み込む（GameData）
  run_state.gd         連戦の進み具合と乱数（RunState）
scenes/
  main.tscn            連戦の進行
  battle/              戦闘画面（出来事を1つずつ表示するだけ）
    unit_view.gd       敵味方1体を図形で描く（形と色は data の shape と color）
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
- 3週目: 戦闘後の能力の成長（熟練と開眼は先に入れた）
- 4週目: 共鳴の型や威力の調整（共鳴と息は先に入れた）
- 5週目: 灯、受け流し、脅威度、30戦の連戦モード
- 6週目: 通して遊び、数値を調整する
