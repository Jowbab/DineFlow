import 'dart:async';
import 'dart:typed_data';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/services.dart' show PlatformException;
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import 'app_theme.dart';
import 'admin_orders_page.dart';
import 'dineflow_repository.dart';
import 'models.dart';
import 'order_status_chip.dart';
import 'receipt.dart';

class AdminHome extends StatefulWidget {
  const AdminHome({super.key, required this.repository, required this.user});

  final DineFlowRepository repository;
  final User user;

  @override
  State<AdminHome> createState() => _AdminHomeState();
}

class _AdminHomeState extends State<AdminHome> {
  int _tabIndex = 0;
  static const _titles = [
    'Overview',
    'Food menu',
    'Orders',
    'Sales',
    'Profile',
  ];

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      leading: Padding(
        padding: const EdgeInsets.all(8),
        child: Image.asset(
          'assets/images/dineflow_logo.jpeg',
          fit: BoxFit.contain,
        ),
      ),
      title: Text(
        _titles[_tabIndex],
        style: const TextStyle(fontWeight: FontWeight.w700),
      ),
      actions: [
        IconButton(
          tooltip: 'Sign out',
          onPressed: widget.repository.signOut,
          icon: const Icon(Icons.logout),
        ),
      ],
    ),
    body: IndexedStack(
      index: _tabIndex,
      children: [_overview(), _menu(), const SizedBox(), _sales(), _profile()],
    ),
    floatingActionButton: _tabIndex == 1
        ? FloatingActionButton.extended(
            onPressed: () => _editFood(),
            icon: const Icon(Icons.add),
            label: const Text('Add food'),
          )
        : null,
    bottomNavigationBar: NavigationBar(
      selectedIndex: _tabIndex,
      onDestinationSelected: (index) {
        if (index == 2) {
          Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => AdminOrdersPage(repository: widget.repository),
            ),
          );
          return;
        }
        setState(() => _tabIndex = index);
      },
      destinations: const [
        NavigationDestination(
          icon: Icon(Icons.space_dashboard_outlined),
          label: 'Home',
        ),
        NavigationDestination(icon: Icon(Icons.restaurant_menu), label: 'Menu'),
        NavigationDestination(
          icon: Icon(Icons.receipt_long_outlined),
          label: 'Orders',
        ),
        NavigationDestination(
          icon: Icon(Icons.bar_chart_outlined),
          label: 'Sales',
        ),
        NavigationDestination(
          icon: Icon(Icons.person_outline),
          label: 'Profile',
        ),
      ],
    ),
  );

  Widget _overview() => StreamBuilder<List<DineOrder>>(
    stream: widget.repository.watchAllOrders(),
    builder: (context, snapshot) {
      if (snapshot.hasError) return _ErrorPanel('${snapshot.error}');
      if (!snapshot.hasData) {
        return const Center(child: CircularProgressIndicator());
      }
      final orders = snapshot.data!;
      final pending = orders.where((order) => order.status == 'Pending').length;
      final active = orders
          .where(
            (order) =>
                ['Accepted', 'Preparing', 'Ready'].contains(order.status),
          )
          .length;
      final completedSales = orders
          .where((order) => order.status == 'Completed')
          .fold<double>(0, (total, order) => total + order.total);
      return ListView(
        padding: const EdgeInsets.all(18),
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: const Color(0xFFE9EDDF),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              'Welcome back, ${widget.user.displayName ?? 'Admin'}',
              style: Theme.of(context).textTheme.titleLarge
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _MetricCard(label: 'New orders', value: '$pending'),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _MetricCard(label: 'In progress', value: '$active'),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _MetricCard(
            label: 'Completed sales',
            value: 'PHP ${completedSales.toStringAsFixed(2)}',
            icon: Icons.payments_outlined,
          ),
          const SizedBox(height: 18),
          Text(
            'All customer orders',
            style: Theme.of(context).textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: _openOrders,
              icon: const Icon(Icons.open_in_new),
              label: const Text('Manage all orders'),
            ),
          ),
          const SizedBox(height: 8),
          if (orders.isEmpty)
            const _EmptyPanel(
              title: 'No orders yet',
              message: 'New customer orders will show up here.',
            )
          else
            ...orders.map(
              (order) => _AdminOrderCard(
                order: order,
                onStatus: (status) => _updateOrder(order, status),
                onReceipt: () => downloadReceipt(context, order),
              ),
            ),
        ],
      );
    },
  );

  Widget _menu() => StreamBuilder<List<FoodItem>>(
    stream: widget.repository.watchFoods(),
    builder: (context, snapshot) {
      if (snapshot.hasError) return _ErrorPanel('${snapshot.error}');
      if (!snapshot.hasData) {
        return const Center(child: CircularProgressIndicator());
      }
      if (snapshot.data!.isEmpty) {
        return const _EmptyPanel(
          title: 'Your menu is empty',
          message: 'Add food and drinks for your restaurant.',
        );
      }
      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 90),
        children: [
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: _manageCategories,
              icon: const Icon(Icons.category_outlined),
              label: const Text('Manage categories'),
            ),
          ),
          ...snapshot.data!.map(
            (food) => Card(
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: const Color(0xFFE9EDDF),
                  child: const Icon(Icons.fastfood_outlined, color: olive),
                ),
                title: Text(food.name),
                subtitle: Text(
                  '${food.restaurant} • ${food.category}\n'
                  '${food.available ? 'Available' : 'Unavailable'}',
                ),
                isThreeLine: true,
                trailing: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      'PHP ${food.price.toStringAsFixed(2)}',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    PopupMenuButton<String>(
                      padding: EdgeInsets.zero,
                      onSelected: (value) {
                        if (value == 'edit') _editFood(food);
                        if (value == 'availability') {
                          _setAvailability(food, !food.available);
                        }
                        if (value == 'delete') _deleteFood(food);
                      },
                      itemBuilder: (_) => [
                        const PopupMenuItem(
                          value: 'edit',
                          child: Text('Edit details'),
                        ),
                        PopupMenuItem(
                          value: 'availability',
                          child: Text(
                            food.available
                                ? 'Mark unavailable'
                                : 'Mark available',
                          ),
                        ),
                        const PopupMenuItem(
                          value: 'delete',
                          child: Text('Delete'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      );
    },
  );

  Widget _sales() => StreamBuilder<List<DineOrder>>(
    stream: widget.repository.watchAllOrders(),
    builder: (context, snapshot) {
      if (snapshot.hasError) return _ErrorPanel('${snapshot.error}');
      if (!snapshot.hasData) {
        return const Center(child: CircularProgressIndicator());
      }
      final orders = snapshot.data!;
      final completed = orders
          .where((order) => order.status == 'Completed')
          .toList();
      final today = DateTime.now();
      final todaysSales = completed
          .where(
            (order) =>
                order.createdAt?.year == today.year &&
                order.createdAt?.month == today.month &&
                order.createdAt?.day == today.day,
          )
          .fold<double>(0, (sum, order) => sum + order.total);
      final totalSales = completed.fold<double>(
        0,
        (sum, order) => sum + order.total,
      );
      return ListView(
        padding: const EdgeInsets.all(18),
        children: [
          _MetricCard(
            label: "Today's completed sales",
            value: 'PHP ${todaysSales.toStringAsFixed(2)}',
            icon: Icons.today_outlined,
          ),
          const SizedBox(height: 10),
          _MetricCard(
            label: 'All completed sales',
            value: 'PHP ${totalSales.toStringAsFixed(2)}',
            icon: Icons.trending_up,
          ),
          const SizedBox(height: 20),
          Text(
            'Completed orders',
            style: Theme.of(context).textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          if (completed.isEmpty)
            const _EmptyPanel(
              title: 'No sales to report',
              message: 'Completed orders will be included in this report.',
            )
          else
            ...completed.map(
              (order) => _AdminOrderCard(
                order: order,
                onStatus: (_) {},
                onReceipt: () => downloadReceipt(context, order),
              ),
            ),
        ],
      );
    },
  );

  Widget _profile() => ListView(
    padding: const EdgeInsets.all(24),
    children: [
      const SizedBox(height: 28),
      CircleAvatar(
        radius: 42,
        backgroundColor: const Color(0xFFE9EDDF),
        child: Text(
          (widget.user.displayName?.isNotEmpty ?? false)
              ? widget.user.displayName![0].toUpperCase()
              : 'A',
          style: const TextStyle(
            fontSize: 30,
            color: olive,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      const SizedBox(height: 14),
      Text(
        widget.user.displayName ?? 'Administrator',
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.titleLarge
            ?.copyWith(fontWeight: FontWeight.w700),
      ),
      const SizedBox(height: 4),
      Text(
        widget.user.email ?? '',
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.bodyMedium,
      ),
      const SizedBox(height: 12),
      Center(
        child: Chip(
          avatar: const Icon(
            Icons.admin_panel_settings,
            color: Colors.white,
            size: 18,
          ),
          label: const Text(
            'ADMIN',
            style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w800,
              letterSpacing: 1,
            ),
          ),
          backgroundColor: olive,
          side: BorderSide.none,
        ),
      ),
      const SizedBox(height: 24),
      Card(
        child: ListTile(
          leading: const Icon(Icons.verified_user_outlined, color: olive),
          title: const Text('Administrator access'),
          subtitle: const Text(
            'You can manage menu items and process customer orders.',
          ),
        ),
      ),
    ],
  );

  Future<void> _editFood([FoodItem? food]) async {
    final name = TextEditingController(text: food?.name ?? '');
    final description = TextEditingController(text: food?.description ?? '');
    final price = TextEditingController(text: food?.price.toString() ?? '');
    final image = TextEditingController(text: food?.imageUrl ?? '');
    final category = TextEditingController(text: food?.category ?? '');
    Uint8List? imageBytes;
    String? imageContentType;
    var restaurant = food?.restaurant ?? restaurants.first;
    var available = food?.available ?? true;
    final formKey = GlobalKey<FormState>();
    final result = await showDialog<_FoodEditResult>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(food == null ? 'Add menu item' : 'Edit menu item'),
          content: SizedBox(
            width: 420,
            child: Form(
              key: formKey,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextFormField(
                      controller: name,
                      decoration: const InputDecoration(labelText: 'Item name'),
                      validator: _required,
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String>(
                      initialValue: restaurant,
                      decoration: const InputDecoration(
                        labelText: 'Restaurant',
                      ),
                      items: restaurants
                          .map(
                            (item) => DropdownMenuItem(
                              value: item,
                              child: Text(item),
                            ),
                          )
                          .toList(),
                      onChanged: (value) =>
                          setDialogState(() => restaurant = value!),
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: category,
                      decoration: const InputDecoration(
                        labelText: 'Category (e.g. Coffee, Tea, Meals)',
                      ),
                      validator: _required,
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: price,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: const InputDecoration(
                        labelText: 'Price (PHP)',
                      ),
                      validator: (value) {
                        final amount = double.tryParse(value ?? '');
                        return amount == null || amount <= 0
                            ? 'Enter a price greater than zero.'
                            : null;
                      },
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: description,
                      decoration: const InputDecoration(
                        labelText: 'Description',
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: image,
                      keyboardType: TextInputType.url,
                      decoration: const InputDecoration(
                        labelText: 'Image URL (optional)',
                        helperText: 'A gallery image will replace this URL.',
                      ),
                    ),
                    const SizedBox(height: 10),
                    if (imageBytes != null || image.text.trim().isNotEmpty)
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: SizedBox(
                          width: double.infinity,
                          height: 150,
                          child: imageBytes != null
                              ? Image.memory(imageBytes!, fit: BoxFit.cover)
                              : Image.network(
                                  image.text.trim(),
                                  fit: BoxFit.cover,
                                  errorBuilder: (context, error, stackTrace) =>
                                      const Center(
                                        child: Icon(
                                          Icons.broken_image_outlined,
                                        ),
                                      ),
                                ),
                        ),
                      ),
                    OutlinedButton.icon(
                      onPressed: () async {
                        try {
                          final selected = await ImagePicker().pickImage(
                            source: ImageSource.gallery,
                            imageQuality: 85,
                            maxWidth: 1600,
                            maxHeight: 1600,
                          );
                          if (selected == null || !context.mounted) return;
                          final bytes = await selected.readAsBytes();
                          if (!context.mounted) return;
                          if (bytes.lengthInBytes > 10 * 1024 * 1024) {
                            _showMessage('Choose an image 10 MB or smaller.');
                            return;
                          }
                          setDialogState(() {
                            imageBytes = bytes;
                            imageContentType =
                                selected.mimeType ?? 'image/jpeg';
                          });
                        } on PlatformException catch (error) {
                          _showMessage(
                            'Could not select image: '
                            '${error.message ?? error.code}',
                          );
                        }
                      },
                      icon: const Icon(Icons.photo_library_outlined),
                      label: Text(
                        imageBytes == null
                            ? 'Choose image from gallery'
                            : 'Change selected image',
                      ),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Available to order'),
                      value: available,
                      onChanged: (value) =>
                          setDialogState(() => available = value),
                    ),
                  ],
                ),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                if (!formKey.currentState!.validate()) return;
                Navigator.pop(
                  context,
                  _FoodEditResult(
                    food: FoodItem(
                      id: food?.id ?? '',
                      name: name.text,
                      restaurant: restaurant,
                      category: category.text.trim(),
                      description: description.text,
                      price: double.parse(price.text),
                      imageUrl: image.text,
                      available: available,
                    ),
                    imageBytes: imageBytes,
                    imageContentType: imageContentType,
                  ),
                );
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
    name.dispose();
    description.dispose();
    price.dispose();
    image.dispose();
    category.dispose();
    if (result == null) return;
    if (!mounted) return;
    unawaited(
      showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (_) => const AlertDialog(
          content: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              SizedBox(width: 14),
              Text('Saving menu item...'),
            ],
          ),
        ),
      ),
    );
    String? saveError;
    try {
      await widget.repository.saveFood(
        result.food,
        imageBytes: result.imageBytes,
        imageContentType: result.imageContentType,
      );
      if (result.food.category.isNotEmpty) {
        await widget.repository.saveCategory(result.food.category);
      }
    } on FirebaseException catch (error) {
      saveError = 'Could not save menu item: ${error.message ?? error.code}';
    } on StateError catch (error) {
      saveError = error.message;
    } finally {
      if (mounted) Navigator.of(context, rootNavigator: true).pop();
    }
    if (saveError != null) {
      _showMessage(saveError);
    } else {
      _showMessage('Menu item saved.');
    }
  }

  Future<void> _manageCategories() async {
    final newCategory = TextEditingController();
    var categoriesFuture = widget.repository.getCategories();
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: const Text('Menu categories'),
          content: SizedBox(
            width: 380,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: newCategory,
                        decoration: const InputDecoration(
                          hintText: 'New category',
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Add category',
                      onPressed: () async {
                        final value = newCategory.text.trim();
                        if (value.isEmpty) return;
                        try {
                          await widget.repository.saveCategory(value);
                          newCategory.clear();
                          if (dialogContext.mounted) {
                            setDialogState(() {
                              categoriesFuture = widget.repository
                                  .getCategories();
                            });
                          }
                        } on FirebaseException catch (error) {
                          _showMessage(
                            'Could not add category: ${error.message}',
                          );
                        }
                      },
                      icon: const Icon(Icons.add_circle, color: olive),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                FutureBuilder<List<String>>(
                  future: categoriesFuture,
                  builder: (context, snapshot) {
                    if (snapshot.hasError) {
                      return Text(
                        'Could not load categories: ${snapshot.error}',
                      );
                    }
                    if (!snapshot.hasData) {
                      return const LinearProgressIndicator();
                    }
                    if (snapshot.data!.isEmpty) {
                      return const Text('No categories yet.');
                    }
                    return ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 240),
                      child: ListView(
                        shrinkWrap: true,
                        children: snapshot.data!
                            .map(
                              (category) => ListTile(
                                dense: true,
                                title: Text(category),
                                trailing: IconButton(
                                  tooltip: 'Delete category',
                                  icon: const Icon(Icons.delete_outline),
                                  onPressed: () async {
                                    try {
                                      await widget.repository.deleteCategory(
                                        category,
                                      );
                                      if (dialogContext.mounted) {
                                        setDialogState(() {
                                          categoriesFuture = widget.repository
                                              .getCategories();
                                        });
                                      }
                                    } on FirebaseException catch (error) {
                                      _showMessage(
                                        'Could not delete category: ${error.message}',
                                      );
                                    } on StateError catch (error) {
                                      _showMessage(error.message);
                                    }
                                  },
                                ),
                              ),
                            )
                            .toList(),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Done'),
            ),
          ],
        ),
      ),
    );
    newCategory.dispose();
  }

  Future<void> _setAvailability(FoodItem food, bool available) async {
    try {
      await widget.repository.saveFood(
        FoodItem(
          id: food.id,
          name: food.name,
          restaurant: food.restaurant,
          category: food.category,
          description: food.description,
          price: food.price,
          imageUrl: food.imageUrl,
          available: available,
        ),
      );
    } on FirebaseException catch (error) {
      _showMessage('Could not update item: ${error.message}');
    }
  }

  Future<void> _deleteFood(FoodItem food) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete menu item?'),
        content: Text('${food.name} will be removed from the menu.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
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
      await widget.repository.deleteFood(food.id);
    } on FirebaseException catch (error) {
      _showMessage('Could not delete item: ${error.message}');
    }
  }

  Future<void> _updateOrder(DineOrder order, String status) async {
    try {
      await widget.repository.updateOrderStatus(order.id, status);
    } on FirebaseException catch (error) {
      _showMessage('Could not update order: ${error.message}');
    }
  }

  void _openOrders() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => AdminOrdersPage(repository: widget.repository),
      ),
    );
  }

  String? _required(String? value) =>
      value == null || value.trim().isEmpty ? 'This field is required.' : null;

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }
}

