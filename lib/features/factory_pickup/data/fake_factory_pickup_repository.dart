import '../../../core/error/app_exception.dart';
import '../../../core/storage/local_store.dart';
import '../domain/factory_pickup.dart';

/// Keeps pickups on the device, for the demo build without a server.
class FakeFactoryPickupRepository implements FactoryPickupRepository {
  FakeFactoryPickupRepository(this._store);

  final LocalStore _store;

  static const _key = 'factory_pickups';

  static const _factories = [
    PickupFactory(id: 'F1', name: 'Bhiwandi plant', city: 'Bhiwandi', address: 'Plot 12, MIDC, Bhiwandi 421302', phone: '+917009090977', loadingHours: '5 AM - 8 PM'),
    PickupFactory(id: 'F2', name: 'Vasai plant', city: 'Vasai', address: 'Gala 4, Sativali Road, Vasai East 401208', phone: '+917009090977', loadingHours: '6 AM - 9 PM'),
  ];

  List<FactoryPickup> _read() => (_store.readList(_key) ?? const []).map(FactoryPickup.fromJson).toList();

  Future<void> _write(List<FactoryPickup> items) => _store.writeList(_key, items.map((p) => p.toJson()).toList());

  @override
  Future<List<PickupFactory>> factories() async => _factories;

  @override
  Future<List<FactoryPickup>> pickups() async {
    await fakeLatency();
    return _read()..sort((a, b) => b.date.compareTo(a.date));
  }

  @override
  Future<FactoryPickup> book(PickupBooking booking) async {
    await fakeLatency();
    if (booking.quantity <= 0) throw const AppException('Enter the quantity');
    final pickup = FactoryPickup(
      id: 'FP-${DateTime.now().millisecondsSinceEpoch}',
      factoryId: booking.factory.id,
      factoryName: booking.factory.name,
      productId: booking.productId,
      productName: booking.productName,
      quantity: booking.quantity,
      date: booking.date,
      slot: booking.slot,
      notes: booking.notes,
      requestedAt: DateTime.now(),
      status: PickupStatus.requested,
    );
    await _write([..._read(), pickup]);
    return pickup;
  }

  @override
  Future<void> cancel(String id) async {
    await _write([for (final p in _read()) p.id == id ? p.copyWith(status: PickupStatus.cancelled) : p]);
  }
}
