import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import '../database/database_helper.dart';
import '../models/expense.dart';
import '../models/transaction_model.dart';

class SyncResult {
  final bool success;
  final int syncedTransactions;
  final int syncedExpenses;
  final int remainingPending;
  final String message;

  const SyncResult({
    required this.success,
    this.syncedTransactions = 0,
    this.syncedExpenses = 0,
    this.remainingPending = 0,
    required this.message,
  });
}

/// Service Sinkronisasi Hybrid Offline-First (SQLite Lokal -> Supabase Cloud)
/// - Kasir selalu simpan ke SQLite lokal lebih dulu (0ms, kebal sinyal mati).
/// - Saat ada internet & URL/Key Supabase terpasang, data otomatis dikirim ke Cloud.
class SupabaseSyncService {
  static final SupabaseSyncService instance = SupabaseSyncService._init();
  SupabaseSyncService._init();

  static const String _keyUrl = 'supabase_url';
  static const String _keyAnonKey = 'supabase_anon_key';
  static const String _envUrl = String.fromEnvironment('SUPABASE_URL');
  static const String _envAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');

  String _url = '';
  String _anonKey = '';
  bool _loaded = false;
  bool _isSyncing = false;

  String get url => _url;
  String get anonKey => _anonKey;
  bool get isConfigured => _url.isNotEmpty && _anonKey.isNotEmpty;
  bool get isSyncing => _isSyncing;

  Future<void> loadConfig({bool force = false}) async {
    if (_loaded && !force) return;
    final db = DatabaseHelper.instance;
    final savedUrl = (await db.getSetting(_keyUrl) ?? '').trim();
    final savedKey = (await db.getSetting(_keyAnonKey) ?? '').trim();
    _url = (savedUrl.isNotEmpty ? savedUrl : _envUrl).trim().replaceAll(RegExp(r'/+$'), '');
    _anonKey = (savedKey.isNotEmpty ? savedKey : _envAnonKey).trim();
    _loaded = true;
  }

  Future<void> saveConfig({required String url, required String anonKey}) async {
    final cleanUrl = url.trim().replaceAll(RegExp(r'/+$'), '');
    final cleanKey = anonKey.trim();
    final db = DatabaseHelper.instance;
    await db.setSetting(_keyUrl, cleanUrl);
    await db.setSetting(_keyAnonKey, cleanKey);
    _url = cleanUrl;
    _anonKey = cleanKey;
    _loaded = true;
  }

  Future<bool> testConnection(String url, String anonKey) async {
    final cleanUrl = url.trim().replaceAll(RegExp(r'/+$'), '');
    final cleanKey = anonKey.trim();
    if (cleanUrl.isEmpty || cleanKey.isEmpty) return false;
    try {
      final res = await _request(
        method: 'GET',
        baseUrl: cleanUrl,
        apiKey: cleanKey,
        path: '/rest/v1/transactions?select=invoice_number&limit=1',
      );
      return res.statusCode >= 200 && res.statusCode < 300;
    } catch (_) {
      return false;
    }
  }

