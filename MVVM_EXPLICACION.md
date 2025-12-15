# Explicación Detallada de MVVM en CuñaPay

Este documento explica cómo funciona el patrón **MVVM (Model-View-ViewModel)** en tu proyecto Flutter, con ejemplos reales de código.

## 📐 ¿Qué es MVVM?

MVVM es un patrón de arquitectura que separa la aplicación en tres capas principales:

```
┌─────────────────────────────────────────┐
│              VIEW (UI)                    │
│  - Pantallas y widgets                    │
│  - Solo muestra datos y captura eventos  │
└──────────────┬──────────────────────────┘
               │ Observa cambios
               ▼
┌─────────────────────────────────────────┐
│         VIEWMODEL (Lógica)              │
│  - Estado de la UI                      │
│  - Lógica de presentación               │
│  - Notifica cambios a la View          │
└──────────────┬──────────────────────────┘
               │ Usa
               ▼
┌─────────────────────────────────────────┐
│      REPOSITORY (Datos)                  │
│  - Acceso a API                          │
│  - Transformación de datos              │
│  - Manejo de errores                    │
└──────────────┬──────────────────────────┘
               │ Usa
               ▼
┌─────────────────────────────────────────┐
│           MODEL (Entidades)              │
│  - Estructura de datos                   │
│  - Serialización JSON                    │
└─────────────────────────────────────────┘
```

## 🏗️ Estructura de Carpetas en tu Proyecto

```
lib/
├── features/
│   ├── auth/
│   │   ├── models/
│   │   │   └── user_model.dart          # Modelo de usuario
│   │   ├── repositories/
│   │   │   └── auth_repository.dart     # Acceso a datos de autenticación
│   │   ├── viewmodels/
│   │   │   └── auth_viewmodel.dart      # Lógica de presentación
│   │   └── presentation/
│   │       ├── login_screen.dart         # View de login
│   │       └── register_screen.dart     # View de registro
│   │
│   └── wallet/
│       ├── models/
│       │   ├── balance_model.dart       # Modelo de balance
│       │   └── transaction_model.dart   # Modelo de transacción
│       ├── repositories/
│       │   └── wallet_repository.dart   # Acceso a datos de wallet
│       ├── viewmodels/
│       │   └── wallet_viewmodel.dart   # Lógica de wallet
│       └── presentation/
│           └── dashboard_screen.dart    # View del dashboard
│
└── core/
    ├── services/
    │   └── api_service.dart             # Servicio HTTP (usado por repositorios)
    └── providers/
        └── theme_provider.dart          # Providers que no son MVVM
```

## 🔄 Flujo de Datos Completo: Ejemplo de Login

Vamos a seguir el flujo completo desde que el usuario presiona el botón "Iniciar Sesión":

### 1. VIEW (LoginScreen) - Captura la Interacción

```dart
// lib/features/auth/presentation/login_screen.dart

class LoginScreen extends StatefulWidget {
  @override
  Widget build(BuildContext context) {
    // Obtiene el ViewModel usando Provider
    final authViewModel = Provider.of<AuthViewModel>(context);
    
    return Scaffold(
      body: ElevatedButton(
        // Cuando el usuario presiona el botón, llama al ViewModel
        onPressed: authViewModel.isLoading ? null : _handleLogin,
        child: authViewModel.isLoading
            ? CircularProgressIndicator()  // Muestra loading del ViewModel
            : Text('Iniciar Sesión'),
      ),
    );
  }
  
  Future<void> _handleLogin() async {
    // Llama al método del ViewModel (NO llama directamente a la API)
    final authViewModel = Provider.of<AuthViewModel>(context, listen: false);
    final success = await authViewModel.login(
      _emailController.text.trim(),
      _passwordController.text,
    );
    
    if (success) {
      context.go('/home');  // Navega si fue exitoso
    } else {
      // Muestra el error que viene del ViewModel
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(authViewModel.error ?? 'Error')),
      );
    }
  }
}
```

**Puntos clave:**
- ✅ La View NO llama directamente a `ApiService`
- ✅ La View solo llama métodos del ViewModel
- ✅ La View observa el estado del ViewModel (`isLoading`, `error`)

### 2. VIEWMODEL (AuthViewModel) - Procesa la Lógica

