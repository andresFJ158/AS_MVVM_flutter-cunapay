import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:dio/dio.dart';
import '../../../core/services/api_service.dart';
import '../../../core/services/biometric_service.dart';
import '../models/user_model.dart';
import 'dart:developer' as developer;

/// Repositorio de autenticación
/// Encapsula toda la lógica de acceso a datos relacionada con autenticación
class AuthRepository {
  final ApiService _apiService = ApiService();

  /// Registra un nuevo usuario
  Future<AuthResult> register({
    required String email,
    required String password,
    required String firstName,
    required String lastName,
  }) async {
    try {
      final normalizedEmail = email.trim().toLowerCase();
      final response = await _apiService.register(
        email: normalizedEmail,
        password: password,
        firstName: firstName.trim(),
        lastName: lastName.trim(),
      );

      developer.log('Register response status: ${response.statusCode}', name: 'AuthRepository');
      developer.log('Register response data: ${response.data}', name: 'AuthRepository');

      if (response.statusCode == 200 || response.statusCode == 201) {
        final responseData = response.data;
        String? token;
        Map<String, dynamic>? userData;

        if (responseData is Map) {
          token = responseData['token']?.toString();
          userData = responseData['user'] is Map
              ? Map<String, dynamic>.from(responseData['user'])
              : null;

          if (userData == null && responseData['email'] != null) {
            userData = {
              'email': responseData['email'],
              'id': responseData['id'] ?? responseData['userId'],
            };
          }
        }

        if (token == null || token.isEmpty) {
          return AuthResult.error(
            'Error: No se recibió el token de autenticación. Respuesta: ${response.data}',
          );
        }

        // Guardar token y datos de usuario
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('auth_token', token);
        if (userData != null) {
          await prefs.setString('user_data', jsonEncode(userData));
        }

        return AuthResult.success(
          token: token,
          user: UserModel.fromJson(userData ?? {}),
        );
      }

      // Manejar errores del servidor
      final errorData = response.data;
      String errorMsg = 'Error al registrar';

      if (errorData is Map) {
        errorMsg = errorData['error'] ??
            errorData['message'] ??
            errorData['msg'] ??
            errorData.toString();
      } else if (errorData is String) {
        errorMsg = errorData;
      }

      return AuthResult.error(errorMsg);
    } catch (e) {
      String errorMessage = 'Error al registrar. Intenta nuevamente';

      if (e is DioException) {
        if (e.response != null) {
          final errorData = e.response?.data;
          if (errorData is Map) {
            errorMessage = errorData['error'] ??
                errorData['message'] ??
                errorData['msg'] ??
                'Error al registrar';
          } else if (errorData is String) {
            errorMessage = errorData;
          }

          if (e.response?.statusCode == 400) {
            if (errorMessage.toLowerCase().contains('email') ||
                errorMessage.toLowerCase().contains('ya está') ||
                errorMessage.toLowerCase().contains('already')) {
              errorMessage = 'El email ya está registrado';
            }
          } else if (e.response?.statusCode == 409) {
            errorMessage = 'El email ya está registrado';
          }
        } else {
          if (e.type == DioExceptionType.connectionTimeout ||
              e.type == DioExceptionType.receiveTimeout) {
            errorMessage = 'Tiempo de espera agotado. Verifica tu conexión';
          } else if (e.type == DioExceptionType.connectionError) {
            errorMessage = 'No se puede conectar al servidor. Verifica que:\n'
                '1. El backend esté corriendo en http://localhost:4000\n'
                '2. El servidor tenga CORS habilitado para web\n'
                '3. No haya firewall bloqueando la conexión';
          }
        }
      } else if (e.toString().contains('Email already registered') ||
          (e.toString().contains('email') && e.toString().contains('already'))) {
        errorMessage = 'El email ya está registrado';
      }

      return AuthResult.error(errorMessage);
    }
  }

  /// Inicia sesión con email y contraseña
  Future<AuthResult> login(String email, String password) async {
    try {
      final normalizedEmail = email.trim().toLowerCase();
      final response = await _apiService.login(normalizedEmail, password);

      if (response.statusCode == 200) {
        final responseData = response.data;
        String? token;
        Map<String, dynamic>? userData;

        if (responseData is Map) {
          token = responseData['token']?.toString();
          userData = responseData['user'] is Map
              ? Map<String, dynamic>.from(responseData['user'])
              : null;

          if (userData == null && responseData['email'] != null) {
            userData = {
              'email': responseData['email'],
              'id': responseData['id'] ?? responseData['userId'],
            };
          }
        }

        if (token == null || token.isEmpty) {
          return AuthResult.error(
            'Error: No se recibió el token de autenticación. Respuesta: ${response.data}',
          );
        }

        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('auth_token', token);
        if (userData != null) {
          await prefs.setString('user_data', jsonEncode(userData));
          await BiometricService.saveEmail(normalizedEmail);
        }

        return AuthResult.success(
          token: token,
          user: UserModel.fromJson(userData ?? {}),
        );
      }

      final errorData = response.data;
      String errorMsg = 'Error al iniciar sesión';

      if (errorData is Map) {
        errorMsg = errorData['error'] ??
            errorData['message'] ??
            errorData['msg'] ??
            errorData.toString();
      } else if (errorData is String) {
        errorMsg = errorData;
      }

      return AuthResult.error(errorMsg);
    } catch (e) {
      String errorMessage = 'Credenciales inválidas. Intenta nuevamente';

      if (e is DioException) {
        if (e.response != null) {
          final errorData = e.response?.data;
          if (errorData is Map) {
            errorMessage = errorData['error'] ??
                errorData['message'] ??
                errorData['msg'] ??
                'Credenciales inválidas';
          } else if (errorData is String) {
            errorMessage = errorData;
          }
        } else {
          if (e.type == DioExceptionType.connectionTimeout ||
              e.type == DioExceptionType.receiveTimeout) {
            errorMessage = 'Tiempo de espera agotado. Verifica tu conexión';
          } else if (e.type == DioExceptionType.connectionError) {
            errorMessage = 'Error de conexión. Verifica que el servidor esté disponible';
          }
        }
      }

      return AuthResult.error(errorMessage);
    }
  }

