import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:kasir_pos/database/database_helper.dart';
import 'package:kasir_pos/models/transaction_item.dart';
import 'package:kasir_pos/models/transaction_model.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  test('membatalkan nota mengembalikan stok dan mengeluarkan omzet', () async {
    final db = DatabaseHelper.instance;
    const outletCode = 'SD01';
    final products = await db.getProducts(outletCode: outletCode);
    final product = products.first;
    const quantity = 2;
    final beforeBranchTwo =
        (await db.getProducts(outletCode: 'SD02')).firstWhere(
      (item) => item.id == product.id,
    );
    final beforeSummary = await db.getShiftCashSettlement(
      date: DateTime.now(),
      outletCode: outletCode,
    );
    final invoice = await db.generateInvoiceNumber(outletCode);
    final transaction = TransactionModel(
      invoiceNumber: invoice,
      transactionDate: DateTime.now(),
      totalAmount: product.price * quantity,
      paidAmount: product.price * quantity,
      paymentMethod: 'TUNAI',
      outletCode: outletCode,
      items: [
        TransactionItem(
          productId: product.id!,
          productName: product.name,
          priceAtSale: product.price,
          quantity: quantity,
          subtotal: product.price * quantity,
        ),
      ],
    );

    final transactionId = await db.createTransaction(transaction);
    await db.voidTransaction(
      transactionId: transactionId,
      outletCode: outletCode,
      reason: 'Salah pilih menu',
      voidedBy: 'Owner',
    );

    final branchOneAfter =
        (await db.getProducts(outletCode: outletCode)).firstWhere(
      (item) => item.id == product.id,
    );
    final branchTwoAfter =
        (await db.getProducts(outletCode: 'SD02')).firstWhere(
      (item) => item.id == product.id,
    );
    final afterSummary = await db.getShiftCashSettlement(
      date: DateTime.now(),
      outletCode: outletCode,
    );
    final savedTransaction = (await db.getTransactions(
      date: DateTime.now(),
      outletCode: outletCode,
    )).firstWhere((item) => item.id == transactionId);

    expect(branchOneAfter.stock, product.stock);
    expect(branchTwoAfter.stock, beforeBranchTwo.stock);
    expect(savedTransaction.isVoided, isTrue);
    expect(savedTransaction.voidReason, 'Salah pilih menu');
    expect(afterSummary['cashRevenue'], beforeSummary['cashRevenue']);
    expect(afterSummary['transactionCount'], beforeSummary['transactionCount']);
    await expectLater(
      db.voidTransaction(
        transactionId: transactionId,
        outletCode: outletCode,
        reason: 'Coba batalkan lagi',
        voidedBy: 'Owner',
      ),
      throwsA(isA<TransactionVoidException>()),
    );
  });
}
