/// Values recorded when Flutter compiles the application, never at app launch.
class AppBuildInfo {
  const AppBuildInfo({
    this.date = const String.fromEnvironment('XIEQI_BUILD_DATE'),
    this.commit = const String.fromEnvironment('XIEQI_GIT_COMMIT'),
  });

  final String date;
  final String commit;
}
