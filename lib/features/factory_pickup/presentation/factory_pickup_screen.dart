import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/contact_launcher.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../cart/domain/delivery_slots.dart';
import '../../catalog/domain/product.dart';
import '../../catalog/presentation/catalog_providers.dart';
import '../data/api_factory_pickup_repository.dart';
import '../data/fake_factory_pickup_repository.dart';
import '../domain/factory_pickup.dart';

final factoryPickupRepositoryProvider = Provider<FactoryPickupRepository>(
  (ref) => useFakeBackend ? FakeFactoryPickupRepository(ref.watch(dealerStoreProvider)) : ApiFactoryPickupRepository(ref.watch(apiProvider)),
);

final pickupFactoriesProvider = FutureProvider<List<PickupFactory>>((ref) => ref.watch(factoryPickupRepositoryProvider).factories());

final factoryPickupsProvider = FutureProvider<List<FactoryPickup>>((ref) => ref.watch(factoryPickupRepositoryProvider).pickups());

/// Book a pickup at a factory, then see the ones already booked below the form.
class FactoryPickupScreen extends ConsumerWidget {
  const FactoryPickupScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final factories = ref.watch(pickupFactoriesProvider);
    final products = ref.watch(productsProvider);
    final pickups = ref.watch(factoryPickupsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Factory pickup')),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(pickupFactoriesProvider);
          ref.invalidate(factoryPickupsProvider);
          await ref.read(factoryPickupsProvider.future);
        },
        child: ListView(
          padding: AppSpacing.page,
          children: [
            const NoticeBanner('Collect ice from our factory with your own vehicle. Choose the date, time slot and quantity, and we will keep it ready.'),
            const SizedBox(height: 12),
            switch ((factories, products)) {
              (AsyncData(value: final f), AsyncData(value: final p)) when f.isEmpty || p.isEmpty =>
                const EmptyState(icon: Icons.factory_outlined, title: 'Factory pickup is not open right now', message: 'Please place a delivery order instead.'),
              (AsyncData(value: final f), AsyncData(value: final p)) => _BookingForm(factories: f, products: [for (final x in p) if (!x.isReturnable) x]),
              (AsyncError(:final error), _) || (_, AsyncError(:final error)) => Text('$error', style: const TextStyle(color: AppColors.red600)),
              _ => const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator())),
            },
            const SectionTitle('My factory pickups'),
            AsyncBody(
              value: pickups,
              builder: (list) => list.isEmpty
                  ? const Padding(padding: EdgeInsets.symmetric(vertical: 12), child: Text('No pickups booked yet.'))
                  : Column(children: [for (final p in list) _PickupTile(pickup: p)]),
            ),
          ],
        ),
      ),
    );
  }
}

class _BookingForm extends ConsumerStatefulWidget {
  const _BookingForm({required this.factories, required this.products});

  final List<PickupFactory> factories;
  final List<Product> products;

  @override
  ConsumerState<_BookingForm> createState() => _BookingFormState();
}

class _BookingFormState extends ConsumerState<_BookingForm> {
  final _form = GlobalKey<FormState>();
  final _quantity = TextEditingController();
  final _notes = TextEditingController();
  late String _factoryId = widget.factories.first.id;
  String? _productId;
  late DateTime _date = firstDeliveryDate(DateTime.now());
  String? _slot;
  bool _saving = false;

  @override
  void dispose() {
    _quantity.dispose();
    _notes.dispose();
    super.dispose();
  }

  PickupFactory get _factory => widget.factories.firstWhere((f) => f.id == _factoryId, orElse: () => widget.factories.first);

