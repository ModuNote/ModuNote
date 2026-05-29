import 'dart:io';

/// Receives a project verification status or error message.
typedef ProjectVerificationMessageSink = void Function(String message);

/// Runs one project verification command.
typedef ProjectVerificationCommandRunner =
    Future<ProjectVerificationCommandResult> Function(
      String executable,
      List<String> arguments, {
      required String workingDirectory,
    });

/// Result returned by a project verification command.
class ProjectVerificationCommandResult {
  /// Creates a command result.
  const ProjectVerificationCommandResult({
    required this.exitCode,
    required this.stdoutText,
    required this.stderrText,
  });

  /// Process exit code.
  final int exitCode;

  /// Captured standard output.
  final String stdoutText;

  /// Captured standard error.
  final String stderrText;
}

/// Runs the standard project verification gate.
Future<void> main(List<String> arguments) async {
  exitCode = await runProjectVerification(
    projectRoot: Directory.current,
    commandRunner: runProjectVerificationCommand,
    stdoutSink: stdout.writeln,
    stderrSink: stderr.writeln,
  );
}

/// Runs all standard verification commands and returns a process-style exit code.
Future<int> runProjectVerification({
  required Directory projectRoot,
  required ProjectVerificationCommandRunner commandRunner,
  required ProjectVerificationMessageSink stdoutSink,
  required ProjectVerificationMessageSink stderrSink,
}) async {
  final List<_VerificationCommand> commands = <_VerificationCommand>[
    const _VerificationCommand(
      label: 'bundled extension freshness',
      executable: 'dart',
      arguments: <String>[
        'run',
        'tool/verify_bundled_extensions.dart',
        '--check',
      ],
    ),
    const _VerificationCommand(
      label: 'extension archive fixtures',
      executable: 'dart',
      arguments: <String>['run', 'tool/verify_extension_archives.dart'],
    ),
    const _VerificationCommand(
      label: 'Flutter analyzer',
      executable: 'flutter',
      arguments: <String>['analyze'],
    ),
    const _VerificationCommand(
      label: 'Flutter tests',
      executable: 'flutter',
      arguments: <String>['test'],
    ),
  ];

  for (final _VerificationCommand command in commands) {
    stdoutSink('Running ${command.label}...');
    final ProjectVerificationCommandResult result = await commandRunner(
      _platformExecutable(command.executable),
      command.arguments,
      workingDirectory: projectRoot.path,
    );
    if (result.exitCode == 0) {
      continue;
    }
    stderrSink(
      'Verification failed during ${command.label}: '
      '${command.executable} ${command.arguments.join(' ')} '
      '(exit ${result.exitCode}).',
    );
    if (result.stdoutText.trim().isNotEmpty) {
      stderrSink(result.stdoutText.trim());
    }
    if (result.stderrText.trim().isNotEmpty) {
      stderrSink(result.stderrText.trim());
    }
    return result.exitCode;
  }
  return 0;
}

/// Runs an external project verification command.
Future<ProjectVerificationCommandResult> runProjectVerificationCommand(
  String executable,
  List<String> arguments, {
  required String workingDirectory,
}) async {
  final ProcessResult result = await Process.run(
    executable,
    arguments,
    workingDirectory: workingDirectory,
    runInShell: Platform.isWindows,
  );
  return ProjectVerificationCommandResult(
    exitCode: result.exitCode,
    stdoutText: result.stdout.toString(),
    stderrText: result.stderr.toString(),
  );
}

String _platformExecutable(String executable) {
  if (!Platform.isWindows) {
    return executable;
  }
  switch (executable) {
    case 'dart':
      return 'dart.bat';
    case 'flutter':
      return 'flutter.bat';
    default:
      return executable;
  }
}

class _VerificationCommand {
  const _VerificationCommand({
    required this.label,
    required this.executable,
    required this.arguments,
  });

  final String label;
  final String executable;
  final List<String> arguments;
}
