import '../../../core/network/api_client.dart';
import '../domain/factory_pickup.dart';

class ApiFactoryPickupRepository implements FactoryPickupRepository {
  ApiFactoryPickupRepository(this._api);

  final ApiClient _api;

  @override
  Future<List<PickupFactory>> factories() async => (await _api.get('/dealer/factories') as Object).mapped(PickupFactory.fromJson);

  @override
  Future<List<FactoryPickup>> pickups() async => (await _api.get('/dealer/factory-pickups') as Object).mapped(FactoryPickup.fromJson);

  @override
  Future<FactoryPickup> book(PickupBooking booking) async =>
      FactoryPickup.fromJson(await _api.post('/dealer/factory-pickups', booking.toJson()) as Map<String, dynamic>);

  @override
  Future<void> cancel(String id) => _api.delete('/dealer/factory-pickups/$id');
}
