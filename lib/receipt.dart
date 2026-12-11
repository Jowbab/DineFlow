import 'package:material_ui/material_ui.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import 'models.dart';

Future<void> downloadReceipt(BuildContext context, DineOrder order) async {
  final document = pw.Document();
  document.addPage(
    pw.Page(
      build: (context) => pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            'DineFlow',
            style: pw.TextStyle(fontSize: 24, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 8),
          pw.Text('Order receipt'),
          pw.Divider(),
          pw.Text('Order: ${order.id}'),
          pw.Text('Customer: ${order.customerName}'),
          pw.Text('Restaurant: ${order.restaurant}'),
          pw.Text('Payment method: ${order.paymentMethod}'),
          pw.Text('Status: ${order.status}'),
          pw.SizedBox(height: 16),
          ...order.items.map(
            (item) => pw.Padding(
              padding: const pw.EdgeInsets.symmetric(vertical: 4),
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Expanded(
                    child: pw.Text('${item.quantity} x ${item.name}'),
                  ),
                  pw.Text('PHP ${item.total.toStringAsFixed(2)}'),
                ],
              ),
            ),
          ),
          pw.Divider(),
          pw.Align(
            alignment: pw.Alignment.centerRight,
            child: pw.Text(
              'Total: PHP ${order.total.toStringAsFixed(2)}',
              style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
            ),
          ),
          pw.SizedBox(height: 12),
          pw.Text('Payment is collected by the restaurant.'),
        ],
      ),
    ),
  );
  try {
    await Printing.sharePdf(
      bytes: await document.save(),
      filename: 'dineflow_receipt_${order.id}.pdf',
    );
  } on Exception catch (error) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not export receipt: $error')),
      );
    }
  }
}
