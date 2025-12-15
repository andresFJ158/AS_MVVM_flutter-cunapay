# Estructura MVVM - CuñaPay

Esta aplicación ha sido refactorizada para seguir el patrón de arquitectura **MVVM** (Model-View-ViewModel).

## Estructura de Carpetas

Cada feature sigue la siguiente estructura:

```
lib/features/{feature}/
├── models/          # Modelos de datos (entidades)
├── repositories/    # Lógica de acceso a datos (API, base de datos, etc.)
├── viewmodels/     # Lógica de presentación y estado de la UI
└── presentation/    # Views (pantallas y widgets de UI)
    └── views/      # (opcional) Si hay muchos widgets
```

## Componentes

### Models
Los modelos representan las entidades de datos de la aplicación. Son clases simples que contienen:
- Propiedades de datos
- Métodos `fromJson` y `toJson` para serialización
- Métodos `copyWith` para inmutabilidad

**Ejemplo:**
- `UserModel` - Representa un usuario
- `BalanceModel` - Representa el balance de la wallet
- `TransactionModel` - Representa una transacción

### Repositories
Los repositorios encapsulan toda la lógica de acceso a datos. Se comunican con:
- Servicios de API (`ApiService`)
- Base de datos local
- Almacenamiento local (`SharedPreferences`)
- Otros servicios externos

**Responsabilidades:**
- Realizar llamadas a la API
- Transformar datos de la API a modelos
- Manejar errores de red/datos
- Cachear datos si es necesario

**Ejemplo:**
- `AuthRepository` - Maneja autenticación (login, registro, logout)
- `WalletRepository` - Maneja operaciones de wallet (balance, transacciones)

### ViewModels
Los ViewModels manejan la lógica de presentación y el estado de la UI. Extienden `ChangeNotifier` para notificar cambios a las Views.

**Responsabilidades:**
- Exponer datos a las Views
- Manejar el estado de carga (`isLoading`)
- Manejar errores (`error`)
- Llamar a los repositorios para obtener/actualizar datos
- Transformar datos del modelo para la UI

**Ejemplo:**
- `AuthViewModel` - Estado de autenticación, login, registro
- `WalletViewModel` - Estado del balance y transacciones

### Views
Las Views son las pantallas y widgets de UI. Son **puras** y solo se encargan de:
- Mostrar datos del ViewModel
- Capturar interacciones del usuario
- Llamar a métodos del ViewModel
- Mostrar estados de carga y errores

**No deben:**
- Hacer llamadas directas a la API
- Contener lógica de negocio
- Manejar transformaciones complejas de datos

## Features Refactorizadas

### ✅ Auth (Completo)
- `UserModel` - Modelo de usuario
- `AuthRepository` - Repositorio de autenticación
- `AuthViewModel` - ViewModel de autenticación
- `LoginScreen` - View de login
- `RegisterScreen` - View de registro

### ✅ Wallet (Completo)
- `BalanceModel` - Modelo de balance
- `TransactionModel` - Modelo de transacción
- `WalletRepository` - Repositorio de wallet
- `WalletViewModel` - ViewModel de wallet
- `DashboardScreen` - View del dashboard (refactorizada)

### ✅ Profile (Parcial)
- Pantallas actualizadas para usar `AuthViewModel`
- Falta crear `ProfileRepository` y `ProfileViewModel` para operaciones de perfil

## Features Pendientes de Refactorizar

### ⏳ Home
- Actualmente solo es un contenedor de navegación
- Puede necesitar un `HomeViewModel` si se agrega lógica

### ⏳ News
- Crear `NewsModel`
- Crear `NewsRepository`
- Crear `NewsViewModel`
- Refactorizar `NewsListScreen` y `NewsDetailScreen`

### ⏳ Staking
- Crear `StakeModel`
- Crear `StakingRepository`
- Crear `StakingViewModel`
- Refactorizar `StakingScreen`

### ⏳ Transactions
- Ya existe `TransactionModel` (en wallet)
- Crear `TransactionsRepository` (o reutilizar `WalletRepository`)
- Crear `TransactionsViewModel`
- Refactorizar `TransactionsScreen` y `TransactionsFilterScreen`

## Uso en el Código

### En main.dart
```dart
MultiProvider(
  providers: [
    ChangeNotifierProvider(create: (_) => AuthViewModel()),
    ChangeNotifierProvider(create: (_) => WalletViewModel()),
    // ... otros ViewModels
  ],
  child: MaterialApp.router(...),
)
```

### En una View
```dart
class MyScreen extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final viewModel = Provider.of<MyViewModel>(context);
    
    return Scaffold(
      body: viewModel.isLoading
          ? CircularProgressIndicator()
          : ListView(
              children: viewModel.items.map((item) => ...).toList(),
            ),
    );
  }
}
```

### En un ViewModel
```dart
class MyViewModel extends ChangeNotifier {
  final MyRepository _repository = MyRepository();
  
  bool _isLoading = false;
  List<MyModel> _items = [];
  
  bool get isLoading => _isLoading;
  List<MyModel> get items => _items;
  
  Future<void> loadItems() async {
    _isLoading = true;
    notifyListeners();
    
    try {
      _items = await _repository.getItems();
    } catch (e) {
      // Manejar error
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }
}
```

## Beneficios de MVVM

1. **Separación de responsabilidades**: Cada capa tiene una responsabilidad clara
2. **Testabilidad**: Fácil de testear ViewModels y Repositories de forma aislada
3. **Mantenibilidad**: Código más organizado y fácil de mantener
4. **Reutilización**: Los repositorios pueden ser reutilizados por múltiples ViewModels
5. **Escalabilidad**: Fácil agregar nuevas features siguiendo el mismo patrón

## Migración de Provider a ViewModel

Si encuentras código que aún usa `AuthProvider`, reemplázalo por `AuthViewModel`:

**Antes:**
```dart
import '../../../core/providers/auth_provider.dart';
final authProvider = Provider.of<AuthProvider>(context);
```

**Después:**
```dart
import '../../auth/viewmodels/auth_viewmodel.dart';
final authViewModel = Provider.of<AuthViewModel>(context);
```

## Notas

- El `AuthProvider` original se mantiene en `lib/core/providers/` por compatibilidad temporal, pero **no debe usarse en código nuevo**
- Los servicios (`ApiService`, `BiometricService`, etc.) se mantienen en `lib/core/services/` y son usados por los repositorios
- Los ViewModels pueden usar múltiples repositorios si es necesario

