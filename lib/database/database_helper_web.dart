import '../models/expense.dart';
import '../models/product.dart';
import '../models/production_log.dart';
import '../models/store_profile.dart';
import '../models/transaction_item.dart';
import '../models/transaction_model.dart';
import 'database_exceptions.dart';

export 'database_exceptions.dart';

/// Implementasi in-memory khusus Preview Chrome Web (`kIsWeb`).
/// Semua perubahan hanya tersimpan selama tab browser terbuka; versi APK tetap memakai SQLite.
class DatabaseHelper {
  static final DatabaseHelper instance = DatabaseHelper._init();

  DatabaseHelper._init() {
    _ensureSeeded();
  }

  static String resolveOutletCode(String branchOrCode) {
    if (branchOrCode.contains('2') || branchOrCode.toUpperCase().contains('SD02')) {
      return 'SD02';
    }
    return 'SD01';
  }

  static const List<Map<String, dynamic>> officialMenuCatalog = [
    {'productCode': 'SD-001', 'name': 'Es Degan Gula Merah', 'category': 'Es Degan Cup', 'price': 6000, 'costPrice': 2500, 'stock': 0, 'unit': 'Cup', 'isActive': 1, 'imagePath': 'assets/images/menu/es_degan_gula_merah.jpg'},
    {'productCode': 'SD-002', 'name': 'Es Degan Gula Putih', 'category': 'Es Degan Cup', 'price': 6000, 'costPrice': 2500, 'stock': 0, 'unit': 'Cup', 'isActive': 1, 'imagePath': 'assets/images/menu/es_degan_gula_putih.jpg'},
    {'productCode': 'SD-003', 'name': 'Es Degan Original', 'category': 'Es Degan Cup', 'price': 6000, 'costPrice': 2000, 'stock': 0, 'unit': 'Cup', 'isActive': 1, 'imagePath': 'assets/images/menu/es_degan_original.jpg'},
    {'productCode': 'SD-004', 'name': 'Es Degan Melon', 'category': 'Es Degan Cup', 'price': 9000, 'costPrice': 3500, 'stock': 0, 'unit': 'Cup', 'isActive': 1, 'imagePath': 'assets/images/menu/es_degan_melon.jpg'},
    {'productCode': 'SD-005', 'name': 'Es Degan Vanila', 'category': 'Es Degan Cup', 'price': 9000, 'costPrice': 3500, 'stock': 0, 'unit': 'Cup', 'isActive': 1, 'imagePath': 'assets/images/menu/es_degan_vanila.jpg'},
    {'productCode': 'SD-006', 'name': 'Air Kelapa 500ml', 'category': 'Air Kelapa & Morong', 'price': 8000, 'costPrice': 4000, 'stock': 0, 'unit': 'Botol', 'isActive': 1, 'imagePath': 'assets/images/menu/air_kelapa_500ml.jpg'},
    {'productCode': 'SD-007', 'name': 'Air Kelapa 1L', 'category': 'Air Kelapa & Morong', 'price': 15000, 'costPrice': 7500, 'stock': 0, 'unit': 'Botol', 'isActive': 1, 'imagePath': 'assets/images/menu/air_kelapa_1l.jpg'},
    {'productCode': 'SD-008', 'name': 'Es Degan Jeruk', 'category': 'Es Degan Cup', 'price': 8000, 'costPrice': 3500, 'stock': 0, 'unit': 'Cup', 'isActive': 1, 'imagePath': 'assets/images/menu/es_degan_jeruk.jpg'},
    {'productCode': 'SD-009', 'name': 'Es Teller Sarjana', 'category': 'Es Degan Cup', 'price': 10000, 'costPrice': 4500, 'stock': 0, 'unit': 'Cup', 'isActive': 1, 'imagePath': 'assets/images/menu/es_teller_sarjana.jpg'},
    {'productCode': 'SD-010', 'name': 'Es Degan Susu', 'category': 'Es Degan Cup', 'price': 9000, 'costPrice': 3500, 'stock': 0, 'unit': 'Cup', 'isActive': 1, 'imagePath': 'assets/images/menu/es_degan_susu.jpg'},
    {'productCode': 'SD-011', 'name': 'Es Degan Tropical', 'category': 'Es Degan Cup', 'price': 8000, 'costPrice': 3500, 'stock': 0, 'unit': 'Cup', 'isActive': 1, 'imagePath': 'assets/images/menu/es_degan_tropical.jpg'},
    {'productCode': 'SD-012', 'name': 'Degan Utuh Besar', 'category': 'Degan Utuh & Kupas', 'price': 15000, 'costPrice': 9500, 'stock': 0, 'unit': 'Butir', 'isActive': 1, 'imagePath': 'assets/images/menu/degan_utuh_besar.jpg'},
    {'productCode': 'SD-013', 'name': 'Degan Utuh Kecil', 'category': 'Degan Utuh & Kupas', 'price': 12000, 'costPrice': 7500, 'stock': 0, 'unit': 'Butir', 'isActive': 1, 'imagePath': 'assets/images/menu/degan_utuh_kecil.jpg'},
    {'productCode': 'SD-014', 'name': 'Kelapa Sereh/Ijo', 'category': 'Degan Utuh & Kupas', 'price': 22000, 'costPrice': 14000, 'stock': 0, 'unit': 'Butir', 'isActive': 1, 'imagePath': 'assets/images/menu/kelapa_sereh_ijo.jpg'},
    {'productCode': 'SD-015', 'name': 'Es Degan Cocopandan', 'category': 'Es Degan Cup', 'price': 9000, 'costPrice': 3500, 'stock': 0, 'unit': 'Cup', 'isActive': 1, 'imagePath': 'assets/images/menu/es_degan_cocopandan.jpg'},
    {'productCode': 'SD-016', 'name': 'Es Degan Satu Morong', 'category': 'Air Kelapa & Morong', 'price': 15000, 'costPrice': 6500, 'stock': 0, 'unit': 'Morong', 'isActive': 1, 'imagePath': 'assets/images/menu/es_degan_satu_morong.jpg'},
    {'productCode': 'SD-017', 'name': 'Es Teller Satu Morong', 'category': 'Air Kelapa & Morong', 'price': 25000, 'costPrice': 11000, 'stock': 0, 'unit': 'Morong', 'isActive': 1, 'imagePath': 'assets/images/menu/es_teller_satu_morong.jpg'},
    {'productCode': 'SD-018', 'name': 'Degan Kupas', 'category': 'Degan Utuh & Kupas', 'price': 13000, 'costPrice': 8000, 'stock': 0, 'unit': 'Butir', 'isActive': 1, 'imagePath': 'assets/images/menu/degan_kupas.jpg'},
    {'productCode': 'SD-019', 'name': 'Degan Jelly Ori', 'category': 'Menu Spesial', 'price': 15000, 'costPrice': 7000, 'stock': 0, 'unit': 'Porsi', 'isActive': 1, 'imagePath': 'assets/images/menu/degan_jelly_ori.jpg'},
    {'productCode': 'SD-020', 'name': 'Degan Jelly Buah', 'category': 'Menu Spesial', 'price': 25000, 'costPrice': 12000, 'stock': 0, 'unit': 'Porsi', 'isActive': 1, 'imagePath': 'assets/images/menu/degan_jelly_buah.jpg'},
    {'productCode': 'SD-021', 'name': 'Es Teler Kelapa Muda', 'category': 'Menu Spesial', 'price': 20000, 'costPrice': 9500, 'stock': 0, 'unit': 'Porsi', 'isActive': 1, 'imagePath': 'assets/images/menu/es_teler_kelapa_muda.jpg'},
  ];

