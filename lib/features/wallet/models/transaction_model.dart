/// Modelo de transacción
class TransactionModel {
  final String id;
  final double amountUsdt;
  final String direction; // 'in' o 'out'
  final String? status;
  final DateTime? timestamp;
  final DateTime? createdAt;
  final String? to;
  final String? from;

  TransactionModel({
    required this.id,
    required this.amountUsdt,
    required this.direction,
    this.status,
    this.timestamp,
    this.createdAt,
    this.to,
    this.from,
  });

  factory TransactionModel.fromJson(Map<String, dynamic> json) {
    DateTime? parseDateTime(dynamic value) {
      if (value == null) return null;
      try {
        if (value is int) {
          return DateTime.fromMillisecondsSinceEpoch(value);
        } else if (value is String) {
          return DateTime.parse(value);
        }
      } catch (e) {
        return null;
      }
      return null;
    }

    return TransactionModel(
      id: json['id']?.toString() ?? '',
      amountUsdt: _parseDouble(json['amount_usdt'] ?? json['amountUsdt']) ?? 0.0,
      direction: json['direction'] ?? 'out',
      status: json['status'],
      timestamp: parseDateTime(json['timestamp']),
      createdAt: parseDateTime(json['created_at'] ?? json['createdAt']),
      to: json['to'],
      from: json['from'],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'amount_usdt': amountUsdt,
      'direction': direction,
      if (status != null) 'status': status,
      if (timestamp != null) 'timestamp': timestamp!.millisecondsSinceEpoch,
      if (createdAt != null) 'created_at': createdAt!.toIso8601String(),
      if (to != null) 'to': to,
      if (from != null) 'from': from,
    };
  }

  bool get isIncoming => direction == 'in';

  static double? _parseDouble(dynamic value) {
    if (value == null) return null;
    if (value is double) return value;
    if (value is int) return value.toDouble();
    if (value is String) return double.tryParse(value);
    return null;
  }
}

