class TransactionVoidException implements Exception {
  final String message;

  const TransactionVoidException(this.message);

  @override
  String toString() => message;
}

class StockTransferException implements Exception {
  final String message;

  const StockTransferException(this.message);

  @override
  String toString() => message;
}
