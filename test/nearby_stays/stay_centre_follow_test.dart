import 'package:bakhli/features/stay/guest/stay_centre_follow.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('live map: move and reload now', () {
    final f = StayCentreFollow();
    expect(f.centreChanged(mapLive: true), isTrue);
    expect(f.pending, isTrue);
    f.fitted();
    expect(f.pending, isFalse);
  });

  test('paused or hidden map: the move is kept and applied on return, even while the camera is moving', () {
    final f = StayCentreFollow();
    expect(f.centreChanged(mapLive: false), isFalse);
    expect(f.pending, isTrue);
    expect(f.fitOnReturn(stale: false, cameraMoving: true), isTrue);
    f.fitted();
    expect(f.fitOnReturn(stale: false, cameraMoving: false), isFalse);
  });

  test('no pick owed: a stale map fits only when the camera is still', () {
    final f = StayCentreFollow();
    expect(f.fitOnReturn(stale: true, cameraMoving: false), isTrue);
    expect(f.fitOnReturn(stale: true, cameraMoving: true), isFalse);
  });
}
