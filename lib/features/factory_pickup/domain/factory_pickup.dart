import 'dart:ui';

import '../../../core/theme/app_colors.dart';

/// A factory a dealer can collect ice from.
class PickupFactory {
  const PickupFactory({required this.id, required this.name, required this.city, required this.address, required this.phone, required this.loadingHours});

  final String id;
  final String name;
  final String city;
  final String address;
  final String phone;
  final String loadingHours;

  factory PickupFactory.fromJson(Map<String, dynamic> j) => PickupFactory(
    id: j['id'] as String,
    name: j['name'] as String,
    city: j['city'] as String? ?? '',
    address: j['address'] as String? ?? '',
    phone: j['phone'] as String? ?? '',
    loadingHours: j['loadingHours'] as String? ?? '',
  );
}

enum PickupStatus {
  requested('Waiting for confirmation', AppColors.amber600),
  confirmed('Confirmed', AppColors.sky600),
  collected('Collected', AppColors.green600),
  declined('Declined', AppColors.red600),
  cancelled('Cancelled', AppColors.neutral500);

  const PickupStatus(this.label, this.color);

  final String label;
  final Color color;

  bool get canCancel => this == requested || this == confirmed;
}

/// The dealer collects ice at a factory with their own vehicle, on a date and in a time slot.
class FactoryPickup {
  const FactoryPickup({
    required this.id,
    required this.factoryId,
    required this.factoryName,
    required this.productId,
    required this.productName,
    required this.quantity,
    required this.date,
    required this.slot,
    required this.notes,
    required this.requestedAt,
    required this.status,
    this.staffNote = '',
  });

  final String id;
  final String factoryId;
  final String factoryName;
  final String productId;
  final String productName;
  final int quantity;
  final DateTime date;
  final String slot;
  final String notes;
  final DateTime requestedAt;
  final PickupStatus status;

  /// Why the factory declined, when it did.
  final String staffNote;

  FactoryPickup copyWith({PickupStatus? status}) => FactoryPickup(
    id: id, factoryId: factoryId, factoryName: factoryName, productId: productId, productName: productName, quantity: quantity,
    date: date, slot: slot, notes: notes, requestedAt: requestedAt, status: status ?? this.status, staffNote: staffNote,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'factoryId': factoryId,
    'factoryName': factoryName,
    'productId': productId,
    'productName': productName,
    'quantity': quantity,
    'date': date.toIso8601String(),
    'slot': slot,
    'notes': notes,
    'requestedAt': requestedAt.toIso8601String(),
    'status': status.name,
    'staffNote': staffNote,
  };

  factory FactoryPickup.fromJson(Map<String, dynamic> j) => FactoryPickup(
    id: j['id'] as String,
    factoryId: j['factoryId'] as String,
    factoryName: j['factoryName'] as String? ?? '',
    productId: j['productId'] as String,
    productName: j['productName'] as String? ?? '',
    quantity: (j['quantity'] as num).toInt(),
    date: DateTime.parse(j['date'] as String),
    slot: j['slot'] as String? ?? '',
    notes: j['notes'] as String? ?? '',
    requestedAt: DateTime.parse(j['requestedAt'] as String),
    status: PickupStatus.values.asNameMap()[j['status']] ?? PickupStatus.requested,
    staffNote: j['staffNote'] as String? ?? '',
  );
}

/// What the dealer fills in to book a pickup.
class PickupBooking {
  const PickupBooking({required this.factory, required this.productId, required this.productName, required this.quantity, required this.date, required this.slot, this.notes = ''});

  final PickupFactory factory;
  final String productId;
  final String productName;
  final int quantity;
  final DateTime date;
  final String slot;
  final String notes;

  Map<String, dynamic> toJson() => {
    'factoryId': factory.id,
    'productId': productId,
    'quantity': quantity,
    'date': date.toIso8601String(),
    'slot': slot,
    'notes': notes,
  };
}

abstract interface class FactoryPickupRepository {
  Future<List<PickupFactory>> factories();

  Future<List<FactoryPickup>> pickups();

  Future<FactoryPickup> book(PickupBooking booking);

  Future<void> cancel(String id);
}
