import 'package:flutter/material.dart';
import '../database/database_helper.dart';
import '../models/transaction_model.dart';

/// Modal Daftar Riwayat Transaksi Hari Ini Khusus Cabang Aktif
/// Memudahkan kasir mengecek nota sebelumnya dan menampilkan ulang struk digital.
class CashierHistorySheet extends StatefulWidget {
  final String branchName;

  const CashierHistorySheet({
    super.key,
    required this.branchName,
  });

  static Future<void> show(
    BuildContext context, {
    required String branchName,
  }) async {
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => CashierHistorySheet(branchName: branchName),
    );
  }

  @override
  State<CashierHistorySheet> createState() => _CashierHistorySheetState();
}

class _CashierHistorySheetState extends State<CashierHistorySheet> {
  bool _isLoading = true;
  List<TransactionModel> _allTx = [];
  String _searchQuery = '';
  String _methodFilter = 'ALL'; // 'ALL', 'TUNAI', 'QRIS'

  static const Color _primaryGreen = Color(0xFF10B981);
  static const Color _primaryDark = Color(0xFF059669);
  static const Color _textDark = Color(0xFF0F172A);
  static const Color _textMuted = Color(0xFF64748B);
  static const Color _borderColor = Color(0xFFE2E8F0);

  String get _outletCode => DatabaseHelper.resolveOutletCode(widget.branchName);

  @override
  void initState() {
    super.initState();
    _loadHistory();
  }

  Future<void> _loadHistory() async {
    setState(() => _isLoading = true);
    final txs = await DatabaseHelper.instance.getTransactions(
      date: DateTime.now(),
      outletCode: _outletCode,
    );
    if (mounted) {
      setState(() {
        _allTx = txs;
        _isLoading = false;
      });
    }
  }