```dart
// lib/features/auth/viewmodels/auth_viewmodel.dart

class AuthViewModel extends ChangeNotifier {
  // Instancia del repositorio (NO del servicio directamente)
  final AuthRepository _repository = AuthRepository();
  
  // Estado privado
  bool _isLoading = false;
  String? _error;
  UserModel? _user;
  bool _isAuthenticated = false;
  
  // Getters públicos para la View
  bool get isLoading => _isLoading;
  String? get error => _error;
  UserModel? get user => _user;
  bool get isAuthenticated => _isAuthenticated;
  
  Future<bool> login(String email, String password) async {
    // 1. Actualiza el estado de carga
    _isLoading = true;
    _error = null;
    notifyListeners();  // Notifica a todas las Views que observan
    
    // 2. Llama al repositorio (NO al servicio directamente)
    final result = await _repository.login(email, password);
    
    // 3. Procesa el resultado
    _isLoading = false;
    
    if (result.success) {
      _isAuthenticated = true;
      _user = result.user;
      _error = null;
      notifyListeners();  // Notifica el cambio
      return true;
    } else {
      _error = result.error;
      notifyListeners();  // Notifica el error
      return false;
    }
  }
}
```

**Puntos clave:**
- ✅ El ViewModel NO conoce cómo se hace la llamada HTTP
- ✅ El ViewModel solo llama al repositorio
- ✅ El ViewModel maneja el estado de la UI (`isLoading`, `error`)
- ✅ `notifyListeners()` actualiza automáticamente todas las Views

### 3. REPOSITORY (AuthRepository) - Accede a los Datos

```dart
// lib/features/auth/repositories/auth_repository.dart

class AuthRepository {
  // Usa el servicio de API (que está en core/services)
  final ApiService _apiService = ApiService();
  
  Future<AuthResult> login(String email, String password) async {
    try {
      // 1. Llama al servicio de API
      final response = await _apiService.login(email, password);
      
      // 2. Verifica la respuesta
      if (response.statusCode == 200) {
        final responseData = response.data;
        String? token = responseData['token'];
        Map<String, dynamic>? userData = responseData['user'];
        
        // 3. Guarda en almacenamiento local
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('auth_token', token);
        await prefs.setString('user_data', jsonEncode(userData));
        
        // 4. Transforma los datos a un Model
        final user = UserModel.fromJson(userData ?? {});
        
        // 5. Retorna un resultado tipado
        return AuthResult.success(token: token, user: user);
      } else {
        // Maneja errores
        return AuthResult.error('Error al iniciar sesión');
      }
    } catch (e) {
      // Maneja excepciones
      return AuthResult.error('Error de conexión: ${e.toString()}');
    }
  }
}
```

**Puntos clave:**
- ✅ El Repository SÍ conoce cómo se hace la llamada HTTP
- ✅ El Repository transforma datos JSON a Models
- ✅ El Repository maneja almacenamiento local
- ✅ El Repository retorna objetos tipados, no datos crudos

### 4. MODEL (UserModel) - Estructura de Datos

```dart
// lib/features/auth/models/user_model.dart

class UserModel {
  final String id;
  final String email;
  final String? firstName;
  final String? lastName;
  
  UserModel({
    required this.id,
    required this.email,
    this.firstName,
    this.lastName,
  });
  
  // Convierte JSON a Model
  factory UserModel.fromJson(Map<String, dynamic> json) {
    return UserModel(
      id: json['id']?.toString() ?? '',
      email: json['email'] ?? '',
      firstName: json['firstName'],
      lastName: json['lastName'],
    );
  }
  
  // Convierte Model a JSON
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'email': email,
      if (firstName != null) 'firstName': firstName,
      if (lastName != null) 'lastName': lastName,
    };
  }
}
```

**Puntos clave:**
- ✅ El Model es una clase simple con datos
- ✅ Tiene métodos para serialización (`fromJson`, `toJson`)
- ✅ Es inmutable (no cambia después de crearse)

## 📊 Diagrama de Flujo Completo

```
Usuario presiona "Iniciar Sesión"
         │
         ▼
┌─────────────────────┐
│   LoginScreen       │  ← VIEW
│   (UI)              │
└──────────┬──────────┘
           │
           │ authViewModel.login(email, password)
           ▼
┌─────────────────────┐
│  AuthViewModel      │  ← VIEWMODEL
│  - _isLoading=true  │
│  - notifyListeners()│
└──────────┬──────────┘
           │
           │ _repository.login(email, password)
           ▼
┌─────────────────────┐
│  AuthRepository     │  ← REPOSITORY
│  - Llama ApiService │
│  - Guarda en Prefs  │
└──────────┬──────────┘
           │
           │ _apiService.login()
           ▼
┌─────────────────────┐
│  ApiService         │  ← SERVICIO (core)
│  - HTTP Request     │
└──────────┬──────────┘
           │
           │ Response JSON
           ▼
┌─────────────────────┐
│  AuthRepository     │
│  - UserModel.fromJson│
│  - AuthResult       │
└──────────┬──────────┘
           │
           │ AuthResult.success(user)
           ▼
┌─────────────────────┐
│  AuthViewModel      │
│  - _user = user     │
│  - _isLoading=false │
│  - notifyListeners()│
└──────────┬──────────┘
           │
           │ UI se actualiza automáticamente
           ▼
┌─────────────────────┐
│   LoginScreen       │
│   - Muestra éxito   │
│   - Navega a /home  │
└─────────────────────┘
```

