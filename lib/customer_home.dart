import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';

import 'app_theme.dart';
import 'dineflow_repository.dart';
import 'menu_catalog.dart';
import 'models.dart';
import 'order_status_chip.dart';
import 'receipt.dart';

class CustomerHome extends StatefulWidget {
  const CustomerHome({super.key, required this.repository, required this.user});

  final DineFlowRepository repository;
  final User user;

  @override
  State<CustomerHome> createState() => _CustomerHomeState();
}

class _CustomerHomeState extends State<CustomerHome> {
  final Map<String, CartEntry> _cart = {};
  int _tabIndex = 0;
  bool _isOrderPending = false;
  String _restaurant = 'All';
  String _category = 'All';
  String _search = '';

  int get _cartCount =>
      _cart.values.fold(0, (total, entry) => total + entry.quantity);

  void _addToCart(FoodItem food) {
    if (_isOrderPending) {
      _showMessage('Wait for your current order to be confirmed first.');
      return;
    }
    final otherRestaurant = _cart.values.any(
      (entry) => entry.food.restaurant != food.restaurant,
    );
    if (otherRestaurant) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Finish your current restaurant order before switching.',
          ),
        ),
      );
      return;
    }
    setState(() {
      final current = _cart[food.id];
      _cart[food.id] = current == null
          ? CartEntry(food: food, quantity: 1)
          : current.withQuantity(current.quantity + 1);
    });
  }

  Future<void> _openCheckout() async {
    if (_cart.isEmpty || _isOrderPending) return;
    final submission = await Navigator.of(context).push<OrderSubmission>(
      MaterialPageRoute(
        builder: (_) => CheckoutScreen(
          repository: widget.repository,
          user: widget.user,
          entries: _cart.values.toList(),
        ),
      ),
    );
    if (submission == null || !mounted) return;
    setState(() {
      _isOrderPending = true;
      _tabIndex = 1;
    });
    _showMessage('Order submitted; waiting for server confirmation.');
    unawaited(
      submission.serverConfirmation.then<void>(
        (_) {
          if (!mounted) return;
          setState(() {
            _cart.clear();
            _isOrderPending = false;
          });
          _showMessage('Order confirmed.');
        },
        onError: (Object error, StackTrace stackTrace) {
          if (!mounted) return;
          setState(() => _isOrderPending = false);
          _showMessage(
            'Order could not be confirmed: $error. Your cart is saved.',
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final titles = ['Discover', 'My orders', 'Profile'];
    return Scaffold(
      appBar: AppBar(
        leading: Padding(
          padding: const EdgeInsets.all(8),
          child: Image.asset(
            'assets/images/dineflow_logo.jpeg',
            fit: BoxFit.contain,
          ),
        ),
        title: Text(
          titles[_tabIndex],
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        actions: [
          if (_tabIndex == 0)
            Padding(
              padding: const EdgeInsets.only(right: 10),
              child: Badge(
                isLabelVisible: _cartCount > 0,
                label: Text('$_cartCount'),
                child: IconButton(
                  tooltip: 'Open cart',
                  onPressed: _isOrderPending ? null : _openCheckout,
                  icon: const Icon(Icons.shopping_bag_outlined),
                ),
              ),
            ),
        ],
      ),
      body: IndexedStack(
        index: _tabIndex,
        children: [_discover(), _orders(), _profile()],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tabIndex,
        onDestinationSelected: (index) => setState(() => _tabIndex = index),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.restaurant_menu_outlined),
            selectedIcon: Icon(Icons.restaurant_menu),
            label: 'Menu',
          ),
          NavigationDestination(
            icon: Icon(Icons.receipt_long_outlined),
            label: 'Orders',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            label: 'Profile',
          ),
        ],
      ),
    );
  }

  Widget _discover() => StreamBuilder<List<FoodItem>>(
    stream: widget.repository.watchFoods(),
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return _ErrorPanel(
          message: 'Could not load the menu: ${snapshot.error}',
        );
      }
      if (!snapshot.hasData) {
        return const Center(child: CircularProgressIndicator());
      }
      final menu = mergeBuiltInMenuItems(snapshot.data!);
      final foods = filterMenuItems(
        foods: menu,
        restaurant: _restaurant,
        category: _category,
        search: _search,
      );
      final categories = {
        'All',
        ...menu
            .where(
              (food) => _restaurant == 'All' || food.restaurant == _restaurant,
            )
            .map((food) => food.category),
      }.toList();
      return CustomScrollView(
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 18),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE9EDDF),
                    borderRadius: BorderRadius.circular(22),
                  ),
                  child: const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'A little something delicious',
                        style: TextStyle(
                          fontSize: 21,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      SizedBox(height: 6),
                      Text('Explore the favorites from your local spots.'),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                TextField(
                  onChanged: (value) => setState(() => _search = value),
                  decoration: const InputDecoration(
                    hintText: 'Search dishes and drinks',
                    prefixIcon: Icon(Icons.search),
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  'Restaurants',
                  style: Theme.of(context).textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 10),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: ['All', ...restaurants].map((name) {
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(name),
                          selected: _restaurant == name,
                          onSelected: (_) => setState(() {
                            _restaurant = name;
                            _category = 'All';
                          }),
                        ),
                      );
                    }).toList(),
                  ),
                ),
                const SizedBox(height: 15),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: categories.map((name) {
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: FilterChip(
                          label: Text(name),
                          selected: _category == name,
                          onSelected: (_) => setState(() => _category = name),
                        ),
                      );
                    }).toList(),
                  ),
                ),
                const SizedBox(height: 10),
              ]),
            ),
          ),
          if (foods.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: _EmptyPanel(
                icon: Icons.search_off,
                title: 'No menu items found',
                message: snapshot.data!.isEmpty
                    ? 'The restaurants are preparing their menus.'
                    : 'Try another search or category.',
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(18, 0, 18, 20),
              sliver: SliverList.separated(
                itemCount: foods.length,
                separatorBuilder: (context, index) =>
                    const SizedBox(height: 12),
                itemBuilder: (context, index) => _FoodCard(
                  food: foods[index],
                  onAdd: () => _addToCart(foods[index]),
                ),
              ),
            ),
        ],
      );
    },
  );

  Widget _orders() => StreamBuilder<List<DineOrder>>(
    stream: widget.repository.watchCustomerOrders(widget.user.uid),
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return _ErrorPanel(message: 'Could not load orders: ${snapshot.error}');
      }
      if (!snapshot.hasData) {
        return const Center(child: CircularProgressIndicator());
      }
      if (snapshot.data!.isEmpty) {
        return const _EmptyPanel(
          icon: Icons.receipt_long_outlined,
          title: 'No orders yet',
          message: 'Your order status and receipts will appear here.',
        );
      }
      return ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: snapshot.data!.length,
        separatorBuilder: (context, index) => const SizedBox(height: 12),
        itemBuilder: (context, index) {
          final order = snapshot.data![index];
          return _OrderCard(
            order: order,
            onReceipt: () => downloadReceipt(context, order),
            onEdit: order.status == 'Pending' ? () => _editOrder(order) : null,
            onDelete: order.status == 'Pending'
                ? () => _deleteOrder(order)
                : null,
          );
        },
      );
    },
  );

  Future<void> _editOrder(DineOrder order) async {
    final edits = await showDialog<_OrderEdits>(
      context: context,
      builder: (context) => _EditOrderDialog(order: order),
    );
    if (edits == null) return;
    try {
      await widget.repository.updateCustomerOrder(
        id: order.id,
        quantities: edits.quantities,
        paymentMethod: edits.paymentMethod,
      );
      if (mounted) _showMessage('Order updated.');
    } on FirebaseException catch (error) {
      if (mounted) _showMessage('Could not update order: ${error.message}');
    } on StateError catch (error) {
      if (mounted) _showMessage(error.message);
    }
  }

  Future<void> _deleteOrder(DineOrder order) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete order?'),
        content: const Text('This will permanently remove your pending order.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep order'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await widget.repository.deleteCustomerOrder(order.id);
      if (mounted) _showMessage('Order deleted.');
    } on FirebaseException catch (error) {
      if (mounted) _showMessage('Could not delete order: ${error.message}');
    } on StateError catch (error) {
      if (mounted) _showMessage(error.message);
    }
  }

  Widget _profile() => FutureBuilder<String>(
    future: widget.repository.getCustomerName(widget.user),
    builder: (context, snapshot) {
      final name = snapshot.data ?? widget.user.displayName ?? 'Customer';
      return ListView(
        padding: const EdgeInsets.all(20),
        children: [
          CircleAvatar(
            radius: 38,
            backgroundColor: const Color(0xFFE9EDDF),
            child: Text(
              name.isEmpty ? '?' : name[0].toUpperCase(),
              style: const TextStyle(
                fontSize: 28,
                color: olive,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            name,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          Text(
            widget.user.email ?? '',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 24),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.edit_outlined),
                  title: const Text('Edit profile'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _editProfile(name),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.logout),
                  title: const Text('Sign out'),
                  onTap: widget.repository.signOut,
                ),
              ],
            ),
          ),
        ],
      );
    },
  );

  Future<void> _editProfile(String currentName) async {
    final controller = TextEditingController(text: currentName);
    final name = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Edit profile'),
        content: TextField(
          controller: controller,
          autofocus: true,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(labelText: 'Full name'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text.trim()),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (name == null || name.trim().isEmpty) return;
    try {
      await widget.repository.updateProfile(user: widget.user, name: name);
      if (mounted) setState(() {});
    } on FirebaseException catch (error) {
      if (mounted) _showMessage('Could not update profile: ${error.message}');
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }
}

class CheckoutScreen extends StatefulWidget {
  const CheckoutScreen({
    super.key,
    required this.repository,
    required this.user,
    required this.entries,
  });

  final DineFlowRepository repository;
  final User user;
  final List<CartEntry> entries;

  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  String _paymentMethod = 'Cash';
  bool _isSubmitting = false;
  String? _error;
  late final String _orderId;
  late final Map<String, int> _quantities;

  @override
  void initState() {
    super.initState();
    _orderId = widget.repository.newOrderId();
    _quantities = {
      for (final entry in widget.entries) entry.food.id: entry.quantity,
    };
  }

  List<CartEntry> get _entries => widget.entries
      .where((entry) => (_quantities[entry.food.id] ?? 0) > 0)
      .map((entry) => entry.withQuantity(_quantities[entry.food.id]!))
      .toList();

  double get _total =>
      _entries.fold(0, (amount, entry) => amount + entry.total);

  void _changeQuantity(CartEntry entry, int amount) {
    setState(() {
      final quantity = (_quantities[entry.food.id] ?? 0) + amount;
      if (quantity <= 0) {
        _quantities.remove(entry.food.id);
      } else {
        _quantities[entry.food.id] = quantity;
      }
    });
  }

  Future<void> _placeOrder() async {
    if (_entries.isEmpty) {
      setState(() => _error = 'Add at least one item to your order.');
      return;
    }
    setState(() {
      _isSubmitting = true;
      _error = null;
    });
    try {
      final name = widget.user.displayName?.trim().isNotEmpty == true
          ? widget.user.displayName!.trim()
          : widget.user.email ?? 'Customer';
      final submission = await widget.repository.placeOrder(
        orderId: _orderId,
        entries: _entries,
        restaurant: _entries.first.food.restaurant,
        paymentMethod: _paymentMethod,
        customerName: name,
      );
      if (mounted) Navigator.pop(context, submission);
    } on FirebaseException catch (error) {
      if (mounted) setState(() => _error = error.message ?? error.code);
    } on StateError catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Your order')),
      body: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          Text(
            widget.entries.first.food.restaurant,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 10),
          if (_entries.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 20),
              child: Text('Your cart is empty. Add an item to continue.'),
            ),
          ..._entries.map(
            (entry) => Card(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: ListTile(
                  title: Text(entry.food.name),
                  subtitle: Text(
                    'PHP ${entry.food.price.toStringAsFixed(2)} each',
                  ),
                  leading: CircleAvatar(
                    backgroundColor: const Color(0xFFE9EDDF),
                    child: Text(
                      '${entry.quantity}',
                      style: const TextStyle(color: olive),
                    ),
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        onPressed: () => _changeQuantity(entry, -1),
                        icon: const Icon(Icons.remove_circle_outline),
                      ),
                      Text('PHP ${entry.total.toStringAsFixed(2)}'),
                      IconButton(
                        onPressed: () => _changeQuantity(entry, 1),
                        icon: const Icon(Icons.add_circle_outline),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Payment method',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 6),
          RadioGroup<String>(
            groupValue: _paymentMethod,
            onChanged: (value) => setState(() => _paymentMethod = value!),
            child: Column(
              children: [
                for (final method in const [
                  ('Cash', Icons.payments_outlined, 'Pay at the restaurant'),
                  ('Card', Icons.credit_card, 'Pay by card at the counter'),
                  (
                    'E-wallet',
                    Icons.account_balance_wallet_outlined,
                    'Pay using the restaurant QR',
                  ),
                ])
                  RadioListTile<String>(
                    value: method.$1,
                    title: Text(method.$1),
                    subtitle: Text(method.$3),
                    secondary: Icon(method.$2),
                    contentPadding: EdgeInsets.zero,
                  ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Payment is arranged with the restaurant; no online charge is made in this app.',
            style: TextStyle(color: Colors.black54),
          ),
          const SizedBox(height: 20),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Total', style: TextStyle(fontSize: 18)),
              Text(
                'PHP ${_total.toStringAsFixed(2)}',
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(
              _error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ],
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _isSubmitting || _entries.isEmpty ? null : _placeOrder,
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 15),
            ),
            child: _isSubmitting
                ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Place order'),
          ),
        ],
      ),
    );
  }
}

class _FoodCard extends StatelessWidget {
  const _FoodCard({required this.food, required this.onAdd});

  final FoodItem food;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) => Card(
    clipBehavior: Clip.antiAlias,
    child: Row(
      children: [
        SizedBox(
          width: 102,
          height: 112,
          child: food.imageUrl.isEmpty
              ? const ColoredBox(
                  color: Color(0xFFE9EDDF),
                  child: Icon(Icons.fastfood_outlined, size: 32, color: olive),
                )
              : food.imageUrl.startsWith('assets/')
              ? Image.asset(
                  food.imageUrl,
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) =>
                      const ColoredBox(
                        color: Color(0xFFE9EDDF),
                        child: Icon(Icons.fastfood_outlined, color: olive),
                      ),
                )
              : Image.network(
                  food.imageUrl,
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) =>
                      const ColoredBox(
                        color: Color(0xFFE9EDDF),
                        child: Icon(Icons.fastfood_outlined, color: olive),
                      ),
                ),
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(13, 11, 6, 11),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  food.restaurant,
                  style: const TextStyle(
                    color: olive,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  food.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                if (food.description.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(
                    food.description,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
                const SizedBox(height: 5),
                Text(
                  'PHP ${food.price.toStringAsFixed(2)}',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ],
            ),
          ),
        ),
        IconButton(
          tooltip: 'Add to cart',
          onPressed: onAdd,
          icon: const Icon(Icons.add_circle, color: olive, size: 30),
        ),
      ],
    ),
  );
}