  final Map<String, String> _settings = {};
  StoreProfile _storeProfile = StoreProfile(
    id: 1,
    storeName: 'Sarjana Degan',
    branchName: 'Cabang 1 - Alun-Alun Madiun',
    address: 'Jl. Pahlawan No. 12, Madiun',
    phone: '0812-3456-7890',
    receiptFooter: 'Terima Kasih! Segarnya Kelapa Alami Tanpa Pemanis Buatan.',
  );

  final List<Product> _products = [];
  final Map<String, Map<int, int>> _branchStocks = {'CENTER': {}, 'SD01': {}, 'SD02': {}};
  final List<TransactionModel> _transactions = [];
  final List<ProductionLog> _productionLogs = [];
  final List<Expense> _expenses = [];
  final List<Map<String, dynamic>> _deliveries = [];
  final List<Map<String, dynamic>> _transfers = [];
  int _nextId = 1;

  void _ensureSeeded() {
    if (_products.isNotEmpty) return;
    for (int i = 0; i < officialMenuCatalog.length; i++) {
      final raw = officialMenuCatalog[i];
      final id = i + 1;
      final p = Product(
        id: id,
        productCode: raw['productCode'] as String,
        name: raw['name'] as String,
        category: raw['category'] as String,
        price: raw['price'] as int,
        costPrice: raw['costPrice'] as int,
        stock: raw['stock'] as int,
        unit: raw['unit'] as String,
        isActive: true,
        imagePath: raw['imagePath'] as String?,
      );
      _products.add(p);
      _branchStocks['CENTER']![id] = p.stock;
      _branchStocks['SD01']![id] = p.stock;
      _branchStocks['SD02']![id] = p.stock;
    }
    _nextId = _products.length + 1;
  }