  /// Verifica el estado de autenticación actual
  Future<AuthStatus> checkAuthStatus() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_token');
      final userDataStr = prefs.getString('user_data');

      if (token != null && token.isNotEmpty && userDataStr != null && userDataStr.isNotEmpty) {
        try {
          final userData = jsonDecode(userDataStr) as Map<String, dynamic>;
          return AuthStatus.authenticated(
            token: token,
            user: UserModel.fromJson(userData),
          );
        } catch (e) {
          await _clearStoredAuth();
          return AuthStatus.unauthenticated();
        }
      }
      return AuthStatus.unauthenticated();
    } catch (e) {
      return AuthStatus.unauthenticated();
    }
  }

  /// Cierra sesión
  Future<void> logout() async {
    await _clearStoredAuth();
  }

  /// Login con autenticación biométrica
  Future<AuthResult> loginWithBiometric() async {
    try {
      final isAvailable = await BiometricService.isAvailable();
      if (!isAvailable) {
        return AuthResult.error(
          'La autenticación biométrica no está disponible en este dispositivo',
        );
      }

      final savedEmail = await BiometricService.getSavedEmail();
      if (savedEmail == null || savedEmail.isEmpty) {
        return AuthResult.error(
          'No hay credenciales guardadas. Por favor, inicia sesión con email y contraseña primero',
        );
      }

      final biometricType = await BiometricService.getBiometricTypeName();
      final authenticated = await BiometricService.authenticate(
        reason: 'Autentícate con $biometricType para acceder a CuñaPay',
      );

      if (!authenticated) {
        return AuthResult.error('Autenticación biométrica cancelada o fallida');
      }

      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_token');
      final userDataStr = prefs.getString('user_data');

      if (token != null && token.isNotEmpty && userDataStr != null && userDataStr.isNotEmpty) {
        try {
          final userData = jsonDecode(userDataStr) as Map<String, dynamic>;
          return AuthResult.success(
            token: token,
            user: UserModel.fromJson(userData),
          );
        } catch (e) {
          return AuthResult.error('Sesión expirada. Por favor, inicia sesión nuevamente');
        }
      } else {
        return AuthResult.error('Sesión expirada. Por favor, inicia sesión nuevamente');
      }
    } catch (e) {
      return AuthResult.error('Error en la autenticación biométrica: ${e.toString()}');
    }
  }

  /// Carga la información del usuario desde el servidor
  Future<UserModel?> loadUser() async {
    try {
      final response = await _apiService.getMe();
      if (response.data is Map) {
        final userData = Map<String, dynamic>.from(response.data);
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('user_data', jsonEncode(userData));
        return UserModel.fromJson(userData);
      }
      return null;
    } catch (e) {
      developer.log('Error loading user: $e', name: 'AuthRepository');
      return null;
    }
  }

  Future<void> _clearStoredAuth() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('auth_token');
      await prefs.remove('user_data');
    } catch (e) {
      // Ignorar errores al limpiar
    }
  }
}

/// Resultado de una operación de autenticación
class AuthResult {
  final bool success;
  final String? error;
  final String? token;
  final UserModel? user;

  AuthResult._({
    required this.success,
    this.error,
    this.token,
    this.user,
  });

  factory AuthResult.success({required String token, required UserModel user}) {
    return AuthResult._(
      success: true,
      token: token,
      user: user,
    );
  }

  factory AuthResult.error(String error) {
    return AuthResult._(
      success: false,
      error: error,
    );
  }
}

/// Estado de autenticación
class AuthStatus {
  final bool isAuthenticated;
  final String? token;
  final UserModel? user;

  AuthStatus._({
    required this.isAuthenticated,
    this.token,
    this.user,
  });

  factory AuthStatus.authenticated({required String token, required UserModel user}) {
    return AuthStatus._(
      isAuthenticated: true,
      token: token,
      user: user,
    );
  }

  factory AuthStatus.unauthenticated() {
    return AuthStatus._(isAuthenticated: false);
  }
}

