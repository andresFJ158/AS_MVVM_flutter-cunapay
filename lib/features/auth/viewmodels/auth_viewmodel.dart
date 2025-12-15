import 'package:flutter/material.dart';
import 'dart:async';
import '../repositories/auth_repository.dart';
import '../models/user_model.dart';

/// ViewModel de autenticación
/// Maneja la lógica de presentación y estado de la UI relacionada con autenticación
class AuthViewModel extends ChangeNotifier {
  final AuthRepository _repository = AuthRepository();

  bool _isAuthenticated = false;
  bool _isLoading = false;
  UserModel? _user;
  String? _error;

  bool get isAuthenticated => _isAuthenticated;
  bool get isLoading => _isLoading;
  UserModel? get user => _user;
  String? get error => _error;

  AuthViewModel() {
    _checkAuthStatus();
    _setupConnectivityListener();
  }

  /// Configura un listener para detectar cuando se limpia la autenticación externamente
  void _setupConnectivityListener() {
    Timer.periodic(const Duration(seconds: 2), (timer) async {
      if (_isAuthenticated) {
        final status = await _repository.checkAuthStatus();
        if (!status.isAuthenticated) {
          _isAuthenticated = false;
          _user = null;
          notifyListeners();
          timer.cancel();
        }
      }
    });
  }

  Future<void> _checkAuthStatus() async {
    try {
      final status = await _repository.checkAuthStatus();
      if (status.isAuthenticated) {
        _isAuthenticated = true;
        _user = status.user;
        notifyListeners();
      } else {
        _isAuthenticated = false;
        _user = null;
      }
    } catch (e) {
      _isAuthenticated = false;
      _user = null;
    }
  }

  /// Registra un nuevo usuario
  Future<bool> register({
    required String email,
    required String password,
    required String firstName,
    required String lastName,
  }) async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    final result = await _repository.register(
      email: email,
      password: password,
      firstName: firstName,
      lastName: lastName,
    );

    _isLoading = false;

    if (result.success) {
      _isAuthenticated = true;
      _user = result.user;
      _error = null;
      notifyListeners();
      return true;
    } else {
      _error = result.error;
      notifyListeners();
      return false;
    }
  }

  /// Inicia sesión con email y contraseña
  Future<bool> login(String email, String password) async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    final result = await _repository.login(email, password);

    _isLoading = false;

    if (result.success) {
      _isAuthenticated = true;
      _user = result.user;
      _error = null;
      notifyListeners();
      return true;
    } else {
      _error = result.error;
      notifyListeners();
      return false;
    }
  }

  /// Cierra sesión
  Future<void> logout() async {
    _isLoading = true;
    notifyListeners();

    await _repository.logout();

    _isAuthenticated = false;
    _user = null;
    _isLoading = false;
    notifyListeners();
  }

  /// Limpia el error actual
  void clearError() {
    _error = null;
    notifyListeners();
  }

  /// Recarga la información del usuario desde el servidor
  Future<void> loadUser() async {
    try {
      final user = await _repository.loadUser();
      if (user != null) {
        _user = user;
        notifyListeners();
      }
    } catch (e) {
      // No lanzar error, solo loguear
    }
  }

  /// Login usando autenticación biométrica
  Future<bool> loginWithBiometric() async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    final result = await _repository.loginWithBiometric();

    _isLoading = false;

    if (result.success) {
      _isAuthenticated = true;
      _user = result.user;
      _error = null;
      notifyListeners();
      return true;
    } else {
      _error = result.error;
      notifyListeners();
      return false;
    }
  }
}