  Future<String?> getSetting(String key) async => _settings[key];

  Future<void> setSetting(String key, String value) async {
    _settings[key] = value;
  }

  Future<StoreProfile> getStoreProfile() async => _storeProfile;

  Future<int> updateStoreProfile(StoreProfile profile) async {
    _storeProfile = profile;
    return 1;
  }

  int _getBranchStock(String outletCode, int productId, int fallback) {
    return _branchStocks[outletCode]?[productId] ?? fallback;
  }

  void _adjustStock(String outletCode, int productId, int delta) {
    final map = _branchStocks.putIfAbsent(outletCode, () => {});
    final base = map[productId] ??
        _products.firstWhere((p) => p.id == productId, orElse: () => Product(productCode: '', name: '', category: '', price: 0)).stock;
    map[productId] = base + delta;
  }

  Future<List<Product>> getProducts({
    String? category,
    String? query,
    String? outletCode,
  }) async {
    final filterOutlet = outletCode != null && outletCode.isNotEmpty && outletCode != 'all';
    final list = _products.where((p) {
      if (!p.isActive) return false;
      if (category != null && category.isNotEmpty && category != 'Semua' && p.category != category) {
        return false;
      }
      if (query != null && query.trim().isNotEmpty) {
        final q = query.trim().toLowerCase();
        if (!p.name.toLowerCase().contains(q) && !p.productCode.toLowerCase().contains(q)) {
          return false;
        }
      }
      return true;
    }).map((p) {
      final pid = p.id ?? 0;
      final stock = filterOutlet
          ? _getBranchStock(outletCode, pid, p.stock)
          : _getBranchStock('SD01', pid, p.stock) + _getBranchStock('SD02', pid, p.stock);
      return p.copyWith(stock: stock);
    }).toList();

    list.sort((a, b) {
      final c = a.category.compareTo(b.category);
      return c != 0 ? c : a.name.compareTo(b.name);
    });
    return list;
  }

  Future<int> insertProduct(Product product) async {
    final id = _nextId++;
    _products.add(product.copyWith(id: id));
    _branchStocks['CENTER']![id] = product.stock;
    _branchStocks['SD01']![id] = product.stock;
    _branchStocks['SD02']![id] = product.stock;
    return id;
  }

  Future<int> updateProduct(Product product, {String? outletCode}) async {
    final idx = _products.indexWhere((p) => p.id == product.id);
    if (idx < 0) return 0;
    final filterOutlet = outletCode != null && outletCode.isNotEmpty && outletCode != 'all';
    if (filterOutlet && product.id != null) {
      _branchStocks.putIfAbsent(outletCode, () => {})[product.id!] = product.stock;
      _products[idx] = product.copyWith(stock: _products[idx].stock);
    } else {
      _products[idx] = product;
    }
    return 1;
  }

