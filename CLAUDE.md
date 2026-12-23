# CLAUDE.md

Rockserwis Podcaster: Flutter app streaming podcasts from rockserwis.fm internet radio.

## Commands
- `dart run build_runner build --delete-conflicting-outputs`: regenerate Riverpod, Freezed and ObjectBox code after changing models, providers or API classes. Generated files (`.g.dart`, `.freezed.dart`) are committed to git.
- `dart analyze`: runs the riverpod_lint analyzer plugin; `flutter analyze` does not run plugins.

## Notes
- Full functionality requires a rockserwis.fm account.
- ObjectBox schema changes require migration handling.
