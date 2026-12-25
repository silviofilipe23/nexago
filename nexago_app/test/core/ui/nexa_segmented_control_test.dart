import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/core/ui/nexa_segmented_control.dart';

void main() {
  Widget wrap(Widget child) =>
      MaterialApp(theme: AppTheme.dark, home: Scaffold(body: child));

  testWidgets('mostra segmentos e troca seleção no tap', (tester) async {
    String selected = 'a';
    await tester.pumpWidget(wrap(StatefulBuilder(
      builder: (context, setState) => NexaSegmentedControl<String>(
        segments: const [
          NexaSegment(value: 'a', label: 'Minha parte'),
          NexaSegment(value: 'b', label: 'Pagar a dupla'),
        ],
        selected: selected,
        onChanged: (v) => setState(() => selected = v),
      ),
    )));
    expect(find.text('Minha parte'), findsOneWidget);
    await tester.tap(find.text('Pagar a dupla'));
    await tester.pumpAndSettle();
    expect(selected, 'b');
  });

  testWidgets('tom neutro não usa o laranja; o toque vale na altura toda',
      (tester) async {
    String? picked;
    await tester.pumpWidget(wrap(Align(
      alignment: Alignment.topLeft,
      child: NexaSegmentedControl<String>(
        segments: const [
          NexaSegment(value: 'a', label: 'A'),
          NexaSegment(value: 'b', label: 'B'),
        ],
        selected: 'a',
        tone: NexaSegmentedTone.neutral,
        onChanged: (v) => picked = v,
      ),
    )));
    final pill = tester.widget<AnimatedContainer>(
      find.byType(AnimatedContainer).first,
    );
    expect(
      (pill.decoration! as BoxDecoration).color,
      AppTheme.dark.colorScheme.onSurface.withValues(alpha: 0.16),
    );
    final size = tester.getSize(find.byType(NexaSegmentedControl<String>));
    await tester.tapAt(Offset(size.width * 0.75, 1));
    expect(picked, 'b');
  });
}
