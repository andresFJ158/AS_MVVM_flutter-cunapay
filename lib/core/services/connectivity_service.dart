import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'dart:developer' as developer;
import 'api_service.dart';

/// Servicio para monitorear la conectividad de red
/// Si se pierde la conexión, cierra sesión automáticamente
class ConnectivityService {
  static final ConnectivityService _instance = ConnectivityService._internal();
  factory ConnectivityService() => _instance;
  ConnectivityService._internal();

  final Connectivity _connectivity = Connectivity();
  StreamSubscription<List<ConnectivityResult>>? _connectivitySubscription;
  bool _hasConnection = true;
  bool _isInitialized = false;

  /// Inicializa el servicio y comienza a escuchar cambios de conectividad
  void initialize() {
    if (_isInitialized) return;
    
    _isInitialized = true;
    _checkInitialConnectivity();
    _startListening();
  }

  /// Verifica el estado inicial de conectividad
  Future<void> _checkInitialConnectivity() async {
    try {
      final result = await _connectivity.checkConnectivity();
      _hasConnection = _hasValidConnection(result);
      
      if (!_hasConnection) {
        developer.log('Sin conexión inicial detectada', name: 'ConnectivityService');
        await _handleDisconnection();
      }
    } catch (e) {
      developer.log('Error al verificar conectividad inicial: $e', name: 'ConnectivityService');
    }
  }

  /// Comienza a escuchar cambios en la conectividad
  void _startListening() {
    _connectivitySubscription = _connectivity.onConnectivityChanged.listen(
      (List<ConnectivityResult> results) {
        final hasConnection = _hasValidConnection(results);
        
        if (_hasConnection != hasConnection) {
          _hasConnection = hasConnection;
          
          if (!hasConnection) {
            developer.log('Pérdida de conexión detectada', name: 'ConnectivityService');
            _handleDisconnection();
          } else {
            developer.log('Conexión restaurada', name: 'ConnectivityService');
          }
        }
      },
      onError: (error) {
        developer.log('Error en listener de conectividad: $error', name: 'ConnectivityService');
      },
    );
  }

  /// Verifica si hay una conexión válida
  bool _hasValidConnection(List<ConnectivityResult> results) {
    // Si no hay resultados, asumir que no hay conexión
    if (results.isEmpty) return false;
    
    // Verificar si hay alguna conexión activa (wifi, móvil, ethernet)
    return results.any((result) => 
      result == ConnectivityResult.wifi ||
      result == ConnectivityResult.mobile ||
      result == ConnectivityResult.ethernet
    );
  }

  /// Maneja la desconexión: cierra sesión automáticamente
  Future<void> _handleDisconnection() async {
    try {
      developer.log('Cerrando sesión por pérdida de conexión', name: 'ConnectivityService');
      await ApiService().clearAuth();
    } catch (e) {
      developer.log('Error al cerrar sesión por desconexión: $e', name: 'ConnectivityService');
    }
  }

  /// Detiene el servicio y cancela las suscripciones
  void dispose() {
    _connectivitySubscription?.cancel();
    _connectivitySubscription = null;
    _isInitialized = false;
  }

  /// Obtiene el estado actual de la conexión
  bool get hasConnection => _hasConnection;
}