  Future<int> deleteProduct(int id) async {
    final idx = _products.indexWhere((p) => p.id == id);
    if (idx < 0) return 0;
    _products[idx] = _products[idx].copyWith(isActive: false);
    return 1;
  }

  Future<void> updateProductStock(int productId, int delta, {String outletCode = 'SD01'}) async {
    _adjustStock(outletCode, productId, delta);
  }

  Future<String> generateInvoiceNumber([String outletCode = 'SD01']) async {
    final now = DateTime.now();
    final ymd = '${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}';
    final prefix = 'TRX-$outletCode-$ymd-';
    final count = _transactions.where((t) => t.invoiceNumber.startsWith(prefix)).length + 1;
    return '$prefix${count.toString().padLeft(3, '0')}';
  }

  Future<int> createTransaction(TransactionModel tx) async {
    final id = _nextId++;
    final saved = TransactionModel(
      id: id,
      invoiceNumber: tx.invoiceNumber,
      transactionDate: tx.transactionDate,
      totalAmount: tx.totalAmount,
      paidAmount: tx.paidAmount,
      changeAmount: tx.changeAmount,
      paymentMethod: tx.paymentMethod,
      cashierName: tx.cashierName,
      outletCode: tx.outletCode,
      notes: tx.notes,
      items: tx.items.map((it) => TransactionItem(
            id: it.id,
            transactionId: id,
            productId: it.productId,
            productName: it.productName,
            priceAtSale: it.priceAtSale,
            quantity: it.quantity,
            subtotal: it.subtotal,
          )).toList(),
    );
    _transactions.insert(0, saved);
    for (final item in tx.items) {
      _adjustStock(tx.outletCode, item.productId, -item.quantity);
    }
    return id;
  }

  Future<void> voidTransaction({
    required int transactionId,
    required String outletCode,
    required String reason,
    required String voidedBy,
  }) async {
    final cleanReason = reason.trim();
    if (cleanReason.isEmpty) {
      throw const TransactionVoidException('Alasan pembatalan wajib diisi.');
    }
    final idx = _transactions.indexWhere((t) => t.id == transactionId);
    if (idx < 0) {
      throw const TransactionVoidException('Nota tidak ditemukan.');
    }
    final tx = _transactions[idx];
    if (tx.isVoided) {
      throw const TransactionVoidException('Nota ini sudah dibatalkan.');
    }
    if (tx.outletCode != outletCode) {
      throw const TransactionVoidException('Nota bukan milik cabang yang sedang dibuka.');
    }
    for (final item in tx.items) {
      _adjustStock(outletCode, item.productId, item.quantity);
    }
    _transactions[idx] = TransactionModel(
      id: tx.id,
      invoiceNumber: tx.invoiceNumber,
      transactionDate: tx.transactionDate,
      totalAmount: tx.totalAmount,
      paidAmount: tx.paidAmount,
      changeAmount: tx.changeAmount,
      paymentMethod: tx.paymentMethod,
      cashierName: tx.cashierName,
      outletCode: tx.outletCode,
      notes: tx.notes,
      items: tx.items,
      isVoided: true,
      voidedAt: DateTime.now(),
      voidReason: cleanReason,
      voidedBy: voidedBy,
    );
  }

  bool _sameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

  Future<List<TransactionModel>> getTransactions({DateTime? date, String? outletCode}) async {
    return _transactions.where((t) {
      if (date != null && !_sameDay(t.transactionDate, date)) return false;
      if (outletCode != null && outletCode.isNotEmpty && outletCode != 'all' && t.outletCode != outletCode) {
        return false;
      }
      return true;
    }).toList();
  }