  List<TransactionModel> get _filteredTx {
    return _allTx.where((tx) {
      if (_methodFilter != 'ALL' && tx.paymentMethod.toUpperCase() != _methodFilter) {
        return false;
      }
      if (_searchQuery.trim().isNotEmpty) {
        final q = _searchQuery.toLowerCase();
        final matchInv = tx.invoiceNumber.toLowerCase().contains(q);
        final matchItems = tx.items.any((it) => it.productName.toLowerCase().contains(q));
        return matchInv || matchItems;
      }
      return true;
    }).toList();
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

  String _formatTime(DateTime dt) {
    final h = dt.hour.toString().padLeft(2, '0');
    final m = dt.minute.toString().padLeft(2, '0');
    return '$h:$m WIB';
  }

  String _formatDateTimeShort(DateTime dt) {
    final day = dt.day.toString().padLeft(2, '0');
    final month = dt.month.toString().padLeft(2, '0');
    final year = dt.year;
    final h = dt.hour.toString().padLeft(2, '0');
    final m = dt.minute.toString().padLeft(2, '0');
    return '$day/$month/$year $h:$m WIB';
  }

  void _showReceiptPreview(TransactionModel tx) {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        backgroundColor: Colors.white,
        child: Container(
          constraints: const BoxConstraints(maxWidth: 400),
          padding: const EdgeInsets.all(22),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 50,
                  height: 50,
                  decoration: const BoxDecoration(
                    color: Color(0xFFDCFCE7),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.receipt_long_rounded, color: _primaryDark, size: 28),
                ),
                const SizedBox(height: 10),
                const Text(
                  'SALINAN STRUK TRANSAKSI',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: _textDark),
                ),
                const SizedBox(height: 4),
                Text(
                  tx.invoiceNumber,
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: _primaryDark),
                ),
                const SizedBox(height: 2),
                Text(
                  '${tx.cashierName} • ${_formatDateTimeShort(tx.transactionDate)}',
                  style: const TextStyle(fontSize: 11, color: _textMuted),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 14),
                const Divider(color: _borderColor, height: 1),
                const SizedBox(height: 10),
                ...tx.items.map(
                  (item) => Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${item.productName} x${item.quantity}',
                            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: Color(0xFF334155)),
                          ),
                        ),
                        Text(
                          _rp(item.subtotal),
                          style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: _textDark),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                const Divider(color: _borderColor, height: 1),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Total Belanja', style: TextStyle(fontSize: 13, color: _textMuted)),
                    Text(_rp(tx.totalAmount), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: _textDark)),
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Bayar (${tx.paymentMethod})', style: const TextStyle(fontSize: 12, color: _textMuted)),
                    Text(_rp(tx.paidAmount), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Kembalian', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: _primaryDark)),
                    Text(_rp(tx.changeAmount), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: _primaryDark)),
                  ],
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () => Navigator.pop(ctx),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _primaryDark,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    child: const Text('Tutup Struk', style: TextStyle(fontWeight: FontWeight.w700)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final maxHeight = MediaQuery.of(context).size.height * 0.88;
    final filtered = _filteredTx;
    final totalOmzet = _allTx.fold<int>(0, (sum, tx) => sum + tx.totalAmount);

    return Container(
      constraints: BoxConstraints(maxHeight: maxHeight),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          children: [
            Center(
              child: Container(
                margin: const EdgeInsets.only(top: 10, bottom: 8),
                width: 44,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFFCBD5E1),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 6, 12, 10),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFDCFCE7),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.receipt_long_rounded, color: _primaryDark, size: 22),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Riwayat Transaksi Hari Ini',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: _textDark),
                        ),
                        Text(
                          '${widget.branchName} ($_outletCode) • ${_allTx.length} Nota • ${_rp(totalOmzet)}',
                          style: const TextStyle(fontSize: 12, color: _textMuted, fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: _loadHistory,
                    icon: const Icon(Icons.refresh_rounded, color: _primaryDark),
                    tooltip: 'Muat Ulang',
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded, color: _textMuted),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(
                children: [
                  TextField(
                    onChanged: (v) => setState(() => _searchQuery = v),
                    decoration: InputDecoration(
                      hintText: 'Cari nomor nota atau nama menu...',
                      hintStyle: const TextStyle(fontSize: 13, color: _textMuted),
                      prefixIcon: const Icon(Icons.search_rounded, size: 20, color: _textMuted),
                      isDense: true,
                      filled: true,
                      fillColor: const Color(0xFFF8FAFC),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(color: _borderColor),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(color: _borderColor),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      _filterChip('ALL', 'Semua (${_allTx.length})'),
                      const SizedBox(width: 8),
                      _filterChip('TUNAI', 'Tunai'),
                      const SizedBox(width: 8),
                      _filterChip('QRIS', 'QRIS'),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            const Divider(height: 1, color: _borderColor),
            Expanded(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator(color: _primaryGreen))
                  : filtered.isEmpty
                      ? const Center(
                          child: Padding(
                            padding: EdgeInsets.all(24),
                            child: Text(
                              'Belum ada transaksi hari ini di cabang ini.',
                              style: TextStyle(color: _textMuted, fontSize: 13.5),
                            ),
                          ),
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.all(16),
                          itemCount: filtered.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 8),
                          itemBuilder: (ctx, idx) {
                            final tx = filtered[idx];
                            final isQris = tx.paymentMethod.toUpperCase() == 'QRIS';
                            final itemSummary = tx.items.isEmpty
                                ? 'Ketuk untuk lihat detail nota'
                                : tx.items.map((e) => '${e.productName} x${e.quantity}').join(', ');

                            return InkWell(
                              onTap: () => _showReceiptPreview(tx),
                              borderRadius: BorderRadius.circular(14),
                              child: Container(
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF8FAFC),
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(color: _borderColor),
                                ),
                                child: Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.all(10),
                                      decoration: BoxDecoration(
                                        color: isQris ? const Color(0xFFE0F2FE) : const Color(0xFFDCFCE7),
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: Icon(
                                        isQris ? Icons.qr_code_2_rounded : Icons.payments_outlined,
                                        color: isQris ? const Color(0xFF0284C7) : _primaryDark,
                                        size: 20,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Expanded(
                                                child: Text(
                                                  tx.invoiceNumber,
                                                  style: const TextStyle(
                                                    fontSize: 12.5,
                                                    fontWeight: FontWeight.w800,
                                                    color: _textDark,
                                                  ),
                                                  overflow: TextOverflow.ellipsis,
                                                ),
                                              ),
                                              Text(
                                                _formatTime(tx.transactionDate),
                                                style: const TextStyle(fontSize: 11, color: _textMuted),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            itemSummary,
                                            style: const TextStyle(fontSize: 11.5, color: _textMuted),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Column(
                                      crossAxisAlignment: CrossAxisAlignment.end,
                                      children: [
                                        Text(
                                          _rp(tx.totalAmount),
                                          style: const TextStyle(
                                            fontSize: 13.5,
                                            fontWeight: FontWeight.w900,
                                            color: _primaryDark,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          tx.paymentMethod.toUpperCase(),
                                          style: TextStyle(
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.w700,
                                            color: isQris ? const Color(0xFF0284C7) : _primaryDark,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _filterChip(String value, String label) {
    final selected = _methodFilter == value;
    return ChoiceChip(
      label: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: selected ? Colors.white : _textDark,
        ),
      ),
      selected: selected,
      selectedColor: _primaryDark,
      backgroundColor: Colors.white,
      side: BorderSide(color: selected ? _primaryDark : _borderColor),
      onSelected: (ok) {
        if (ok) setState(() => _methodFilter = value);
      },
    );
  }
}
