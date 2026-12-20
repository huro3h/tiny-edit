---
name: tiny-edit
description: 1ファイルを表示・編集・保存するだけの軽い macOS テキストエディタ TinyEdit の改修・ビルド・インストール・動作確認。NSDocument の使い方、終了と起動の振る舞い、文字コードと改行コードの判別、te コマンド、拡張子のないファイルの扱いを触るときに参照。
---

# `tiny-edit` — 軽い macOS テキストエディタ

実体: `~/projects/tiny-edit/`。VS Code などの起動の重さ・最後のファイルを閉じても空のエディタが残る・起動時の通知を避けるために作った。
Xcode のプロジェクトを使わず、`setup.sh` が `swiftc` で `.app` を組み立てる(`app-grid` と同じ型。ツールチェーンは Xcode のものを使う)。

## 構成

| 部品 | 役割 |
|---|---|
| `Sources/main.swift` | `NSDocumentController` のサブクラス、`AppDelegate`(終了・起動の振る舞い、メニュー)、起動処理 |
| `Sources/TextDocument.swift` | `NSDocument` のサブクラス。ウィンドウと `NSTextView` を作り、読み書きを `TextCodec` に任せる |
| `Sources/SyntaxHighlighter.swift` | Monokai の色・言語ごとの規則・ファイル名からの言語の判定・色付け |
| `Sources/TextCodec.swift` | 文字コード・改行コードの判別と変換。AppKit に依存しないので単体で試験できる |
| `resources/Info.plist` | `{{VERSION}}` を `setup.sh` が置き換える。識別子は `local.tiny-edit` |
| `resources/icon.svg` | アプリのアイコン。`setup.sh` が `rsvg-convert` + `iconutil` で `.icns` にする |
| `bin/te.sh` | ターミナルから開くコマンド。`setup.sh --apply` が `/opt/homebrew/bin/te` へシンボリックリンクを張る |
| `setup.sh` | 既定はドライラン。`--build` でビルドだけ、`--apply` でビルド → `~/Applications` へ配置 → LaunchServices に登録 → `te` を置く |

バージョンは `setup.sh` の `VERSION` が正。リリース時はここを上げる。

## 終了と起動の振る舞い

- 最後の書類を閉じたら終了する(`DocumentController.removeDocument` で書類が空になったら `quitIfIdleLater`)。
  `applicationShouldTerminateAfterLastWindowClosed` は使わない。「開く」画面も1つのウィンドウとして数えられ、
  ファイルなしで起動して開く画面でファイルを選ぶと、画面が閉じた瞬間(書類のウィンドウが出る前)に終了してしまうため
- ファイルなしで起動したとき・Dock から開き直したときは、`applicationShouldOpenUntitledFile` で false を返して空の書類を作らず、
  代わりに「開く」画面を出す。キャンセルしたら終了する。何も出さないと、メニューバーだけのアプリが残って閉じ方が分からないため
- 開けなかったとき(バイナリなど)は、エラーを出したあと書類もウィンドウもなければ終了する(`DocumentController.openDocument` の上書き)。
  終了の判定は `RunLoop.main.perform(inModes: [.default])` で遅らせる。エラーのダイアログは `runModal` で出るので、
  既定のモードに限れば、ダイアログを閉じた後に判定される(`DispatchQueue.main` だとダイアログ中に走りうる)
- 前回のウィンドウを復元しない(`NSQuitAlwaysKeepsWindows` を false に登録し、ウィンドウの `isRestorable` も false)。
  `te` で1つ開いたのに前回のファイルまで並ぶのを避けるため

## NSDocument の使い方

- 自動保存(`autosavesInPlace`)は切っている。⌘S で保存し、未保存のまま閉じると尋ねる、という一般的なエディタの動きにするため。
  オンにすると保存の操作が「複製」中心になり、閉じるときに尋ねなくなる
- どのファイルも1つの種類 `public.data` として扱う。`Info.plist` の書類の種類は `public.data` だけを `Editor`・`Alternate` で宣言し、
  `DocumentController` で `typeForContents(of:)` と `documentClass(forType:)` を固定している。
  ファイルの実際の UTI(`public.plain-text` など)のまま扱うと、宣言していない種類として開けないことがあるため。
  `Alternate` にしているのは、ほかのアプリの既定を奪わずに「このアプリケーションで開く」の候補にだけ出すため
