import 'package:flutter/material.dart';
import '../database/database_helper.dart';
import '../models/product.dart';

class CashierStockSheet extends StatefulWidget {
  final String branchName;

  const CashierStockSheet({
    super.key,
    required this.branchName,
  });

  static Future<void> show(
    BuildContext context, {
    required String branchName,
  }) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => CashierStockSheet(branchName: branchName),
    );
  }

  @override
  State<CashierStockSheet> createState() => _CashierStockSheetState();
}

class _CashierStockSheetState extends State<CashierStockSheet> {
  late Future<List<Product>> _productsFuture;

  String get _outletCode => DatabaseHelper.resolveOutletCode(widget.branchName);

  @override
  void initState() {
    super.initState();
    _loadStock();
  }

  void _loadStock() {
    _productsFuture = DatabaseHelper.instance.getProducts(
      outletCode: _outletCode,
    );
  }

  void _refreshStock() {
    setState(_loadStock);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final screenHeight = MediaQuery.sizeOf(context).height;

    return SafeArea(
      top: false,
      child: Container(
        height: screenHeight * 0.78,
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
        decoration: const BoxDecoration(
          color: Color(0xFFF8FAFC),
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFFCBD5E1),
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                const Icon(
                  Icons.inventory_2_outlined,
                  color: Color(0xFF059669),
                  size: 23,
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Text(
                    'Stok Cabang',
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: const Color(0xFF0F172A),
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Muat ulang stok',
                  onPressed: _refreshStock,
                  icon: const Icon(Icons.refresh_rounded),
                ),
                IconButton(
                  tooltip: 'Tutup',
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
            Text(
              '${widget.branchName} • $_outletCode',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: const Color(0xFF64748B),
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 14),
            Expanded(
              child: FutureBuilder<List<Product>>(
                future: _productsFuture,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(
                      child: CircularProgressIndicator(
                        color: Color(0xFF059669),
                      ),
                    );
                  }
                  if (snapshot.hasError) {
                    return _StockMessage(
                      icon: Icons.error_outline_rounded,
                      message: 'Stok gagal dimuat:\n${snapshot.error}',
                      actionLabel: 'Coba Lagi',
                      onPressed: _refreshStock,
                    );
                  }

                  final products = snapshot.data ?? const <Product>[];
                  if (products.isEmpty) {
                    return const _StockMessage(
                      icon: Icons.inventory_2_outlined,
                      message: 'Belum ada data stok untuk cabang ini.',
                    );
                  }

                  final outOfStockCount =
                      products.where((product) => product.stock <= 0).length;

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${products.length} barang • $outOfStockCount habis',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: const Color(0xFF64748B),
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Expanded(
                        child: ListView.separated(
                          itemCount: products.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: 7),
                          itemBuilder: (context, index) {
                            final product = products[index];
                            final isOutOfStock = product.stock <= 0;
                            final statusColor = isOutOfStock
                                ? const Color(0xFFB91C1C)
                                : const Color(0xFF047857);

                            return Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 12,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: const Color(0xFFE2E8F0),
                                ),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          product.name,
                                          style: theme.textTheme.bodyMedium
                                              ?.copyWith(
                                            color: const Color(0xFF0F172A),
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                        const SizedBox(height: 3),
                                        Text(
                                          isOutOfStock
                                              ? 'Habis'
                                              : 'Masih tersedia',
                                          style: theme.textTheme.bodySmall
                                              ?.copyWith(
                                            color: statusColor,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Text(
                                    '${product.stock} ${product.unit}',
                                    style: theme.textTheme.titleSmall?.copyWith(
                                      color: statusColor,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StockMessage extends StatelessWidget {
  final IconData icon;
  final String message;
  final String? actionLabel;
  final VoidCallback? onPressed;

  const _StockMessage({
    required this.icon,
    required this.message,
    this.actionLabel,
    this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 34, color: const Color(0xFF64748B)),
          const SizedBox(height: 10),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Color(0xFF475569),
              fontWeight: FontWeight.w600,
            ),
          ),
          if (actionLabel != null && onPressed != null) ...[
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: onPressed,
              child: Text(actionLabel!),
            ),
          ],
        ],
      ),
    );
  }
}
