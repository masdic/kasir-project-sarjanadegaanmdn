import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'cashier_pos_screen.dart';
import 'cash_settlement_sheet.dart';
import 'cashier_history_sheet.dart';
import 'cashier_stock_sheet.dart';
import '../database/database_helper.dart';
import '../models/product.dart';
import '../services/sound_service.dart';
import '../services/supabase_sync_service.dart';

/// Layar Dashboard Menu Utama - Sarjana Degan POS Madiun
/// Desain UI/UX: Terinspirasi dari Chili POS Modern Clean (Off-White, Emerald Green, Card UI)
/// Responsif: Sidebar Navigation untuk Desktop/Tablet & Drawer/Bottom-friendly untuk Mobile.
class CashierMenuScreen extends StatefulWidget {
  final String branchName;
  final String shiftName;
  final bool isOwner;

  const CashierMenuScreen({
    super.key,
    required this.branchName,
    required this.shiftName,
    this.isOwner = false,
  });

  @override
  State<CashierMenuScreen> createState() => _CashierMenuScreenState();
}

class _CashierMenuScreenState extends State<CashierMenuScreen> {
  int _selectedNavIndex = 0;
  String _selectedCategory = 'Semua Menu';
  late Timer _clockTimer;
  DateTime _now = DateTime.now();

  // ── Preferensi Notifikasi Lapak ───────────────────────────────────────────
  bool _notifLowStock = true;
  bool _notifShiftEnd = true;
  bool _notifStockIncoming = true;
  bool _notifAdminOrders = true;
  bool _notifSoundChime = true;
  String _soundPreset = 'chime';
  String _ringtoneUri = '';
  String _ringtoneTitle = 'Ting! Kasir Bawaan';

  // ── Data Real-time SQLite Kasir & Setoran ─────────────────────────────────
  int _liveDepositCash = 100000;
  int _liveTotalRevenue = 0;
  int _liveCashRevenue = 0;
  int _liveQrisRevenue = 0;
  int _liveCoconutStock = 0;
  int _liveTxCount = 0;
  int _liveItemsSold = 0;
  int _lowStockCount = 0;
  List<Product> _products = [];
  List<Map<String, dynamic>> _pendingTransfers = [];
  bool _hasShownTransferPopup = false;
  String _searchQuery = '';

  // ── Warna Tema (Palet Chili POS Clean Green) ───────────────────────────────
  static const Color _bgCanvas = Color(0xFFF4F6F8);
  static const Color _primaryGreen = Color(0xFF10B981);
  static const Color _primaryDark = Color(0xFF059669);
  static const Color _primaryMint = Color(0xFFDCFCE7);
  static const Color _textDark = Color(0xFF0F172A);
  static const Color _textMuted = Color(0xFF64748B);
  static const Color _borderColor = Color(0xFFE2E8F0);

  // ── Daftar Kategori (Header Cards Model Chili POS) ─────────────────────────
  final List<_CategoryCardData> _categories = const [
    _CategoryCardData('Semua Menu', Icons.apps_rounded, '21 Pilihan'),
    _CategoryCardData('Es Degan Cup', Icons.local_drink_outlined, '10 Pilihan'),
    _CategoryCardData('Degan Utuh & Kupas', Icons.eco_outlined, '4 Pilihan'),
    _CategoryCardData('Air Kelapa & Morong', Icons.water_drop_outlined, '4 Pilihan'),
    _CategoryCardData('Menu Spesial', Icons.star_outline_rounded, '3 Pilihan'),
  ];

  // ── Daftar Menu Navigasi Samping (Sidebar) ──────────────────────────────────
  final List<_NavItemData> _navItems = const [
    _NavItemData('Menu Kasir', Icons.point_of_sale_rounded),
    _NavItemData('Riwayat Nota', Icons.receipt_long_rounded),
    _NavItemData('Stok Cabang', Icons.inventory_2_outlined),
    _NavItemData('Distribusi Kelapa', Icons.local_shipping_outlined),
    _NavItemData('Buku Kas & Biaya', Icons.account_balance_wallet_outlined),
    _NavItemData('Pengaturan', Icons.settings_outlined),
  ];

  @override
  void initState() {
    super.initState();
    _loadLiveStats();
    _clockTimer = Timer.periodic(const Duration(seconds: 15), (_) {
      final now = DateTime.now();
      if (mounted && now.minute != _now.minute) {
        setState(() => _now = now);
      }
    });
  }

