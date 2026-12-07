[中文](README.md) · [English](README.en.md) · [日本語](README.ja.md) · [한국어](README.ko.md) · [Português](README.pt-BR.md)

# AirPlay 自動承認

Windows の TuneBlade などサードパーティの AirPlay 送信元からこの Mac に音声を送ると、接続のたびに macOS が「… would like to AirPlay to this Mac」と確認ダイアログを表示し、毎回 **Accept** を押す必要があります。このツールが自動で押します。

- ダイアログが出た瞬間にクリック（通常 0.1 秒以内）
- ログイン時に自動起動。インストール後は何もしなくて OK
- Intel / Apple Silicon の両方に対応（macOS 13 以降）

## 利用シーン

- **主な用途：Windows → Mac の音声送信。** Windows の TuneBlade（または同種の送信アプリ）からこの Mac へ接続すると毎回確認が出るので、そのクリックを自動化します。
- **Apple デバイス（iPhone / iPad / Mac）：** 通常は不要です。多くの場合そのまま接続されます。もし確認が出ても同様に処理します。
- 「Accept / Decline」形式の AirPlay 確認ダイアログであれば、どの送信元でも動作します。

## インストール（3 ステップ）

### 1. ダウンロード

[Releases](https://github.com/JesseBa1/airplay-accept/releases/latest) から `airplay-accept-v1.0.1.zip` をダウンロードし、**固定のフォルダ**（例：`書類/AirPlayAutoAccept`）に解凍します。

> 解凍後にフォルダを移動しないでください。移動すると再許可が必要になります。

### 2. インストーラーを実行

解凍したフォルダ内の `install.command`（インストール）を**右クリック** →「開く」→ もう一度「開く」。

ターミナルが開き、ログイン時の自動起動を登録して「アクセシビリティ」設定を開きます。**3/3 完成** と表示されたら閉じて構いません。

### 3. 権限を許可

「システム設定 > プライバシーとセキュリティ > アクセシビリティ」で:

1. 左下の **＋** をクリック
2. 解凍したフォルダの `airplay-accept` を選択（ターミナルにもフルパスが表示されます）
3. **airplay-accept** のスイッチをオン

これで次回の AirPlay 接続は自動で承認されます。

## 動作確認

実際に一度接続してログを見ます:

```sh
tail -f ~/Library/Logs/airplay-accept.log
```

次の行が出ていれば動作中です（ログ本文は中国語です）:

```
[airplay-accept] 就绪（自动接受），监听 AirPlayUIAgent / ControlCenter / NotificationCenter
```

自動クリックのたびに `按钮="Accept" … -> 已点击`（クリック済み）という行も記録されます。

## アンインストール

`uninstall.command`（アンインストール）を**右クリック** →「開く」。

または手動で:

```sh
launchctl bootout "gui/$(id -u)/com.local.airplay-accept"
rm ~/Library/LaunchAgents/com.local.airplay-accept.plist
```

最後に「アクセシビリティ」から **airplay-accept** を削除してください。

## よくある質問

**「開発元を確認できないため開けません」と表示される**

右クリック →「開く」→ もう一度「開く」。それでもだめならターミナルで（パスは適宜変更）:

```sh
xattr -dr com.apple.quarantine ~/Documents/AirPlayAutoAccept
```

**毎回確認が出る／ログに何も出ない**

「アクセシビリティ」で `airplay-accept` のスイッチがオンか確認し、次を実行:

```sh
launchctl kickstart -k "gui/$(id -u)/com.local.airplay-accept"
```

解決しない場合は `~/Library/Logs/airplay-accept.log` の最後の数行を添えて Issue を作成してください。

**送信側で 4 桁のコードを求められる**

「システム設定 > 一般 > AirDrop と Handoff > AirPlay レシーバ」で「パスワードを要求」をオフにしてください。コードは手入力が必要で自動化できません。

**ログの場所**

`~/Library/Logs/airplay-accept.log`

**新しい Mac／フォルダを移動した**

もう一度 `install.command` を実行し、「アクセシビリティ」で `airplay-accept` を再度オンにしてください（権限はファイルパスに紐づきます）。

## ソースからビルド

```sh
./build.sh          # カレントに universal バイナリ（x86_64 + arm64）を生成
OUT=dist/airplay-accept ./build.sh   # 出力先を指定
```

Xcode Command Line Tools が必要です（`xcode-select --install`）。

## 仕組み

- macOS 標準の「アクセシビリティ」API でシステムの確認ダイアログを監視し、**Accept** を押します。プロセスへの注入やシステムファイルの変更は行いません。
- この Mac では確認ダイアログは `NotificationCenter` の `AXSystemDialog` として表示され、ボタン名は `description` に入っています（タイトルは空）。ツールはこの形式にも対応しています。
- `AirPlayUIAgent` / `ControlCenter` / `NotificationCenter` を監視し、ウィンドウが出た瞬間にクリック。0.5 秒間隔のポーリングも併用します。
- 送信元のデバイス名やシステム言語には依存しません。ローカライズされた Accept / Allow 系のボタンを優先し、見つからない場合は「Decline と対になるボタンがあり、システムダイアログである」ことを条件に判定します。
- 本機の確認ダイアログのみ対象です。サードパーティ製レシーバアプリには対応しません。

## セキュリティ

自動承認は、**同じネットワーク上の許可されたデバイスが確認なしで AirPlay できる**ことを意味します。「AirPlay を許可」を「現在のユーザ / 連絡先」に保つか、必要なときだけ本ツールを起動してください。

## コントリビューター

- [JesseBa1](https://github.com/JesseBa1) — 要件・検証・リリース
- DeepSeek — コード協力

## メンテナンス

- アクセシビリティ権限は**絶対パス**に紐づきます。フォルダ移動や再ビルドの後は再許可が必要です。
- ログのリアルタイム出力は LaunchAgent の `NSUnbufferedIO=YES` に依存します。
