# agy-statusline

Antigravity CLI (`agy`) 向けの 1 行カスタムステータスラインスクリプトです。

## 特徴

- **元のレイアウトを維持した 1 行表示**
  - 左端: `? for shortcuts`（エージェント動作中は `esc to cancel`）
  - 右端: `auto · Orchestrator · モデル名 · effort · 5h XX% (XhYm) · weekly YY% (XdYh)`
- **危険度に応じたカラー表示（GUI Antigravity 準拠）**
  - `50%` 以上: 緑
  - `20%` 〜 `49%`: 黄
  - `20%` 未満: 赤（太字・ラベルごと強調）
- **リセットまでの残り時間表示**
  - `5h`: `(3h53m)` / 1時間未満は `(45m)` / 1分未満は `(<1m)`
  - `weekly`: `(6d2h)` / 1日未満は `(5h)` / 1時間未満は `(<1h)`
- **狭い端末幅への対応**: 1 行に収まらない場合は左端ヒントを自動で省略して折り返しを防止します。

## 動作要件

- macOS 標準の `/usr/bin/jq`
  - Linux や別環境の `jq` を使う場合は、`agy-statusline.sh` 内の `/usr/bin/jq` を環境に合わせて書き換えてください。

## セットアップ

1. スクリプトに実行権限を付与します。

```bash
chmod +x /path/to/agy-statusline.sh
```

2. `agy` のチャット欄で以下を実行して有効化します。

```text
/statusline /path/to/agy-statusline.sh
```

または、`~/.gemini/antigravity-cli/settings.json` に直接以下を追加します。

```json
{
  "statusLine": {
    "type": "command",
    "command": "/path/to/agy-statusline.sh",
    "enabled": true,
    "padding": 0,
    "stack_with_default": false
  }
}
```

## カスタマイズ

- **右端余白の調整**: スクリプト冒頭の `MARGIN=2` を端末やパディングに合わせて `0`〜`4` などに変更できます。
- **ペイロード確認（デバッグ）**: 7 行目の `# printf '%s\n' "$input" > /tmp/agy-statusline-debug.json` のコメントを外すと、`agy` から渡される JSON を確認できます。