  Product? get _product => widget.products.where((p) => p.id == _productId).firstOrNull;

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(context: context, initialDate: _date, firstDate: firstDeliveryDate(now), lastDate: now.add(const Duration(days: 30)));
    if (picked != null) {
      setState(() {
        _date = picked;
        _slot = null;
      });
    }
  }

  Future<void> _book() async {
    if (!_form.currentState!.validate()) return;
    if (_slot == null) {
      showMessage(context, 'Select a time slot', isError: true);
      return;
    }
    final product = _product!;
    setState(() => _saving = true);
    try {
      await ref.read(factoryPickupRepositoryProvider).book(PickupBooking(
        factory: _factory,
        productId: product.id,
        productName: product.name,
        quantity: int.parse(_quantity.text.trim()),
        date: _date,
        slot: _slot!,
        notes: _notes.text.trim(),
      ));
      ref.invalidate(factoryPickupsProvider);
      if (!mounted) return;
      showMessage(context, 'Pickup booked. We will confirm it shortly.');
      _form.currentState!.reset();
      _quantity.clear();
      _notes.clear();
      setState(() {
        _productId = null;
        _slot = null;
      });
    } catch (e) {
      if (mounted) showMessage(context, '$e', isError: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final slots = availableSlots(_date, DateTime.now());
    final factory = _factory;
    final product = _product;
    return Form(
      key: _form,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.factories.length > 1) ...[
            LabeledField(
              label: 'Factory',
              child: DropdownButtonFormField<String>(
                initialValue: _factoryId,
                isExpanded: true,
                decoration: const InputDecoration(hintText: 'Select the factory'),
                items: [for (final f in widget.factories) DropdownMenuItem(value: f.id, child: Text('${f.name}, ${f.city}', overflow: TextOverflow.ellipsis))],
                onChanged: (id) => setState(() => _factoryId = id ?? _factoryId),
              ),
            ),
            const SizedBox(height: 8),
          ],
          AppCard(
            child: Row(
              children: [
                const Icon(Icons.factory_outlined, color: AppColors.sky600),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(factory.name, style: Theme.of(context).textTheme.labelLarge),
                      if (factory.address.isNotEmpty) Text(factory.address),
                      if (factory.loadingHours.isNotEmpty) Text('Loading hours: ${factory.loadingHours}', style: Theme.of(context).textTheme.bodySmall),
                    ],
                  ),
                ),
                if (factory.phone.isNotEmpty)
                  IconButton(tooltip: 'Call the factory', icon: const Icon(Icons.call_outlined), onPressed: () => ContactLauncher.call(factory.phone)),
              ],
            ),
          ),
          const SizedBox(height: 12),
          LabeledField(
            label: 'Product',
            child: DropdownButtonFormField<String>(
              initialValue: _productId,
              isExpanded: true,
              decoration: const InputDecoration(hintText: 'Select the ice to collect'),
              items: [for (final p in widget.products) DropdownMenuItem(value: p.id, child: Text('${p.name} (${p.packSize})', overflow: TextOverflow.ellipsis))],
              validator: (v) => v == null ? 'Select the product' : null,
              onChanged: (id) => setState(() => _productId = id),
            ),
          ),
          const SizedBox(height: 12),
          LabeledField(
            label: 'Quantity${product == null ? '' : ' (${product.unit})'}',
            child: TextFormField(
              controller: _quantity,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(5)],
              decoration: const InputDecoration(hintText: 'Enter the quantity'),
              validator: (v) {
                final n = int.tryParse(v?.trim() ?? '');
                if (n == null || n <= 0) return 'Enter the quantity';
                if (n > 10000) return 'For more than 10,000 please call us';
                return null;
              },
            ),
          ),
          const SectionTitle('Pickup date'),
          AppCard(
            onTap: _pickDate,
            child: Row(
              children: [
                const Icon(Icons.calendar_today_outlined, size: 20, color: AppColors.sky600),
                const SizedBox(width: 10),
                Expanded(child: Text(formatDateShort(_date))),
                const Text('Change'),
              ],
            ),
          ),
          const SectionTitle('Time slot'),
          if (slots.isEmpty)
            const NoticeBanner('No more slots today. Please choose another day.')
          else
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final slot in slots) ChoiceChip(label: Text(slot), selected: _slot == slot, onSelected: (_) => setState(() => _slot = slot)),
              ],
            ),
          const SizedBox(height: 12),
          LabeledField(
            label: 'Note for the factory (optional)',
            child: TextFormField(
              controller: _notes,
              maxLength: 300,
              decoration: const InputDecoration(hintText: 'For example: vehicle number or driver name'),
            ),
          ),
          const SizedBox(height: 4),
          LoadingButton(label: 'Book factory pickup', loading: _saving, onPressed: _book),
        ],
      ),
    );
  }
}

class _PickupTile extends ConsumerWidget {
  const _PickupTile({required this.pickup});

  final FactoryPickup pickup;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Text('${pickup.quantity} × ${pickup.productName}', style: Theme.of(context).textTheme.labelLarge)),
                StatusChip(pickup.status.label, color: pickup.status.color),
              ],
            ),
            const SizedBox(height: 4),
            Text('${formatDateShort(pickup.date)}, ${pickup.slot}'),
            Text(pickup.factoryName, style: Theme.of(context).textTheme.bodySmall),
            if (pickup.notes.isNotEmpty) Text(pickup.notes, style: Theme.of(context).textTheme.bodySmall),
            if (pickup.staffNote.isNotEmpty) Text('Factory: ${pickup.staffNote}', style: const TextStyle(color: AppColors.red600)),
            if (pickup.status.canCancel)
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () async {
                    if (!await confirmDialog(context, title: 'Cancel this pickup?', message: 'The factory will be told you are not coming.', confirmLabel: 'Cancel pickup')) return;
                    try {
                      await ref.read(factoryPickupRepositoryProvider).cancel(pickup.id);
                      ref.invalidate(factoryPickupsProvider);
                    } catch (e) {
                      if (context.mounted) showMessage(context, '$e', isError: true);
                    }
                  },
                  child: const Text('Cancel'),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