- `TextDocument` に `@objc(TextDocument)` を付け、`Info.plist` の `NSDocumentClass` と名前を合わせている。
  `swiftc` で組み立てるとモジュール名が決まらず、`<モジュール>.TextDocument` の形で書けないため
- 未保存の印は `NSTextView` の取り消しを書類の `undoManager` にまとめることで付ける(`undoManager(for:)` の委譲)。
  `textDidChange` で `updateChangeCount` を呼ぶ方式にしないのは、取り消しで保存した状態まで戻ったときに印が消えなくなるため
- 「保存した状態に戻す」は `read(from:ofType:)` が呼ばれ直すので、そこでテキストビューの中身も入れ替え、取り消しの履歴を消す
- 別名で保存の画面では、拡張子を足さず今のファイル名をそのまま入れる(`prepareSavePanel`)。`public.data` には拡張子がないため
- 「最近使った項目を開く」は自前で作る(`menuNeedsUpdate` で `recentDocumentURLs` から組み立てる)。nib を使わずにメニューを作ると、
  AppKit が自動で中身を入れてくれないため

## テキストビュー

等幅フォントのプレーンテキスト。引用符・ダッシュの置き換え、テキストの置き換え、スペルと文法のチェック、リンクの自動検出、
インラインの予測入力(`inlinePredictionType`)はすべて切っている。コードや設定ファイルを開いたときに勝手に書き換えないため。
検索は `usesFindBar` のバーで、メニューの検索項目は `performTextFinderAction:` に `NSTextFinder.Action` の値をタグで渡す。

## コードハイライト(`SyntaxHighlighter`)

配色は Monokai 固定で、ウィンドウも `darkAqua` にしてタイトルバーの色を合わせる。言語を見分けられないファイルも配色は同じで、文字を1色で出す。

- 言語ごとに「(正規表現, 色)」の規則を並べ、全部を1つの正規表現の選択肢(`(規則1)|(規則2)|…`)にまとめて、左から1回だけ走査する。
  どのグループに当たったかで色を決める。規則ごとに別々に塗り重ねる方式にしないのは、文字列の中の `#` や `//`、コメントの中の引用符を
  正しく扱えないため(左端から先に当たったものが勝つので、文字列の中はコメントにならない)。同じ位置で当たるときは先に書いた規則が勝つので、
  コメントと文字列を先、キーワードや型を後に並べる。規則の正規表現の中で捕獲グループ `( )` を使うとグループの番号がずれるので、`(?: )` だけを使う
- 言語はファイル名で決める(`Languages.detect`)。`Dockerfile` や `Makefile` のような拡張子のない名前・`.zshrc` のようなドットファイルを先に見て、次に拡張子を見る。
  別名で保存して名前が変わったときに選び直すため、`fileURL` の `didSet` でも塗り直す
- 色は `NSTextStorage` の前景色として付ける。テキストビューの取り消しを通さない書き換えなので、未保存の印や取り消しの履歴に入らない
- 入力のたびに 0.15 秒待ってから全体を塗り直す(待っている間の入力は前景の標準色)。複数行のコメント・文字列・Markdown のコードブロックがあるので、
  変更した行だけを塗り直す方式にはしていない。IME の変換中(`hasMarkedText`)は塗り直すと変換が崩れるので、確定まで待つ
- 30万文字を超えるファイルは色分けしない(`maxLength`)。全体を塗り直す時間が、10万文字で約 50ms、50万文字で約 190ms と長さに比例し、
  入力の合間に引っかかりを感じない範囲に抑えるため

## 文字コードと改行コード(`TextCodec`)

- 判別の順: BOM(UTF-8・UTF-16LE/BE)→ 先頭 8KB に NUL があればバイナリとして断る → ISO-2022-JP のエスケープ(`ESC $ B` / `ESC $ @`)があれば ISO-2022-JP →
  UTF-8 → EUC-JP → Shift_JIS。どれでも読めなければ断る