  Future<void> recordProduction({
    required int coconutId,
    required int coconutUsed,
    required int targetEsCupId,
    String outletCode = 'SD01',
    String? notes,
  }) async {
    final cups = coconutUsed * 3;
    _adjustStock(outletCode, coconutId, -coconutUsed);
    _adjustStock(outletCode, targetEsCupId, cups);
    _productionLogs.insert(
      0,
      ProductionLog(
        id: _nextId++,
        productionDate: DateTime.now(),
        coconutUsed: coconutUsed,
        cupProduced: cups,
        notes: notes ?? 'Produksi otomatis 1 kelapa = 3 cup es',
      ),
    );
  }

  Future<List<ProductionLog>> getProductionLogs() async => List.from(_productionLogs);

  Future<int> insertExpense(Expense expense) async {
    final id = _nextId++;
    _expenses.insert(
      0,
      Expense(
        id: id,
        expenseDate: expense.expenseDate,
        category: expense.category,
        amount: expense.amount,
        outletCode: expense.outletCode,
        notes: expense.notes,
      ),
    );
    return id;
  }

  Future<List<Expense>> getExpenses({DateTime? date, String? outletCode}) async {
    return _expenses.where((e) {
      if (date != null && !_sameDay(e.expenseDate, date)) return false;
      if (outletCode != null && outletCode.isNotEmpty && outletCode != 'all' && e.outletCode != outletCode) {
        return false;
      }
      return true;
    }).toList();
  }

  Future<int> deleteExpense(int id) async {
    final before = _expenses.length;
    _expenses.removeWhere((e) => e.id == id);
    return before - _expenses.length;
  }

  Future<Map<String, int>> getDailySummary(DateTime date, {String? outletCode}) async {
    final txs = (await getTransactions(date: date, outletCode: outletCode)).where((t) => !t.isVoided).toList();
    final exps = await getExpenses(date: date, outletCode: outletCode);
    final rev = txs.fold<int>(0, (s, t) => s + t.totalAmount);
    final exp = exps.fold<int>(0, (s, e) => s + e.amount);
    return {
      'totalRevenue': rev,
      'transactionCount': txs.length,
      'totalExpenses': exp,
      'netCash': rev - exp,
    };
  }

  Future<Map<String, dynamic>> getShiftCashSettlement({
    DateTime? date,
    int initialCash = 100000,
    String? outletCode,
  }) async {
    final targetDate = date ?? DateTime.now();
    final ymd = '${targetDate.year}-${targetDate.month.toString().padLeft(2, '0')}-${targetDate.day.toString().padLeft(2, '0')}';
    final txs = (await getTransactions(date: targetDate, outletCode: outletCode)).where((t) => !t.isVoided).toList();
    final exps = await getExpenses(date: targetDate, outletCode: outletCode);

    int totalCash = 0, countCash = 0, totalQris = 0, countQris = 0, itemsSold = 0;
    for (final tx in txs) {
      if (tx.paymentMethod.toUpperCase() == 'QRIS') {
        totalQris += tx.totalAmount;
        countQris++;
      } else {
        totalCash += tx.totalAmount;
        countCash++;
      }
      for (final it in tx.items) {
        itemsSold += it.quantity;
      }
    }

    final totalExp = exps.fold<int>(0, (s, e) => s + e.amount);
    final prods = await getProducts(outletCode: outletCode);
    final coconutStock = prods.where((p) => p.unit == 'Butir').fold<int>(0, (s, p) => s + p.stock);

    return {
      'date': ymd,
      'outletCode': outletCode ?? 'all',
      'initialCash': initialCash,
      'cashRevenue': totalCash,
      'cashTxCount': countCash,
      'qrisRevenue': totalQris,
      'qrisTxCount': countQris,
      'totalExpenses': totalExp,
      'totalRevenue': totalCash + totalQris,
      'transactionCount': countCash + countQris,
      'itemsSold': itemsSold,
      'depositCash': initialCash + totalCash - totalExp,
      'coconutStock': coconutStock,
    };
  }