  Future<void> _loadLiveStats() async {
    await SoundService.instance.loadSettings(force: true);
    final outletCode = DatabaseHelper.resolveOutletCode(widget.branchName);
    // Coba sinkronkan antrean lokal ke Supabase di background jika ada sinyal
    unawaited(SupabaseSyncService.instance.syncNow(currentOutletCode: outletCode));
    final data = await DatabaseHelper.instance.getShiftCashSettlement(outletCode: outletCode);
    final prods = await DatabaseHelper.instance.getProducts(outletCode: outletCode);
    final pending = await DatabaseHelper.instance.getPendingTransfers(widget.branchName);
    if (mounted) {
      setState(() {
        _notifLowStock = SoundService.instance.notifLowStock;
        _notifShiftEnd = SoundService.instance.notifShiftEnd;
        _notifStockIncoming = SoundService.instance.notifStockIncoming;
        _notifAdminOrders = SoundService.instance.notifAdminOrders;
        _notifSoundChime = SoundService.instance.notifSoundChime;
        _soundPreset = SoundService.instance.soundPreset;
        _ringtoneUri = SoundService.instance.ringtoneUri;
        _ringtoneTitle = SoundService.instance.ringtoneTitle;
        _liveDepositCash = data['depositCash'] as int? ?? 100000;
        _liveTotalRevenue = data['totalRevenue'] as int? ?? 0;
        _liveCashRevenue = data['cashRevenue'] as int? ?? 0;
        _liveQrisRevenue = data['qrisRevenue'] as int? ?? 0;
        _liveCoconutStock = data['coconutStock'] as int? ?? 0;
        _liveTxCount = data['transactionCount'] as int? ?? 0;
        _liveItemsSold = data['itemsSold'] as int? ?? 0;
        _lowStockCount = prods.where((p) => p.stock < 10).length;
        _products = prods;
        _pendingTransfers = pending;
      });
      if (pending.isNotEmpty && !_hasShownTransferPopup) {
        _hasShownTransferPopup = true;
        if (_notifStockIncoming) {
          SoundService.instance.playTransactionChime();
        }
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) unawaited(_showPendingTransfersPopup());
        });
      }
    }
  }

  Future<void> _showPendingTransfersPopup() async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEF3C7),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.local_shipping_rounded, color: Color(0xFFD97706), size: 22),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Kiriman Kelapa dari Owner',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: _textDark),
                    ),
                    Text(
                      '${widget.branchName} • ${_pendingTransfers.length} menunggu terima',
                      style: const TextStyle(fontSize: 11.5, color: _textMuted, fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
            ],
          ),
          content: SizedBox(
            width: 420,
            child: _pendingTransfers.isEmpty
                ? const Padding(
                    padding: EdgeInsets.symmetric(vertical: 18),
                    child: Text(
                      'Tidak ada kiriman kelapa berstatus PENDING untuk cabang ini.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: _textMuted, fontSize: 13),
                    ),
                  )
                : SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: _pendingTransfers.map((trf) {
                        final id = trf['id'] as int;
                        final productId = trf['productId'] as int;
                        final productName = trf['productName']?.toString() ?? 'Kelapa';
                        final sentQty = trf['sentQuantity'] as int? ?? 0;
                        final trfNumber = trf['transferNumber']?.toString() ?? '';
                        final notes = trf['notes']?.toString() ?? '';

                        return Container(
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFFBEB),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: const Color(0xFFFDE68A)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      '$productName ($sentQty Butir)',
                                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: _textDark),
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFFEF3C7),
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: const Text(
                                      'PENDING',
                                      style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: Color(0xFFB45309)),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Surat Jalan: $trfNumber${notes.isNotEmpty ? ' • $notes' : ''}',
                                style: const TextStyle(fontSize: 11.5, color: _textMuted),
                              ),
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  Expanded(
                                    child: ElevatedButton.icon(
                                      onPressed: () async {
                                        await DatabaseHelper.instance.confirmStockTransfer(
                                          transferId: id,
                                          productId: productId,
                                          receivedQuantity: sentQty,
                                          receivedBy: 'Kasir ${widget.branchName}',
                                        );
                                        await _loadLiveStats();
                                        setDlg(() {});
                                        if (mounted) {
                                          ScaffoldMessenger.of(context).showSnackBar(
                                            SnackBar(
                                              content: Text('Stok $productName +$sentQty masuk ke ${widget.branchName}!'),
                                              backgroundColor: _primaryDark,
                                              behavior: SnackBarBehavior.floating,
                                            ),
                                          );
                                        }
                                        if (_pendingTransfers.isEmpty && ctx.mounted) {
                                          Navigator.pop(ctx);
                                        }
                                      },
                                      icon: const Icon(Icons.check_circle_rounded, size: 17),
                                      label: Text('Terima $sentQty'),
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: _primaryDark,
                                        foregroundColor: Colors.white,
                                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  OutlinedButton(
                                    onPressed: () async {
                                      final receivedCtrl = TextEditingController(text: sentQty.toString());
                                      final reasonCtrl = TextEditingController();
                                      String? err;
                                      final res = await showDialog<(int, String)?>(
                                        context: ctx,
                                        builder: (dCtx) => StatefulBuilder(
                                          builder: (dCtx, setInner) => AlertDialog(
                                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                                            title: Text('Hitung Fisik $productName', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                                            content: Column(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Text('Jumlah dikirim Owner: $sentQty', style: const TextStyle(fontSize: 12, color: _textMuted)),
                                                const SizedBox(height: 10),
                                                TextField(
                                                  controller: receivedCtrl,
                                                  keyboardType: TextInputType.number,
                                                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                                                  decoration: const InputDecoration(labelText: 'Jumlah Fisik Diterima', border: OutlineInputBorder()),
                                                ),
                                                const SizedBox(height: 10),
                                                TextField(
                                                  controller: reasonCtrl,
                                                  decoration: const InputDecoration(labelText: 'Alasan jika selisih (wajib jika beda)', border: OutlineInputBorder()),
                                                ),
                                                if (err != null) ...[
                                                  const SizedBox(height: 8),
                                                  Text(err!, style: TextStyle(color: Colors.red.shade700, fontSize: 12, fontWeight: FontWeight.w700)),
                                                ],
                                              ],
                                            ),
                                            actions: [
                                              TextButton(onPressed: () => Navigator.pop(dCtx), child: const Text('Batal')),
                                              ElevatedButton(
                                                onPressed: () {
                                                  final qty = int.tryParse(receivedCtrl.text.trim()) ?? -1;
                                                  final reason = reasonCtrl.text.trim();
                                                  if (qty < 0) {
                                                    setInner(() => err = 'Jumlah fisik tidak valid.');
                                                    return;
                                                  }
                                                  if (qty != sentQty && reason.isEmpty) {
                                                    setInner(() => err = 'Isi alasan karena jumlah berbeda ($qty != $sentQty).');
                                                    return;
                                                  }
                                                  Navigator.pop(dCtx, (qty, reason));
                                                },
                                                style: ElevatedButton.styleFrom(backgroundColor: _primaryDark, foregroundColor: Colors.white),
                                                child: const Text('Simpan Terima'),
                                              ),
                                            ],
                                          ),
                                        ),
                                      );
                                      receivedCtrl.dispose();
                                      reasonCtrl.dispose();
                                      if (res != null) {
                                        await DatabaseHelper.instance.confirmStockTransfer(
                                          transferId: id,
                                          productId: productId,
                                          receivedQuantity: res.$1,
                                          receivedBy: 'Kasir ${widget.branchName}',
                                          discrepancyReason: res.$2.isEmpty ? null : res.$2,
                                        );
                                        await _loadLiveStats();
                                        setDlg(() {});
                                        if (mounted) {
                                          ScaffoldMessenger.of(context).showSnackBar(
                                            SnackBar(
                                              content: Text('Stok $productName +${res.$1} masuk ke ${widget.branchName}!'),
                                              backgroundColor: _primaryDark,
                                              behavior: SnackBarBehavior.floating,
                                            ),
                                          );
                                        }
                                        if (_pendingTransfers.isEmpty && ctx.mounted) {
                                          Navigator.pop(ctx);
                                        }
                                      }
                                    },
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: const Color(0xFFB45309),
                                      side: const BorderSide(color: Color(0xFFF59E0B)),
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                    ),
                                    child: const Text('Selisih', style: TextStyle(fontWeight: FontWeight.w700)),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        );
                      }).toList(),
                    ),
                  ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Tutup', style: TextStyle(color: _textMuted)),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openCashSettlement() async {
    await CashSettlementSheet.show(
      context,
      branchName: widget.branchName,
      shiftName: widget.shiftName,
      isOwner: widget.isOwner,
      onClosed: _loadLiveStats,
    );
  }

  String _formatRupiah(int nominal) {
    final str = nominal.abs().toString();
    final buffer = StringBuffer();
    int count = 0;
    for (int i = str.length - 1; i >= 0; i--) {
      buffer.write(str[i]);
      count++;
      if (count % 3 == 0 && i > 0) buffer.write('.');
    }
    final formatted = buffer.toString().split('').reversed.join('');
    return nominal < 0 ? '-Rp $formatted' : 'Rp $formatted';
  }

  @override
  void dispose() {
    _clockTimer.cancel();
    super.dispose();
  }

  String _formatTime(DateTime dt) {
    final h = dt.hour.toString().padLeft(2, '0');
    final m = dt.minute.toString().padLeft(2, '0');
    final s = dt.second.toString().padLeft(2, '0');
    return '$h:$m:$s WIB';
  }

  // ══════════════════════════════════════════════════════════════════════════
  //  MODAL PAYMENT SUCCESS (Persis Kartu Kiri Referensi Chili POS)
  // ══════════════════════════════════════════════════════════════════════════
  void _showPaymentSuccessDialog() {
    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          child: Container(
            width: double.infinity,
            constraints: const BoxConstraints(maxWidth: 360),
            padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 32),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(28),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x200F172A),
                  blurRadius: 36,
                  offset: Offset(0, 16),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Lingkaran Centang Hijau Besar
                Container(
                  width: 78,
                  height: 78,
                  decoration: const BoxDecoration(
                    color: _primaryGreen,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: Color(0x4010B981),
                        blurRadius: 20,
                        offset: Offset(0, 8),
                      ),
                    ],
                  ),
                  child: const Icon(
                    Icons.check_rounded,
                    size: 46,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 20),

                // Judul & Nominal
                const Text(
                  'Payment Success!',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: _textDark,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Rp 36.000',
                  style: TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w900,
                    color: _primaryGreen,
                  ),
                ),
                const SizedBox(height: 22),

                // Rincian Pembayaran
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  decoration: const BoxDecoration(
                    border: Border(
                      top: BorderSide(color: Color(0xFFE2E8F0), style: BorderStyle.solid),
                      bottom: BorderSide(color: Color(0xFFE2E8F0), style: BorderStyle.solid),
                    ),
                  ),
                  child: Column(
                    children: [
                      _buildReceiptRow('Order ID', 'TRX-SD01-20261115-001'),
                      const SizedBox(height: 8),
                      _buildReceiptRow('Payment Method', 'QRIS / TUNAI'),
                      const SizedBox(height: 8),
                      _buildReceiptRow('Payment Time', _formatTime(_now)),
                    ],
                  ),
                ),
                const SizedBox(height: 22),

                // Tombol New Order (Hijau Solid)
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () => Navigator.pop(ctx),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _primaryGreen,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(999),
                      ),
                      elevation: 0,
                    ),
                    child: const Text(
                      'New Order',
                      style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
                const SizedBox(height: 6),

                // Tombol Cetak Struk
                TextButton.icon(
                  onPressed: () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('🖨️ Mengirim cetak ke Printer Thermal POS...'),
                        backgroundColor: _primaryDark,
                        behavior: SnackBarBehavior.floating,
                      ),
                    );
                  },
                  icon: const Icon(Icons.print_outlined, size: 17, color: _textDark),
                  label: const Text(
                    'Print Receipt',
                    style: TextStyle(color: _textDark, fontWeight: FontWeight.w700, fontSize: 13),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildReceiptRow(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 12, color: _textMuted, fontWeight: FontWeight.w500),
        ),
        Text(
          value,
          style: const TextStyle(fontSize: 12.5, color: _textDark, fontWeight: FontWeight.w700),
        ),
      ],
    );
  }

  // ══════════════════════════════════════════════════════════════════════════
  //  ROOT BUILD
  // ══════════════════════════════════════════════════════════════════════════
  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (ctx, constraints) {
        final isWide = constraints.maxWidth >= 720;
        return Scaffold(
          backgroundColor: _bgCanvas,
          drawer: isWide ? null : Drawer(child: _buildSidebarContent()),
          body: SafeArea(
            child: Row(
              children: [
                // 1. Sidebar Kiri (Tampil Tetap di Layar Lebar)
                if (isWide)
                  Container(
                    width: 240,
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      border: Border(right: BorderSide(color: _borderColor)),
                    ),
                    child: _buildSidebarContent(),
                  ),

                // 2. Konten Utama Dashboard
                Expanded(
                  child: Column(
                    children: [
                      // Bilah Atas (Top Bar)
                      _buildTopBar(isWide),

                      // Area Scrollable Tengah
                      Expanded(
                        child: SingleChildScrollView(
                          physics: const BouncingScrollPhysics(),
                          padding: const EdgeInsets.all(20),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // Ringkasan Penjualan, Akses Cepat, Stok & Notifikasi
                              _buildCashierOverviewSection(isWide),
                              const SizedBox(height: 20),

                              // Kategori Menu (Kartu Horizontal)
                              _buildCategoryHeaderRow(),
                              const SizedBox(height: 20),

                              // Katalog Menu 1 Menu 1 Kotak (Foto Papan Menu Asli)
                              _buildProductGridCatalog(),
                            ],
                          ),
                        ),
                      ),

                      // Bilah Status Operasional Bawah
                      _buildBottomTrackerBar(),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // ══════════════════════════════════════════════════════════════════════════
  //  1. SIDEBAR CONTENT (Navigasi Samping)
  // ══════════════════════════════════════════════════════════════════════════
  Widget _buildSidebarContent() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Logo & Nama Brand
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: const BoxDecoration(
                  color: _primaryMint,
                  shape: BoxShape.circle,
                ),
                child: const Center(
                  child: Text(
                    'SD',
                    style: TextStyle(
                      color: _primaryDark,
                      fontWeight: FontWeight.w900,
                      fontSize: 16,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'SARJANA DEGAN',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: _textDark,
                        letterSpacing: -0.3,
                      ),
                    ),
                    Text(
                      'Madiun POS',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: _primaryGreen,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 22),
          const Divider(color: Color(0xFFF1F5F9), height: 1),
          const SizedBox(height: 12),

          // Menu List (Pill Vertikal)
          Expanded(
            child: ListView.separated(
              itemCount: _navItems.length,
              separatorBuilder: (_, __) => const SizedBox(height: 6),
              itemBuilder: (ctx, i) {
                final item = _navItems[i];
                final isActive = _selectedNavIndex == i;
                return InkWell(
                  onTap: () async {
                    setState(() => _selectedNavIndex = i);
                    if (i == 1) {
                      await CashierHistorySheet.show(
                        context,
                        branchName: widget.branchName,
                      );
                      if (!mounted) return;
                      setState(() => _selectedNavIndex = 0);
                      await _loadLiveStats();
                    } else if (i == 2) {
                      await CashierStockSheet.show(
                        context,
                        branchName: widget.branchName,
                      );
                      if (!mounted) return;
                      setState(() => _selectedNavIndex = 0);
                    } else if (i == 3) {
                      // Index 3 = Distribusi Kelapa → buka Pop-up Kiriman Kelapa
                      await _showPendingTransfersPopup();
                      if (!mounted) return;
                      setState(() => _selectedNavIndex = 0);
                    } else if (i == 4) {
                      // Index 4 = Buku Kas & Biaya → buka Sheet Hitung Kas & Setoran
                      await _openCashSettlement();
                      if (!mounted) return;
                      setState(() => _selectedNavIndex = 0);
                    } else if (i == 5) {
                      // Index 5 = Pengaturan → tampilkan sub-menu logout
                      await _showSettingsPanel();
                      if (!mounted) return;
                      setState(() => _selectedNavIndex = 0);
                    }
                  },
                  borderRadius: BorderRadius.circular(999),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    decoration: BoxDecoration(
                      color: isActive ? _primaryGreen : Colors.transparent,
                      borderRadius: BorderRadius.circular(999),
                      boxShadow: isActive
                          ? const [
                              BoxShadow(
                                color: Color(0x3510B981),
                                blurRadius: 12,
                                offset: Offset(0, 4),
                              ),
                            ]
                          : null,
                    ),
                    child: Row(
                      children: [
                        Icon(
                          item.icon,
                          size: 19,
                          color: isActive ? Colors.white : _textMuted,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            item.label,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: isActive ? FontWeight.w700 : FontWeight.w600,
                              color: isActive ? Colors.white : _textMuted,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (i == 3 && _pendingTransfers.isNotEmpty)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                            decoration: BoxDecoration(
                              color: const Color(0xFFEF4444),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              '${_pendingTransfers.length}',
                              style: const TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.w800),
                            ),
                          ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),

          // Sesi User (info cabang & shift)
          const Divider(color: Color(0xFFF1F5F9), height: 1),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: _borderColor),
            ),
            child: Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: widget.isOwner ? const Color(0xFFFEF3C7) : _primaryMint,
                    shape: BoxShape.circle,
                  ),
                  child: Center(
                    child: Text(
                      widget.isOwner ? '👑' : '👤',
                      style: const TextStyle(fontSize: 14),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.isOwner ? 'Dicky (Owner)' : 'Kasir Lapak',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: _textDark,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        widget.branchName,
                        style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          color: _primaryDark,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }

  // ══════════════════════════════════════════════════════════════════════════
  //  2. TOP APPLICATION BAR
  // ══════════════════════════════════════════════════════════════════════════
  Widget _buildTopBar(bool isWide) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isCompact = constraints.maxWidth < 600;

        return Container(
          padding: EdgeInsets.symmetric(horizontal: isCompact ? 12 : 20, vertical: 12),
          decoration: const BoxDecoration(
            color: Colors.white,
            border: Border(bottom: BorderSide(color: _borderColor)),
          ),
          child: Row(
            children: [
              // Tombol Drawer untuk Layar Mobile
              if (!isWide)
                Builder(
                  builder: (ctx) => IconButton(
                    onPressed: () => Scaffold.of(ctx).openDrawer(),
                    icon: const Icon(Icons.menu_rounded, color: _textDark),
                    tooltip: 'Buka Menu',
                  ),
                ),

              // Search Bar
              Expanded(
                child: Container(
                  height: 42,
                  constraints: const BoxConstraints(maxWidth: 420),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: _borderColor),
                  ),
                  child: Row(
                    children: [
                      const SizedBox(width: 12),
                      const Icon(Icons.search, size: 17, color: _textMuted),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          onChanged: (val) => setState(() => _searchQuery = val.trim().toLowerCase()),
                          style: const TextStyle(fontSize: 12.5, color: _textDark),
                          decoration: InputDecoration(
                            hintText: isCompact ? 'Cari menu...' : 'Cari menu Sarjana Degan...',
                            hintStyle: const TextStyle(fontSize: 12.5, color: _textMuted),
                            border: InputBorder.none,
                            isDense: true,
                            contentPadding: EdgeInsets.zero,
                          ),
                        ),
                      ),
                      if (_searchQuery.isNotEmpty)
                        IconButton(
                          icon: const Icon(Icons.close, size: 16, color: _textMuted),
                          onPressed: () => setState(() => _searchQuery = ''),
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(),
                        ),
                      const SizedBox(width: 8),
                    ],
                  ),
                ),
              ),

              const SizedBox(width: 8),

              // Badge Shift
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: _primaryMint,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  isCompact ? widget.shiftName : 'Shift ${widget.shiftName}',
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: _primaryDark,
                  ),
                ),
              ),

              if (!isCompact) ...[
                const SizedBox(width: 8),
                Text(
                  _formatTime(_now),
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: _textDark,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(width: 10),
                ElevatedButton.icon(
                  onPressed: _showPaymentSuccessDialog,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _textDark,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
                    elevation: 0,
                  ),
                  icon: const Icon(Icons.receipt_long, size: 15),
                  label: const Text('Contoh Struk', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700)),
                ),
              ] else ...[
                const SizedBox(width: 4),
                IconButton(
                  onPressed: _showPaymentSuccessDialog,
                  tooltip: 'Contoh Struk',
                  icon: const Icon(Icons.receipt_long, size: 19, color: _textDark),
                  style: IconButton.styleFrom(
                    backgroundColor: const Color(0xFFF1F5F9),
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  // ══════════════════════════════════════════════════════════════════════════
  //  2B. RINGKASAN PENJUALAN & AKSES CEPAT KASIR
  // ══════════════════════════════════════════════════════════════════════════
  Widget _buildCashierOverviewSection(bool isWide) {
    final hasTransfer = _pendingTransfers.isNotEmpty;
    final notifTitle = hasTransfer
        ? '${_pendingTransfers.length} Kiriman Masuk'
        : (_lowStockCount > 0 ? '$_lowStockCount Stok Menipis' : '$_liveCoconutStock Butir Kelapa');
    final notifSub = hasTransfer
        ? 'Ketuk untuk terima stok kelapa'
        : (_lowStockCount > 0 ? 'Barang < 10 pcs • Ketuk cek stok' : 'Stok kelapa siap racik');
    final notifColor = hasTransfer
        ? const Color(0xFFD97706)
        : (_lowStockCount > 0 ? const Color(0xFFDC2626) : _primaryDark);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 4 Kartu Ringkasan Outlet (Grid 4 kolom lebar / 2x2 layar kecil)
        LayoutBuilder(
          builder: (ctx, box) {
            final cols = box.maxWidth >= 900 ? 4 : (box.maxWidth >= 320 ? 2 : 1);
            return GridView(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: cols,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                mainAxisExtent: cols == 4 ? 110 : 114,
              ),
              children: [
            _buildSummaryCard(
              title: 'Omzet Hari Ini',
              value: _formatRupiah(_liveTotalRevenue),
              subtitle: 'Tunai ${_formatRupiah(_liveCashRevenue)} • QRIS ${_formatRupiah(_liveQrisRevenue)}',
              icon: Icons.payments_outlined,
              color: _primaryDark,
              onTap: _openCashSettlement,
            ),
            _buildSummaryCard(
              title: 'Total Transaksi',
              value: '$_liveTxCount Nota',
              subtitle: 'Ketuk lihat riwayat nota',
              icon: Icons.receipt_long_rounded,
              color: const Color(0xFF0284C7),
              onTap: () async {
                await CashierHistorySheet.show(
                  context,
                  branchName: widget.branchName,
                );
                if (mounted) await _loadLiveStats();
              },
            ),
            _buildSummaryCard(
              title: 'Produk Terjual',
              value: '$_liveItemsSold Item',
              subtitle: 'Cup & kelapa terjual hari ini',
              icon: Icons.local_drink_outlined,
              color: const Color(0xFF7C3AED),
              onTap: () => _openPosScreen(),
            ),
            _buildSummaryCard(
              title: 'Notifikasi & Stok',
              value: notifTitle,
              subtitle: notifSub,
              icon: hasTransfer
                  ? Icons.local_shipping_outlined
                  : (_lowStockCount > 0 ? Icons.warning_amber_rounded : Icons.eco_outlined),
              color: notifColor,
              onTap: hasTransfer
                  ? _showPendingTransfersPopup
                  : () => CashierStockSheet.show(
                        context,
                        branchName: widget.branchName,
                      ),
            ),
          ],
            );
          },
        ),
        const SizedBox(height: 14),

        // Akses Cepat Kasir
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            ElevatedButton.icon(
              onPressed: () => _openPosScreen(),
              style: ElevatedButton.styleFrom(
                backgroundColor: _primaryDark,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                elevation: 0,
              ),
              icon: const Icon(Icons.point_of_sale_rounded, size: 18),
              label: const Text(
                'Mulai Transaksi (POS)',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
              ),
            ),
            OutlinedButton.icon(
              onPressed: () => CashierStockSheet.show(
                context,
                branchName: widget.branchName,
              ),
              style: OutlinedButton.styleFrom(
                foregroundColor: _textDark,
                backgroundColor: Colors.white,
                side: const BorderSide(color: _borderColor),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              icon: const Icon(Icons.inventory_2_outlined, size: 17, color: _primaryDark),
              label: const Text(
                'Cek Stok',
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
              ),
            ),
            OutlinedButton.icon(
              onPressed: () async {
                await CashierHistorySheet.show(
                  context,
                  branchName: widget.branchName,
                );
                if (mounted) await _loadLiveStats();
              },
              style: OutlinedButton.styleFrom(
                foregroundColor: _textDark,
                backgroundColor: Colors.white,
                side: const BorderSide(color: _borderColor),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              icon: const Icon(Icons.history_rounded, size: 17, color: Color(0xFF0284C7)),
              label: const Text(
                'Riwayat Transaksi',
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
              ),
            ),
            OutlinedButton.icon(
              onPressed: _openCashSettlement,
              style: OutlinedButton.styleFrom(
                foregroundColor: _textDark,
                backgroundColor: Colors.white,
                side: const BorderSide(color: _borderColor),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              icon: const Icon(Icons.lock_clock_outlined, size: 17, color: Color(0xFFD97706)),
              label: Text(
                'Tutup Shift ${widget.shiftName}',
                style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildSummaryCard({
    required String title,
    required String value,
    required String subtitle,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: _borderColor),
          boxShadow: const [
            BoxShadow(
              color: Color(0x06000000),
              blurRadius: 8,
              offset: Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                Icon(icon, size: 16, color: color),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: _textMuted,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            Text(
              value,
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w900,
                color: color,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            Text(
              subtitle,
              style: const TextStyle(fontSize: 10.5, color: _textMuted),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }

  // ══════════════════════════════════════════════════════════════════════════
  //  3. KARTU KATEGORI MENU (Horizontal Row)
  // ══════════════════════════════════════════════════════════════════════════
  Widget _buildCategoryHeaderRow() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'Kategori Menu',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: _textDark),
            ),
            InkWell(
              onTap: () {},
              borderRadius: BorderRadius.circular(6),
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                child: Text(
                  'Lihat Semua',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: _primaryGreen),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          physics: const BouncingScrollPhysics(),
          child: Row(
            children: _categories.map((cat) {
              final isActive = _selectedCategory == cat.name;
              return Padding(
                padding: const EdgeInsets.only(right: 12),
                child: InkWell(
                  onTap: () => setState(() => _selectedCategory = cat.name),
                  borderRadius: BorderRadius.circular(18),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    width: 134,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: isActive ? _primaryMint : Colors.white,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: isActive ? const Color(0xFF86EFAC) : _borderColor,
                      ),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x06000000),
                          blurRadius: 8,
                          offset: Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: isActive ? Colors.white : const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(
                            cat.icon,
                            color: isActive ? _primaryDark : _primaryGreen,
                            size: 20,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          cat.name,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: isActive ? _primaryDark : _textDark,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          cat.itemCount,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: isActive ? _primaryDark.withOpacity(0.8) : _textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ),
      ],
    );
  }

  // ══════════════════════════════════════════════════════════════════════════
  //  4. KATALOG MENU 1 MENU 1 KOTAK (Foto Asli Papan Menu Sarjana Degan)
  // ══════════════════════════════════════════════════════════════════════════
  Widget _buildProductGridCatalog() {
    final filtered = _products.where((p) {
      final matchesCat = _selectedCategory == 'Semua Menu' || p.category == _selectedCategory;
      final matchesSearch = _searchQuery.isEmpty ||
          p.name.toLowerCase().contains(_searchQuery) ||
          p.category.toLowerCase().contains(_searchQuery);
      return matchesCat && matchesSearch;
    }).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                '$_selectedCategory (${filtered.length} Menu)',
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: _textDark),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 8),
            ElevatedButton.icon(
              onPressed: _openPosScreen,
              style: ElevatedButton.styleFrom(
                backgroundColor: _primaryGreen,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
                elevation: 0,
              ),
              icon: const Icon(Icons.point_of_sale_rounded, size: 17),
              label: Text(
                MediaQuery.sizeOf(context).width < 480 ? 'Buka POS' : 'Buka Mesin Kasir POS',
                style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        if (filtered.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(32),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: _borderColor),
            ),
            child: const Column(
              children: [
                Icon(Icons.search_off_rounded, size: 42, color: _textMuted),
                SizedBox(height: 10),
                Text(
                  'Menu tidak ditemukan',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: _textDark),
                ),
              ],
            ),
          )
        else
          LayoutBuilder(
            builder: (ctx, constraints) {
              final w = constraints.maxWidth;
              final cols = w >= 1050 ? 5 : (w >= 720 ? 4 : (w >= 480 ? 3 : 2));
              return GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: filtered.length,
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: cols,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                  childAspectRatio: w >= 720 ? 0.78 : 0.70,
                ),
                itemBuilder: (ctx, i) {
                  final prod = filtered[i];
                  return _buildMenuProductCard(prod);
                },
              );
            },
          ),
      ],
    );
  }

  Widget _buildMenuProductCard(Product prod) {
    return InkWell(
      onTap: () {
        HapticFeedback.lightImpact();
        _openPosScreen(initialProduct: prod);
      },
      borderRadius: BorderRadius.circular(18),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: _borderColor),
          boxShadow: const [
            BoxShadow(
              color: Color(0x07000000),
              blurRadius: 10,
              offset: Offset(0, 3),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Foto Menu 1:1
            Expanded(
              child: ClipRRect(
                borderRadius: const BorderRadius.vertical(top: Radius.circular(17)),
                child: prod.imagePath != null && prod.imagePath!.isNotEmpty
                    ? Image.asset(
                        prod.imagePath!,
                        fit: BoxFit.cover,
                        cacheWidth: 240,
                        errorBuilder: (_, __, ___) => _buildFallbackProductArt(prod),
                      )
                    : _buildFallbackProductArt(prod),
              ),
            ),
            // Info Nama + Harga
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 9, 10, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    prod.name,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      color: _textDark,
                      height: 1.2,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 5),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        _formatRupiah(prod.price),
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w900,
                          color: _primaryDark,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: _primaryMint,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          '${prod.stock} ${prod.unit}',
                          style: const TextStyle(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w700,
                            color: _primaryDark,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFallbackProductArt(Product prod) {
    return Container(
      color: _primaryMint,
      child: Center(
        child: Icon(
          prod.unit == 'Butir' ? Icons.eco_rounded : Icons.local_drink_rounded,
          size: 42,
          color: _primaryDark,
        ),
      ),
    );
  }

  // ══════════════════════════════════════════════════════════════════════════
  //  5. BILAH STATUS OPERASIONAL BAWAH (Tracker Bar)
  // ══════════════════════════════════════════════════════════════════════════
  Widget _buildBottomTrackerBar() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: _borderColor)),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        child: Row(
          children: [
            InkWell(
              onTap: () async {
                await CashierHistorySheet.show(
                  context,
                  branchName: widget.branchName,
                );
                if (mounted) {
                  await _loadLiveStats();
                }
              },
              borderRadius: BorderRadius.circular(999),
              child: _buildTrackerPill('T1', 'Shift ${widget.shiftName} • $_liveTxCount Transaksi', '${widget.branchName} • Lihat Nota', const Color(0xFFFEF3C7), const Color(0xFFB45309)),
            ),
            const SizedBox(width: 10),
            _buildTrackerPill('🥥', 'Stok Kelapa: $_liveCoconutStock Butir', 'Lapak Siap Jual', _primaryMint, _primaryDark),
            const SizedBox(width: 10),
            InkWell(
              onTap: _openCashSettlement,
              borderRadius: BorderRadius.circular(999),
              child: _buildTrackerPill(
                '💰',
                'Wajib Setor: ${_formatRupiah(_liveDepositCash)}',
                'Tunai ${_formatRupiah(_liveCashRevenue)} • QRIS ${_formatRupiah(_liveQrisRevenue)}',
                const Color(0xFFE0F2FE),
                const Color(0xFF0369A1),
              ),
            ),
            const SizedBox(width: 10),
            _buildTrackerPill('✓', 'SQLite Offline', '100% Mandiri Tanpa Internet', _primaryMint, _primaryDark),
          ],
        ),
      ),
    );
  }

  Widget _buildTrackerPill(String badge, String title, String sub, Color badgeBg, Color badgeFg) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: _borderColor),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 24,
            height: 24,
            decoration: BoxDecoration(color: badgeBg, shape: BoxShape.circle),
            child: Center(
              child: Text(badge, style: TextStyle(color: badgeFg, fontSize: 10.5, fontWeight: FontWeight.w800)),
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(title, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: _textDark)),
              Text(sub, style: const TextStyle(fontSize: 9.5, color: _textMuted)),
            ],
          ),
        ],
      ),
    );
  }

  void _openPosScreen({Product? initialProduct}) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (ctx) => CashierPosScreen(
          branchName: widget.branchName,
          shiftName: widget.shiftName,
          isOwner: widget.isOwner,
          initialProduct: initialProduct,
        ),
      ),
    );
    _loadLiveStats();
  }

  // ── Panel Pengaturan (Bottom Sheet) ─────────────────────────────────────────
  Future<void> _showSettingsPanel() async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(ctx).size.height * 0.85,
          ),
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Handle bar
                Center(
                  child: Container(
                    width: 40, height: 4,
                    decoration: BoxDecoration(
                      color: const Color(0xFFE2E8F0),
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // Header
                Row(
                  children: [
                    Container(
                      width: 40, height: 40,
                      decoration: BoxDecoration(
                        color: const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(Icons.settings_outlined, color: Color(0xFF64748B), size: 20),
                    ),
                    const SizedBox(width: 12),
                    const Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Pengaturan', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: Color(0xFF0F172A))),
                        Text('Sarjana Degan POS', style: TextStyle(fontSize: 12, color: Color(0xFF64748B))),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                const Divider(color: Color(0xFFE2E8F0)),
                const SizedBox(height: 10),

                // Info sesi aktif
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 36, height: 36,
                        decoration: BoxDecoration(
                          color: widget.isOwner ? const Color(0xFFFEF3C7) : const Color(0xFFDCFCE7),
                          shape: BoxShape.circle,
                        ),
                        child: Center(child: Text(widget.isOwner ? '👑' : '👤', style: const TextStyle(fontSize: 16))),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              widget.isOwner ? 'Dicky (Owner)' : 'Kasir Lapak',
                              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Color(0xFF0F172A)),
                            ),
                            Text(
                              '${widget.branchName} • Shift ${widget.shiftName}',
                              style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: const Color(0xFFDCFCE7),
                          borderRadius: BorderRadius.circular(99),
                        ),
                        child: const Text('Aktif', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: Color(0xFF059669))),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),

                // Menu pengaturan lainnya
                _buildSettingsItem(
                  Icons.notifications_outlined,
                  'Notifikasi Lapak',
                  'Stok menipis, tutup shift, kelapa masuk, pesanan admin',
                  () {
                    Navigator.pop(ctx);
                    _showNotificationSettings();
                  },
                ),
                _buildSettingsItem(Icons.print_outlined, 'Printer Struk', 'Hubungkan printer bluetooth', () {}),
                _buildSettingsItem(Icons.wifi_outlined, 'Sinkronisasi', 'Status koneksi & backup data', () {}),

                const SizedBox(height: 8),
                const Divider(color: Color(0xFFE2E8F0)),
                const SizedBox(height: 8),

                // Tombol Logout (Keluar / Ganti Akun)
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () {
                      Navigator.pop(ctx);
                      _confirmLogout();
                    },
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFFDC2626),
                      side: const BorderSide(color: Color(0xFFFECACA)),
                      backgroundColor: const Color(0xFFFFF5F5),
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    icon: const Icon(Icons.logout_rounded, size: 18),
                    label: const Text('Keluar / Ganti Akun', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSettingsItem(IconData icon, String title, String sub, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
        child: Row(
          children: [
            Icon(icon, size: 20, color: const Color(0xFF64748B)),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF0F172A))),
                  Text(sub, style: const TextStyle(fontSize: 11, color: Color(0xFF94A3B8))),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, size: 18, color: Color(0xFFCBD5E1)),
          ],
        ),
      ),
    );
  }

  // ── Dialog Konfirmasi Logout ─────────────────────────────────────────────────
  void _confirmLogout() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        contentPadding: const EdgeInsets.fromLTRB(24, 28, 24, 20),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 56, height: 56,
              decoration: BoxDecoration(
                color: const Color(0xFFFFF5F5),
                shape: BoxShape.circle,
                border: Border.all(color: const Color(0xFFFECACA), width: 2),
              ),
              child: const Icon(Icons.logout_rounded, color: Color(0xFFDC2626), size: 26),
            ),
            const SizedBox(height: 16),
            const Text('Keluar dari Sesi?', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: Color(0xFF0F172A))),
            const SizedBox(height: 8),
            const Text(
              'Kamu akan kembali ke halaman login.\nPastikan semua transaksi sudah tersimpan.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: Color(0xFF64748B), height: 1.5),
            ),
          ],
        ),
        actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        actions: [
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => Navigator.pop(ctx),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    side: const BorderSide(color: Color(0xFFE2E8F0)),
                  ),
                  child: const Text('Batal', style: TextStyle(fontWeight: FontWeight.w700, color: Color(0xFF64748B))),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ElevatedButton(
                  onPressed: () {
                    Navigator.pop(ctx);
                    // Kembali ke layar Login (pop semua route)
                    Navigator.of(context).popUntil((route) => route.isFirst);
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFDC2626),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    elevation: 0,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: const Text('Ya, Keluar', style: TextStyle(fontWeight: FontWeight.w700)),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ── Panel Pengaturan Notifikasi Lapak (5 Fitur Permintaan Mas Dicky) ──────────
  void _showNotificationSettings() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) {
          int activeCount = [
            _notifLowStock,
            _notifShiftEnd,
            _notifStockIncoming,
            _notifAdminOrders,
            _notifSoundChime,
          ].where((b) => b).length;

          return SafeArea(
            child: Container(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(ctx).size.height * 0.88,
              ),
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
              ),
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(22, 16, 22, 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Handle bar
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: const Color(0xFFE2E8F0),
                          borderRadius: BorderRadius.circular(99),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Header
                    Row(
                      children: [
                        Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: _primaryMint,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: const Icon(
                            Icons.notifications_active_rounded,
                            color: _primaryDark,
                            size: 22,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const Text(
                                    'Notifikasi Lapak',
                                    style: TextStyle(
                                      fontSize: 17,
                                      fontWeight: FontWeight.w800,
                                      color: _textDark,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: _primaryMint,
                                      borderRadius: BorderRadius.circular(99),
                                    ),
                                    child: Text(
                                      '$activeCount/5 Aktif',
                                      style: const TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w800,
                                        color: _primaryDark,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const Text(
                                'Alarm & pemberitahuan operasional Sarjana Degan',
                                style: TextStyle(fontSize: 11.5, color: _textMuted),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    const Divider(color: Color(0xFFE2E8F0)),
                    const SizedBox(height: 8),

                    // 1. Peringatan Stok Menipis
                    _buildNotifToggleCard(
                      icon: Icons.inventory_2_outlined,
                      iconBg: const Color(0xFFFEF3C7),
                      iconColor: const Color(0xFFB45309),
                      title: 'Peringatan Stok Menipis (< 10 Butir)',
                      subtitle: 'Alarm otomatis berbunyi jika stok kelapa utuh di lapak tersisa di bawah 10 butir.',
                      value: _notifLowStock,
                      onChanged: (val) {
                        setState(() => _notifLowStock = val);
                        setModalState(() {});
                      },
                    ),

                    // 2. Pengingat Tutup Shift & Setoran
                    _buildNotifToggleCard(
                      icon: Icons.alarm_on_rounded,
                      iconBg: const Color(0xFFFFEDD5),
                      iconColor: const Color(0xFFC2410C),
                      title: 'Pengingat Tutup Shift & Setoran',
                      subtitle: 'Alarm pengingat saat jam kerja berakhir untuk hitung uang fisik dan setoran ke Mas Dicky.',
                      value: _notifShiftEnd,
                      onChanged: (val) {
                        setState(() => _notifShiftEnd = val);
                        setModalState(() {});
                      },
                    ),

                    // 3. Pemberitahuan Kelapa Masuk
                    _buildNotifToggleCard(
                      icon: Icons.local_shipping_outlined,
                      iconBg: const Color(0xFFE0F2FE),
                      iconColor: const Color(0xFF0369A1),
                      title: 'Pemberitahuan Kelapa Masuk',
                      subtitle: 'Notifikasi pop-up saat Mas Dicky mendistribusikan pasokan kelapa baru ke cabang.',
                      value: _notifStockIncoming,
                      onChanged: (val) {
                        setState(() => _notifStockIncoming = val);
                        setModalState(() {});
                      },
                    ),

                    // 4. Pesanan Masuk dari Admin
                    _buildNotifToggleCard(
                      icon: Icons.admin_panel_settings_outlined,
                      iconBg: const Color(0xFFF3E8FF),
                      iconColor: const Color(0xFF7E22CE),
                      title: 'Pesanan Masuk dari Admin',
                      subtitle: 'Pemberitahuan seketika jika ada pesanan khusus/online yang diinput langsung oleh Admin/Owner.',
                      value: _notifAdminOrders,
                      onChanged: (val) {
                        setState(() => _notifAdminOrders = val);
                        setModalState(() {});
                      },
                    ),

                    // 5. Suara Kasir (Audio Chime)
                    _buildNotifToggleCard(
                      icon: Icons.volume_up_outlined,
                      iconBg: _primaryMint,
                      iconColor: _primaryDark,
                      title: 'Suara Kasir (Audio Chime "Ting!")',
                      subtitle: 'Memutar efek suara renyah saat pembayaran tunai atau QRIS sukses diverifikasi.',
                      value: _notifSoundChime,
                      onChanged: (val) {
                        setState(() => _notifSoundChime = val);
                        setModalState(() {});
                      },
                    ),

                    const SizedBox(height: 10),

                    // Pemilih Nada Dering & Suara Kasir
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: _borderColor),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.music_note_rounded, size: 18, color: _primaryDark),
                              const SizedBox(width: 8),
                              const Expanded(
                                child: Text(
                                  'Pilih Nada Dering & Suara',
                                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: _textDark),
                                ),
                              ),
                              Text(
                                _soundPreset == 'custom'
                                    ? _ringtoneTitle
                                    : (_soundPreset == 'alarm'
                                        ? 'Alarm Tablet'
                                        : (_soundPreset == 'notification' ? 'Notif Standar' : 'Ting! Kasir')),
                                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: _primaryDark),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              ChoiceChip(
                                label: const Text('Ting! Kasir', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700)),
                                selected: _soundPreset == 'chime',
                                selectedColor: _primaryMint,
                                onSelected: (_) {
                                  setState(() => _soundPreset = 'chime');
                                  setModalState(() {});
                                  SoundService.instance.playSelectedSound(overridePreset: 'chime');
                                },
                              ),
                              ChoiceChip(
                                label: const Text('Notif Standar', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700)),
                                selected: _soundPreset == 'notification',
                                selectedColor: _primaryMint,
                                onSelected: (_) {
                                  setState(() => _soundPreset = 'notification');
                                  setModalState(() {});
                                  SoundService.instance.playSelectedSound(overridePreset: 'notification');
                                },
                              ),
                              ChoiceChip(
                                label: const Text('Alarm', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700)),
                                selected: _soundPreset == 'alarm',
                                selectedColor: _primaryMint,
                                onSelected: (_) {
                                  setState(() => _soundPreset = 'alarm');
                                  setModalState(() {});
                                  SoundService.instance.playSelectedSound(overridePreset: 'alarm');
                                },
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          SizedBox(
                            width: double.infinity,
                            child: OutlinedButton.icon(
                              onPressed: () async {
                                final picked = await SoundService.instance.pickSystemRingtone();
                                if (picked != null) {
                                  setState(() {
                                    _soundPreset = 'custom';
                                    _ringtoneUri = picked['uri'] ?? '';
                                    _ringtoneTitle = picked['title'] ?? 'Nada Dering Terpilih';
                                  });
                                  setModalState(() {});
                                  SoundService.instance.playSelectedSound(
                                    overridePreset: 'custom',
                                    overrideUri: _ringtoneUri,
                                  );
                                }
                              },
                              icon: const Icon(Icons.library_music_rounded, size: 16),
                              label: Text(
                                _soundPreset == 'custom'
                                    ? 'Ganti Nada: $_ringtoneTitle'
                                    : 'Pilih Nada Dering / MP3 dari Tablet...',
                                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                                overflow: TextOverflow.ellipsis,
                              ),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: _primaryDark,
                                side: const BorderSide(color: Color(0xFF86EFAC)),
                                backgroundColor: Colors.white,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 12),
                    const Divider(color: Color(0xFFE2E8F0)),
                    const SizedBox(height: 12),

                    // Tombol Uji Coba & Tombol Simpan
                    Row(
                      children: [
                        // Tombol Tes Notifikasi
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () {
                              SoundService.instance.playSelectedSound(
                                overridePreset: _soundPreset,
                                overrideUri: _ringtoneUri,
                              );
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  backgroundColor: const Color(0xFF0F172A),
                                  behavior: SnackBarBehavior.floating,
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                                  content: Row(
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.all(6),
                                        decoration: const BoxDecoration(
                                          color: Color(0xFF7E22CE),
                                          shape: BoxShape.circle,
                                        ),
                                        child: const Icon(Icons.notifications_active, color: Colors.white, size: 16),
                                      ),
                                      const SizedBox(width: 10),
                                      const Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Text(
                                              '🔔 Pesanan Masuk dari Admin!',
                                              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5),
                                            ),
                                            Text(
                                              'Order #ADM-08: 5 Es Degan Cup (Cabang Alun-Alun)',
                                              style: TextStyle(fontSize: 11, color: Color(0xFFCBD5E1)),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                            style: OutlinedButton.styleFrom(
                              foregroundColor: _textDark,
                              side: const BorderSide(color: _borderColor),
                              padding: const EdgeInsets.symmetric(vertical: 13),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                            ),
                            icon: const Icon(Icons.play_circle_outline_rounded, size: 18),
                            label: const Text('Tes Notif', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                          ),
                        ),
                        const SizedBox(width: 12),

                        // Tombol Simpan
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: () async {
                              await SoundService.instance.saveSettings(
                                lowStock: _notifLowStock,
                                shiftEnd: _notifShiftEnd,
                                stockIncoming: _notifStockIncoming,
                                adminOrders: _notifAdminOrders,
                                soundChime: _notifSoundChime,
                                preset: _soundPreset,
                                uri: _ringtoneUri,
                                title: _ringtoneTitle,
                              );
                              if (ctx.mounted) Navigator.pop(ctx);
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('✅ Pengaturan notifikasi & nada dering tersimpan permanen!'),
                                    backgroundColor: _primaryDark,
                                    behavior: SnackBarBehavior.floating,
                                  ),
                                );
                              }
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: _primaryGreen,
                              foregroundColor: Colors.white,
                              elevation: 0,
                              padding: const EdgeInsets.symmetric(vertical: 13),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                            ),
                            icon: const Icon(Icons.check_rounded, size: 18),
                            label: const Text('Simpan', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildNotifToggleCard({
    required IconData icon,
    required Color iconBg,
    required Color iconColor,
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: value ? Colors.white : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: value ? _primaryGreen.withOpacity(0.35) : _borderColor,
          width: value ? 1.4 : 1.0,
        ),
        boxShadow: value
            ? [
                BoxShadow(
                  color: _primaryGreen.withOpacity(0.06),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ]
            : null,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: iconBg,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: iconColor, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: value ? _textDark : _textMuted,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  style: const TextStyle(fontSize: 11, color: _textMuted, height: 1.35),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Switch(
            value: value,
            activeColor: _primaryGreen,
            activeTrackColor: _primaryMint,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}

// ══════════════════════════════════════════════════════════════════════════
//  DATA HELPERS
// ══════════════════════════════════════════════════════════════════════════
class _CategoryCardData {
  final String name;
  final IconData icon;
  final String itemCount;
  const _CategoryCardData(this.name, this.icon, this.itemCount);
}

class _NavItemData {
  final String label;
  final IconData icon;
  const _NavItemData(this.label, this.icon);
}