- EUC-JP を Shift_JIS より先に試すのは、EUC-JP のバイト列が Shift_JIS としても読めてしまう(半角カナや別の漢字に化ける)ことが多い一方、
  Shift_JIS の文字はほとんどが EUC-JP として不正になるため
- Foundation の `.shiftJIS` は CP932 の拡張(①・㈱ など)も読み書きできる
- 改行コードは数の多いものを採る(CRLF が LF と同数以上なら CRLF)。編集中は LF にそろえ、保存時に元の改行へ戻す。
  改行が混ざったファイルは保存すると1種類にそろう
- 保存時に表せない文字(Shift_JIS のファイルに絵文字など)があれば、勝手に置き換えず保存を断る
- 今の文字コード・改行コード・言語はウィンドウの `subtitle` に出す

## `te` コマンド

`open -b local.tiny-edit` に渡すだけ。まだないファイル名は空のファイルを作ってから渡す(NSDocument は存在しないファイルを開けないため)。
フォルダは断る。識別子で開くので、LaunchServices に `~/Applications/TinyEdit.app` が登録されている必要がある(`setup.sh --apply` が登録する)。
ルール6に従って実体は `bin/te.sh` で、リンク側で拡張子を落としている。

## 拡張子のないファイル

macOS はファイルの種類を拡張子で決めるので、`Dockerfile` などは `public.data` にまとめられる。ファイル名で既定のアプリを決める仕組みは OS にない。
そのため「このアプリケーションで開く」に出す・ファイルごとに「情報を見る」で既定にする・`te` で開く、の3つで扱う。
拡張子のないファイルで「すべてを変更」を押すと、拡張子のないすべてのファイルの既定が変わるので勧めない。

## 動作確認のしかた

`screencapture` は画面収録の許可がないとウィンドウが写らないので、スクラッチパッドに複製したデバッグ版で確かめる。

- `Sources/*.swift` をスクラッチパッドへ写し、`main.swift` の `application.run()` の前に確認用の処理を足して `swiftc` で組む。
  識別子を `local.tiny-edit-dbg` にした `Info.plist` と一緒に `.app` へ入れ、`open -n -W --stderr <ログ> -a <デバッグ版.app> <ファイル>` で起動する
- 表示は、少し待ってから `contentView.superview` を `cacheDisplay(in:to:)` で PNG に書き出す
- ファイルなしで起動して開く画面で選ぶ流れは、表示された `NSOpenPanel` を `close` してから `openDocument` を呼び、アプリが生きているかで確かめる。
  開く画面のキャンセルは `panel.cancel(nil)` で試せる
- 色分けは、いくつかの種類のファイルを開いて PNG に書き出して見る。正規表現だけを試すなら、`SyntaxHighlighter.swift` と試験用の `main.swift` を組み、
  `Languages.<言語>.regex` の当たり方を出力する
- 編集・保存・閉じて終了は、`NSTextView.insertText` → `save(nil)` → `performClose` を順に呼び、`open -W` が戻ることとファイルのバイト列で確かめる。
  未保存の印(`isDocumentEdited`)は取り消しのグループが閉じてから付くので、入力した直後ではなく少し後に見る
- エラーのダイアログは `runModal` 中なので `DispatchQueue.main` の処理が走らない。`.modalPanel` モードに足した `Timer` で文言を読み、`NSApp.abortModal()` で閉じる
- ウィンドウの数と大きさは `CGWindowListCopyWindowInfo` で取れる(題名は許可がないと取れない)
- 終わったら、デバッグ版を `lsregister -u` で登録解除して消し、`~/Library/Application Support/com.apple.sharedfilelist/com.apple.LSSharedFileList.ApplicationRecentDocuments/` の
  デバッグ版の `.sfl4` も消す。残すと「このアプリケーションで開く」に TinyEdit が2つ並び、最近使った項目にテストのファイルが残る
- `TextCodec` は `TextCodec.swift` と試験用の `main.swift` だけを組めば、アプリを起動せずに往復(読んで書いて同じバイト列に戻るか)を試せる
- エディタの SourceKit は1ファイルずつ解析するため、別ファイルの型が「見つからない」と出るが、`swiftc` で全ファイルを組めば問題ない
