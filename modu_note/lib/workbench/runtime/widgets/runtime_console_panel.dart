import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:modu_note/workbench/runtime/script_runtime_bloc.dart';
import 'package:modu_note/workbench/runtime/script_runtime_event.dart';
import 'package:modu_note/workbench/runtime/script_runtime_models.dart';
import 'package:modu_note/workbench/runtime/script_runtime_state.dart';

/// Workspace bottom-panel console for Python and JavaScript execution.
class RuntimeConsolePanel extends StatefulWidget {
  /// Creates a runtime console panel.
  const RuntimeConsolePanel({super.key});

  @override
  State<RuntimeConsolePanel> createState() {
    return _RuntimeConsolePanelState();
  }
}

class _RuntimeConsolePanelState extends State<RuntimeConsolePanel> {
  late final TextEditingController _codeController;

  @override
  void initState() {
    super.initState();
    _codeController = TextEditingController();
  }

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ScriptRuntimeBloc, ScriptRuntimeState>(
      builder: (BuildContext context, ScriptRuntimeState state) {
        return DecoratedBox(
          decoration: BoxDecoration(
            color: const Color(0xFF1F2428),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xFF48525B)),
          ),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                _RuntimeConsoleToolbar(state: state),
                const SizedBox(height: 8),
                Expanded(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Expanded(
                        child: _RuntimeCodeInput(
                          controller: _codeController,
                          isEnabled: !state.isRunning,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _RuntimeOutputHistory(outputs: state.outputs),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _RuntimeConsoleToolbar extends StatelessWidget {
  const _RuntimeConsoleToolbar({required this.state});

  final ScriptRuntimeState state;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    return Row(
      children: <Widget>[
        const Icon(Icons.terminal, color: Color(0xFFE8EDF2), size: 18),
        const SizedBox(width: 8),
        Text(
          'Runtime',
          style: textTheme.titleSmall?.copyWith(
            color: const Color(0xFFE8EDF2),
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(width: 12),
        SegmentedButton<ScriptRuntimeLanguage>(
          key: const Key('runtime-language-selector'),
          segments: const <ButtonSegment<ScriptRuntimeLanguage>>[
            ButtonSegment<ScriptRuntimeLanguage>(
              value: ScriptRuntimeLanguage.python,
              label: Text('Python'),
            ),
            ButtonSegment<ScriptRuntimeLanguage>(
              value: ScriptRuntimeLanguage.javascript,
              label: Text('JavaScript'),
            ),
          ],
          selected: <ScriptRuntimeLanguage>{state.selectedLanguage},
          onSelectionChanged: state.isRunning
              ? null
              : (Set<ScriptRuntimeLanguage> selection) {
                  context.read<ScriptRuntimeBloc>().add(
                    ScriptRuntimeLanguageSelected(language: selection.single),
                  );
                },
        ),
        const Spacer(),
        Text(
          state.message ?? state.statusLabel,
          overflow: TextOverflow.ellipsis,
          style: textTheme.bodySmall?.copyWith(
            color: const Color(0xFFE8EDF2),
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(width: 12),
        IconButton.filledTonal(
          key: const Key('runtime-run-button'),
          tooltip: 'Run',
          onPressed: state.isRunning
              ? null
              : () {
                  final _RuntimeConsolePanelState? panel = context
                      .findAncestorStateOfType<_RuntimeConsolePanelState>();
                  context.read<ScriptRuntimeBloc>().add(
                    ScriptRuntimeExecutionRequested(
                      code: panel?._codeController.text ?? '',
                    ),
                  );
                },
          icon: const Icon(Icons.play_arrow),
        ),
        const SizedBox(width: 8),
        IconButton.outlined(
          key: const Key('runtime-cancel-button'),
          tooltip: 'Cancel',
          onPressed: state.isRunning
              ? () {
                  context.read<ScriptRuntimeBloc>().add(
                    const ScriptRuntimeCancelRequested(),
                  );
                }
              : null,
          icon: const Icon(Icons.stop),
        ),
      ],
    );
  }
}

class _RuntimeCodeInput extends StatelessWidget {
  const _RuntimeCodeInput({required this.controller, required this.isEnabled});

  final TextEditingController controller;
  final bool isEnabled;

  @override
  Widget build(BuildContext context) {
    return TextField(
      key: const Key('runtime-code-input'),
      controller: controller,
      enabled: isEnabled,
      expands: true,
      maxLines: null,
      minLines: null,
      keyboardType: TextInputType.multiline,
      style: const TextStyle(
        color: Color(0xFFF2F5F7),
        fontFamily: 'monospace',
        fontSize: 13,
      ),
      decoration: const InputDecoration(
        filled: true,
        fillColor: Color(0xFF15191D),
        border: OutlineInputBorder(),
        hintText: 'Enter runtime code',
        hintStyle: TextStyle(color: Color(0xFF8B98A5)),
      ),
    );
  }
}

class _RuntimeOutputHistory extends StatelessWidget {
  const _RuntimeOutputHistory({required this.outputs});

  final List<ScriptRuntimeOutputEntry> outputs;

  @override
  Widget build(BuildContext context) {
    if (outputs.isEmpty) {
      return const DecoratedBox(
        decoration: BoxDecoration(color: Color(0xFF15191D)),
        child: Center(
          child: Text(
            'No runtime output',
            style: TextStyle(color: Color(0xFF8B98A5)),
          ),
        ),
      );
    }
    return DecoratedBox(
      decoration: const BoxDecoration(color: Color(0xFF15191D)),
      child: ListView.builder(
        key: const Key('runtime-output-history'),
        itemCount: outputs.length,
        itemBuilder: (BuildContext context, int index) {
          final ScriptRuntimeOutputEntry output = outputs[index];
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            child: Text(
              '${_outputPrefix(output.type)} ${output.message}',
              style: TextStyle(
                color: _outputColor(output.type),
                fontFamily: 'monospace',
                fontSize: 12,
              ),
            ),
          );
        },
      ),
    );
  }

  String _outputPrefix(ScriptRuntimeOutputType type) {
    switch (type) {
      case ScriptRuntimeOutputType.stdout:
        return 'stdout';
      case ScriptRuntimeOutputType.stderr:
        return 'stderr';
      case ScriptRuntimeOutputType.result:
        return 'result';
      case ScriptRuntimeOutputType.diagnostic:
        return 'diagnostic';
    }
  }

  Color _outputColor(ScriptRuntimeOutputType type) {
    switch (type) {
      case ScriptRuntimeOutputType.stdout:
        return const Color(0xFFE8EDF2);
      case ScriptRuntimeOutputType.stderr:
        return const Color(0xFFFFC0B8);
      case ScriptRuntimeOutputType.result:
        return const Color(0xFFBEEBC2);
      case ScriptRuntimeOutputType.diagnostic:
        return const Color(0xFFFFDFA7);
    }
  }
}
