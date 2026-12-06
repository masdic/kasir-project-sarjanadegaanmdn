import 'transaction_item.dart';

class TransactionModel {
  final int? id;
  final String invoiceNumber;
  final DateTime transactionDate;
  final int totalAmount;
  final int paidAmount;
  final int changeAmount;
  final String paymentMethod;
  final String cashierName;
  final String outletCode;
  final String? notes;
  final bool isVoided;
  final DateTime? voidedAt;
  final String? voidReason;
  final String? voidedBy;
  final List<TransactionItem> items;

  TransactionModel({
    this.id,
    required this.invoiceNumber,
    required this.transactionDate,
    required this.totalAmount,
    required this.paidAmount,
    this.changeAmount = 0,
    required this.paymentMethod,
    this.cashierName = 'Staf Kasir',
    this.outletCode = 'SD01',
    this.notes,
    this.isVoided = false,
    this.voidedAt,
    this.voidReason,
    this.voidedBy,
    this.items = const [],
  });

  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'invoiceNumber': invoiceNumber,
      'transactionDate': transactionDate.toIso8601String(),
      'totalAmount': totalAmount,
      'paidAmount': paidAmount,
      'changeAmount': changeAmount,
      'paymentMethod': paymentMethod,
      'cashierName': cashierName,
      'outletCode': outletCode,
      'notes': notes,
      'isVoided': isVoided ? 1 : 0,
      'voidedAt': voidedAt?.toIso8601String(),
      'voidReason': voidReason,
      'voidedBy': voidedBy,
    };
  }

  factory TransactionModel.fromMap(Map<String, dynamic> map, {List<TransactionItem> items = const []}) {
    final invoice = map['invoiceNumber'] as String? ?? '';
    final notes = map['notes'] as String?;
    final rawOutlet = map['outletCode'] as String?;
    final rawIsVoided = map['isVoided'];
    final resolvedOutlet = (rawOutlet != null && rawOutlet.isNotEmpty)
        ? rawOutlet
        : ((invoice.contains('SD02') || (notes ?? '').contains('SD02')) ? 'SD02' : 'SD01');

    return TransactionModel(
      id: map['id'] as int?,
      invoiceNumber: invoice,
      transactionDate: DateTime.tryParse(map['transactionDate'] as String? ?? '') ?? DateTime.now(),
      totalAmount: (map['totalAmount'] as num?)?.toInt() ?? 0,
      paidAmount: (map['paidAmount'] as num?)?.toInt() ?? 0,
      changeAmount: (map['changeAmount'] as num?)?.toInt() ?? 0,
      paymentMethod: map['paymentMethod'] as String? ?? 'TUNAI',
      cashierName: map['cashierName'] as String? ?? 'Staf Kasir',
      outletCode: resolvedOutlet,
      notes: notes,
      isVoided: rawIsVoided == true ||
          (rawIsVoided is num && rawIsVoided != 0),
      voidedAt: DateTime.tryParse(map['voidedAt'] as String? ?? ''),
      voidReason: map['voidReason'] as String?,
      voidedBy: map['voidedBy'] as String?,
      items: items,
    );
  }
}

