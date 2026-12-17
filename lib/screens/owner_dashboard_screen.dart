import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../constants/pin_codes.dart';
import '../database/database_helper.dart';
import '../models/product.dart';
import '../models/transaction_model.dart';
import '../models/expense.dart';
import '../services/supabase_sync_service.dart';

/// Ruang Khusus Owner (Mas Dicky) - PIN 8888
/// Terpisah 100% dari Layar Kasir:
/// 1. Ringkasan Omzet, Laba Kotor & Laba Bersih
/// 2. Kirim Stok Kelapa ke Cabang (StockTransfers)
/// 3. Kelola 21 Menu, Harga Jual, Harga Modal & Stok
/// 4. Audit Nota Transaksi & Pengeluaran Lapak
class OwnerDashboardScreen extends StatefulWidget {
  final String branchName;

  const OwnerDashboardScreen({
    super.key,
    required this.branchName,
  });

  @override
  State<OwnerDashboardScreen> createState() => _OwnerDashboardScreenState();
}

class _OwnerDashboardScreenState extends State<OwnerDashboardScreen> {
  int _selectedTab = 0;
  String _selectedBranch = 'all'; // 'all', 'SD01', 'SD02'
  bool _isLoading = true;
  bool _isCloudLive = false;
  int _pendingSyncCount = 0;

  Map<String, dynamic> _summary = {};
  Map<String, dynamic> _branch1Summary = {};
  Map<String, dynamic> _branch2Summary = {};
  List<Product> _products = [];
  List<Product> _centerProducts = [];
  List<Map<String, dynamic>> _centralDeliveries = [];
  List<Map<String, dynamic>> _stockControlOverview = [];
  List<Map<String, dynamic>> _transfers = [];
  List<TransactionModel> _transactions = [];
  List<Expense> _expenses = [];

  static const Color _bgCanvas = Color(0xFFF1F5F9);
  static const Color _navyDark = Color(0xFF0F172A);
  static const Color _navyCard = Color(0xFF1E293B);
  static const Color _emerald = Color(0xFF10B981);
  static const Color _emeraldDark = Color(0xFF059669);
  static const Color _amber = Color(0xFFD97706);

  @override
  void initState() {
    super.initState();
    _loadOwnerData();
  }

  Future<void> _loadOwnerData() async {
    setState(() => _isLoading = true);
    try {
      final db = DatabaseHelper.instance;
      final sync = SupabaseSyncService.instance;
      await sync.loadConfig();
      if (sync.isConfigured) {
        await sync.syncNow();
      }
      final pending = await db.getPendingSyncCount();
      final now = DateTime.now();

      final cloudData = await sync.fetchCloudOwnerDashboardData(
        date: now,
        outletCode: _selectedBranch,
      );

      final products =
          await db.getProducts(query: null, outletCode: _selectedBranch);
      final centerProducts =
          await db.getProducts(query: null, outletCode: 'CENTER');
      final centralDeliveries =
          await db.getSupplierDeliveries(outletCode: 'CENTER');
      final stockOverview = await db.getStockControlOverview();
      final transfers = await db.getAllStockTransfers();

      if (sync.isConfigured) {
        unawaited(sync.pushBranchStocks('CENTER'));
      }

      if (cloudData != null) {
        if (mounted) {
          setState(() {
            _summary = cloudData['summary'] as Map<String, dynamic>;
            _branch1Summary = cloudData['branch1'] as Map<String, dynamic>;
            _branch2Summary = cloudData['branch2'] as Map<String, dynamic>;
            _transactions = cloudData['transactions'] as List<TransactionModel>;
            _expenses = cloudData['expenses'] as List<Expense>;
            _products = products;
            _centerProducts = centerProducts;
            _centralDeliveries = centralDeliveries;
            _stockControlOverview = stockOverview;
            _transfers = transfers;
            _isCloudLive = true;
            _pendingSyncCount = pending;
            _isLoading = false;
          });
        }
        return;
      }

      // Fallback ke SQLite Lokal jika offline atau Supabase belum diisi
      final summary = await db.getOwnerProfitSummary(
          date: now, outletCode: _selectedBranch);
      final b1 = await db.getOwnerProfitSummary(date: now, outletCode: 'SD01');
      final b2 = await db.getOwnerProfitSummary(date: now, outletCode: 'SD02');
      final txs =
          await db.getTransactions(date: now, outletCode: _selectedBranch);
      final exps = await db.getExpenses(date: now, outletCode: _selectedBranch);
      if (mounted) {
        setState(() {
          _summary = summary;
          _branch1Summary = b1;
          _branch2Summary = b2;
          _products = products;
          _centerProducts = centerProducts;
          _centralDeliveries = centralDeliveries;
          _stockControlOverview = stockOverview;
          _transfers = transfers;
          _transactions = txs;
          _expenses = exps;
          _isCloudLive = false;
          _pendingSyncCount = pending;
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  String get _selectedBranchLabel {
    switch (_selectedBranch) {
      case 'SD01':
        return 'CABANG 1 (ALUN-ALUN)';
      case 'SD02':
        return 'CABANG 2 (PASAR BESAR)';
      default:
        return 'SEMUA CABANG';
    }
  }

  Widget _buildBranchFilterBar() {
    final options = [
      ('all', 'Semua Cabang'),
      ('SD01', 'Cabang 1 • Alun-Alun'),
      ('SD02', 'Cabang 2 • Pasar Besar'),
    ];
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: options.map((opt) {
                final isSelected = _selectedBranch == opt.$1;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(
                      opt.$2,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: isSelected ? Colors.white : _navyDark,
                      ),
                    ),
                    selected: isSelected,
                    selectedColor: _emeraldDark,
                    backgroundColor: Colors.white,
                    side: BorderSide(
                      color:
                          isSelected ? _emeraldDark : const Color(0xFFCBD5E1),
                    ),
                    onSelected: (val) {
                      if (val && _selectedBranch != opt.$1) {
                        setState(() => _selectedBranch = opt.$1);
                        _loadOwnerData();
                      }
                    },
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 8),
          InkWell(
            onTap: _showSupabaseConfigDialog,
            borderRadius: BorderRadius.circular(999),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: _isCloudLive
                    ? const Color(0xFFDCFCE7)
                    : const Color(0xFFE2E8F0),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    _isCloudLive
                        ? Icons.cloud_done_rounded
                        : Icons.cloud_off_rounded,
                    size: 14,
                    color:
                        _isCloudLive ? _emeraldDark : const Color(0xFF475569),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    _isCloudLive
                        ? 'Live Cloud Supabase (Cabang 1 & 2)'
                        : (SupabaseSyncService.instance.isConfigured
                            ? 'Mode Offline Lokal ($_pendingSyncCount antre sync)'
                            : 'Mode Offline Lokal • Ketuk untuk sambung Supabase'),
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color:
                          _isCloudLive ? _emeraldDark : const Color(0xFF475569),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showSupabaseConfigDialog() async {
    await SupabaseSyncService.instance.loadConfig(force: true);
    if (!mounted) return;
    final urlCtrl =
        TextEditingController(text: SupabaseSyncService.instance.url);
    final keyCtrl =
        TextEditingController(text: SupabaseSyncService.instance.anonKey);
    String? statusMsg;
    bool isTesting = false;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          title: const Row(
            children: [
              Icon(Icons.cloud_sync_rounded, color: _emeraldDark),
              SizedBox(width: 8),
              Text('Koneksi Cloud Supabase',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Kasir tetap simpan ke SQLite lokal dulu. Jika URL & Anon Key diisi, data otomatis disetor ke Supabase saat ada internet.',
                  style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: urlCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Supabase Project URL',
                    hintText: 'https://xxxxx.supabase.co',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: keyCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Supabase Anon Key',
                    hintText: 'eyJhbGciOiJIUzI1NiIs...',
                    border: OutlineInputBorder(),
                  ),
                ),
                if (statusMsg != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    statusMsg!,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: statusMsg!.startsWith('✅')
                          ? _emeraldDark
                          : Colors.red.shade700,
                    ),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: isTesting
                  ? null
                  : () async {
                      setDlg(() {
                        isTesting = true;
                        statusMsg = 'Menguji koneksi ke Supabase...';
                      });
                      final ok =
                          await SupabaseSyncService.instance.testConnection(
                        urlCtrl.text,
                        keyCtrl.text,
                      );
                      setDlg(() {
                        isTesting = false;
                        statusMsg = ok
                            ? '✅ Koneksi berhasil! Tabel Supabase siap.'
                            : '❌ Gagal terhubung. Cek URL, Anon Key, atau internet.';
                      });
                    },
              child: const Text('Tes Koneksi'),
            ),
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Tutup')),
            ElevatedButton(
              onPressed: isTesting
                  ? null
                  : () async {
                      await SupabaseSyncService.instance.saveConfig(
                        url: urlCtrl.text,
                        anonKey: keyCtrl.text,
                      );
                      final res = await SupabaseSyncService.instance.syncNow();
                      if (ctx.mounted) Navigator.pop(ctx);
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                              content: Text(res.message),
                              backgroundColor: _emeraldDark),
                        );
                        _loadOwnerData();
                      }
                    },
              style: ElevatedButton.styleFrom(
                  backgroundColor: _emeraldDark, foregroundColor: Colors.white),
              child: const Text('Simpan & Sync'),
            ),
          ],
        ),
      ),
    );
  }