## 🎯 Ejemplo Real: Dashboard con Balance

Veamos cómo funciona el Dashboard que muestra el balance:

### View (DashboardScreen)

```dart
// lib/features/wallet/presentation/dashboard_screen.dart

class DashboardScreen extends StatefulWidget {
  @override
  void initState() {
    super.initState();
    // Al iniciar, carga los datos usando el ViewModel
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final walletViewModel = Provider.of<WalletViewModel>(context, listen: false);
      walletViewModel.loadBalance();
      walletViewModel.loadTransactions(limit: 20);
    });
  }
  
  @override
  Widget build(BuildContext context) {
    // Observa el ViewModel (se actualiza automáticamente)
    final walletViewModel = Provider.of<WalletViewModel>(context);
    final isLoading = walletViewModel.isLoading;
    
    return Scaffold(
      body: isLoading
          ? DashboardSkeleton()  // Muestra skeleton mientras carga
          : RefreshIndicator(
              onRefresh: () async {
                // Al hacer pull-to-refresh, recarga datos
                final walletViewModel = Provider.of<WalletViewModel>(context, listen: false);
                await walletViewModel.refresh();
              },
              child: CustomScrollView(
                slivers: [
                  // Muestra el balance del ViewModel
                  SliverToBoxAdapter(
                    child: Text(
                      '${walletViewModel.balance?.available ?? 0.0} USDT',
                    ),
                  ),
                  // Muestra las transacciones del ViewModel
                  SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (context, index) {
                        final tx = walletViewModel.transactions[index];
                        return TransactionItem(transaction: tx);
                      },
                      childCount: walletViewModel.transactions.length,
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}
```

### ViewModel (WalletViewModel)

```dart
// lib/features/wallet/viewmodels/wallet_viewmodel.dart

class WalletViewModel extends ChangeNotifier {
  final WalletRepository _repository = WalletRepository();
  
  BalanceModel? _balance;
  List<TransactionModel> _transactions = [];
  bool _isLoadingBalance = false;
  bool _isLoadingTransactions = false;
  
  // Getters
  BalanceModel? get balance => _balance;
  List<TransactionModel> get transactions => _transactions;
  bool get isLoading => _isLoadingBalance || _isLoadingTransactions;
  
  Future<void> loadBalance() async {
    _isLoadingBalance = true;
    notifyListeners();
    
    try {
      // Llama al repositorio
      _balance = await _repository.getBalance();
    } catch (e) {
      // Maneja errores
    } finally {
      _isLoadingBalance = false;
      notifyListeners();  // Actualiza la UI
    }
  }
  
  Future<void> loadTransactions({int? limit}) async {
    _isLoadingTransactions = true;
    notifyListeners();
    
    try {
      // Llama al repositorio
      _transactions = await _repository.getTransactions(limit: limit);
    } catch (e) {
      // Maneja errores
    } finally {
      _isLoadingTransactions = false;
      notifyListeners();  // Actualiza la UI
    }
  }
  
  Future<void> refresh() async {
    // Recarga todos los datos
    await Future.wait([
      loadBalance(),
      loadTransactions(),
    ]);
  }
}
```

### Repository (WalletRepository)

```dart
// lib/features/wallet/repositories/wallet_repository.dart

class WalletRepository {
  final ApiService _apiService = ApiService();
  
  Future<BalanceModel?> getBalance() async {
    try {
      // Llama a la API
      final response = await _apiService.getBalance();
      
      if (response.data is Map) {
        // Transforma JSON a Model
        return BalanceModel.fromJson(response.data);
      }
      return null;
    } catch (e) {
      // Maneja errores
      return null;
    }
  }
  
  Future<List<TransactionModel>> getTransactions({
    int? limit,
    String? status,
    String? direction,
  }) async {
    try {
      // Llama a la API
      final response = await _apiService.getTransactions(
        source: 'onchain',
        limit: limit,
        status: status,
        direction: direction,
      );
      
      if (response.data is Map) {
        final data = response.data as Map<String, dynamic>;
        final items = data['items'] as List?;
        
        if (items != null) {
          // Transforma cada item JSON a TransactionModel
          return items
              .map((item) => TransactionModel.fromJson(item as Map<String, dynamic>))
              .toList();
        }
      }
      return [];
    } catch (e) {
      return [];
    }
  }
}
```

