import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:developer' as developer;
import '../config/api_config.dart';

class ApiService {
  late Dio _dio;
  static final ApiService _instance = ApiService._internal();
  
  factory ApiService() => _instance;
  
  ApiService._internal() {
    _dio = Dio(BaseOptions(
      baseUrl: ApiConfig.baseUrl,
      connectTimeout: ApiConfig.connectTimeout,
      receiveTimeout: ApiConfig.receiveTimeout,
      headers: {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
      },
      validateStatus: (status) {
        return status != null && status < 500;
      },
    ));
    
    _dio.interceptors.add(InterceptorsWrapper(
      onRequest: (options, handler) async {
        try {
          // Limpiar headers null
          options.headers.removeWhere((key, value) => value == null);
          
          // Limpiar datos null del body antes de enviar
          if (options.data != null) {
            if (options.data is Map) {
              try {
                final cleanedData = _removeNullValues(options.data as Map<String, dynamic>);
                // Asegurar que el mapa no esté vacío después de limpiar
                if (cleanedData.isNotEmpty) {
                  options.data = cleanedData;
                }
                // Verificar que no haya nulls en los valores
                final hasNulls = cleanedData.values.any((v) => v == null);
                if (hasNulls) {
                  developer.log('WARNING: Se encontraron valores null en los datos después de limpiar', name: 'ApiService');
                }
              } catch (e) {
                developer.log('Error al limpiar datos del request: $e', name: 'ApiService', error: e);
                // Continuar con los datos originales si hay error
              }
            } else if (options.data is List) {
              // Limpiar nulls de listas
              try {
                final list = options.data as List;
                options.data = list.where((item) => item != null).toList();
              } catch (e) {
                developer.log('Error al limpiar lista del request: $e', name: 'ApiService', error: e);
              }
            }
          }
          
          // Asegurar que Content-Type esté configurado correctamente para POST/PUT/PATCH
          if (options.data != null && 
              (options.method == 'POST' || options.method == 'PUT' || options.method == 'PATCH') &&
              options.headers['Content-Type'] == null) {
            options.headers['Content-Type'] = 'application/json';
          }
          
          final prefs = await SharedPreferences.getInstance();
          final token = prefs.getString('auth_token');
          if (token != null && token.isNotEmpty) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          
          // Asegurar que el endpoint de transacciones siempre tenga source=onchain
          if (options.path.contains('/transactions') || options.path.endsWith('/transactions')) {
            developer.log('🔍 Interceptor: Found transactions endpoint', name: 'ApiService');
            developer.log('🔍 Interceptor: Path: ${options.path}', name: 'ApiService');
            developer.log('🔍 Interceptor: Initial query params: ${options.queryParameters}', name: 'ApiService');
            
            if (options.queryParameters.isEmpty || !options.queryParameters.containsKey('source')) {
              options.queryParameters['source'] = 'onchain';
              developer.log('🔧 Added source=onchain to transactions endpoint', name: 'ApiService');
            } else if (options.queryParameters['source'] != 'onchain') {
              developer.log('⚠️ WARNING: source parameter is not onchain: ${options.queryParameters['source']}', name: 'ApiService');
              options.queryParameters['source'] = 'onchain';
              developer.log('🔧 Forced source=onchain in transactions endpoint', name: 'ApiService');
            }
            
            // Construir URL final para verificar
            final queryString = options.queryParameters.entries
                .map((e) => '${Uri.encodeComponent(e.key)}=${Uri.encodeComponent(e.value.toString())}')
                .join('&');
            final finalUrl = '${options.baseUrl}${options.path}${queryString.isNotEmpty ? '?$queryString' : ''}';
            developer.log('📡 Final URL after interceptor: $finalUrl', name: 'ApiService');
            developer.log('📡 Final query params for transactions: ${options.queryParameters}', name: 'ApiService');
          }

        } catch (e) {
          developer.log('Error al procesar request: $e', name: 'ApiService', error: e);
          // Continuar con la petición aunque haya error al obtener el token
        }
        return handler.next(options);
      },
      onError: (error, handler) {
        try {
          if (error.response?.statusCode == 401) {
            _clearAuth();
          }
        } catch (e) {
          developer.log('Error al limpiar auth: $e', name: 'ApiService', error: e);
          // Continuar con el manejo del error aunque haya fallado la limpieza
        }
        return handler.next(error);
      },
    ));
  }
  