class _OrderCard extends StatelessWidget {
  const _OrderCard({
    required this.order,
    required this.onReceipt,
    this.onEdit,
    this.onDelete,
  });

  final DineOrder order;
  final VoidCallback onReceipt;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  order.restaurant,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              OrderStatusChip(status: order.status),
            ],
          ),
          const SizedBox(height: 7),
          Text(
            order.items
                .map((item) => '${item.quantity} x ${item.name}')
                .join(', '),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('PHP ${order.total.toStringAsFixed(2)}'),
              TextButton.icon(
                onPressed: onReceipt,
                icon: const Icon(Icons.download_outlined),
                label: const Text('Receipt'),
              ),
            ],
          ),
          if (onEdit != null || onDelete != null)
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton.icon(
                  onPressed: onEdit,
                  icon: const Icon(Icons.edit_outlined),
                  label: const Text('Edit'),
                ),
                TextButton.icon(
                  onPressed: onDelete,
                  icon: const Icon(Icons.delete_outline),
                  label: const Text('Delete'),
                ),
              ],
            ),
          _OrderProgress(status: order.status),
        ],
      ),
    ),
  );
}

class _OrderEdits {
  const _OrderEdits({required this.quantities, required this.paymentMethod});

  final List<int> quantities;
  final String paymentMethod;
}

