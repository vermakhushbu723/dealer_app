import 'package:dealer_app/features/factory_pickup/domain/factory_pickup.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('pickup slots cover the whole day, because the factory runs 24 hours', () {
    expect(pickupSlots.length, 8);
    expect(pickupSlots.first.$2, 0);
    expect(pickupSlots.last.$3, 24);
    for (var i = 1; i < pickupSlots.length; i++) {
      expect(pickupSlots[i].$2, pickupSlots[i - 1].$3, reason: 'no gap between slots');
    }
  });

  test('another day offers every slot, even at night', () {
    final now = DateTime(2026, 11, 11, 23, 30);
    expect(availablePickupSlots(DateTime(2026, 11, 12), now), [for (final s in pickupSlots) s.$1]);
    expect(availablePickupSlots(DateTime(2026, 11, 12), now).first, '12 AM - 3 AM');
  });

  test("today's slot stays open until an hour before it ends", () {
    final today = DateTime(2026, 11, 11);
    expect(availablePickupSlots(today, DateTime(2026, 11, 11, 16, 30)).first, '3 PM - 6 PM');
    expect(availablePickupSlots(today, DateTime(2026, 11, 11, 17, 15)).first, '6 PM - 9 PM');
    expect(availablePickupSlots(today, DateTime(2026, 11, 11, 2)).first, '12 AM - 3 AM');
  });

  test('late at night the first pickup date moves to tomorrow', () {
    expect(firstPickupDate(DateTime(2026, 11, 11, 23, 30)), DateTime(2026, 11, 12));
    expect(firstPickupDate(DateTime(2026, 11, 11, 22)), DateTime(2026, 11, 11));
  });
}
