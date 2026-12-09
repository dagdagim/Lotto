import 'package:flutter_test/flutter_test.dart';
import 'package:nati_lotto/core/push/push_service.dart';

void main() {
  test('a push about a lot opens that lot', () {
    expect(
      PushTarget.fromData({
        'auctionId': 'auc_9',
        'type': 'results_available',
      }).route,
      '/auctions/auc_9',
    );
  });

  test('broadcasts and pushes without a lot open the inbox', () {
    expect(
      PushTarget.fromData({'type': 'admin_broadcast'}).route,
      '/notifications',
    );
    expect(PushTarget.fromData({'auctionId': ''}).route, '/notifications');
  });

  test('the disabled service never reports a permission or a tap', () async {
    final push = PushService.disabled();
    expect(push.isSupported, isFalse);
    expect(await push.permission(), PushPermission.unsupported);
    expect(push.takePendingTap(), isNull);
  });
}
