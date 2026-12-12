import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';

import 'dineflow_repository.dart';
import 'models.dart';
import 'order_status_chip.dart';
import 'receipt.dart';

class AdminOrdersPage extends StatefulWidget {
  const AdminOrdersPage({super.key, required this.repository});

  final DineFlowRepository repository;

  @override
  State<AdminOrdersPage> createState() => _AdminOrdersPageState();
}

class _AdminOrdersPageState extends State<AdminOrdersPage> {
  static const _statuses = [
    'All',
    'Pending',
    'Accepted',
    'Preparing',
    'Ready',
    'Completed',
    'Rejected',
  ];

  String _selectedStatus = 'All';
  String _searchQuery = '';
  late final Stream<List<DineOrder>> _ordersStream;

  @override
  void initState() {
    super.initState();
    _ordersStream = widget.repository.watchAllOrders();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text(
        'Order management',
        style: TextStyle(fontWeight: FontWeight.w700),
      ),
    ),
    body: StreamBuilder<List<DineOrder>>(
      stream: _ordersStream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                'Could not load customer orders: ${snapshot.error}',
                textAlign: TextAlign.center,
              ),
            ),
          );
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        final allOrders = snapshot.data!;
        final query = _searchQuery.trim().toLowerCase();
        final orders = allOrders.where((order) {
          final matchesStatus =
              _selectedStatus == 'All' || order.status == _selectedStatus;
          final matchesSearch =
              query.isEmpty ||
              order.customerName.toLowerCase().contains(query) ||
              order.customerEmail.toLowerCase().contains(query) ||
              order.id.toLowerCase().contains(query);
          return matchesStatus && matchesSearch;
        }).toList();

        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _OrderSummary(orders: allOrders),
            const SizedBox(height: 18),
            TextField(
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                hintText: 'Search customer or order number',
              ),
              onChanged: (value) => setState(() => _searchQuery = value),
            ),
            const SizedBox(height: 12),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: _statuses
                    .map(
                      (status) => Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(status),
                          selected: _selectedStatus == status,
                          onSelected: (_) =>
                              setState(() => _selectedStatus = status),
                        ),
                      ),
                    )
                    .toList(),
              ),
            ),
            const SizedBox(height: 12),
            if (orders.isEmpty)
              _EmptyOrders(
                title: allOrders.isEmpty
                    ? 'No customer orders yet'
                    : 'No matching orders',
                message: allOrders.isEmpty
                    ? 'New orders will appear here as customers check out.'
                    : 'Try another status or search term.',
              )
            else
              ...orders.map(
                (order) => _ManageOrderCard(
                  order: order,
                  onStatus: (status) => _updateOrder(order, status),
                  onReceipt: () => downloadReceipt(context, order),
                ),
              ),
          ],
        );
      },
    ),
  );

  Future<void> _updateOrder(DineOrder order, String status) async {
    try {
      await widget.repository.updateOrderStatus(order.id, status);
    } on FirebaseException catch (error) {
      _showMessage('Could not update order: ${error.message ?? error.code}');
    } on StateError catch (error) {
      _showMessage(error.message);
    }
  }

  void _showMessage(String? message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message ?? 'The order could not be updated.')),
    );
  }
}

class _OrderSummary extends StatelessWidget {
  const _OrderSummary({required this.orders});

  final List<DineOrder> orders;

  @override
  Widget build(BuildContext context) {
    final pending = orders.where((order) => order.status == 'Pending').length;
    final inProgress = orders
        .where(
          (order) => ['Accepted', 'Preparing', 'Ready'].contains(order.status),
        )
        .length;
    final completed = orders
        .where((order) => order.status == 'Completed')
        .length;
    return Row(
      children: [
        Expanded(
          child: _SummaryTile(label: 'New', value: pending),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _SummaryTile(label: 'In progress', value: inProgress),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _SummaryTile(label: 'Completed', value: completed),
        ),
      ],
    );
  }
}

class _SummaryTile extends StatelessWidget {
  const _SummaryTile({required this.label, required this.value});

  final String label;
  final int value;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
      child: Column(
        children: [
          Text(
            '$value',
            style: Theme.of(context).textTheme.titleLarge
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 2),
          Text(label, textAlign: TextAlign.center),
        ],
      ),
    ),
  );
}

class _ManageOrderCard extends StatelessWidget {
  const _ManageOrderCard({
    required this.order,
    required this.onStatus,
    required this.onReceipt,
  });

  final DineOrder order;
  final ValueChanged<String> onStatus;
  final VoidCallback onReceipt;

  @override
  Widget build(BuildContext context) {
    final nextStatus = switch (order.status) {
      'Pending' => 'Accepted',
      'Accepted' => 'Preparing',
      'Preparing' => 'Ready',
      'Ready' => 'Completed',
      _ => null,
    };

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        order.customerName,
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      if (order.customerEmail.isNotEmpty)
                        Text(order.customerEmail),
                    ],
                  ),
                ),
                OrderStatusChip(status: order.status),
              ],
            ),
            const SizedBox(height: 8),
            Text('Order #${order.id}'),
            if (order.createdAt != null)
              Text('Placed ${_formatDate(order.createdAt!)}'),
            const SizedBox(height: 4),
            Text('${order.restaurant} • ${order.paymentMethod}'),
            const Divider(height: 20),
            ...order.items.map(
              (item) => Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  children: [
                    Expanded(child: Text('${item.quantity} × ${item.name}')),
                    Text('PHP ${item.total.toStringAsFixed(2)}'),
                  ],
                ),
              ),
            ),
            const Divider(height: 20),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Total  PHP ${order.total.toStringAsFixed(2)}',
                    style: Theme.of(context).textTheme.titleSmall
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
                TextButton.icon(
                  onPressed: onReceipt,
                  icon: const Icon(Icons.receipt_outlined),
                  label: const Text('Receipt'),
                ),
              ],
            ),
            if (order.status == 'Pending')
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => onStatus('Rejected'),
                      child: const Text('Reject'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton(
                      onPressed: () => onStatus('Accepted'),
                      child: const Text('Accept order'),
                    ),
                  ),
                ],
              )
            else if (nextStatus != null)
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () => onStatus(nextStatus),
                  child: Text(switch (order.status) {
                    'Accepted' => 'Start preparing',
                    'Preparing' => 'Mark ready',
                    'Ready' => 'Complete order',
                    _ => 'Update order',
                  }),
                ),
              ),
          ],
        ),
      ),
    );
  }

  String _formatDate(DateTime dateTime) {
    final date = dateTime.toLocal();
    final hour = date.hour % 12 == 0 ? 12 : date.hour % 12;
    final minute = date.minute.toString().padLeft(2, '0');
    final period = date.hour < 12 ? 'AM' : 'PM';
    return '${date.month}/${date.day}/${date.year} at $hour:$minute $period';
  }
}

class _EmptyOrders extends StatelessWidget {
  const _EmptyOrders({required this.title, required this.message});

  final String title;
  final String message;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 18),
    child: Column(
      children: [
        const Icon(Icons.receipt_long_outlined, size: 42),
        const SizedBox(height: 12),
        Text(
          title,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.titleMedium
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 6),
        Text(message, textAlign: TextAlign.center),
      ],
    ),
  );
}