## 🔑 Conceptos Clave

### 1. Separación de Responsabilidades

| Capa | Responsabilidad | NO debe hacer |
|------|----------------|---------------|
| **View** | Mostrar UI, capturar eventos | Llamar a API, lógica de negocio |
| **ViewModel** | Estado UI, lógica de presentación | Llamar a API directamente, mostrar UI |
| **Repository** | Acceso a datos, transformación | Manejar estado de UI, mostrar errores |
| **Model** | Estructura de datos | Lógica de negocio, acceso a datos |

### 2. Flujo de Datos Unidireccional

```
View → ViewModel → Repository → API
  ↑                                  │
  └────────── notifyListeners() ──────┘
```

- Los datos fluyen **hacia abajo** (View → ViewModel → Repository)
- Las actualizaciones fluyen **hacia arriba** (Repository → ViewModel → View)

### 3. Provider y ChangeNotifier

```dart
// En main.dart - Registra los ViewModels
MultiProvider(
  providers: [
    ChangeNotifierProvider(create: (_) => AuthViewModel()),
    ChangeNotifierProvider(create: (_) => WalletViewModel()),
  ],
  child: MaterialApp.router(...),
)

// En una View - Observa cambios
final viewModel = Provider.of<AuthViewModel>(context);  // Se actualiza automáticamente

// En el ViewModel - Notifica cambios
notifyListeners();  // Todas las Views que observan se actualizan
```

### 4. Manejo de Estados

El ViewModel expone diferentes estados:

```dart
class WalletViewModel extends ChangeNotifier {
  // Estados
  bool _isLoading = false;        // ¿Está cargando?
  String? _error;                  // ¿Hay error?
  BalanceModel? _balance;          // Datos exitosos
  List<TransactionModel> _items;   // Lista de datos
  
  // La View puede mostrar diferentes UIs según el estado
  // if (isLoading) → CircularProgressIndicator
  // else if (error != null) → ErrorWidget
  // else → Mostrar datos
}
```

## 🎓 Buenas Prácticas

### ✅ DO (Hacer)

1. **View debe ser "tonta"**: Solo muestra datos y llama métodos del ViewModel
2. **ViewModel maneja estado**: Toda la lógica de estado va en el ViewModel
3. **Repository transforma datos**: Convierte JSON a Models
4. **Model es inmutable**: No cambia después de crearse
5. **Usa `notifyListeners()`**: Después de cambiar estado en ViewModel

### ❌ DON'T (No hacer)

1. **View NO llama a API**: `ApiService().getBalance()` ❌
2. **ViewModel NO muestra UI**: `ScaffoldMessenger.showSnackBar()` ❌
3. **Repository NO maneja UI**: No debe conocer nada de Flutter widgets ❌
4. **Model NO tiene lógica**: Solo datos y serialización ❌

## 📝 Resumen

1. **View (UI)**: Muestra datos del ViewModel, captura eventos del usuario
2. **ViewModel (Lógica)**: Maneja estado, llama a Repository, notifica cambios
3. **Repository (Datos)**: Llama a API, transforma JSON a Models, guarda en local
4. **Model (Estructura)**: Define cómo son los datos

**Flujo típico:**
```
Usuario interactúa → View llama ViewModel → ViewModel llama Repository 
→ Repository llama API → Repository transforma a Model 
→ Repository retorna a ViewModel → ViewModel actualiza estado 
→ ViewModel notifica → View se actualiza automáticamente
```

## 🔗 Archivos Relacionados

- **Models**: `lib/features/{feature}/models/`
- **Repositories**: `lib/features/{feature}/repositories/`
- **ViewModels**: `lib/features/{feature}/viewmodels/`
- **Views**: `lib/features/{feature}/presentation/`
- **Servicios**: `lib/core/services/` (usados por repositorios)

---

**¿Dudas?** Revisa los ejemplos en:
- `lib/features/auth/` - Ejemplo completo de autenticación
- `lib/features/wallet/` - Ejemplo completo de wallet

