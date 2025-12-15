import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'dart:developer' as developer;
import '../../../core/services/api_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';

class TransactionsFilterScreen extends StatefulWidget {
  const TransactionsFilterScreen({super.key});

  @override
  State<TransactionsFilterScreen> createState() => _TransactionsFilterScreenState();
}

class _TransactionsFilterScreenState extends State<TransactionsFilterScreen> {
  List<dynamic> _transactions = [];
  bool _isLoading = true;
  String _source = 'onchain'; // Solo usar onchain - contiene todas las transacciones
  DateTime? _dateFrom;
  DateTime? _dateTo;

  @override
  void initState() {
    super.initState();
    _loadTransactions();
  }

  Future<void> _loadTransactions() async {
    setState(() => _isLoading = true);
    try {
      // SIEMPRE usar source=onchain y sin límite para el filtro de fechas
      // Cargar todas las transacciones para poder filtrar correctamente por fechas
      final response = await ApiService().getTransactions(
        source: 'onchain', // Forzar onchain siempre
        limit: null, // Sin límite para obtener todas las transacciones
      );
      if (mounted) {
        // Usar exactamente el mismo parsing que el home
        List<dynamic> allTransactions = List.from(response.data['items'] ?? []);

        // Filtrar por fechas si están seleccionadas
        if (_dateFrom != null || _dateTo != null) {
          developer.log('🔍 Filtrando transacciones por fechas: Desde ${_dateFrom?.toString()} Hasta ${_dateTo?.toString()}', name: 'TransactionsFilter');
          developer.log('🔍 Total de transacciones antes del filtro: ${allTransactions.length}', name: 'TransactionsFilter');
          
          allTransactions = allTransactions.where((tx) {
          DateTime? txDate;
          try {
            // Usar exactamente el mismo método de parsing que el dashboard
            if (tx['timestamp'] != null) {
              final timestamp = tx['timestamp'];
              if (timestamp is int) {
                txDate = DateTime.fromMillisecondsSinceEpoch(timestamp);
              } else if (timestamp is double) {
                txDate = DateTime.fromMillisecondsSinceEpoch(timestamp.toInt());
              } else if (timestamp is String) {
                // Primero intentar parsear como ISO string (formato: 2025-12-04T19:45:45Z)
                try {
                  txDate = DateTime.parse(timestamp);
                } catch (e) {
                  // Si falla, intentar como timestamp numérico en string
                  final parsed = int.tryParse(timestamp);
                  if (parsed != null) {
                    txDate = parsed > 1000000000000 
                        ? DateTime.fromMillisecondsSinceEpoch(parsed)
                        : DateTime.fromMillisecondsSinceEpoch(parsed * 1000);
                  }
                }
              }
            } else if (tx['created_at'] != null || tx['createdAt'] != null) {
              final createdAt = tx['created_at'] ?? tx['createdAt'];
              if (createdAt is String) {
                try {
                  txDate = DateTime.parse(createdAt);
                } catch (e) {
                  developer.log('⚠️ Error parseando created_at como string: $createdAt', name: 'TransactionsFilter');
                  // Intentar como timestamp
                  final parsed = int.tryParse(createdAt);
                  if (parsed != null) {
                    txDate = parsed > 1000000000000 
                        ? DateTime.fromMillisecondsSinceEpoch(parsed)
                        : DateTime.fromMillisecondsSinceEpoch(parsed * 1000);
                  }
                }
              } else if (createdAt is int) {
                txDate = createdAt > 1000000000000 
                    ? DateTime.fromMillisecondsSinceEpoch(createdAt)
                    : DateTime.fromMillisecondsSinceEpoch(createdAt * 1000);
              } else if (createdAt is double) {
                final timestamp = createdAt.toInt();
                txDate = timestamp > 1000000000000 
                    ? DateTime.fromMillisecondsSinceEpoch(timestamp)
                    : DateTime.fromMillisecondsSinceEpoch(timestamp * 1000);
              }
            }
            
            // Si aún no tenemos fecha, loggear para debug
            if (txDate == null) {
              developer.log('⚠️ No se pudo obtener fecha de transacción. Campos disponibles: ${tx.keys.toList()}', name: 'TransactionsFilter');
              developer.log('⚠️ Datos de la transacción: $tx', name: 'TransactionsFilter');
            }
          } catch (e) {
            developer.log('❌ Error parseando fecha de transacción: $e', name: 'TransactionsFilter');
            developer.log('❌ Stack trace: ${StackTrace.current}', name: 'TransactionsFilter');
            // Si hay error parseando, excluir la transacción del filtro
            return false;
          }
          
          if (txDate == null) {
            developer.log('⚠️ No se pudo obtener fecha de la transacción', name: 'TransactionsFilter');
            return false;
          }
          
          // Normalizar fechas a medianoche UTC para comparación solo por día
          // Esto evita problemas de zona horaria
          final txDateUtc = txDate.toUtc();
          final dateOnly = DateTime.utc(txDateUtc.year, txDateUtc.month, txDateUtc.day);
          
          final fromDate = _dateFrom != null 
              ? DateTime.utc(_dateFrom!.year, _dateFrom!.month, _dateFrom!.day)
              : null;
          final toDate = _dateTo != null
              ? DateTime.utc(_dateTo!.year, _dateTo!.month, _dateTo!.day)
              : null;

          developer.log('📅 Fecha transacción: $dateOnly (UTC), Desde: $fromDate, Hasta: $toDate', name: 'TransactionsFilter');

          // Filtrar: incluir si está dentro del rango (inclusive en ambos extremos)
          bool include = true;
          
          // Si hay fecha desde, la transacción debe ser >= fromDate
          if (fromDate != null) {
            if (dateOnly.isBefore(fromDate)) {
              include = false;
              developer.log('❌ Transacción antes de fecha desde: $dateOnly < $fromDate', name: 'TransactionsFilter');
            } else {
              developer.log('✅ Transacción >= fecha desde: $dateOnly >= $fromDate', name: 'TransactionsFilter');
            }
          }
          
          // Si hay fecha hasta, la transacción debe ser <= toDate
          if (toDate != null && include) {
            if (dateOnly.isAfter(toDate)) {
              include = false;
              developer.log('❌ Transacción después de fecha hasta: $dateOnly > $toDate', name: 'TransactionsFilter');
            } else {
              developer.log('✅ Transacción <= fecha hasta: $dateOnly <= $toDate', name: 'TransactionsFilter');
          }
          }
          
          if (include) {
            developer.log('✅ Transacción incluida en filtro: $dateOnly', name: 'TransactionsFilter');
          }
          
          return include;
          }).toList();
          
          developer.log('✅ Total de transacciones después del filtro: ${allTransactions.length}', name: 'TransactionsFilter');
        }

        setState(() {
          _transactions = allTransactions;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _selectDateFrom() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _dateFrom ?? DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
      locale: const Locale('es', 'ES'),
    );
    if (picked != null) {
      setState(() {
        _dateFrom = picked;
      });
      _loadTransactions();
    }
  }

  Future<void> _selectDateTo() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _dateTo ?? (_dateFrom ?? DateTime.now()),
      firstDate: _dateFrom ?? DateTime(2020),
      lastDate: DateTime.now(),
      locale: const Locale('es', 'ES'),
    );
    if (picked != null && mounted) {
      // Validar que la fecha "hasta" no sea anterior a la fecha "desde"
      if (_dateFrom != null && picked.isBefore(_dateFrom!)) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('La fecha "Hasta" no puede ser anterior a la fecha "Desde"'),
            backgroundColor: AppColors.error,
            duration: Duration(seconds: 3),
          ),
        );
        return;
      }
      
