import 'dart:io';

/// Resolves desktop interpreter executables for local runtime hosts.
class RuntimeExecutableResolver {
  /// Creates an executable resolver with optional extra candidate directories.
  const RuntimeExecutableResolver({
    List<String> extraCandidateDirectories = const <String>[],
  }) : _extraCandidateDirectories = extraCandidateDirectories;

  static const List<String> _defaultCandidateDirectories = <String>[
    '/opt/homebrew/bin',
    '/usr/local/bin',
    '/usr/bin',
    '/bin',
  ];

  final List<String> _extraCandidateDirectories;

  /// Resolves the Python executable used by the Python host.
  String resolvePythonExecutable({required Map<String, String> environment}) {
    return resolveExecutable(command: 'python3', environment: environment);
  }

  /// Resolves the Node.js executable used by the JavaScript host.
  String resolveJavaScriptExecutable({
    required Map<String, String> environment,
  }) {
    return resolveExecutable(command: 'node', environment: environment);
  }

  /// Resolves an executable from PATH and common desktop install locations.
  String resolveExecutable({
    required String command,
    required Map<String, String> environment,
  }) {
    for (final String directory in _candidateDirectories(environment)) {
      final File candidate = File('$directory/$command');
      if (candidate.existsSync()) {
        return candidate.path;
      }
    }
    return command;
  }

  Iterable<String> _candidateDirectories(Map<String, String> environment) {
    final List<String> pathDirectories =
        environment['PATH']?.split(_pathListSeparator).where((
          String directory,
        ) {
          return directory.isNotEmpty;
        }).toList() ??
        <String>[];
    return <String>{
      ...pathDirectories,
      ..._extraCandidateDirectories,
      ..._defaultCandidateDirectories,
    };
  }

  String get _pathListSeparator {
    if (Platform.isWindows) {
      return ';';
    }
    return ':';
  }
}