class _AdminOrderCard extends StatelessWidget {
  const _AdminOrderCard({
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
      'Pending' => 'Accept order',
      'Accepted' => 'Start preparing',
      'Preparing' => 'Mark ready',
      'Ready' => 'Complete order',
      _ => null,
    };
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    order.customerName,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                OrderStatusChip(status: order.status),
              ],
            ),
            const SizedBox(height: 4),
            if (order.customerEmail.isNotEmpty) Text(order.customerEmail),
            Text('Order #${order.id}'),
            const SizedBox(height: 4),
            Text('${order.restaurant} • ${order.paymentMethod}'),
            const SizedBox(height: 4),
            Text(
              order.items
                  .map((item) => '${item.quantity} x ${item.name}')
                  .join(', '),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'PHP ${order.total.toStringAsFixed(2)}',
                    style: const TextStyle(fontWeight: FontWeight.w700),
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
                      child: const Text('Accept'),
                    ),
                  ),
                ],
              )
            else if (nextStatus != null)
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () => onStatus(switch (order.status) {
                    'Accepted' => 'Preparing',
                    'Preparing' => 'Ready',
                    'Ready' => 'Completed',
                    _ => order.status,
                  }),
                  child: Text(nextStatus),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.label,
    required this.value,
    this.icon = Icons.insights_outlined,
  });

  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(17),
      child: Row(
        children: [
          Icon(icon, size: 26, color: olive),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: Theme.of(context).textTheme.bodyMedium),
                const SizedBox(height: 3),
                Text(
                  value,
                  style: Theme.of(context).textTheme.titleLarge
                      ?.copyWith(fontWeight: FontWeight.w800, color: ink),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

class _EmptyPanel extends StatelessWidget {
  const _EmptyPanel({required this.title, required this.message});

  final String title;
  final String message;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(30),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.inbox_outlined, color: olive, size: 40),
        const SizedBox(height: 10),
        Text(
          title,
          style: Theme.of(context).textTheme.titleMedium
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 5),
        Text(message, textAlign: TextAlign.center),
      ],
    ),
  );
}

class _ErrorPanel extends StatelessWidget {
  const _ErrorPanel(this.message);

  final String message;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Text(message, textAlign: TextAlign.center),
    ),
  );
}

class _FoodEditResult {
  const _FoodEditResult({
    required this.food,
    required this.imageBytes,
    required this.imageContentType,
  });

  final FoodItem food;
  final Uint8List? imageBytes;
  final String? imageContentType;
}
