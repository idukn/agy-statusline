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

- **macOS / Linux (`agy-statusline.sh`)**: macOS 標準の `/usr/bin/jq`
  - Linux や別環境の `jq` を使う場合は、`agy-statusline.sh` 内の `/usr/bin/jq` を環境に合わせて書き換えてください。
- **Windows (`agy-statusline.ps1`)**: Windows PowerShell 5.1 以上 または PowerShell 7+（外部コマンド不要）

## セットアップ

### macOS / Linux (Bash)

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

### Windows (PowerShell)

1. `agy` のチャット欄で以下を実行して有効化します（パスは配置先に合わせて変更してください。Windows では `"` を付けるとパス文字として解釈されエラーになるため、クォートなしで指定します）。

```text
/statusline powershell -NoProfile -NonInteractive -ExecutionPolicy Bypass -File C:\path\to\agy-statusline.ps1
```

または、`%USERPROFILE%\.gemini\antigravity-cli\settings.json` に直接以下を追加します。

```json
{
  "statusLine": {
    "type": "command",
    "command": "powershell -NoProfile -NonInteractive -ExecutionPolicy Bypass -File C:\\path\\to\\agy-statusline.ps1",
    "enabled": true,
    "padding": 0,
    "stack_with_default": false
  }
}
```

## カスタマイズ

- **右端余白の調整**: スクリプト冒頭の `MARGIN=2`（PowerShell 版は `$Margin = 2`）を端末やパディングに合わせて `0`〜`4` などに変更できます。
- **ペイロード確認（デバッグ）**: `agy-statusline.sh` の 7 行目（PowerShell 版は `agy-statusline.ps1` の 22 行目）のコメントを外すと、`agy` から渡される JSON を確認できます。