class _EditOrderDialog extends StatelessWidget {
  const _EditOrderDialog({required this.order});

  final DineOrder order;

  @override
  Widget build(BuildContext context) {
    final quantities = order.items.map((item) => item.quantity).toList();
    var paymentMethod = order.paymentMethod;
    return StatefulBuilder(
      builder: (context, setDialogState) {
        final total = List.generate(
          order.items.length,
          (index) => order.items[index].unitPrice * quantities[index],
        ).fold<double>(0, (sum, lineTotal) => sum + lineTotal);
        final hasItems = quantities.any((quantity) => quantity > 0);
        return AlertDialog(
          title: const Text('Edit pending order'),
          content: SizedBox(
            width: 440,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var index = 0; index < order.items.length; index++)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(order.items[index].name),
                      subtitle: Text(
                        'PHP ${order.items[index].unitPrice.toStringAsFixed(2)} each',
                      ),
                      leading: IconButton(
                        tooltip: 'Remove one',
                        onPressed: quantities[index] == 0
                            ? null
                            : () => setDialogState(() => quantities[index]--),
                        icon: const Icon(Icons.remove_circle_outline),
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text('${quantities[index]}'),
                          IconButton(
                            tooltip: 'Add one',
                            onPressed: () =>
                                setDialogState(() => quantities[index]++),
                            icon: const Icon(Icons.add_circle_outline),
                          ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    initialValue: paymentMethod,
                    decoration: const InputDecoration(
                      labelText: 'Payment method',
                    ),
                    items: const [
                      DropdownMenuItem(value: 'Cash', child: Text('Cash')),
                      DropdownMenuItem(value: 'Card', child: Text('Card')),
                      DropdownMenuItem(
                        value: 'E-wallet',
                        child: Text('E-wallet'),
                      ),
                    ],
                    onChanged: (value) {
                      if (value != null) {
                        setDialogState(() => paymentMethod = value);
                      }
                    },
                  ),
                  const SizedBox(height: 12),
                  Align(
                    alignment: Alignment.centerRight,
                    child: Text(
                      'Total: PHP ${total.toStringAsFixed(2)}',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: hasItems
                  ? () => Navigator.pop(
                      context,
                      _OrderEdits(
                        quantities: quantities,
                        paymentMethod: paymentMethod,
                      ),
                    )
                  : null,
              child: const Text('Save changes'),
            ),
          ],
        );
      },
    );
  }
}

class _OrderProgress extends StatelessWidget {
  const _OrderProgress({required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    const steps = ['Pending', 'Accepted', 'Preparing', 'Ready', 'Completed'];
    if (status == 'Rejected') {
      return const Text(
        'This order was rejected.',
        style: TextStyle(color: Colors.redAccent),
      );
    }
    final active = steps.indexOf(status);
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        children: steps.map((step) {
          final done = steps.indexOf(step) <= active;
          return Expanded(
            child: Column(
              children: [
                Container(
                  height: 5,
                  margin: const EdgeInsets.symmetric(horizontal: 2),
                  decoration: BoxDecoration(
                    color: done ? olive : const Color(0xFFE6E6E0),
                    borderRadius: BorderRadius.circular(5),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  step,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 9),
                ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }
}

class _EmptyPanel extends StatelessWidget {
  const _EmptyPanel({
    required this.icon,
    required this.title,
    required this.message,
  });

  final IconData icon;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 42, color: olive),
          const SizedBox(height: 12),
          Text(
            title,
            style: Theme.of(context).textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          Text(message, textAlign: TextAlign.center),
        ],
      ),
    ),
  );
}

class _ErrorPanel extends StatelessWidget {
  const _ErrorPanel({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Text(message, textAlign: TextAlign.center),
    ),
  );
}
