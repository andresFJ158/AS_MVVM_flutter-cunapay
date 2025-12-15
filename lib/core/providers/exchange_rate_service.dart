import '../services/api_service.dart';
import '../theme/app_colors.dart';
import 'dart:developer' as developer;

/// Servicio para calcular el momento de compra basado en el tipo de cambio
/// 
/// Este servicio determina si es un buen momento para comprar USDT
/// basándose en umbrales configurables del tipo de cambio.
class ExchangeRateService {
  // Umbrales configurables para determinar el momento de compra
  // Estos valores pueden ajustarse según las necesidades del negocio
  static const double _lowThreshold = 10.0;  // Por debajo de este valor = VERDE (buen momento)
  static const double _highThreshold = 13.0; // Por encima de este valor = ROJO (mal momento)
  // Entre _lowThreshold y _highThreshold (inclusive) = AMARILLO (momento neutral)
  
  /// Obtiene el precio actual de USDT en BS (Bolívares Soberanos)
  /// 
  /// Para el módulo de noticias (índice de momento), usa el endpoint
  /// /api/p2p/usdt/buy/avg que retorna el precio promedio de Binance P2P
  /// 
  /// Retorna null si hay error de conexión o el formato de respuesta no es válido
  Future<double?> getCurrentExchangeRate() async {
    try {
      // Usar el endpoint de Binance P2P para el índice de momento en noticias
      final response = await ApiService().getP2pBuyAvg();
      
      developer.log('P2P Buy Avg Response Status: ${response.statusCode}', name: 'ExchangeRateService');
      developer.log('P2P Buy Avg Response Data: ${response.data}', name: 'ExchangeRateService');
      
      // Verificar que la respuesta sea exitosa
      if (response.statusCode != null && 
          response.statusCode! >= 200 && 
          response.statusCode! < 300 && 
          response.data != null) {
        final data = response.data;
        
        // El endpoint de Binance P2P puede retornar diferentes formatos
        if (data is Map) {
          // Buscar el precio en diferentes campos posibles
          final rate = data['price'] ?? 
                      data['avgPrice'] ??
                      data['averagePrice'] ??
                      data['avg'] ??
                      data['average'] ??
                      data['rate'] ?? 
                      data['exchangeRate'] ?? 
                      data['usdToBob'] ??
                      data['usdToBs'] ??
                      data['value'] ??
                      data['data'];
          
          developer.log('Found rate value: $rate', name: 'ExchangeRateService');
          
          if (rate != null) {
            // Si rate es un Map, buscar dentro de él
            if (rate is Map) {
              final nestedRate = rate['price'] ?? 
                                rate['avgPrice'] ?? 
                                rate['value'] ??
                                rate['avg'];
              if (nestedRate != null) {
                final parsedRate = double.tryParse(nestedRate.toString());
                if (parsedRate != null && parsedRate > 0) {
                  developer.log('Parsed nested rate: $parsedRate', name: 'ExchangeRateService');
                  return parsedRate;
                }
              }
            } else {
              final parsedRate = double.tryParse(rate.toString());
              if (parsedRate != null && parsedRate > 0) {
                developer.log('Parsed rate: $parsedRate', name: 'ExchangeRateService');
                return parsedRate;
              }
            }
          }
          
          // Si no se encontró en los campos comunes, buscar en cualquier campo numérico
          for (var value in data.values) {
            if (value is num && value > 0 && value < 1000) {
              // Valores razonables para tipo de cambio (entre 0 y 1000)
              developer.log('Found numeric value in data: $value', name: 'ExchangeRateService');
              return value.toDouble();
            }
          }
        } else if (data is num && data > 0) {
          developer.log('Data is num: $data', name: 'ExchangeRateService');
          return data.toDouble();
        } else if (data is String) {
          // Si viene como string, intentar parsearlo
          final parsedRate = double.tryParse(data);
          if (parsedRate != null && parsedRate > 0) {
            developer.log('Parsed string data: $parsedRate', name: 'ExchangeRateService');
            return parsedRate;
          }
        } else if (data is List && data.isNotEmpty) {
          // Si viene como lista, tomar el primer elemento
          final firstItem = data.first;
          if (firstItem is Map) {
            final rate = firstItem['price'] ?? firstItem['avgPrice'] ?? firstItem['value'];
            if (rate != null) {
              final parsedRate = double.tryParse(rate.toString());
              if (parsedRate != null && parsedRate > 0) {
                developer.log('Parsed rate from list: $parsedRate', name: 'ExchangeRateService');
                return parsedRate;
              }
            }
          } else if (firstItem is num && firstItem > 0) {
            developer.log('First item is num: $firstItem', name: 'ExchangeRateService');
            return firstItem.toDouble();
          }
        }
        
        developer.log('Could not parse rate from response data', name: 'ExchangeRateService');
      } else {
        developer.log('Response not successful: statusCode=${response.statusCode}, data=${response.data}', name: 'ExchangeRateService');
      }
      return null;
    } catch (e, stackTrace) {
      // Error de conexión o formato inválido
      developer.log('Error getting exchange rate: $e', name: 'ExchangeRateService', error: e, stackTrace: stackTrace);
      // Retornar null para que la UI pueda manejar el error apropiadamente
      return null;
    }
  }
  
  /// Determina el momento de compra basado en el tipo de cambio
  /// 
  /// Retorna:
  /// - 'green': Buen momento para comprar (tipo de cambio bajo)
  /// - 'yellow': Momento incierto (tipo de cambio intermedio)
  /// - 'red': Mal momento para comprar (tipo de cambio alto)
  /// - null: No se pudo determinar (error al obtener el precio)
  Future<BuyMoment?> getBuyMoment() async {
    final rate = await getCurrentExchangeRate();
    if (rate == null) return null;
    
    if (rate < _lowThreshold) {
      // Precio < 10: Buen momento (verde)
      return BuyMoment.green;
    } else if (rate >= _lowThreshold && rate <= _highThreshold) {
      // Precio entre 10 y 13 (inclusive): Momento neutral (amarillo)
      return BuyMoment.yellow;
    } else {
      // Precio > 13: Mal momento (rojo)
      return BuyMoment.red;
    }
  }
  
  /// Obtiene el mensaje descriptivo para el momento de compra
  String getBuyMomentMessage(BuyMoment moment) {
    switch (moment) {
      case BuyMoment.green:
        return 'Buen momento para comprar USDT';
      case BuyMoment.yellow:
        return 'Momento neutral';
      case BuyMoment.red:
        return 'Mal momento para comprar USDT';
    }
  }
  
  /// Obtiene el color asociado al momento de compra
  int getBuyMomentColor(BuyMoment moment) {
    switch (moment) {
      case BuyMoment.green:
        return AppColors.green.value; // Verde - Buen momento
      case BuyMoment.yellow:
        return AppColors.greyDark.value; // Gris oscuro - Mercado estable
      case BuyMoment.red:
        return AppColors.yellow.value; // Amarillo - Mal momento
    }
  }
  
  /// Obtiene el ícono asociado al momento de compra
  String getBuyMomentIcon(BuyMoment moment) {
    switch (moment) {
      case BuyMoment.green:
        return '↓'; // Flecha hacia abajo (precio bajo)
      case BuyMoment.yellow:
        return '↔'; // Flecha bidireccional (incierto)
      case BuyMoment.red:
        return '↑'; // Flecha hacia arriba (precio alto)
    }
  }
}

/// Enum que representa el momento de compra
enum BuyMoment {
  green,   // Buen momento
  yellow,  // Momento incierto
  red,     // Mal momento
}

