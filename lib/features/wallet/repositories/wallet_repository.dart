import '../../../core/services/api_service.dart';
import '../models/balance_model.dart';
import '../models/transaction_model.dart';
import 'dart:developer' as developer;

/// Repositorio de wallet
/// Encapsula toda la lógica de acceso a datos relacionada con wallet
class WalletRepository {
  final ApiService _apiService = ApiService();

  /// Obtiene el balance del usuario
  Future<BalanceModel?> getBalance() async {
    try {
      final response = await _apiService.getBalance();
      if (response.data is Map) {
        return BalanceModel.fromJson(response.data);
      }
      return null;
    } catch (e) {
      developer.log('Error getting balance: $e', name: 'WalletRepository');
      return null;
    }
  }

  /// Obtiene las transacciones del usuario
  Future<List<TransactionModel>> getTransactions({
    int? limit,
    String? status,
    String? direction,
    String? fingerprint,
  }) async {
    try {
      final response = await _apiService.getTransactions(
        source: 'onchain', // Siempre forzado a onchain
        limit: limit,
        status: status,
        direction: direction,
        fingerprint: fingerprint,
      );

      if (response.data is Map) {
        final data = response.data as Map<String, dynamic>;
        final items = data['items'] as List?;
        if (items != null) {
          return items
              .map((item) => TransactionModel.fromJson(item as Map<String, dynamic>))
              .toList();
        }
      }
      return [];
    } catch (e) {
      developer.log('Error getting transactions: $e', name: 'WalletRepository');
      return [];
    }
  }

  /// Envía USDT a una dirección
  Future<Map<String, dynamic>?> sendUSDT(
    String to,
    String amount, {
    String? idempotencyKey,
  }) async {
    try {
      final response = await _apiService.sendUSDT(to, amount, idempotencyKey: idempotencyKey);
      if (response.data is Map) {
        return Map<String, dynamic>.from(response.data);
      }
      return null;
    } catch (e) {
      developer.log('Error sending USDT: $e', name: 'WalletRepository');
      rethrow;
    }
  }
}