      setState(() {
        _dateTo = picked;
      });
      _loadTransactions();
    }
  }

  void _clearFilters() {
    setState(() {
      _dateFrom = null;
      _dateTo = null;
    });
    _loadTransactions();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    
    return Scaffold(
      backgroundColor: isDark ? AppColors.backgroundDark : AppColors.backgroundLight,
      appBar: AppBar(
        title: const Text(
          'Transacciones',
          style: TextStyle(
            fontWeight: FontWeight.w600,
            fontSize: 20,
            letterSpacing: -0.5,
          ),
        ),
        backgroundColor: isDark ? AppColors.backgroundDark : AppColors.backgroundLight,
        elevation: 0,
        foregroundColor: isDark ? AppColors.textPrimary : AppColors.textDark,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(
            height: 1,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  Colors.transparent,
                  (isDark ? AppColors.textPrimary : AppColors.textDark).withValues(alpha: 0.1),
                  Colors.transparent,
                ],
              ),
            ),
          ),
        ),
      ),
      body: Column(
        children: [
          // Filtros - Diseño mejorado
          Container(
            margin: EdgeInsets.fromLTRB(
              AppSpacing.screenHorizontal,
              AppSpacing.md,
              AppSpacing.screenHorizontal,
              AppSpacing.sm,
            ),
            padding: EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF252940) : AppColors.surface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: (isDark ? AppColors.textPrimary : AppColors.textDark).withValues(alpha: 0.1),
                width: 1,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? 0.3 : 0.05),
                  blurRadius: 20,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              children: [
                // Filtros de fecha - Diseño mejorado
                Row(
                  children: [
                    Expanded(
                      child: _buildDateFilter(
                        label: 'Desde',
                        date: _dateFrom,
                        onTap: _selectDateFrom,
                        theme: theme,
                        isDark: isDark,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: _buildDateFilter(
                        label: 'Hasta',
                        date: _dateTo,
                        onTap: _selectDateTo,
                        theme: theme,
                        isDark: isDark,
                      ),
                    ),
                  ],
                ),
                if (_dateFrom != null || _dateTo != null) ...[
                  const SizedBox(height: AppSpacing.sm),
                  SizedBox(
                    width: double.infinity,
                    child: TextButton.icon(
                      onPressed: _clearFilters,
                      icon: Icon(
                        Icons.clear_rounded,
                        size: 18,
                        color: AppColors.primary,
                      ),
                      label: Text(
                        'Limpiar filtros',
                        style: TextStyle(
                          color: AppColors.primary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          // Lista de transacciones
          Expanded(
            child: _isLoading
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        CircularProgressIndicator(
                          color: AppColors.primary,
                          strokeWidth: 3,
                        ),
                        const SizedBox(height: AppSpacing.md),
                        Text(
                          'Cargando transacciones...',
                          style: TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 14,
                          ),
                        ),
                      ],
                    ),
                  )
                : RefreshIndicator(
                    onRefresh: _loadTransactions,
                    color: AppColors.primary,
                    backgroundColor: isDark ? const Color(0xFF252940) : Colors.white,
                    child: _transactions.isEmpty
                        ? Center(
                            child: Padding(
                              padding: EdgeInsets.all(AppSpacing.xl),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(24),
                                    decoration: BoxDecoration(
                                      color: AppColors.primary.withValues(alpha: 0.1),
                                      shape: BoxShape.circle,
                                    ),
                                    child: Icon(
                                      Icons.history_rounded,
                                      size: 64,
                                      color: AppColors.primary.withValues(alpha: 0.6),
                                    ),
                                  ),
                                  const SizedBox(height: AppSpacing.lg),
                                  Text(
                                    'No hay transacciones',
                                    style: TextStyle(
                                      fontSize: 20,
                                      fontWeight: FontWeight.w600,
                                      color: isDark ? AppColors.textPrimary : AppColors.textDark,
                                    ),
                                  ),
                                  const SizedBox(height: AppSpacing.sm),
                                  Text(
                                    'Tus transacciones aparecerán aquí',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 14,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          )
                        : ListView.builder(
                            padding: EdgeInsets.symmetric(
                              horizontal: AppSpacing.screenHorizontal,
                              vertical: AppSpacing.sm,
                            ),
                            itemCount: _transactions.length,
                            itemBuilder: (context, index) {
                              final tx = _transactions[index];
                              
                              // Parsear amount igual que en el dashboard
                              final amountValue = tx['amount_usdt'] ?? tx['amountUsdt'] ?? 0.0;
                              final amount = amountValue is int 
                                  ? amountValue.toDouble() 
                                  : (amountValue is double 
                                      ? amountValue 
                                      : double.tryParse(amountValue.toString()) ?? 0.0);
                              
                              final direction = tx['direction'] ?? 'out';
                              final isIncoming = direction == 'in';
                              
                              // Parsear fecha exactamente igual que en el dashboard
                              DateTime? dateTime;
                              try {
                                if (tx['timestamp'] != null) {
                                  dateTime = DateTime.fromMillisecondsSinceEpoch(tx['timestamp'] as int);
                                } else if (tx['created_at'] != null || tx['createdAt'] != null) {
                                  dateTime = DateTime.parse(tx['created_at'] ?? tx['createdAt']);
                                }
                              } catch (e) {
                                dateTime = DateTime.now();
                              }
                              dateTime ??= DateTime.now();
                              
                              return Padding(
                                padding: EdgeInsets.only(bottom: AppSpacing.sm),
                                child: _buildTransactionCard(tx, amount, isIncoming, theme, isDark, dateTime),
                              );
                            },
                          ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildDateFilter({
    required String label,
    required DateTime? date,
    required VoidCallback onTap,
    required ThemeData theme,
    required bool isDark,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1E2130) : Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: date != null
                  ? AppColors.primary.withValues(alpha: 0.3)
                  : (isDark ? AppColors.textPrimary : AppColors.textDark).withValues(alpha: 0.1),
              width: 1.5,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(
                      Icons.calendar_today_rounded,
                      size: 14,
                      color: AppColors.primary,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                date != null
                    ? DateFormat('dd/MM/yyyy').format(date)
                    : 'Seleccionar',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: date != null
                      ? (isDark ? AppColors.textPrimary : AppColors.textDark)
                      : AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTransactionCard(
    dynamic tx,
    double amount,
    bool isIncoming,
    ThemeData theme,
    bool isDark,
    DateTime dateTime,
  ) {
    // Colores según tipo de transacción - igual que el home
    final Color transactionColor = isIncoming ? AppColors.success : AppColors.error;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: transactionColor.withOpacity(0.2),
          width: 1.5,
        ),
      ),
      child: Row(
        children: [
          // Icono - igual que el home
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: transactionColor.withOpacity(0.15),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              isIncoming ? Icons.arrow_downward_rounded : Icons.arrow_upward_rounded,
              color: transactionColor,
              size: 24,
            ),
          ),
          const SizedBox(width: 16),
          // Texto "Recibiste" o "Enviaste" y fecha - igual que el home
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isIncoming ? 'Recibiste' : 'Enviaste',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textDark,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${dateTime.day}/${dateTime.month}/${dateTime.year}',
                  style: TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          // Monto - igual que el home
          Text(
            '${isIncoming ? '+' : '-'}${amount.toStringAsFixed(2)} USDT',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: transactionColor,
            ),
          ),
        ],
      ),
    );
  }
}

