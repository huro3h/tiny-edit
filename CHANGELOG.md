# Changelog

このプロジェクトの主な変更点を記録する。
書式は [Keep a Changelog](https://keepachangelog.com/ja/1.1.0/) に、バージョンは
[セマンティック バージョニング](https://semver.org/lang/ja/) に従う。

## [Unreleased]

## [1.0.0] - 2026-12-20

### Added

- 1つのファイルを表示・編集・保存する最小版。最後のファイルを閉じると終了し、空のウィンドウは出さない
- 拡張子のないファイルも含め、どのファイルでも「このアプリケーションで開く」の候補に出す。バイナリは断る
- 文字コードと改行コードの自動判別と、保存時の書き戻し
- ターミナルから開く `te` コマンド
- Monokai の配色でのコードハイライト。ファイル名から言語を見分ける(Swift・JavaScript / TypeScript・Python・Ruby・シェル・Dockerfile・Makefile・JSON・YAML・Markdown・HTML / XML・CSS など)
