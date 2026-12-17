import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:kasir_pos/database/database_helper.dart';
import 'package:kasir_pos/models/transaction_model.dart';
import 'package:kasir_pos/models/transaction_item.dart';
import 'package:kasir_pos/models/expense.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  group('DatabaseHelper SQLite Offline-First Tests', () {
    final dbHelper = DatabaseHelper.instance;

    test('1. Database Inisialisasi & Seed Data Toko', () async {
      final profile = await dbHelper.getStoreProfile();
      expect(profile.storeName, 'Sarjana Degan');
      expect(profile.branchName.contains('Cabang 1'), true);
    });

    test('2. Query Master Produk Awal', () async {
      final products = await dbHelper.getProducts();
      expect(products.isNotEmpty, true);
      final kelapaUtuh = products.firstWhere((p) => p.productCode == 'SD-012');
      expect(kelapaUtuh.name, 'Degan Utuh Besar');
      expect(kelapaUtuh.costPrice, 9500);

      final esDegan = products.firstWhere((p) => p.productCode == 'SD-003');
      expect(esDegan.name, 'Es Degan Original');
      expect(esDegan.costPrice, 2000);
      expect(products.every((p) => p.costPrice >= 0), isTrue);
    });

    test('3. Transaksi Penjualan Memotong Stok Otomatis', () async {
      final products = await dbHelper.getProducts(outletCode: 'SD01');
      final esDegan = products.firstWhere((p) => p.productCode == 'SD-003');
      final initialStock = esDegan.stock;
      await dbHelper.updateProductStock(
        esDegan.id!,
        10 - initialStock,
        outletCode: 'SD01',
      );
      const quantity = 2;

      final invoice = await dbHelper.generateInvoiceNumber();
      expect(invoice.startsWith('TRX-'), true);

      final beforeProfit = await dbHelper.getOwnerProfitSummary(
        date: DateTime.now(),
        outletCode: 'SD01',
      );
      final tx = TransactionModel(
        invoiceNumber: invoice,
        transactionDate: DateTime.now(),
        totalAmount: esDegan.price * quantity,
        paidAmount: 50000,
        changeAmount: 50000 - (esDegan.price * quantity),
        paymentMethod: 'TUNAI',
        outletCode: 'SD01',
        items: [
          TransactionItem(
            productId: esDegan.id!,
            productName: esDegan.name,
            priceAtSale: esDegan.price,
            quantity: quantity,
            subtotal: esDegan.price * quantity,
          ),
        ],
      );

      final txId = await dbHelper.createTransaction(tx);
      expect(txId > 0, true);

      final updatedProducts =
          await dbHelper.getProducts(outletCode: 'SD01');
      final updatedEsDegan =
          updatedProducts.firstWhere((p) => p.id == esDegan.id);
      expect(updatedEsDegan.stock, 8);

      final afterProfit = await dbHelper.getOwnerProfitSummary(
        date: DateTime.now(),
        outletCode: 'SD01',
      );
      expect(
        (afterProfit['totalCogs'] as int) -
            (beforeProfit['totalCogs'] as int),
        esDegan.costPrice * quantity,
      );
      expect(
        (afterProfit['grossProfit'] as int) -
            (beforeProfit['grossProfit'] as int),
        (esDegan.price - esDegan.costPrice) * quantity,
      );
    });

    test('4. Formula Produksi Es Cup (1 Butir = 3 Cup) Atomic', () async {
      final products = await dbHelper.getProducts(outletCode: 'SD01');
      final kelapa =
          products.firstWhere((p) => p.productCode == 'SD-012');
      final esCup =
          products.firstWhere((p) => p.productCode == 'SD-003');

      final initialKelapaStock = kelapa.stock;
      final initialEsStock = esCup.stock;
      await dbHelper.updateProductStock(
        kelapa.id!,
        5 - initialKelapaStock,
        outletCode: 'SD01',
      );
      await dbHelper.updateProductStock(
        esCup.id!,
        -initialEsStock,
        outletCode: 'SD01',
      );

      // Konversi 5 butir kelapa -> 15 cup es
      await dbHelper.recordProduction(
        coconutId: kelapa.id!,
        coconutUsed: 5,
        targetEsCupId: esCup.id!,
        outletCode: 'SD01',
        notes: 'Uji formula produksi otomatis',
      );

      final updatedProducts =
          await dbHelper.getProducts(outletCode: 'SD01');
      final updatedKelapa = updatedProducts.firstWhere((p) => p.id == kelapa.id);
      final updatedEs = updatedProducts.firstWhere((p) => p.id == esCup.id);

      expect(updatedKelapa.stock, 0);
      expect(updatedEs.stock, 15);
      expect(kelapa.costPrice, 9500);
      expect(esCup.costPrice, 2000);
    });

    test('5. Pencatatan Pengeluaran Kas & Ringkasan Kas Bersih', () async {
      await dbHelper.insertExpense(Expense(
        expenseDate: DateTime.now(),
        category: 'Es Batu',
        amount: 10000,
        notes: 'Beli es batu kristal 2 bal',
      ));

      final summary = await dbHelper.getDailySummary(DateTime.now());
      expect(summary['totalExpenses']! >= 10000, true);
      expect(summary['netCash'], summary['totalRevenue']! - summary['totalExpenses']!);
    });
  });
}

