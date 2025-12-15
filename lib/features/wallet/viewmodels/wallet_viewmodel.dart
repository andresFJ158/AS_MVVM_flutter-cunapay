import 'package:flutter/material.dart';
import '../repositories/wallet_repository.dart';
import '../models/balance_model.dart';
import '../models/transaction_model.dart';

/// ViewModel de wallet
/// Maneja la lógica de presentación y estado de la UI relacionada con wallet
class WalletViewModel extends ChangeNotifier {
  final WalletRepository _repository = WalletRepository();

  BalanceModel? _balance;
  List<TransactionModel> _transactions = [];
  bool _isLoadingBalance = false;
  bool _isLoadingTransactions = false;
  String? _error;

  BalanceModel? get balance => _balance;
  List<TransactionModel> get transactions => _transactions;
  bool get isLoadingBalance => _isLoadingBalance;
  bool get isLoadingTransactions => _isLoadingTransactions;
  bool get isLoading => _isLoadingBalance || _isLoadingTransactions;
  String? get error => _error;

  /// Carga el balance del usuario
  Future<void> loadBalance() async {
    _isLoadingBalance = true;
    _error = null;
    notifyListeners();

    try {
      _balance = await _repository.getBalance();
      _error = null;
    } catch (e) {
      _error = 'Error al cargar el balance: ${e.toString()}';
    } finally {
      _isLoadingBalance = false;
      notifyListeners();
    }
  }

  /// Carga las transacciones del usuario
  Future<void> loadTransactions({
    int? limit,
    String? status,
    String? direction,
    String? fingerprint,
  }) async {
    _isLoadingTransactions = true;
    _error = null;
    notifyListeners();

    try {
      _transactions = await _repository.getTransactions(
        limit: limit,
        status: status,
        direction: direction,
        fingerprint: fingerprint,
      );
      _error = null;
    } catch (e) {
      _error = 'Error al cargar las transacciones: ${e.toString()}';
    } finally {
      _isLoadingTransactions = false;
      notifyListeners();
    }
  }

  /// Recarga todos los datos
  Future<void> refresh() async {
    await Future.wait([
      loadBalance(),
      loadTransactions(),
    ]);
  }

  /// Envía USDT a una dirección
  Future<Map<String, dynamic>?> sendUSDT(
    String to,
    String amount, {
    String? idempotencyKey,
  }) async {
    _isLoadingBalance = true;
    _error = null;
    notifyListeners();

    try {
      final result = await _repository.sendUSDT(to, amount, idempotencyKey: idempotencyKey);
      _error = null;
      // Recargar balance después de enviar
      await loadBalance();
      return result;
    } catch (e) {
      _error = 'Error al enviar USDT: ${e.toString()}';
      return null;
    } finally {
      _isLoadingBalance = false;
      notifyListeners();
    }
  }

  /// Limpia el error actual
  void clearError() {
    _error = null;
    notifyListeners();
  }
}

