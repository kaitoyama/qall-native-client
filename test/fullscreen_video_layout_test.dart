import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qall/features/qall/call_page.dart';

void main() {
  testWidgets('the video fills the screen in full screen', (tester) async {
    // iPhone くらいの大きさで、上にステータスバーの余白がある
    tester.view.physicalSize = const Size(1179, 2556);
    tester.view.devicePixelRatio = 3;
    tester.view.padding = const FakeViewPadding(top: 177);
    addTearDown(tester.view.reset);

    const videoKey = Key('video');
    var closed = false;
    await tester.pumpWidget(
      MaterialApp(
        home: FullscreenVideoLayout(
          video: const ColoredBox(key: videoKey, color: Colors.red),
          onClose: () => closed = true,
        ),
      ),
    );

    expect(
      tester.getRect(find.byKey(videoKey)),
      Offset.zero & const Size(393, 852),
    );

    // 閉じるボタンはステータスバーの下に、小さいまま出る
    final closeButton = tester.getRect(find.byTooltip('閉じる'));
    expect(closeButton.top, greaterThanOrEqualTo(59));
    expect(closeButton.width, lessThan(100));

    await tester.tap(find.byTooltip('閉じる'));
    expect(closed, isTrue);
  });
}