  /// Sinkronkan semua nota transaksi & pengeluaran yang belum terkirim ke Supabase
  Future<SyncResult> syncNow({String? currentOutletCode}) async {
    await loadConfig();
    if (!isConfigured) {
      final pending = await DatabaseHelper.instance.getPendingSyncCount();
      return SyncResult(
        success: false,
        remainingPending: pending,
        message: 'Supabase belum dikonfigurasi (mode offline lokal).',
      );
    }

    if (_isSyncing) {
      final pending = await DatabaseHelper.instance.getPendingSyncCount();
      return SyncResult(
        success: false,
        remainingPending: pending,
        message: 'Sinkronisasi sedang berjalan...',
      );
    }

    _isSyncing = true;
    int syncedTx = 0;
    int syncedExp = 0;

    try {
      final db = DatabaseHelper.instance;

      // 1. Kirim Transactions + TransactionItems yang belum tersinkron
      final unsyncedTxs = await db.getUnsyncedTransactions();
      for (final tx in unsyncedTxs) {
        final txId = tx['id'] as int;
        final invoice = tx['invoiceNumber'] as String? ?? '';
        final items = (tx['items'] as List<dynamic>? ?? []).cast<Map<String, dynamic>>();

        final txPayload = {
          'invoice_number': invoice,
          'transaction_date': tx['transactionDate'],
          'total_amount': tx['totalAmount'],
          'paid_amount': tx['paidAmount'],
          'change_amount': tx['changeAmount'],
          'payment_method': tx['paymentMethod'],
          'cashier_name': tx['cashierName'],
          'outlet_code': tx['outletCode'] ?? 'SD01',
          'notes': tx['notes'],
          'is_voided': (tx['isVoided'] as num?)?.toInt() == 1,
          'voided_at': tx['voidedAt'],
          'void_reason': tx['voidReason'],
          'voided_by': tx['voidedBy'],
        };

        final txRes = await _request(
          method: 'POST',
          baseUrl: _url,
          apiKey: _anonKey,
          path: '/rest/v1/transactions?on_conflict=invoice_number',
          body: txPayload,
          prefer: 'resolution=merge-duplicates,return=minimal',
        );

        if (txRes.statusCode < 200 || txRes.statusCode >= 300) {
          throw Exception('Upload transaksi $invoice gagal (${txRes.statusCode})');
        }

        if (items.isNotEmpty) {
          final itemPayloads = <Map<String, dynamic>>[];
          for (int i = 0; i < items.length; i++) {
            final it = items[i];
            itemPayloads.add({
              'item_key': '${invoice}_$i',
              'invoice_number': invoice,
              'product_code': it['productCode'] ?? '',
              'product_name': it['productName'] ?? '',
              'price_at_sale': it['priceAtSale'] ?? 0,
              'cost_price': it['costPrice'] ?? 0,
              'quantity': it['quantity'] ?? 1,
              'subtotal': it['subtotal'] ?? 0,
            });
          }

          final itemsRes = await _request(
            method: 'POST',
            baseUrl: _url,
            apiKey: _anonKey,
            path: '/rest/v1/transaction_items?on_conflict=item_key',
            body: itemPayloads,
            prefer: 'resolution=merge-duplicates,return=minimal',
          );

          if (itemsRes.statusCode < 200 || itemsRes.statusCode >= 300) {
            throw Exception('Upload item nota $invoice gagal (${itemsRes.statusCode})');
          }
        }

        await db.markTransactionSynced(txId);
        syncedTx++;
      }

      // 2. Kirim Expenses (Biaya Lapak) yang belum tersinkron
      final unsyncedExps = await db.getUnsyncedExpenses();
      for (final exp in unsyncedExps) {
        final expId = exp['id'] as int;
        final outlet = (exp['outletCode'] as String?) ?? 'SD01';
        final expDate = (exp['expenseDate'] as String?) ?? '';
        final clientKey = '${outlet}_${expDate}_$expId';

        final expPayload = {
          'client_key': clientKey,
          'expense_date': expDate,
          'outlet_code': outlet,
          'category': exp['category'],
          'amount': exp['amount'],
          'notes': exp['notes'],
        };

        final expRes = await _request(
          method: 'POST',
          baseUrl: _url,
          apiKey: _anonKey,
          path: '/rest/v1/expenses?on_conflict=client_key',
          body: expPayload,
          prefer: 'resolution=merge-duplicates,return=minimal',
        );

        if (expRes.statusCode < 200 || expRes.statusCode >= 300) {
          throw Exception('Upload biaya #$expId gagal (${expRes.statusCode})');
        }

        await db.markExpenseSynced(expId);
        syncedExp++;
      }

      // 3. Push snapshot stok cabang aktif agar Owner bisa lihat stok Cabang 1 & 2 dari HP
      if (currentOutletCode != null && currentOutletCode.isNotEmpty) {
        await pushBranchStocks(currentOutletCode);
      }

      final remaining = await db.getPendingSyncCount();
      return SyncResult(
        success: true,
        syncedTransactions: syncedTx,
        syncedExpenses: syncedExp,
        remainingPending: remaining,
        message: syncedTx == 0 && syncedExp == 0
            ? 'Semua data sudah sinkron dengan Cloud.'
            : 'Terkirim $syncedTx nota & $syncedExp biaya ke Cloud.',
      );
    } catch (e) {
      debugPrint('SupabaseSyncService error: $e');
      final remaining = await DatabaseHelper.instance.getPendingSyncCount();
      return SyncResult(
        success: false,
        syncedTransactions: syncedTx,
        syncedExpenses: syncedExp,
        remainingPending: remaining,
        message: 'Mode offline: $remaining data tersimpan lokal & menunggu sinyal.',
      );
    } finally {
      _isSyncing = false;
    }
  }

