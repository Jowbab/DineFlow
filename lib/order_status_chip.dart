import 'package:material_ui/material_ui.dart';

class OrderStatusChip extends StatelessWidget {
  const OrderStatusChip({super.key, required this.status});

  final String status;

  @override
  Widget build(BuildContext context) => Chip(
    label: Text(status),
    backgroundColor: status == 'Rejected'
        ? const Color(0xFFF9E5E2)
        : const Color(0xFFE9EDDF),
    side: BorderSide.none,
    visualDensity: VisualDensity.compact,
  );
}