  Future<Map<String, dynamic>> getOwnerProfitSummary({DateTime? date, String? outletCode}) async {
    final targetDate = date ?? DateTime.now();
    final settlement = await getShiftCashSettlement(date: targetDate, outletCode: outletCode);
    final txs = (await getTransactions(date: targetDate, outletCode: outletCode)).where((t) => !t.isVoided).toList();

    int totalCogs = 0;
    for (final tx in txs) {
      for (final it in tx.items) {
        final prod = _products.firstWhere(
          (p) => p.id == it.productId,
          orElse: () => Product(productCode: '', name: '', category: '', price: 0, costPrice: 0),
        );
        final costAtSale = it.costPriceAtSale > 0
            ? it.costPriceAtSale
            : prod.costPrice;
        totalCogs += it.quantity * costAtSale;
      }
    }

    final totalRevenue = settlement['totalRevenue'] as int? ?? 0;
    final totalExpenses = settlement['totalExpenses'] as int? ?? 0;
    final grossProfit = totalRevenue - totalCogs;
    return {
      ...settlement,
      'totalCogs': totalCogs,
      'grossProfit': grossProfit,
      'netProfit': grossProfit - totalExpenses,
    };
  }

  Future<void> recordSupplierDelivery({
    required String outletCode,
    required int productId,
    required String productName,
    required int quantity,
    String? supplierName,
    String? notes,
  }) async {
    _deliveries.insert(0, {
      'id': _nextId++,
      'deliveryDate': DateTime.now().toIso8601String(),
      'outletCode': outletCode,
      'productId': productId,
      'productName': productName,
      'quantity': quantity,
      'supplierName': supplierName ?? 'Supplier Langganan',
      'notes': notes,
    });
    _adjustStock(outletCode, productId, quantity);
  }

  Future<List<Map<String, dynamic>>> getSupplierDeliveries({String? outletCode}) async {
    if (outletCode == null) return List.from(_deliveries);
    return _deliveries.where((d) => d['outletCode'] == outletCode).toList();
  }

  Future<String> generateTransferNumber() async {
    final now = DateTime.now();
    final ymd = '${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}';
    final prefix = 'TRF-$ymd-';
    final seq = _transfers.where((t) => (t['transferNumber'] as String).startsWith(prefix)).length + 1;
    return '$prefix${seq.toString().padLeft(3, '0')}';
  }

  Future<void> addCentralStock({
    required int productId,
    required String productName,
    required int quantity,
    String? supplierName,
    String? notes,
  }) async {
    await recordSupplierDelivery(
      outletCode: 'CENTER',
      productId: productId,
      productName: productName,
      quantity: quantity,
      supplierName: supplierName ?? 'Supplier / Gudang Pusat',
      notes: notes,
    );
  }

  Future<int> createStockTransfer({
    required String targetOutlet,
    required int productId,
    required String productName,
    required int sentQuantity,
    String? notes,
  }) async {
    if (sentQuantity <= 0) {
      throw const StockTransferException('Jumlah kirim harus lebih dari 0.');
    }
    final availableCenter = _getBranchStock('CENTER', productId, 0);
    if (availableCenter < sentQuantity) {
      throw StockTransferException(
        'Bank Stok Pusat tidak cukup ($productName sisa $availableCenter, mau kirim $sentQuantity). Silakan isi Bank Stok dulu.',
      );
    }
    _adjustStock('CENTER', productId, -sentQuantity);
    final id = _nextId++;
    final num = await generateTransferNumber();
    _transfers.insert(0, {
      'id': id,
      'transferNumber': num,
      'transferDate': DateTime.now().toIso8601String(),
      'source': 'Bank Stok Pusat (Owner)',
      'targetOutlet': targetOutlet,
      'productId': productId,
      'productName': productName,
      'sentQuantity': sentQuantity,
      'status': 'PENDING',
      'notes': notes ?? 'Kiriman resmi dari Bank Stok Owner',
    });
    return id;
  }

