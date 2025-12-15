import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'dart:developer' as developer;
import '../../../core/services/api_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';

class DepositQrScreen extends StatefulWidget {
  final double amountUsdt;
  final double amountBs;
  final double exchangeRate;

  const DepositQrScreen({
    super.key,
    required this.amountUsdt,
    required this.amountBs,
    required this.exchangeRate,
  });

  @override
  State<DepositQrScreen> createState() => _DepositQrScreenState();
}

class _DepositQrScreenState extends State<DepositQrScreen> {
  String? _purchaseId;
  bool _isLoading = true;
  bool _isConfirming = false;

  @override
  void initState() {
    super.initState();
    _createPurchase();
  }

  Future<void> _createPurchase() async {
    try {
      final response = await ApiService().createPurchase(widget.amountUsdt);
      
      developer.log('📦 Create Purchase Response Status: ${response.statusCode}', name: 'DepositQrScreen');
      developer.log('📦 Create Purchase Response Data: ${response.data}', name: 'DepositQrScreen');
      developer.log('📦 Response Data Type: ${response.data.runtimeType}', name: 'DepositQrScreen');
      
      if (mounted) {
        // Verificar si la respuesta fue exitosa (status 200-299)
        final isSuccess = response.statusCode != null && 
                         response.statusCode! >= 200 && 
                         response.statusCode! < 300;
        
        if (isSuccess && response.data != null) {
          // Intentar obtener el ID de diferentes formatos posibles
          String? purchaseId;
          
          if (response.data is Map) {
            final data = response.data as Map<String, dynamic>;
            purchaseId = data['id']?.toString() ?? 
                       data['purchaseId']?.toString() ??
                       data['_id']?.toString() ??
                       data['purchase']?['id']?.toString() ??
                       data['purchase']?['purchaseId']?.toString();
          }
          
          developer.log('📦 Extracted Purchase ID: $purchaseId', name: 'DepositQrScreen');
          
          setState(() {
            _purchaseId = purchaseId;
            _isLoading = false;
          });
          
          // Si no se encontró el ID pero la respuesta fue exitosa, 
          // consideramos que la compra se creó correctamente
          if (_purchaseId == null) {
            developer.log('⚠️ No se encontró ID en la respuesta, pero el POST fue exitoso', name: 'DepositQrScreen');
            // Permitir continuar aunque no tengamos el ID
          }
        } else {
          // Si la respuesta no fue exitosa, mostrar error
          setState(() => _isLoading = false);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Error al crear la compra: ${response.statusMessage ?? "Error desconocido"}'),
              backgroundColor: AppColors.error,
            ),
          );
        }
      }
    } catch (e) {
      developer.log('❌ Error al crear la compra: $e', name: 'DepositQrScreen', error: e);
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error al crear la compra: $e'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    }
  }

  Future<void> _confirmPayment() async {
    // Si no hay purchaseId pero el POST fue exitoso, permitir confirmar
    // El purchaseId puede ser null si la API no lo retorna, pero la compra se creó
    if (_purchaseId == null && _isLoading) {
      // Si aún está cargando, esperar un momento
      await Future.delayed(const Duration(milliseconds: 500));
      if (_purchaseId == null && _isLoading) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Espera mientras se crea la compra...'),
              backgroundColor: AppColors.warning,
            ),
          );
        }
        return;
      }
    }

    setState(() => _isConfirming = true);
    
    developer.log('✅ Confirmando pago. Purchase ID: $_purchaseId', name: 'DepositQrScreen');

    try {
      // El createPurchase ya crea la compra, así que solo redirigimos
      // En un caso real, aquí se llamaría a un endpoint de confirmación
      // await ApiService().confirmPurchase(_purchaseId!);
      
      if (mounted) {
        // Mostrar notificación antes de navegar
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Pago confirmado. El administrador verificará el pago y recibirás el saldo en tu balance.',
            ),
            backgroundColor: AppColors.success,
            duration: Duration(seconds: 4),
            behavior: SnackBarBehavior.floating,
          ),
        );
        
        // Esperar un momento para que se muestre el mensaje
        await Future.delayed(const Duration(milliseconds: 500));
        
        if (mounted) {
          // Regresar al home usando pop en lugar de go para evitar errores
          Navigator.of(context).popUntil((route) => route.isFirst);
          if (mounted) {
            context.go('/home');
          }
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isConfirming = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error al confirmar el pago: ${e.toString()}'),
            backgroundColor: AppColors.error,
            duration: const Duration(seconds: 3),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDark ? AppColors.backgroundDark : AppColors.backgroundLight,
      appBar: AppBar(
        title: const Text('Realizar Pago'),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.all(AppSpacing.screenHorizontal),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: AppSpacing.md),
              // Instrucciones
              Container(
                padding: EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: AppColors.primary.withValues(alpha: 0.3),
                    width: 1.5,
                  ),
                ),
                child: Column(
                  children: [
                    Icon(
                      Icons.info_outline_rounded,
                      color: AppColors.primary,
                      size: 32,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      'Tu pago debe ser de Bs ${widget.amountBs.toStringAsFixed(2)}',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        color: isDark ? AppColors.textPrimary : AppColors.textDark,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      'Equivalente a ${widget.amountUsdt.toStringAsFixed(2)} USDT',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 14,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.xl),
              // QR del banco
              Center(
                child: Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF252940) : Colors.white,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(
                      color: AppColors.primary.withValues(alpha: 0.2),
                      width: 2,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: isDark ? 0.4 : 0.1),
                        blurRadius: 30,
                        offset: const Offset(0, 10),
                      ),
                    ],
                  ),
                  child: _isLoading
                      ? const SizedBox(
                          width: 280,
                          height: 280,
                          child: Center(
                            child: CircularProgressIndicator(
                              color: AppColors.primary,
                            ),
                          ),
                        )
                      : ClipRRect(
                          borderRadius: BorderRadius.circular(16),
                          child: Image.asset(
                            'lib/assets/qr.jpeg',
                            fit: BoxFit.contain,
                            width: 280,
                            height: 280,
                          ),
                        ),
                ),
              ),
              const SizedBox(height: AppSpacing.xl),
              // Botón Ya pagué
              SizedBox(
                height: 56,
                child: ElevatedButton(
                  onPressed: _isConfirming || _isLoading ? null : _confirmPayment,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: AppColors.textPrimary,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  child: _isConfirming
                      ? const SizedBox(
                          height: 24,
                          width: 24,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.5,
                            valueColor: AlwaysStoppedAnimation<Color>(AppColors.textPrimary),
                          ),
                        )
                      : const Text(
                          'Ya pagué',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                ),
              ),
              SizedBox(height: MediaQuery.of(context).padding.bottom + AppSpacing.md),
            ],
          ),
        ),
      ),
    );
  }
}