  Future<void> _clearAuth() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('auth_token');
    await prefs.remove('user_data');
  }
  
  // Método público para limpiar autenticación (usado por ConnectivityService)
  Future<void> clearAuth() async {
    await _clearAuth();
  }
  
  // Función para limpiar valores null de los datos antes de enviarlos
  // Evita enviar valores null que pueden causar errores en el servidor
  Map<String, dynamic> _removeNullValues(Map<String, dynamic> data) {
    final cleaned = <String, dynamic>{};
    data.forEach((key, value) {
      // Solo eliminar si es null, no si es string vacío u otros valores
      if (value != null) {
        if (value is Map) {
          cleaned[key] = _removeNullValues(value as Map<String, dynamic>);
        } else if (value is List) {
          // Mantener listas aunque estén vacías, pero limpiar nulls dentro
          cleaned[key] = value.map((item) {
            if (item is Map) {
              return _removeNullValues(item as Map<String, dynamic>);
            }
            return item;
          }).toList();
        } else {
          // Asegurar que no se envíen valores que puedan causar problemas
          // Convertir tipos problemáticos a strings si es necesario
          cleaned[key] = value;
        }
      }
    });
    return cleaned;
  }
  
  // ==================== AUTENTICACIÓN ====================
  
  /// Registra un nuevo usuario
  /// 
  /// Requiere: email, password, firstName, lastName
  Future<Response> register({
    required String email,
    required String password,
    required String firstName,
    required String lastName,
  }) async {
    // Validar campos requeridos
    if (email.isEmpty || password.isEmpty || firstName.isEmpty || lastName.isEmpty) {
      throw DioException(
        requestOptions: RequestOptions(path: ApiConfig.authRegister),
        error: 'Email, contraseña, nombre y apellido son requeridos',
      );
    }
    
    // Preparar datos asegurándonos de que no haya nulls ni strings vacíos después de trim
    final emailTrimmed = email.trim();
    final firstNameTrimmed = firstName.trim();
    final lastNameTrimmed = lastName.trim();
    
    if (emailTrimmed.isEmpty || firstNameTrimmed.isEmpty || lastNameTrimmed.isEmpty) {
      throw DioException(
        requestOptions: RequestOptions(path: ApiConfig.authRegister),
        error: 'Email, nombre y apellido no pueden estar vacíos',
      );
    }
    
    // Crear mapa limpio sin nulls
    final data = <String, dynamic>{
      'email': emailTrimmed,
      'password': password,
      'firstName': firstNameTrimmed,
      'lastName': lastNameTrimmed,
    };
    
    // Limpiar nulls explícitamente antes de enviar
    final cleanedData = _removeNullValues(data);
    
    developer.log('Register request to: ${ApiConfig.baseUrl}${ApiConfig.authRegister}', name: 'ApiService');
    developer.log('Register data (cleaned): $cleanedData', name: 'ApiService');
    
    try {
      final response = await _dio.post(
        ApiConfig.authRegister,
        data: cleanedData,
        options: Options(
          validateStatus: (status) => status != null && status < 500,
        ),
      );
      
      developer.log('Register response status: ${response.statusCode}', name: 'ApiService');
      developer.log('Register response data: ${response.data}', name: 'ApiService');
      
      return response;
    } catch (e) {
      developer.log('Register error: $e', name: 'ApiService', error: e);
      if (e is DioException) {
        developer.log('DioException type: ${e.type}', name: 'ApiService');
        developer.log('DioException response: ${e.response?.data}', name: 'ApiService');
        developer.log('DioException statusCode: ${e.response?.statusCode}', name: 'ApiService');
        
        if (e.type == DioExceptionType.connectionError) {
          developer.log('ERROR DE CONEXIÓN:', name: 'ApiService');
          developer.log('  - Verifica que el servidor esté corriendo en: ${ApiConfig.baseUrl}', name: 'ApiService');
          developer.log('  - Para web, el servidor debe tener CORS habilitado', name: 'ApiService');
          developer.log('  - Prueba abrir en el navegador: ${ApiConfig.baseUrl}/auth/register', name: 'ApiService');
        }
      }
      rethrow;
    }
  }
  
  Future<Response> login(String email, String password) async {
    // Validar que email y password no sean null o vacíos
    if (email.isEmpty || password.isEmpty) {
      throw DioException(
        requestOptions: RequestOptions(path: ApiConfig.authLogin),
        error: 'Email y contraseña son requeridos',
      );
    }
    
    final emailTrimmed = email.trim();
    if (emailTrimmed.isEmpty) {
      throw DioException(
        requestOptions: RequestOptions(path: ApiConfig.authLogin),
        error: 'Email no puede estar vacío',
      );
    }
    
    // Crear mapa limpio sin nulls
    final data = <String, dynamic>{
      'email': emailTrimmed,
      'password': password,
    };
    
    // Limpiar nulls explícitamente
    final cleanedData = _removeNullValues(data);
    
    return await _dio.post(
      ApiConfig.authLogin,
      data: cleanedData,
      options: Options(
        validateStatus: (status) => status != null && status < 500,
      ),
    );
  }
  
  // User & Wallet
  Future<Response> getMe() async {
    return await _dio.get(ApiConfig.apiMe);
  }
  
  Future<Response> getWallet() async {
    return await _dio.get(ApiConfig.apiWallet);
  }
  
  Future<Response> getBalance() async {
    return await _dio.get(ApiConfig.apiBalance);
  }
  
  /// Actualiza el perfil del usuario
  Future<Response> updateProfile({
    String? bankAccountNumber,
    String? bankEntity,
  }) async {
    final data = _removeNullValues({
      'bankAccountNumber': bankAccountNumber,
      'bankEntity': bankEntity,
    });
    return await _dio.put(ApiConfig.apiMe, data: data);
  }
  
  /// Cambia la contraseña del usuario
  Future<Response> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final data = _removeNullValues({
      'currentPassword': currentPassword,
      'newPassword': newPassword,
    });
    return await _dio.post(ApiConfig.apiMeChangePassword, data: data);
  }
  
  // Transactions
  // source siempre debe ser 'onchain' según los requerimientos - FORZADO
  Future<Response> getTransactions({
    String? source, // Ignorado - siempre será 'onchain'
    int? limit,
    String? status,
    String? direction,
    String? fingerprint,
  }) async {
    // FORZAR source=onchain SIEMPRE, sin excepciones
    const forcedSource = 'onchain';
    
    final queryParams = <String, dynamic>{
      'source': forcedSource, // SIEMPRE onchain, sin excepciones
    };
    if (limit != null) queryParams['limit'] = limit;
    if (status != null) queryParams['status'] = status;
    if (direction != null) queryParams['direction'] = direction;
    if (fingerprint != null) queryParams['fingerprint'] = fingerprint;
    
    // Construir la URL completa para verificar
    final queryString = queryParams.entries
        .map((e) => '${Uri.encodeComponent(e.key)}=${Uri.encodeComponent(e.value.toString())}')
        .join('&');
    final fullUrl = '${ApiConfig.baseUrl}${ApiConfig.apiTransactions}?$queryString';
    
    developer.log('📡 ========== TRANSACTIONS REQUEST ==========', name: 'ApiService');
    developer.log('📡 Calling transactions endpoint: ${ApiConfig.apiTransactions}', name: 'ApiService');
    developer.log('📡 FORCED source parameter: $forcedSource', name: 'ApiService');
    developer.log('📡 Query params: $queryParams', name: 'ApiService');
    developer.log('📡 Full URL: $fullUrl', name: 'ApiService');
    developer.log('📡 ==========================================', name: 'ApiService');
    
    try {
      final response = await _dio.get(
        ApiConfig.apiTransactions, 
        queryParameters: queryParams,
        options: Options(
          // Asegurar que los query params se envíen
          followRedirects: true,
          validateStatus: (status) => status != null && status < 500,
        ),
      );
      developer.log('✅ ========== TRANSACTIONS RESPONSE ==========', name: 'ApiService');
      developer.log('✅ Transactions response status: ${response.statusCode}', name: 'ApiService');
      developer.log('✅ Transactions response data type: ${response.data.runtimeType}', name: 'ApiService');
      developer.log('✅ Transactions response data: ${response.data}', name: 'ApiService');
      
      // Verificar que el source en la respuesta sea 'onchain'
      if (response.data is Map) {
        final responseData = response.data as Map<String, dynamic>;
        if (responseData['source'] != null) {
          developer.log('📡 Response source: ${responseData['source']}', name: 'ApiService');
          if (responseData['source'] != 'onchain') {
            developer.log('❌ ERROR: Response source is not onchain! Got: ${responseData['source']}', name: 'ApiService');
            developer.log('❌ This means the server did not receive source=onchain parameter', name: 'ApiService');
            developer.log('❌ Request URL should have been: $fullUrl', name: 'ApiService');
          } else {
            developer.log('✅ Response source is correct: onchain', name: 'ApiService');
          }
        } else {
          developer.log('❌ ERROR: Response does not contain source field', name: 'ApiService');
          developer.log('❌ This usually means the server used default source (db) instead of onchain', name: 'ApiService');
          developer.log('❌ Request URL should have been: $fullUrl', name: 'ApiService');
        }
        
        // Verificar items
        final itemsCount = (responseData['items'] as List?)?.length ?? 0;
        developer.log('📊 Items count in response: $itemsCount', name: 'ApiService');
        if (itemsCount == 0) {
          if (responseData['source'] == null || responseData['source'] != 'onchain') {
            developer.log('❌ ERROR: No items returned and source is not onchain!', name: 'ApiService');
            developer.log('❌ The source=onchain parameter was NOT received by the server', name: 'ApiService');
            developer.log('❌ Expected URL: $fullUrl', name: 'ApiService');
          } else {
            developer.log('ℹ️ No items returned, but source is onchain (user may have no transactions)', name: 'ApiService');
          }
        } else {
          developer.log('✅ Items found: $itemsCount transactions', name: 'ApiService');
        }
      }
      developer.log('✅ ==========================================', name: 'ApiService');
      
      return response;
    } catch (e) {
      developer.log('❌ Error calling transactions endpoint: $e', name: 'ApiService', error: e);
      rethrow;
    }
  }
  
  /// Envía USDT desde tu wallet a otra dirección TRON
  /// 
  /// Opcionalmente puedes pasar un idempotencyKey para prevenir duplicados
  Future<Response> sendUSDT(String to, String amount, {String? idempotencyKey}) async {
    final headers = <String, dynamic>{};
    if (idempotencyKey != null && idempotencyKey.isNotEmpty) {
      headers['Idempotency-Key'] = idempotencyKey;
    }
    
    final data = _removeNullValues({
      'to': to,
      'amount': amount,
    });
    
    return await _dio.post(
      ApiConfig.apiSend,
      data: data,
      options: Options(headers: headers),
    );
  }
  
  // Staking
  Future<Response> getStakes() async {
    return await _dio.get(ApiConfig.apiStakes);
  }
  
  /// Crea un nuevo stake
  /// 
  /// El dailyRateBp viene del backend, no se envía desde el cliente
  Future<Response> createStake(double amountUsdt) async {
    // Validar que el monto sea válido
    if (amountUsdt <= 0) {
      throw DioException(
        requestOptions: RequestOptions(path: ApiConfig.apiStakes),
        error: 'El monto debe ser mayor a 0',
      );
    }
    
    final data = _removeNullValues({
      'amountUsdt': amountUsdt,
    });
    
    developer.log('📤 Creating stake with amount: $amountUsdt', name: 'ApiService');
    developer.log('📤 Endpoint: ${ApiConfig.apiStakes}', name: 'ApiService');
    developer.log('📤 Data: $data', name: 'ApiService');
    
    try {
      final response = await _dio.post(
        ApiConfig.apiStakes, 
        data: data,
        options: Options(
          validateStatus: (status) => status != null && status < 500,
        ),
      );
      
      developer.log('✅ Create stake response status: ${response.statusCode}', name: 'ApiService');
      developer.log('✅ Create stake response data: ${response.data}', name: 'ApiService');
      
      // Validar que la respuesta sea exitosa
      if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
        return response;
      } else {
        // Extraer mensaje de error de la respuesta
        String errorMessage = 'Error al crear el stake';
        if (response.data != null) {
          if (response.data is Map) {
            final errorData = response.data as Map<String, dynamic>;
            errorMessage = errorData['error'] ?? 
                          errorData['message'] ?? 
                          errorData['msg'] ?? 
                          errorMessage;
          } else if (response.data is String) {
            errorMessage = response.data as String;
          }
        }
        
        throw DioException(
          requestOptions: response.requestOptions,
          response: response,
          error: errorMessage,
        );
      }
    } catch (e) {
      developer.log('❌ Error creating stake: $e', name: 'ApiService', error: e);
      if (e is DioException) {
        developer.log('❌ DioException type: ${e.type}', name: 'ApiService');
        developer.log('❌ DioException response: ${e.response?.data}', name: 'ApiService');
        developer.log('❌ DioException statusCode: ${e.response?.statusCode}', name: 'ApiService');
        
        // Mejorar el mensaje de error si hay respuesta del servidor
        if (e.response != null && e.response!.data != null) {
          final errorData = e.response!.data;
          String errorMessage = 'Error al crear el stake';
          
          if (errorData is Map) {
            errorMessage = errorData['error'] ?? 
                          errorData['message'] ?? 
                          errorData['msg'] ?? 
                          errorMessage;
          } else if (errorData is String) {
            errorMessage = errorData;
          }
          
          throw DioException(
            requestOptions: e.requestOptions,
            response: e.response,
            error: errorMessage,
          );
        }
      }
      rethrow;
    }
  }
  
  /// Cierra un stake y recibe principal + recompensas
  Future<Response> closeStake(String stakeId) async {
    return await _dio.post(ApiConfig.stakeClose(stakeId));
  }
  
  // ==================== NOTICIAS (SOLO LECTURA PARA USUARIOS) ====================
  
  /// Obtiene todas las noticias (solo lectura para usuarios)
  Future<Response> getNews({int? limit, String? category}) async {
    final queryParams = <String, dynamic>{};
    if (limit != null) queryParams['limit'] = limit;
    if (category != null) queryParams['category'] = category;
    
    return await _dio.get(ApiConfig.apiNews, queryParameters: queryParams);
  }
  
  /// Obtiene todas las categorías disponibles de noticias
  Future<Response> getNewsCategories() async {
    return await _dio.get(ApiConfig.apiNewsCategories);
  }
  
  // Nota: Los métodos createNews, updateNews, deleteNews y getNewsById
  // requieren rol Admin y no están disponibles para usuarios normales
  
  // ==================== COMPRAS USDT/BS ====================
  
  /// Obtiene el precio actual de USDT en BS (Bolívares Soberanos)
  /// 
  /// El precio se calcula como Binance P2P + 0.10 BS adicionales
  Future<Response> getPurchasePrice() async {
    try {
      final response = await _dio.get(ApiConfig.apiPurchasesPrice);
      return response;
    } catch (e) {
      developer.log('Error al obtener precio de compra: $e', name: 'ApiService', error: e);
      if (e is DioException && e.type == DioExceptionType.connectionError) {
        developer.log('ERROR DE CONEXIÓN al obtener precio:', name: 'ApiService');
        developer.log('  - Verifica que el servidor esté corriendo en: ${ApiConfig.baseUrl}', name: 'ApiService');
        developer.log('  - Endpoint: ${ApiConfig.apiPurchasesPrice}', name: 'ApiService');
      }
      rethrow;
    }
  }
  
  /// Crea una nueva solicitud de compra de USDT
  /// 
  /// Requiere: amountUsdt (cantidad de USDT a comprar)
  Future<Response> createPurchase(double amountUsdt) async {
    final data = _removeNullValues({
      'amountUsdt': amountUsdt,
    });
    
    developer.log('📤 Creating purchase with amount: $amountUsdt', name: 'ApiService');
    developer.log('📤 Endpoint: ${ApiConfig.apiPurchases}', name: 'ApiService');
    developer.log('📤 Data: $data', name: 'ApiService');
    
    try {
      final response = await _dio.post(ApiConfig.apiPurchases, data: data);
      developer.log('✅ Create purchase response status: ${response.statusCode}', name: 'ApiService');
      developer.log('✅ Create purchase response data: ${response.data}', name: 'ApiService');
      return response;
    } catch (e) {
      developer.log('❌ Error creating purchase: $e', name: 'ApiService', error: e);
      rethrow;
    }
  }
  
  /// Obtiene la URL del código QR estático para realizar el pago
  Future<Response> getPurchaseQr() async {
    return await _dio.get(ApiConfig.apiPurchasesQr);
  }
  
  /// Obtiene todas las compras del usuario
  /// 
  /// Query params opcionales: status (pending, waiting_payment, completed, rejected)
  Future<Response> getMyPurchases({String? status}) async {
    final queryParams = <String, dynamic>{};
    if (status != null) queryParams['status'] = status;
    
    return await _dio.get(ApiConfig.apiPurchasesMe, queryParameters: queryParams);
  }
  
  /// Obtiene los detalles de una compra específica del usuario
  Future<Response> getPurchaseById(String purchaseId) async {
    return await _dio.get(ApiConfig.apiPurchasesMeById(purchaseId));
  }
  
  // ==================== RETIROS USDT/BS ====================
  
  /// Obtiene el precio actual de venta de USDT en BS (Bolivianos)
  /// 
  /// El precio se calcula como Binance P2P - 0.10 BS (o similar)
  Future<Response> getWithdrawalPrice() async {
    try {
      final response = await _dio.get(ApiConfig.apiWithdrawalsPrice);
      return response;
    } catch (e) {
      developer.log('Error al obtener precio de retiro: $e', name: 'ApiService', error: e);
      rethrow;
    }
  }
  
  /// Crea una nueva solicitud de retiro de USDT
  /// 
  /// Requiere: amountUsdt (cantidad de USDT a retirar)
  /// El usuario debe tener perfil completado (bankAccountNumber y bankEntity)
  Future<Response> createWithdrawal(double amountUsdt) async {
    final data = _removeNullValues({
      'amountUsdt': amountUsdt,
    });
    return await _dio.post(ApiConfig.apiWithdrawals, data: data);
  }
  
  /// Obtiene todos los retiros del usuario
  /// 
  /// Query params opcionales: status (pending, processing, completed, rejected)
  Future<Response> getMyWithdrawals({String? status}) async {
    final queryParams = <String, dynamic>{};
    if (status != null) queryParams['status'] = status;
    
    return await _dio.get(ApiConfig.apiWithdrawalsMe, queryParameters: queryParams);
  }
  
  /// Obtiene los detalles de un retiro específico del usuario
  Future<Response> getWithdrawalById(String withdrawalId) async {
    return await _dio.get(ApiConfig.apiWithdrawalsMeById(withdrawalId));
  }
  
  // ==================== PRECIOS BINANCE P2P (PÚBLICO - NO REQUIERE TOKEN) ====================
  
  /// Obtiene el precio promedio de compra de USDT en Binance P2P
  /// 
  /// Endpoint público - No requiere autenticación
  /// El endpoint /api/p2p/usdt/buy/avg puede no requerir query parameters
  Future<Response> getP2pBuyAvg() async {
    try {
      // Crear un cliente sin token para endpoints públicos
      final publicDio = Dio(BaseOptions(
        baseUrl: ApiConfig.baseUrl,
        connectTimeout: ApiConfig.connectTimeout,
        receiveTimeout: ApiConfig.receiveTimeout,
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
      ));
      
      developer.log('Calling P2P endpoint: ${ApiConfig.baseUrl}${ApiConfig.apiP2pUsdtBuyAvg}', name: 'ApiService');
      
      final response = await publicDio.get(
        ApiConfig.apiP2pUsdtBuyAvg,
      );
      
      developer.log('P2P endpoint response status: ${response.statusCode}', name: 'ApiService');
      developer.log('P2P endpoint response data: ${response.data}', name: 'ApiService');
      
      return response;
    } catch (e) {
      developer.log('Error calling P2P endpoint: $e', name: 'ApiService', error: e);
      rethrow;
    }
  }
  
  // ==================== EXCHANGE RATE (DEPRECATED - USAR getPurchasePrice) ====================
  
  /// @deprecated Usa getPurchasePrice() en su lugar
  /// Obtiene el precio actual de USDT en BS
  Future<Response> getExchangeRate() async {
    // Usar el nuevo endpoint de compras
    return await getPurchasePrice();
  }
}

