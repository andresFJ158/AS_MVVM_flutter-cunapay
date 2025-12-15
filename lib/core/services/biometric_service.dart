import 'package:local_auth/local_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:developer' as developer;

/// Servicio para manejar autenticación biométrica
/// Soporta Face ID, Touch ID, huella dactilar y reconocimiento facial
class BiometricService {
  static final LocalAuthentication _localAuth = LocalAuthentication();

  /// Verifica si el dispositivo soporta autenticación (biométrica, PIN, patrón, etc.)
  /// Sigue las mejores prácticas de la documentación oficial de local_auth
  /// Retorna true si el dispositivo puede autenticar de alguna forma
  static Future<bool> isAvailable() async {
    try {
      // Según la documentación oficial:
      // canCheckBiometrics: verifica si hay hardware biométrico disponible
      // isDeviceSupported: verifica si hay algún tipo de autenticación a nivel de dispositivo
      final bool canAuthenticateWithBiometrics = await _localAuth.canCheckBiometrics;
      final bool canAuthenticate = canAuthenticateWithBiometrics || await _localAuth.isDeviceSupported();
      
      developer.log('🔐 Can authenticate with biometrics: $canAuthenticateWithBiometrics', name: 'BiometricService');
      developer.log('🔐 Can authenticate (device supported): $canAuthenticate', name: 'BiometricService');
      
      if (canAuthenticate) {
        // Verificar si hay datos biométricos inscritos
        // canCheckBiometrics solo indica hardware, no si hay datos registrados
        final List<BiometricType> availableBiometrics = await _localAuth.getAvailableBiometrics();
        developer.log('🔐 Available biometrics: $availableBiometrics', name: 'BiometricService');
        
        // Si hay biometrías disponibles, el dispositivo puede autenticar
        if (availableBiometrics.isNotEmpty) {
          developer.log('✅ Device can authenticate with enrolled biometrics', name: 'BiometricService');
          return true;
        }
        
        // Si no hay biometrías pero el dispositivo está soportado, aún puede usar PIN/patrón
        if (canAuthenticate) {
          developer.log('✅ Device can authenticate (may use PIN/pattern/password)', name: 'BiometricService');
          return true;
        }
      }
      
      developer.log('❌ Device does not support authentication', name: 'BiometricService');
      return false;
    } catch (e) {
      developer.log('❌ Error checking biometric availability: $e', name: 'BiometricService', error: e);
      return false;
    }
  }

  /// Obtiene los tipos de biometría disponibles en el dispositivo
  static Future<List<BiometricType>> getAvailableBiometrics() async {
    try {
      return await _localAuth.getAvailableBiometrics();
    } catch (e) {
      return [];
    }
  }

  /// Verifica si el usuario tiene biometría habilitada en la app
  static Future<bool> isBiometricEnabled() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool('biometric_enabled') ?? false;
    } catch (e) {
      return false;
    }
  }

  /// Habilita la biometría para el usuario
  static Future<void> enableBiometric() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('biometric_enabled', true);
    } catch (e) {
      // Ignorar errores
    }
  }

  /// Deshabilita la biometría para el usuario
  static Future<void> disableBiometric() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('biometric_enabled', false);
    } catch (e) {
      // Ignorar errores
    }
  }

  /// Obtiene el email guardado para login biométrico
  static Future<String?> getSavedEmail() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString('biometric_email');
    } catch (e) {
      return null;
    }
  }

  /// Guarda el email para login biométrico
  static Future<void> saveEmail(String email) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('biometric_email', email);
    } catch (e) {
      // Ignorar errores
    }
  }

  /// Autentica al usuario usando biometría, PIN, patrón o contraseña del dispositivo
  /// Retorna true si la autenticación fue exitosa
  /// Sigue las mejores prácticas de la documentación oficial de local_auth
  /// Con biometricOnly: false, permite usar cualquier método de desbloqueo del dispositivo
  static Future<bool> authenticate({
    String reason = 'Autentícate para acceder a CuñaPay',
    bool persistAcrossBackgrounding = true,
    bool biometricOnly = false,
  }) async {
    try {
      developer.log('🔐 Attempting authentication with reason: $reason', name: 'BiometricService');
      developer.log('🔐 Biometric only: $biometricOnly', name: 'BiometricService');
      
      final bool didAuthenticate = await _localAuth.authenticate(
        localizedReason: reason,
        biometricOnly: biometricOnly, // false = permite PIN, patrón, contraseña además de biometría
        persistAcrossBackgrounding: persistAcrossBackgrounding,
      );
      
      developer.log('🔐 Authentication result: $didAuthenticate', name: 'BiometricService');
      return didAuthenticate;
    } on LocalAuthException catch (e) {
      // Manejo de excepciones según la documentación oficial
      developer.log('❌ LocalAuthException: ${e.code}', name: 'BiometricService', error: e);
      
      switch (e.code) {
        case LocalAuthExceptionCode.noBiometricHardware:
          developer.log('❌ No biometric hardware available', name: 'BiometricService');
          break;
        case LocalAuthExceptionCode.noBiometricsEnrolled:
          developer.log('❌ No biometrics enrolled', name: 'BiometricService');
          break;
        case LocalAuthExceptionCode.temporaryLockout:
        case LocalAuthExceptionCode.biometricLockout:
          developer.log('❌ Biometric temporarily locked out', name: 'BiometricService');
          break;
        case LocalAuthExceptionCode.userCanceled:
          developer.log('ℹ️ User canceled authentication', name: 'BiometricService');
          break;
        case LocalAuthExceptionCode.authInProgress:
          developer.log('❌ Authentication already in progress', name: 'BiometricService');
          break;
        default:
          developer.log('❌ Unknown authentication error: ${e.code}', name: 'BiometricService');
      }
      
      return false;
    } catch (e) {
      developer.log('❌ Error during authentication: $e', name: 'BiometricService', error: e);
      return false;
    }
  }

  /// Obtiene un mensaje descriptivo del tipo de biometría disponible
  static Future<String> getBiometricTypeName() async {
    try {
      final availableBiometrics = await getAvailableBiometrics();
      
      if (availableBiometrics.contains(BiometricType.face)) {
        return 'Reconocimiento Facial';
      } else if (availableBiometrics.contains(BiometricType.fingerprint)) {
        return 'Huella Dactilar';
      } else if (availableBiometrics.contains(BiometricType.iris)) {
        return 'Reconocimiento de Iris';
      } else if (availableBiometrics.contains(BiometricType.strong)) {
        return 'Autenticación Biométrica';
      } else if (availableBiometrics.contains(BiometricType.weak)) {
        return 'Autenticación Biométrica';
      }
      
      return 'Autenticación Biométrica';
    } catch (e) {
      return 'Autenticación Biométrica';
    }
  }

  /// Obtiene el icono apropiado según el tipo de biometría
  static Future<String> getBiometricIcon() async {
    try {
      final availableBiometrics = await getAvailableBiometrics();
      
      if (availableBiometrics.contains(BiometricType.face)) {
        return 'face';
      } else if (availableBiometrics.contains(BiometricType.fingerprint)) {
        return 'fingerprint';
      } else if (availableBiometrics.contains(BiometricType.iris)) {
        return 'visibility';
      }
      
      return 'fingerprint';
    } catch (e) {
      return 'fingerprint';
    }
  }
}