  /// Kirim snapshot stok produk milik cabang aktif ke tabel branch_stocks
  Future<void> pushBranchStocks(String outletCode) async {
    if (!isConfigured) return;
    final products = await DatabaseHelper.instance.getProducts(outletCode: outletCode);
    if (products.isEmpty) return;

    final nowIso = DateTime.now().toIso8601String();
    final payloads = products
        .map((p) => {
              'stock_key': '${outletCode}_${p.productCode}',
              'outlet_code': outletCode,
              'product_code': p.productCode,
              'product_name': p.name,
              'unit': p.unit,
              'stock': p.stock,
              'updated_at': nowIso,
            })
        .toList();

    await _request(
      method: 'POST',
      baseUrl: _url,
      apiKey: _anonKey,
      path: '/rest/v1/branch_stocks?on_conflict=stock_key',
      body: payloads,
      prefer: 'resolution=merge-duplicates,return=minimal',
    );
  }

  /// Tarik data gabungan Cabang 1 & Cabang 2 dari Supabase untuk Dashboard Owner
  /// Mengembalikan null jika offline atau Supabase belum dikonfigurasi.
  Future<Map<String, dynamic>?> fetchCloudOwnerDashboardData({
    required DateTime date,
    String? outletCode,
  }) async {
    await loadConfig();
    if (!isConfigured) return null;

    try {
      final start = DateTime(date.year, date.month, date.day);
      final end = start.add(const Duration(days: 1));
      final startIso = Uri.encodeComponent(start.toIso8601String());
      final endIso = Uri.encodeComponent(end.toIso8601String());

      final txRes = await _request(
        method: 'GET',
        baseUrl: _url,
        apiKey: _anonKey,
        path:
            '/rest/v1/transactions?select=*&transaction_date=gte.$startIso&transaction_date=lt.$endIso&order=transaction_date.desc',
      );
      if (txRes.statusCode < 200 || txRes.statusCode >= 300) return null;

      final expRes = await _request(
        method: 'GET',
        baseUrl: _url,
        apiKey: _anonKey,
        path:
            '/rest/v1/expenses?select=*&expense_date=gte.$startIso&expense_date=lt.$endIso&order=expense_date.desc',
      );
      if (expRes.statusCode < 200 || expRes.statusCode >= 300) return null;

      final stockRes = await _request(
        method: 'GET',
        baseUrl: _url,
        apiKey: _anonKey,
        path: "/rest/v1/branch_stocks?select=*&unit=eq.Butir",
      );

      final rawTxs = (jsonDecode(txRes.body) as List<dynamic>).cast<Map<String, dynamic>>();
      final rawExps = (jsonDecode(expRes.body) as List<dynamic>).cast<Map<String, dynamic>>();
      final rawStocks = stockRes.statusCode >= 200 && stockRes.statusCode < 300
          ? (jsonDecode(stockRes.body) as List<dynamic>).cast<Map<String, dynamic>>()
          : <Map<String, dynamic>>[];

      // Ambil item transaksi untuk hitung HPP (COGS)
      final invoiceNumbers = rawTxs.map((t) => t['invoice_number'] as String? ?? '').where((s) => s.isNotEmpty).toList();
      final Map<String, int> cogsByInvoice = {};
      if (invoiceNumbers.isNotEmpty) {
        final inFilter = Uri.encodeComponent('(${invoiceNumbers.map((e) => '"$e"').join(',')})');
        final itemsRes = await _request(
          method: 'GET',
          baseUrl: _url,
          apiKey: _anonKey,
          path: '/rest/v1/transaction_items?select=invoice_number,quantity,cost_price&invoice_number=in.$inFilter',
        );
        if (itemsRes.statusCode >= 200 && itemsRes.statusCode < 300) {
          final rawItems = (jsonDecode(itemsRes.body) as List<dynamic>).cast<Map<String, dynamic>>();
          for (final it in rawItems) {
            final inv = it['invoice_number'] as String? ?? '';
            final qty = (it['quantity'] as num?)?.toInt() ?? 0;
            final cost = (it['cost_price'] as num?)?.toInt() ?? 0;
            cogsByInvoice[inv] = (cogsByInvoice[inv] ?? 0) + (qty * cost);
          }
        }
      }

      Map<String, dynamic> buildSummary(String? filterCode) {
        final filterActive = filterCode != null && filterCode.isNotEmpty && filterCode != 'all';
        final activeTxs = rawTxs.where((t) => t['is_voided'] != true);
        final txs = filterActive
            ? activeTxs.where((t) => t['outlet_code'] == filterCode).toList()
            : activeTxs.toList();
        final exps = filterActive ? rawExps.where((e) => e['outlet_code'] == filterCode).toList() : rawExps;
        final stocks = filterActive ? rawStocks.where((s) => s['outlet_code'] == filterCode).toList() : rawStocks;

        int cashRev = 0;
        int qrisRev = 0;
        int totalCogs = 0;
        for (final t in txs) {
          final amt = (t['total_amount'] as num?)?.toInt() ?? 0;
          final method = (t['payment_method'] as String? ?? '').toUpperCase();
          if (method == 'QRIS') {
            qrisRev += amt;
          } else {
            cashRev += amt;
          }
          totalCogs += cogsByInvoice[t['invoice_number'] as String? ?? ''] ?? 0;
        }

        int totalExp = 0;
        for (final e in exps) {
          totalExp += (e['amount'] as num?)?.toInt() ?? 0;
        }

        int coconutStock = 0;
        for (final s in stocks) {
          coconutStock += (s['stock'] as num?)?.toInt() ?? 0;
        }

        final totalRev = cashRev + qrisRev;
        final grossProfit = totalRev - totalCogs;
        final netProfit = grossProfit - totalExp;
        final depositCash = 100000 + cashRev - totalExp;

        return {
          'outletCode': filterCode ?? 'all',
          'initialCash': 100000,
          'cashRevenue': cashRev,
          'qrisRevenue': qrisRev,
          'totalExpenses': totalExp,
          'totalRevenue': totalRev,
          'transactionCount': txs.length,
          'depositCash': depositCash,
          'coconutStock': coconutStock,
          'totalCogs': totalCogs,
          'grossProfit': grossProfit,
          'netProfit': netProfit,
        };
      }

      final activeCode = (outletCode != null && outletCode != 'all') ? outletCode : null;
      final filteredTxs = (activeCode != null ? rawTxs.where((t) => t['outlet_code'] == activeCode) : rawTxs)
          .map((t) => TransactionModel(
                invoiceNumber: t['invoice_number'] as String? ?? '',
                transactionDate: DateTime.tryParse(t['transaction_date'] as String? ?? '') ?? DateTime.now(),
                totalAmount: (t['total_amount'] as num?)?.toInt() ?? 0,
                paidAmount: (t['paid_amount'] as num?)?.toInt() ?? 0,
                changeAmount: (t['change_amount'] as num?)?.toInt() ?? 0,
                paymentMethod: t['payment_method'] as String? ?? 'TUNAI',
                cashierName: t['cashier_name'] as String? ?? 'Staf Kasir',
                outletCode: t['outlet_code'] as String? ?? 'SD01',
                notes: t['notes'] as String?,
                isVoided: t['is_voided'] == true,
                voidedAt:
                    DateTime.tryParse(t['voided_at'] as String? ?? ''),
                voidReason: t['void_reason'] as String?,
                voidedBy: t['voided_by'] as String?,
              ))
          .toList();

      final filteredExps = (activeCode != null ? rawExps.where((e) => e['outlet_code'] == activeCode) : rawExps)
          .map((e) => Expense(
                expenseDate: DateTime.tryParse(e['expense_date'] as String? ?? '') ?? DateTime.now(),
                category: e['category'] as String? ?? 'Operasional',
                amount: (e['amount'] as num?)?.toInt() ?? 0,
                outletCode: e['outlet_code'] as String? ?? 'SD01',
                notes: e['notes'] as String?,
              ))
          .toList();

      return {
        'summary': buildSummary(outletCode),
        'branch1': buildSummary('SD01'),
        'branch2': buildSummary('SD02'),
        'transactions': filteredTxs,
        'expenses': filteredExps,
      };
    } catch (e) {
      debugPrint('fetchCloudOwnerDashboardData error: $e');
      return null;
    }
  }

  Future<_HttpResponse> _request({
    required String method,
    required String baseUrl,
    required String apiKey,
    required String path,
    Object? body,
    String? prefer,
  }) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 6);
    try {
      final uri = Uri.parse('$baseUrl$path');
      final req = await client.openUrl(method, uri);
      req.headers.set('apikey', apiKey);
      if (apiKey.startsWith('eyJ')) {
        req.headers.set('Authorization', 'Bearer $apiKey');
      }
      req.headers.set('Content-Type', 'application/json');
      if (prefer != null) {
        req.headers.set('Prefer', prefer);
      }
      if (body != null) {
        req.add(utf8.encode(jsonEncode(body)));
      }
      final res = await req.close().timeout(const Duration(seconds: 8));
      final resBody = await res.transform(utf8.decoder).join();
      return _HttpResponse(res.statusCode, resBody);
    } finally {
      client.close(force: true);
    }
  }
}

class _HttpResponse {
  final int statusCode;
  final String body;
  const _HttpResponse(this.statusCode, this.body);
}
