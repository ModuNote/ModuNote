import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:modu_note/workbench/collection/collection_save_coalescer.dart';

void main() {
  group('CollectionSaveCoalescer', () {
    test('serializes commits and keeps the latest pending value', () async {
      final List<String> committedValues = <String>[];
      final Completer<void> firstCommitGate = Completer<void>();
      int commitCount = 0;
      final CollectionSaveCoalescer<String> coalescer =
          CollectionSaveCoalescer<String>(
            commit: (String value) async {
              commitCount += 1;
              if (commitCount == 1) {
                committedValues.add(value);
                await firstCommitGate.future;
                return;
              }
              committedValues.add(value);
            },
          );

      final Future<void> firstSchedule = coalescer.schedule('first');
      await Future<void>.delayed(Duration.zero);
      final Future<void> secondSchedule = coalescer.schedule('second');
      final Future<void> thirdSchedule = coalescer.schedule('third');

      expect(committedValues, <String>['first']);
      firstCommitGate.complete();
      await Future.wait(<Future<void>>[
        firstSchedule,
        secondSchedule,
        thirdSchedule,
      ]);

      expect(committedValues, <String>['first', 'third']);
    });
  });
}