  String _rp(int nominal) {
    final str = nominal.abs().toString();
    final buf = StringBuffer();
    int c = 0;
    for (int i = str.length - 1; i >= 0; i--) {
      buf.write(str[i]);
      c++;
      if (c % 3 == 0 && i > 0) buf.write('.');
    }
    final fmt = buf.toString().split('').reversed.join('');
    return nominal < 0 ? '-Rp $fmt' : 'Rp $fmt';
  }

  void _confirmLogout() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Keluar dari Ruang Owner?',
            style: TextStyle(fontWeight: FontWeight.w800)),
        content: const Text('Anda akan kembali ke layar pemilihan PIN.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Batal')),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
              Navigator.pop(context);
            },
            style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red.shade600,
                foregroundColor: Colors.white),
            child: const Text('Keluar'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final screenW = MediaQuery.sizeOf(context).width;
    final isWide = screenW >= 820;
    final isCompactBar = screenW < 540;

    return Scaffold(
      backgroundColor: _bgCanvas,
      drawer: isWide
          ? null
          : Drawer(
              backgroundColor: _navyDark,
              child: SafeArea(
                child: _buildOwnerSidebar(closeDrawerOnTap: true),
              ),
            ),
      appBar: AppBar(
        backgroundColor: _navyDark,
        foregroundColor: Colors.white,
        elevation: 0,
        automaticallyImplyLeading: false,
        leading: isWide
            ? null
            : Builder(
                builder: (ctx) => IconButton(
                  onPressed: () => Scaffold.of(ctx).openDrawer(),
                  icon: const Icon(Icons.menu_rounded),
                  tooltip: 'Buka Menu Sidebar',
                ),
              ),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF3C7),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Text('👑', style: TextStyle(fontSize: 16)),
            ),
            const SizedBox(width: 10),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Ruang Kontrol Owner • Mas Dicky',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    'Sarjana Degan Madiun • Mode Pemilik',
                    style: TextStyle(fontSize: 11, color: Color(0xFF94A3B8)),
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            onPressed: _showSupabaseConfigDialog,
            icon: Icon(_isCloudLive
                ? Icons.cloud_done_rounded
                : Icons.cloud_off_rounded),
            tooltip: 'Pengaturan Cloud Supabase',
          ),
          IconButton(
            onPressed: _loadOwnerData,
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Muat Ulang Data',
          ),
          if (isCompactBar)
            IconButton(
              onPressed: _confirmLogout,
              icon: const Icon(Icons.logout_rounded, color: Color(0xFFFCA5A5)),
              tooltip: 'Keluar',
            )
          else
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: TextButton.icon(
                onPressed: _confirmLogout,
                icon: const Icon(Icons.logout_rounded,
                    size: 18, color: Color(0xFFFCA5A5)),
                label: const Text('Keluar',
                    style: TextStyle(
                        color: Color(0xFFFCA5A5), fontWeight: FontWeight.w700)),
              ),
            ),
        ],
      ),
      body: Row(
        children: [
          if (isWide)
            Container(
              width: 245,
              color: _navyDark,
              child: _buildOwnerSidebar(closeDrawerOnTap: false),
            ),
          Expanded(
            child: Column(
              children: [
                if (!isWide)
                  // Tab Navigasi Cepat Mobile (Sidebar tetap bisa dibuka via tombol menu)
                  Container(
                    color: _navyCard,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 10),
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          _buildNavTab(
                              0, Icons.analytics_outlined, 'Ringkasan & Laba'),
                          const SizedBox(width: 8),
                          _buildNavTab(
                              1, Icons.local_shipping_outlined, 'Kirim Kelapa'),
                          const SizedBox(width: 8),
                          _buildNavTab(2, Icons.restaurant_menu_rounded,
                              'Kelola 21 Menu & Harga'),
                          const SizedBox(width: 8),
                          _buildNavTab(3, Icons.receipt_long_outlined,
                              'Audit Nota & Biaya'),
                          const SizedBox(width: 8),
                          _buildNavTab(
                              4, Icons.warehouse_outlined, 'Bank Stok'),
                          const SizedBox(width: 8),
                          _buildNavTab(
                              5, Icons.fact_check_outlined, 'Kontrol Stok'),
                        ],
                      ),
                    ),
                  ),
                Expanded(
                  child: _isLoading
                      ? const Center(
                          child: CircularProgressIndicator(color: _emeraldDark))
                      : RefreshIndicator(
                          onRefresh: _loadOwnerData,
                          child: SingleChildScrollView(
                            physics: const AlwaysScrollableScrollPhysics(),
                            padding: EdgeInsets.all(isWide ? 24 : 16),
                            child: _buildSelectedBody(isWide),
                          ),
                        ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOwnerSidebar({required bool closeDrawerOnTap}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(18, 18, 18, 10),
          child: Text(
            'MENU UTAMA OWNER',
            style: TextStyle(
              color: Color(0xFF94A3B8),
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.9,
            ),
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            children: [
              _buildSidebarButton(
                index: 0,
                icon: Icons.analytics_outlined,
                label: 'Ringkasan & Laba',
                closeDrawerOnTap: closeDrawerOnTap,
              ),
              _buildSidebarButton(
                index: 1,
                icon: Icons.local_shipping_outlined,
                label: 'Kirim Kelapa',
                closeDrawerOnTap: closeDrawerOnTap,
              ),
              _buildSidebarButton(
                index: 2,
                icon: Icons.restaurant_menu_rounded,
                label: 'Kelola 21 Menu & Harga',
                closeDrawerOnTap: closeDrawerOnTap,
              ),
              _buildSidebarButton(
                index: 3,
                icon: Icons.receipt_long_outlined,
                label: 'Audit Nota & Biaya',
                closeDrawerOnTap: closeDrawerOnTap,
              ),
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 12, horizontal: 6),
                child: Divider(color: Color(0xFF334155), height: 1),
              ),
              const Padding(
                padding: EdgeInsets.fromLTRB(6, 0, 6, 8),
                child: Text(
                  'GUDANG & KONTROL',
                  style: TextStyle(
                    color: Color(0xFF94A3B8),
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.9,
                  ),
                ),
              ),
              // Menu Gudang & Kontrol Aktif
              _buildSidebarButton(
                index: 4,
                icon: Icons.warehouse_outlined,
                label: 'Bank Stok',
                closeDrawerOnTap: closeDrawerOnTap,
              ),
              _buildSidebarButton(
                index: 5,
                icon: Icons.fact_check_outlined,
                label: 'Kontrol Stok',
                closeDrawerOnTap: closeDrawerOnTap,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSidebarButton({
    required int index,
    required IconData icon,
    required String label,
    required bool closeDrawerOnTap,
  }) {
    final active = _selectedTab == index;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: InkWell(
        onTap: () {
          setState(() => _selectedTab = index);
          if (closeDrawerOnTap) Navigator.pop(context);
        },
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: active ? _emeraldDark : const Color(0xFF1E293B),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              Icon(icon, size: 19, color: Colors.white),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: active ? FontWeight.w800 : FontWeight.w600,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNavTab(int index, IconData icon, String label) {
    final active = _selectedTab == index;
    return InkWell(
      onTap: () => setState(() => _selectedTab = index),
      borderRadius: BorderRadius.circular(999),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: active ? _emerald : const Color(0xFF334155),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          children: [
            Icon(icon, size: 17, color: Colors.white),
            const SizedBox(width: 8),
            Text(
              label,
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSelectedBody(bool isWide) {
    switch (_selectedTab) {
      case 0:
        return _buildSummaryTab(isWide);
      case 1:
        return _buildStockTransferTab();
      case 2:
        return _buildManageMenuTab();
      case 3:
        return _buildAuditTab();
      case 4:
        return _buildBankStockTab(isWide);
      case 5:
        return _buildStockControlTab(isWide);
      default:
        return _buildSummaryTab(isWide);
    }
  }

  // ══════════════════════════════════════════════════════════════════════════
  // TAB 1: RINGKASAN OMZET, LABA KOTOR & SETORAN
  // ══════════════════════════════════════════════════════════════════════════
  Widget _buildSummaryTab(bool isWide) {
    final totalRev = _summary['totalRevenue'] as int? ?? 0;
    final cashRev = _summary['cashRevenue'] as int? ?? 0;
    final qrisRev = _summary['qrisRevenue'] as int? ?? 0;
    final totalCogs = _summary['totalCogs'] as int? ?? 0;
    final grossProfit = _summary['grossProfit'] as int? ?? 0;
    final totalExp = _summary['totalExpenses'] as int? ?? 0;
    final netProfit = _summary['netProfit'] as int? ?? 0;
    final depositCash = _summary['depositCash'] as int? ?? 100000;
    final txCount = _summary['transactionCount'] as int? ?? 0;
    final coconutStock = _summary['coconutStock'] as int? ?? 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildBranchFilterBar(),
        // Hero Laba Bersih & Omzet
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [_navyDark, Color(0xFF065F46)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'ESTIMASI LABA BERSIH HARI INI • $_selectedBranchLabel',
                style: const TextStyle(
                    color: Color(0xFF6EE7B7),
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.8),
              ),
              const SizedBox(height: 6),
              Text(
                _rp(netProfit),
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 30,
                    fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 8),
              Text(
                'Omzet ${_rp(totalRev)}  −  Modal HPP ${_rp(totalCogs)}  −  Biaya Lapak ${_rp(totalExp)}',
                style:
                    const TextStyle(color: Color(0xFFCBD5E1), fontSize: 12.5),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // Grid Metrik Keuangan (Responsif HP, Tablet, Desktop)
        LayoutBuilder(
          builder: (ctx, box) {
            final cols =
                box.maxWidth >= 820 ? 3 : (box.maxWidth >= 320 ? 2 : 1);
            return GridView(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: cols,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                mainAxisExtent: 112,
              ),
              children: [
                _metricCard('Total Omzet ($txCount Nota)', _rp(totalRev),
                    'Tunai + QRIS', Icons.payments_outlined, _emeraldDark),
                _metricCard(
                    'Laba Kotor (Margin)',
                    _rp(grossProfit),
                    'Omzet − Harga Modal',
                    Icons.trending_up_rounded,
                    const Color(0xFF2563EB)),
                _metricCard(
                    'Wajib Setor Kasir',
                    _rp(depositCash),
                    'Modal + Tunai − Biaya',
                    Icons.account_balance_wallet_outlined,
                    _amber),
                _metricCard('Omzet Tunai', _rp(cashRev), 'Masuk Laci Kasir',
                    Icons.money_rounded, _emeraldDark),
                _metricCard('Omzet QRIS', _rp(qrisRev), 'Langsung Rekening',
                    Icons.qr_code_2_rounded, const Color(0xFF7C3AED)),
                _metricCard(
                    'Sisa Stok Kelapa',
                    '$coconutStock Butir',
                    'Siap Jual & Racik',
                    Icons.eco_outlined,
                    const Color(0xFF0D9488)),
              ],
            );
          },
        ),
        const SizedBox(height: 20),

        // Perbandingan Performa Cabang 1 vs Cabang 2
        _buildBranchComparisonSection(isWide),
      ],
    );
  }

  Widget _buildBranchComparisonSection(bool isWide) {
    final c1 = _buildBranchCompareCard(
      title: 'Cabang 1 • Alun-Alun',
      code: 'SD01',
      accentColor: _emeraldDark,
      data: _branch1Summary,
    );
    final c2 = _buildBranchCompareCard(
      title: 'Cabang 2 • Pasar Besar',
      code: 'SD02',
      accentColor: const Color(0xFF2563EB),
      data: _branch2Summary,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Perbandingan Performa Cabang Hari Ini',
          style: TextStyle(
              fontSize: 15, fontWeight: FontWeight.w800, color: _navyDark),
        ),
        const SizedBox(height: 10),
        if (isWide)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: c1),
              const SizedBox(width: 12),
              Expanded(child: c2),
            ],
          )
        else
          Column(
            children: [
              c1,
              const SizedBox(height: 12),
              c2,
            ],
          ),
      ],
    );
  }

  Widget _buildBranchCompareCard({
    required String title,
    required String code,
    required Color accentColor,
    required Map<String, dynamic> data,
  }) {
    final rev = data['totalRevenue'] as int? ?? 0;
    final txCount = data['transactionCount'] as int? ?? 0;
    final gross = data['grossProfit'] as int? ?? 0;
    final exp = data['totalExpenses'] as int? ?? 0;
    final net = data['netProfit'] as int? ?? 0;
    final deposit = data['depositCash'] as int? ?? 100000;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: accentColor.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  code,
                  style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: accentColor),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: _navyDark),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Text(
                '$txCount Nota',
                style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF64748B)),
              ),
            ],
          ),
          const Divider(height: 18, color: Color(0xFFE2E8F0)),
          _compareRow('Omzet Hari Ini', _rp(rev), _navyDark, bold: true),
          _compareRow('Laba Kotor', _rp(gross), const Color(0xFF2563EB)),
          _compareRow('Biaya Lapak', '-${_rp(exp)}', _amber),
          _compareRow('Laba Bersih', _rp(net), accentColor, bold: true),
          const Divider(height: 14, color: Color(0xFFF1F5F9)),
          _compareRow(
              'Wajib Setor Kasir', _rp(deposit), const Color(0xFF475569)),
        ],
      ),
    );
  }

  Widget _compareRow(String label, String value, Color valueColor,
      {bool bold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label,
              style: const TextStyle(fontSize: 12, color: Color(0xFF64748B))),
          Text(
            value,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
              color: valueColor,
            ),
          ),
        ],
      ),
    );
  }

  Widget _metricCard(
      String title, String value, String sub, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Icon(icon, size: 17, color: color),
              const SizedBox(width: 6),
              Expanded(
                child: Text(title,
                    style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF475569)),
                    overflow: TextOverflow.ellipsis),
              ),
            ],
          ),
          Text(value,
              style: TextStyle(
                  fontSize: 18, fontWeight: FontWeight.w900, color: color)),
          Text(sub,
              style: const TextStyle(fontSize: 10.5, color: Color(0xFF94A3B8))),
        ],
      ),
    );
  }

  // ══════════════════════════════════════════════════════════════════════════
  // TAB 2: KIRIM KELAPA KE CABANG (DARI BANK STOK PUSAT)
  // ══════════════════════════════════════════════════════════════════════════
  Widget _buildStockTransferTab() {
    final coconutProducts =
        _centerProducts.where((p) => p.unit == 'Butir').toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Expanded(
              child: Text(
                'Distribusi Stok Kelapa ke Cabang',
                style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: _navyDark),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 8),
            ElevatedButton.icon(
              onPressed: coconutProducts.isEmpty
                  ? null
                  : () => _showSendStockDialog(coconutProducts),
              style: ElevatedButton.styleFrom(
                backgroundColor: _emeraldDark,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
              ),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Kirim Kelapa Baru',
                  style: TextStyle(fontWeight: FontWeight.w700)),
            ),
          ],
        ),
        const SizedBox(height: 14),
        ..._buildTransferHistoryWidgets(),
      ],
    );
  }

  List<Widget> _buildTransferHistoryWidgets() {
    if (_transfers.isEmpty) {
      return [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(28),
          decoration: BoxDecoration(
              color: Colors.white, borderRadius: BorderRadius.circular(16)),
          child: const Center(
              child: Text('Belum ada riwayat kiriman dari Bank Stok ke cabang.',
                  style: TextStyle(color: Color(0xFF64748B)))),
        ),
      ];
    }

    return _transfers.map((t) {
      final id = (t['id'] as num?)?.toInt();
      final status = t['status']?.toString() ?? 'PENDING';
      final isPending = status == 'PENDING';
      final isDiscrepancy = status == 'DITERIMA_SELISIH';
      final isCancelled = status == 'DIBATALKAN';
      final sentQty = (t['sentQuantity'] as num?)?.toInt() ?? 0;
      final recQty = (t['receivedQuantity'] as num?)?.toInt();
      final reason = t['discrepancyReason']?.toString() ?? '';

      Color bgColor = const Color(0xFFDCFCE7);
      Color fgColor = _emeraldDark;
      IconData icon = Icons.check_circle_rounded;
      if (isPending) {
        bgColor = const Color(0xFFFEF3C7);
        fgColor = _amber;
        icon = Icons.hourglass_top_rounded;
      } else if (isDiscrepancy) {
        bgColor = const Color(0xFFFEE2E2);
        fgColor = Colors.red.shade700;
        icon = Icons.warning_amber_rounded;
      } else if (isCancelled) {
        bgColor = const Color(0xFFE2E8F0);
        fgColor = const Color(0xFF64748B);
        icon = Icons.cancel_outlined;
      }

      final detailQty = recQty != null
          ? 'Kirim $sentQty • Terima $recQty'
          : '$sentQty unit';

      return Card(
        margin: const EdgeInsets.only(bottom: 10),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        child: ListTile(
          leading: CircleAvatar(
            backgroundColor: bgColor,
            child: Icon(icon, color: fgColor),
          ),
          title: Text('${t['productName']} ($detailQty)',
              style:
                  const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5)),
          subtitle: Text(
            '${t['targetOutlet']} • ${t['transferNumber']} • $status'
            '${reason.isNotEmpty ? '\nCatatan: $reason' : ''}',
            style: const TextStyle(fontSize: 11.5),
          ),
          trailing: isPending && id != null
              ? TextButton(
                  onPressed: () => _confirmCancelTransfer(id),
                  style: TextButton.styleFrom(
                      foregroundColor: Colors.red.shade700),
                  child: const Text('Batalkan',
                      style: TextStyle(fontWeight: FontWeight.w700)),
                )
              : null,
        ),
      );
    }).toList();
  }

  Future<void> _confirmCancelTransfer(int transferId) async {
    try {
      await DatabaseHelper.instance.cancelStockTransfer(transferId);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content:
                Text('Surat jalan dibatalkan, stok dikembalikan ke Bank Stok.'),
            backgroundColor: _emeraldDark,
          ),
        );
      }
      await _loadOwnerData();
    } on StockTransferException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message), backgroundColor: Colors.red.shade700),
        );
      }
    }
  }

  void _showSendStockDialog(List<Product> products,
      {String title = 'Kirim Stok dari Bank Stok'}) {
    if (products.isEmpty) return;
    Product selectedProd = products.first;
    String selectedOutlet = 'Cabang 1 - Alun-Alun';
    final qtyCtrl = TextEditingController(text: '10');
    final noteCtrl = TextEditingController();
    String? errMsg;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          title: Text(title,
              style:
                  const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  value: selectedOutlet,
                  decoration: const InputDecoration(
                      labelText: 'Cabang Tujuan', border: OutlineInputBorder()),
                  items: const [
                    DropdownMenuItem(
                        value: 'Cabang 1 - Alun-Alun',
                        child: Text('Cabang 1 - Alun-Alun')),
                    DropdownMenuItem(
                        value: 'Cabang 2 - Pasar Besar',
                        child: Text('Cabang 2 - Pasar Besar')),
                  ],
                  onChanged: (v) {
                    if (v != null) setDlg(() => selectedOutlet = v);
                  },
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<Product>(
                  value: selectedProd,
                  isExpanded: true,
                  decoration: const InputDecoration(
                      labelText: 'Pilih Produk (Sisa Bank Stok)',
                      border: OutlineInputBorder()),
                  items: products
                      .map((p) => DropdownMenuItem(
                            value: p,
                            child: Text(
                              '${p.name} (Pusat: ${p.stock} ${p.unit})',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) {
                      setDlg(() {
                        selectedProd = v;
                        errMsg = null;
                      });
                    }
                  },
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: qtyCtrl,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: InputDecoration(
                      labelText: 'Jumlah Kirim (${selectedProd.unit})',
                      border: const OutlineInputBorder()),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: noteCtrl,
                  decoration: const InputDecoration(
                      labelText: 'Catatan (Opsional)',
                      border: OutlineInputBorder()),
                ),
                if (errMsg != null) ...[
                  const SizedBox(height: 10),
                  Text(errMsg!,
                      style: TextStyle(
                          color: Colors.red.shade700,
                          fontSize: 12,
                          fontWeight: FontWeight.w700)),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Batal')),
            ElevatedButton(
              onPressed: () async {
                final qty = int.tryParse(qtyCtrl.text.trim()) ?? 0;
                if (qty <= 0 || selectedProd.id == null) {
                  setDlg(() => errMsg = 'Jumlah kirim harus lebih dari 0.');
                  return;
                }
                try {
                  await DatabaseHelper.instance.createStockTransfer(
                    targetOutlet: selectedOutlet,
                    productId: selectedProd.id!,
                    productName: selectedProd.name,
                    sentQuantity: qty,
                    notes: noteCtrl.text.trim().isEmpty
                        ? null
                        : noteCtrl.text.trim(),
                  );
                  if (ctx.mounted) Navigator.pop(ctx);
                  _loadOwnerData();
                } on StockTransferException catch (e) {
                  setDlg(() => errMsg = e.message);
                }
              },
              style: ElevatedButton.styleFrom(
                  backgroundColor: _emeraldDark, foregroundColor: Colors.white),
              child: const Text('Kirim Surat Jalan'),
            ),
          ],
        ),
      ),
    );
  }

  // ══════════════════════════════════════════════════════════════════════════
  // TAB 5 (INDEX 4): BANK STOK PUSAT OWNER (CENTER)
  // ══════════════════════════════════════════════════════════════════════════
  Widget _buildBankStockTab(bool isWide) {
    final totalCenterStock =
        _centerProducts.fold<int>(0, (s, p) => s + p.stock);
    final pendingQty = _transfers
        .where((t) => t['status'] == 'PENDING')
        .fold<int>(0, (s, t) => s + ((t['sentQuantity'] as num?)?.toInt() ?? 0));
    final sortedCenter = List<Product>.from(_centerProducts)
      ..sort((a, b) => b.stock.compareTo(a.stock));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 10,
          runSpacing: 10,
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            const Text(
              'Bank Stok Pusat (Gudang Owner)',
              style: TextStyle(
                  fontSize: 16, fontWeight: FontWeight.w800, color: _navyDark),
            ),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ElevatedButton.icon(
                  onPressed: _centerProducts.isEmpty
                      ? null
                      : _showAddCentralStockDialog,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF2563EB),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                  icon: const Icon(Icons.add_box_outlined, size: 18),
                  label: const Text('Isi Bank Stok',
                      style: TextStyle(fontWeight: FontWeight.w700)),
                ),
                ElevatedButton.icon(
                  onPressed: _centerProducts.isEmpty
                      ? null
                      : () => _showSendStockDialog(_centerProducts,
                          title: 'Kirim dari Bank Stok ke Cabang'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _emeraldDark,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                  icon: const Icon(Icons.local_shipping_outlined, size: 18),
                  label: const Text('Kirim ke Cabang',
                      style: TextStyle(fontWeight: FontWeight.w700)),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 14),
        LayoutBuilder(
          builder: (ctx, box) {
            final cols = box.maxWidth >= 700 ? 3 : (box.maxWidth >= 320 ? 2 : 1);
            return GridView(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: cols,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                mainAxisExtent: 108,
              ),
              children: [
                _metricCard('Total Bank Stok Pusat', '$totalCenterStock Unit',
                    'Siap dikirim ke cabang', Icons.warehouse_outlined, const Color(0xFF2563EB)),
                _metricCard('Sedang Di Jalan', '$pendingQty Unit',
                    'Menunggu terima kasir', Icons.local_shipping_outlined, _amber),
                _metricCard('Barang Masuk Pusat', '${_centralDeliveries.length} Catatan',
                    'Dari supplier', Icons.inventory_2_outlined, _emeraldDark),
              ],
            );
          },
        ),
        const SizedBox(height: 18),
        const Text(
          'Isi Bank Stok Saat Ini (CENTER)',
          style: TextStyle(
              fontSize: 14.5, fontWeight: FontWeight.w800, color: _navyDark),
        ),
        const SizedBox(height: 8),
        ...sortedCenter.map((p) {
          final empty = p.stock <= 0;
          return Card(
            margin: const EdgeInsets.only(bottom: 8),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            child: ListTile(
              dense: true,
              leading: CircleAvatar(
                backgroundColor:
                    empty ? const Color(0xFFF1F5F9) : const Color(0xFFDBEAFE),
                child: Icon(
                  p.unit == 'Butir' ? Icons.eco_outlined : Icons.inventory_2_outlined,
                  size: 18,
                  color: empty ? const Color(0xFF94A3B8) : const Color(0xFF2563EB),
                ),
              ),
              title: Text(p.name,
                  style: const TextStyle(
                      fontWeight: FontWeight.w700, fontSize: 13)),
              subtitle: Text(p.category,
                  style: const TextStyle(fontSize: 11, color: Color(0xFF64748B))),
              trailing: Text(
                '${p.stock} ${p.unit}',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w900,
                  color: empty ? const Color(0xFF94A3B8) : const Color(0xFF2563EB),
                ),
              ),
            ),
          );
        }),
        const SizedBox(height: 16),
        const Text(
          'Riwayat Stok Masuk Bank Stok',
          style: TextStyle(
              fontSize: 14.5, fontWeight: FontWeight.w800, color: _navyDark),
        ),
        const SizedBox(height: 8),
        if (_centralDeliveries.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(18),
              child: Text('Belum ada catatan stok masuk ke Bank Stok Pusat.'),
            ),
          )
        else
          ..._centralDeliveries.take(15).map((d) => Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: const Icon(Icons.add_circle_outline_rounded,
                      color: Color(0xFF2563EB)),
                  title: Text('${d['productName']} (+${d['quantity']})',
                      style: const TextStyle(
                          fontWeight: FontWeight.w800, fontSize: 13)),
                  subtitle: Text(
                      '${d['supplierName'] ?? 'Supplier'} • ${d['notes'] ?? '-'}',
                      style: const TextStyle(fontSize: 11.5)),
                ),
              )),
      ],
    );
  }

  void _showAddCentralStockDialog() {
    if (_centerProducts.isEmpty) return;
    Product selectedProd = _centerProducts.first;
    final qtyCtrl = TextEditingController(text: '50');
    final supplierCtrl = TextEditingController(text: 'Supplier Kelapa Madiun');
    final noteCtrl = TextEditingController();
    String? err;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          title: const Text('Isi Bank Stok Pusat',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<Product>(
                  value: selectedProd,
                  isExpanded: true,
                  decoration: const InputDecoration(
                      labelText: 'Pilih Produk', border: OutlineInputBorder()),
                  items: _centerProducts
                      .map((p) => DropdownMenuItem(
                            value: p,
                            child: Text('${p.name} (Pusat: ${p.stock} ${p.unit})',
                                overflow: TextOverflow.ellipsis),
                          ))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setDlg(() => selectedProd = v);
                  },
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: qtyCtrl,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: InputDecoration(
                      labelText: 'Jumlah Masuk (${selectedProd.unit})',
                      border: const OutlineInputBorder()),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: supplierCtrl,
                  decoration: const InputDecoration(
                      labelText: 'Sumber / Nama Supplier',
                      border: OutlineInputBorder()),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: noteCtrl,
                  decoration: const InputDecoration(
                      labelText: 'Catatan (Opsional)',
                      border: OutlineInputBorder()),
                ),
                if (err != null) ...[
                  const SizedBox(height: 8),
                  Text(err!,
                      style: TextStyle(
                          color: Colors.red.shade700,
                          fontSize: 12,
                          fontWeight: FontWeight.w700)),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Batal')),
            ElevatedButton(
              onPressed: () async {
                final qty = int.tryParse(qtyCtrl.text.trim()) ?? 0;
                if (qty <= 0 || selectedProd.id == null) {
                  setDlg(() => err = 'Jumlah masuk harus lebih dari 0.');
                  return;
                }
                await DatabaseHelper.instance.addCentralStock(
                  productId: selectedProd.id!,
                  productName: selectedProd.name,
                  quantity: qty,
                  supplierName: supplierCtrl.text.trim().isEmpty
                      ? 'Supplier'
                      : supplierCtrl.text.trim(),
                  notes: noteCtrl.text.trim().isEmpty
                      ? null
                      : noteCtrl.text.trim(),
                );
                if (ctx.mounted) Navigator.pop(ctx);
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                          'Bank Stok ${selectedProd.name} bertambah +$qty ${selectedProd.unit}.'),
                      backgroundColor: _emeraldDark,
                    ),
                  );
                }
                _loadOwnerData();
              },
              style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF2563EB),
                  foregroundColor: Colors.white),
              child: const Text('Simpan ke Bank Stok'),
            ),
          ],
        ),
      ),
    );
  }

  // ══════════════════════════════════════════════════════════════════════════
  // TAB 6 (INDEX 5): KONTROL STOK (PUSAT | DI JALAN | CABANG 1 | CABANG 2 + RESET)
  // ══════════════════════════════════════════════════════════════════════════
  Widget _buildStockControlTab(bool isWide) {
    int minusCount = 0;
    int zeroCount = 0;
    int pendingCount = 0;
    for (final row in _stockControlOverview) {
      final sd1 = row['sd01Stock'] as int? ?? 0;
      final sd2 = row['sd02Stock'] as int? ?? 0;
      final p1 = row['pendingSd01'] as int? ?? 0;
      final p2 = row['pendingSd02'] as int? ?? 0;
      if (sd1 < 0 || sd2 < 0) minusCount++;
      if (sd1 == 0 || sd2 == 0) zeroCount++;
      pendingCount += p1 + p2;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 10,
          runSpacing: 10,
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            const Text(
              'Kontrol Posisi Stok (Pusat & 2 Cabang)',
              style: TextStyle(
                  fontSize: 16, fontWeight: FontWeight.w800, color: _navyDark),
            ),
            ElevatedButton.icon(
              onPressed: _showResetAllStocksDialog,
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red.shade700,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
              ),
              icon: const Icon(Icons.restart_alt_rounded, size: 18),
              label: const Text('Reset Semua Stok ke 0',
                  style: TextStyle(fontWeight: FontWeight.w700)),
            ),
          ],
        ),
        const SizedBox(height: 14),
        LayoutBuilder(
          builder: (ctx, box) {
            final cols = box.maxWidth >= 700 ? 3 : (box.maxWidth >= 320 ? 2 : 1);
            return GridView(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: cols,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                mainAxisExtent: 108,
              ),
              children: [
                _metricCard('Stok Minus di Cabang', '$minusCount Produk',
                    'Butuh kirim / opname', Icons.warning_amber_rounded, Colors.red.shade700),
                _metricCard('Stok Kosong (0)', '$zeroCount Produk',
                    'Salah satu / kedua cabang 0', Icons.inventory_outlined, _amber),
                _metricCard('Total Di Jalan', '$pendingCount Unit',
                    'Belum diterima kasir', Icons.local_shipping_outlined, const Color(0xFF2563EB)),
              ],
            );
          },
        ),
        const SizedBox(height: 16),
        ..._stockControlOverview.map((row) {
          final prod = row['product'] as Product;
          final center = row['centerStock'] as int? ?? 0;
          final sd1 = row['sd01Stock'] as int? ?? 0;
          final sd2 = row['sd02Stock'] as int? ?? 0;
          final p1 = row['pendingSd01'] as int? ?? 0;
          final p2 = row['pendingSd02'] as int? ?? 0;
          final hasMinus = sd1 < 0 || sd2 < 0;

          return Card(
            margin: const EdgeInsets.only(bottom: 10),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: BorderSide(
                color: hasMinus
                    ? Colors.red.shade300
                    : const Color(0xFFE2E8F0),
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${prod.name} (${prod.unit})',
                          style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 13.5,
                              color: _navyDark),
                        ),
                      ),
                      if (hasMinus)
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFEE2E2),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            'PERLU CEK MINUS',
                            style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                color: Colors.red.shade700),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _stockBadge('Bank Pusat', '$center', const Color(0xFF2563EB)),
                      _stockBadge('Di Jalan', '${p1 + p2}', _amber),
                      _stockBadge('Cabang 1 (SD01)', '$sd1',
                          sd1 < 0 ? Colors.red.shade700 : _emeraldDark),
                      _stockBadge('Cabang 2 (SD02)', '$sd2',
                          sd2 < 0 ? Colors.red.shade700 : _emeraldDark),
                    ],
                  ),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }

  Widget _stockBadge(String label, String value, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withOpacity(0.08),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withOpacity(0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label,
              style: const TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF475569))),
          Text(value,
              style: TextStyle(
                  fontSize: 13, fontWeight: FontWeight.w900, color: color)),
        ],
      ),
    );
  }

  Future<void> _showResetAllStocksDialog() async {
    final pinCtrl = TextEditingController();
    bool includeCenter = false;
    String? err;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          title: const Text('Reset Semua Stok ke 0?',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Stok Cabang 1 (SD01) dan Cabang 2 (SD02) untuk 21 menu akan dikembalikan ke 0. Riwayat nota & omzet tetap aman.',
                style: TextStyle(fontSize: 12.5, color: Color(0xFF475569)),
              ),
              const SizedBox(height: 10),
              CheckboxListTile(
                value: includeCenter,
                contentPadding: EdgeInsets.zero,
                title: const Text('Ikut reset Bank Stok Pusat (CENTER)',
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                onChanged: (v) => setDlg(() => includeCenter = v ?? false),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: pinCtrl,
                obscureText: true,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(4),
                ],
                decoration: const InputDecoration(
                    labelText: 'Masukkan PIN Owner',
                    border: OutlineInputBorder()),
              ),
              if (err != null) ...[
                const SizedBox(height: 8),
                Text(err!,
                    style: TextStyle(
                        color: Colors.red.shade700,
                        fontSize: 12,
                        fontWeight: FontWeight.w700)),
              ],
            ],
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Batal')),
            ElevatedButton(
              onPressed: () {
                if (pinCtrl.text != ownerPinCode) {
                  setDlg(() => err = 'PIN Owner salah.');
                  return;
                }
                Navigator.pop(ctx, true);
              },
              style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red.shade700,
                  foregroundColor: Colors.white),
              child: const Text('Reset ke 0'),
            ),
          ],
        ),
      ),
    );
    pinCtrl.dispose();

    if (confirmed == true) {
      await DatabaseHelper.instance.resetAllStocks(includeCenter: includeCenter);
      if (SupabaseSyncService.instance.isConfigured) {
        unawaited(SupabaseSyncService.instance.pushBranchStocks('SD01'));
        unawaited(SupabaseSyncService.instance.pushBranchStocks('SD02'));
        if (includeCenter) {
          unawaited(SupabaseSyncService.instance.pushBranchStocks('CENTER'));
        }
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(includeCenter
                ? 'Semua stok cabang & Bank Stok Pusat berhasil di-reset ke 0.'
                : 'Semua stok Cabang 1 & Cabang 2 berhasil di-reset ke 0.'),
            backgroundColor: _emeraldDark,
          ),
        );
      }
      await _loadOwnerData();
    }
  }

  // ══════════════════════════════════════════════════════════════════════════
  // TAB 3: KELOLA 21 MENU, HARGA JUAL, HARGA MODAL & STOK
  // ══════════════════════════════════════════════════════════════════════════
  Widget _buildManageMenuTab() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildBranchFilterBar(),
        Row(
          children: [
            Expanded(
              child: Text(
                'Kelola Produk, HPP & Stok • $_selectedBranchLabel',
                style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: _navyDark),
              ),
            ),
            IconButton(
              tooltip: 'Atur Logika Kelapa',
              onPressed: _showCoconutRecipeDialog,
              icon: const Icon(Icons.science_outlined, color: _emeraldDark),
            ),
            ElevatedButton.icon(
              onPressed: _showAddProductDialog,
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Tambah Produk'),
              style: ElevatedButton.styleFrom(
                backgroundColor: _emeraldDark,
                foregroundColor: Colors.white,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        ..._products.map((p) {
          final margin = p.price - p.costPrice;
          return Card(
            margin: const EdgeInsets.only(bottom: 10),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            child: ListTile(
              leading: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: p.imagePath != null
                    ? Image.asset(p.imagePath!,
                        width: 46,
                        height: 46,
                        fit: BoxFit.cover,
                        cacheWidth: 100)
                    : const Icon(Icons.local_drink_rounded, size: 36),
              ),
              title: Text(p.name,
                  style: const TextStyle(
                      fontWeight: FontWeight.w800, fontSize: 13.5)),
              subtitle: Text(
                'Jual: ${_rp(p.price)} • Modal: ${_rp(p.costPrice)} • Untung: ${_rp(margin)} • Stok: ${p.stock} ${p.unit}',
                style: const TextStyle(fontSize: 11.5),
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    onPressed: () => _showEditProductDialog(p),
                    icon: const Icon(Icons.edit_rounded, color: _emeraldDark),
                    tooltip: 'Ubah Harga & Stok',
                  ),
                  IconButton(
                    onPressed: () => _confirmDeleteProduct(p),
                    icon: const Icon(Icons.delete_outline_rounded,
                        color: Colors.red),
                    tooltip: 'Nonaktifkan Produk',
                  ),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }

  Future<void> _showCoconutRecipeDialog() async {
    final db = DatabaseHelper.instance;
    final coconutCostText =
        await db.getSetting('hpp_kelapa_per_butir') ?? '9500';
    final yieldText =
        await db.getSetting('coconut_cups_per_unit') ?? '3';
    final overheadText =
        await db.getSetting('hpp_overhead_per_cup') ?? '0';
    final coconutCostCtrl =
        TextEditingController(text: coconutCostText);
    final yieldCtrl = TextEditingController(text: yieldText);
    final overheadCtrl = TextEditingController(text: overheadText);

    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(
          'Logika HPP Kelapa',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: coconutCostCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'HPP 1 butir kelapa (Rp)',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: yieldCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Hasil cup per 1 kelapa',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: overheadCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Tambahan HPP per cup (Rp)',
                  helperText:
                      'Cup, sedotan, gula, es, atau bahan tambahan.',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () async {
              final coconutCost =
                  int.tryParse(coconutCostCtrl.text.trim()) ?? 0;
              final cupsPerCoconut =
                  int.tryParse(yieldCtrl.text.trim()) ?? 3;
              final overhead =
                  int.tryParse(overheadCtrl.text.trim()) ?? 0;
              if (coconutCost < 0 ||
                  cupsPerCoconut <= 0 ||
                  overhead < 0) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text(
                        'HPP kelapa tidak boleh negatif; hasil cup minimal 1.'),
                    backgroundColor: Colors.red,
                  ),
                );
                return;
              }

              await db.setSetting(
                  'hpp_kelapa_per_butir', coconutCost.toString());
              await db.setSetting(
                  'coconut_cups_per_unit',
                  cupsPerCoconut.toString());
              await db.setSetting(
                  'hpp_overhead_per_cup', overhead.toString());

              final cupCost =
                  ((coconutCost / cupsPerCoconut).ceil() + overhead);
              for (final product in _products) {
                final isCoconutProduct = product.unit == 'Butir';
                final isCupProduct =
                    product.category.toLowerCase().contains('cup') ||
                    product.category.toLowerCase().contains('es');
                if (isCoconutProduct) {
                  await db.updateProduct(
                    product.copyWith(costPrice: coconutCost),
                    outletCode: _selectedBranch,
                  );
                } else if (isCupProduct) {
                  await db.updateProduct(
                    product.copyWith(costPrice: cupCost),
                    outletCode: _selectedBranch,
                  );
                }
              }

              if (ctx.mounted) Navigator.pop(ctx);
              await _loadOwnerData();
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                        'Logika HPP disimpan. HPP cup = $cupCost'),
                    backgroundColor: _emeraldDark,
                  ),
                );
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: _emeraldDark,
              foregroundColor: Colors.white,
            ),
            child: const Text('Simpan Logika'),
          ),
        ],
      ),
    );
  }

  Future<void> _showAddProductDialog() async {
    final codeCtrl = TextEditingController();
    final nameCtrl = TextEditingController();
    final categoryCtrl =
        TextEditingController(text: 'Es Degan Cup');
    final priceCtrl = TextEditingController(text: '6000');
    final costCtrl = TextEditingController(text: '2000');
    final stockCtrl = TextEditingController(text: '0');
    final unitCtrl = TextEditingController(text: 'Cup');

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Tambah Produk'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                  controller: codeCtrl,
                  decoration:
                      const InputDecoration(labelText: 'Kode Produk')),
              const SizedBox(height: 8),
              TextField(
                  controller: nameCtrl,
                  decoration:
                      const InputDecoration(labelText: 'Nama Produk')),
              const SizedBox(height: 8),
              TextField(
                  controller: categoryCtrl,
                  decoration:
                      const InputDecoration(labelText: 'Kategori')),
              const SizedBox(height: 8),
              TextField(
                  controller: priceCtrl,
                  keyboardType: TextInputType.number,
                  decoration:
                      const InputDecoration(labelText: 'Harga Jual')),
              const SizedBox(height: 8),
              TextField(
                  controller: costCtrl,
                  keyboardType: TextInputType.number,
                  decoration:
                      const InputDecoration(labelText: 'HPP / Harga Modal')),
              const SizedBox(height: 8),
              TextField(
                  controller: stockCtrl,
                  keyboardType: TextInputType.number,
                  decoration:
                      const InputDecoration(labelText: 'Stok Awal')),
              const SizedBox(height: 8),
              TextField(
                  controller: unitCtrl,
                  decoration:
                      const InputDecoration(labelText: 'Satuan')),
            ],
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Batal')),
          ElevatedButton(
            onPressed: () async {
              final code = codeCtrl.text.trim();
              final name = nameCtrl.text.trim();
              if (code.isEmpty || name.isEmpty) return;
              await DatabaseHelper.instance.insertProduct(Product(
                productCode: code,
                name: name,
                category: categoryCtrl.text.trim(),
                price: int.tryParse(priceCtrl.text.trim()) ?? 0,
                costPrice: int.tryParse(costCtrl.text.trim()) ?? 0,
                stock: int.tryParse(stockCtrl.text.trim()) ?? 0,
                unit: unitCtrl.text.trim(),
                isActive: true,
              ));
              if (ctx.mounted) Navigator.pop(ctx);
              await _loadOwnerData();
            },
            child: const Text('Simpan Produk'),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmDeleteProduct(Product product) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Nonaktifkan Produk'),
        content: Text(
            'Produk "${product.name}" akan disembunyikan dari kasir tanpa menghapus riwayat transaksi.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Batal')),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style:
                ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Nonaktifkan'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await DatabaseHelper.instance.deleteProduct(product.id!);
      await _loadOwnerData();
    }
  }

  void _showEditProductDialog(Product prod) {
    final priceCtrl = TextEditingController(text: prod.price.toString());
    final costCtrl = TextEditingController(text: prod.costPrice.toString());
    final stockCtrl = TextEditingController(text: prod.stock.toString());
    final canEditBranchStock = _selectedBranch != 'all';

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Edit ${prod.name}',
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: priceCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                  labelText: 'Harga Jual (Rp)', border: OutlineInputBorder()),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: costCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                  labelText: 'Harga Modal / HPP (Rp)',
                  border: OutlineInputBorder()),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: stockCtrl,
              enabled: canEditBranchStock,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                  labelText: canEditBranchStock
                      ? 'Stok $_selectedBranchLabel (${prod.unit})'
                      : 'Total Stok Gabungan (${prod.unit})',
                  helperText: canEditBranchStock
                      ? null
                      : 'Pilih Cabang 1 atau Cabang 2 di atas untuk ubah stok cabang.',
                  helperMaxLines: 2,
                  border: const OutlineInputBorder()),
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Batal')),
          ElevatedButton(
            onPressed: () async {
              final updated = prod.copyWith(
                price: int.tryParse(priceCtrl.text.trim()) ?? prod.price,
                costPrice: int.tryParse(costCtrl.text.trim()) ?? prod.costPrice,
                stock: canEditBranchStock
                    ? (int.tryParse(stockCtrl.text.trim()) ?? prod.stock)
                    : prod.stock,
              );
              await DatabaseHelper.instance.updateProduct(
                updated,
                outletCode: _selectedBranch,
              );
              if (ctx.mounted) Navigator.pop(ctx);
              _loadOwnerData();
            },
            style: ElevatedButton.styleFrom(
                backgroundColor: _emeraldDark, foregroundColor: Colors.white),
            child: const Text('Simpan Perubahan'),
          ),
        ],
      ),
    );
  }

  // ══════════════════════════════════════════════════════════════════════════
  // TAB 4: AUDIT NOTA TRANSAKSI & BIAYA LAPAK HARI INI
  // ══════════════════════════════════════════════════════════════════════════
  Widget _buildAuditTab() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildBranchFilterBar(),
        Text('Riwayat Transaksi Hari Ini (${_transactions.length} Nota)',
            style: const TextStyle(
                fontSize: 15, fontWeight: FontWeight.w800, color: _navyDark)),
        const SizedBox(height: 10),
        if (_transactions.isEmpty)
          const Card(
              child: Padding(
                  padding: EdgeInsets.all(20),
                  child: Text('Belum ada transaksi hari ini.')))
        else
          ..._transactions.map((tx) => Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: Icon(
                      tx.paymentMethod == 'QRIS'
                          ? Icons.qr_code_2
                          : Icons.payments_outlined,
                      color: _emeraldDark),
                  title: Text('${tx.invoiceNumber} • ${_rp(tx.totalAmount)}',
                      style: const TextStyle(
                          fontWeight: FontWeight.w800, fontSize: 13)),
                  subtitle: Text(
                      '[${tx.outletCode}] • ${tx.paymentMethod} • ${tx.cashierName}',
                      style: const TextStyle(fontSize: 11.5)),
                ),
              )),
        const SizedBox(height: 20),
        Text('Pengeluaran Kas Kecil Hari Ini (${_expenses.length} Catatan)',
            style: const TextStyle(
                fontSize: 15, fontWeight: FontWeight.w800, color: _navyDark)),
        const SizedBox(height: 10),
        if (_expenses.isEmpty)
          const Card(
              child: Padding(
                  padding: EdgeInsets.all(20),
                  child: Text('Belum ada pengeluaran kas kecil hari ini.')))
        else
          ..._expenses.map((ex) => Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: const Icon(Icons.receipt_outlined, color: _amber),
                  title: Text('${ex.category} • -${_rp(ex.amount)}',
                      style: const TextStyle(
                          fontWeight: FontWeight.w800, fontSize: 13)),
                  subtitle: Text('[${ex.outletCode}] • ${ex.notes ?? '-'}',
                      style: const TextStyle(fontSize: 11.5)),
                ),
              )),
      ],
    );
  }
}
