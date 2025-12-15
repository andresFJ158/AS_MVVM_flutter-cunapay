/// Modelo de balance de wallet
class BalanceModel {
  final double available;
  final double usdt;
  final double lockedInStaking;

  BalanceModel({
    required this.available,
    required this.usdt,
    required this.lockedInStaking,
  });

  factory BalanceModel.fromJson(Map<String, dynamic> json) {
    return BalanceModel(
      available: _parseDouble(json['available']) ?? 0.0,
      usdt: _parseDouble(json['usdt']) ?? 0.0,
      lockedInStaking: _parseDouble(json['locked_in_staking'] ?? 
                                    json['lockedInStaking'] ?? 
                                    json['staking']) ?? 0.0,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'available': available,
      'usdt': usdt,
      'locked_in_staking': lockedInStaking,
    };
  }

  static double? _parseDouble(dynamic value) {
    if (value == null) return null;
    if (value is double) return value;
    if (value is int) return value.toDouble();
    if (value is String) return double.tryParse(value);
    return null;
  }
}