  Future<void> cancelStockTransfer(int transferId) async {
    final idx = _transfers.indexWhere((t) => t['id'] == transferId);
    if (idx < 0) {
      throw const StockTransferException('Surat jalan tidak ditemukan.');
    }
    if (_transfers[idx]['status'] != 'PENDING') {
      throw const StockTransferException('Hanya kiriman berstatus PENDING yang bisa dibatalkan.');
    }
    final pid = (_transfers[idx]['productId'] as num).toInt();
    final qty = (_transfers[idx]['sentQuantity'] as num).toInt();
    _adjustStock('CENTER', pid, qty);
    _transfers[idx]['status'] = 'DIBATALKAN';
    _transfers[idx]['discrepancyReason'] = 'Dibatalkan oleh Owner (dikembalikan ke Bank Stok)';
  }

  Future<List<Map<String, dynamic>>> getStockControlOverview() async {
    final list = _products.where((p) => p.isActive).toList()
      ..sort((a, b) {
        final c = a.category.compareTo(b.category);
        return c != 0 ? c : a.name.compareTo(b.name);
      });
    return list.map((prod) {
      final pid = prod.id ?? 0;
      int pSd01 = 0;
      int pSd02 = 0;
      for (final t in _transfers) {
        if (t['status'] == 'PENDING' && (t['productId'] as num).toInt() == pid) {
          final target = resolveOutletCode(t['targetOutlet']?.toString() ?? 'SD01');
          final q = (t['sentQuantity'] as num?)?.toInt() ?? 0;
          if (target == 'SD02') {
            pSd02 += q;
          } else {
            pSd01 += q;
          }
        }
      }
      return {
        'product': prod,
        'centerStock': _getBranchStock('CENTER', pid, 0),
        'sd01Stock': _getBranchStock('SD01', pid, 0),
        'sd02Stock': _getBranchStock('SD02', pid, 0),
        'pendingSd01': pSd01,
        'pendingSd02': pSd02,
      };
    }).toList();
  }

  Future<void> resetAllStocks({bool includeCenter = false}) async {
    for (int i = 0; i < _products.length; i++) {
      _products[i] = _products[i].copyWith(stock: 0);
      final pid = _products[i].id ?? 0;
      _branchStocks['SD01']![pid] = 0;
      _branchStocks['SD02']![pid] = 0;
      if (includeCenter) {
        _branchStocks['CENTER']![pid] = 0;
      }
    }
  }

  Future<List<Map<String, dynamic>>> getPendingTransfers(String targetOutlet) async {
    final code = resolveOutletCode(targetOutlet);
    final branchLabel = code == 'SD02' ? 'Cabang 2' : 'Cabang 1';
    return _transfers.where((t) {
      if (t['status'] != 'PENDING') return false;
      final target = t['targetOutlet']?.toString() ?? '';
      return target == targetOutlet ||
          target.contains(targetOutlet) ||
          target.contains(code) ||
          target.contains(branchLabel);
    }).toList();
  }

  Future<List<Map<String, dynamic>>> getAllStockTransfers() async => List.from(_transfers);

  Future<void> confirmStockTransfer({
    required int transferId,
    required int productId,
    required int receivedQuantity,
    required String receivedBy,
    String? discrepancyReason,
  }) async {
    final idx = _transfers.indexWhere((t) => t['id'] == transferId);
    if (idx >= 0) {
      final sentQty = (_transfers[idx]['sentQuantity'] as int?) ?? receivedQuantity;
      _transfers[idx]['receivedQuantity'] = receivedQuantity;
      _transfers[idx]['status'] = receivedQuantity == sentQty ? 'DITERIMA' : 'DITERIMA_SELISIH';
      _transfers[idx]['receivedDate'] = DateTime.now().toIso8601String();
      _transfers[idx]['receivedBy'] = receivedBy;
      _transfers[idx]['discrepancyReason'] = discrepancyReason;
      final targetCode = resolveOutletCode(_transfers[idx]['targetOutlet']?.toString() ?? 'SD01');
      _adjustStock(targetCode, productId, receivedQuantity);
    }
  }

  Future<int> getPendingSyncCount() async => 0;
  Future<List<Map<String, dynamic>>> getUnsyncedTransactions() async => [];
  Future<void> markTransactionSynced(int txId) async {}
  Future<List<Map<String, dynamic>>> getUnsyncedExpenses() async => [];
  Future<void> markExpenseSynced(int expId) async {}
}
