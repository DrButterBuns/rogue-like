/// The build label shown in the bottom-left corner.
///
/// The deploy workflow fills these in with --dart-define (version from
/// pubspec.yaml, the workflow run number and the short commit hash), so every
/// deployed build shows a different label without anyone editing it. Local
/// builds show "dev".
const appVersion = String.fromEnvironment('APP_VERSION');
const appBuild = String.fromEnvironment('APP_BUILD');
const appCommit = String.fromEnvironment('APP_COMMIT');

String get versionLabel {
  if (appVersion.isEmpty) return 'dev build';
  final build = appBuild.isEmpty ? '' : ' build $appBuild';
  final commit = appCommit.isEmpty ? '' : ' ($appCommit)';
  return 'v$appVersion$build$commit';
}
