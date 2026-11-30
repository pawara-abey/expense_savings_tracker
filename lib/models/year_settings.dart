class YearSettings {
  final int year;
  double dailyBudget;
  DateTime? trackingStartOverride;
  DateTime? trackingEndOverride;

  YearSettings({
    required this.year,
    this.dailyBudget = 750.0,
    this.trackingStartOverride,
    this.trackingEndOverride,
  });

  Map<String, dynamic> toJson() => {
    'year': year,
    'dailyBudget': dailyBudget,
    'trackingStartOverride': trackingStartOverride?.toIso8601String(),
    'trackingEndOverride': trackingEndOverride?.toIso8601String(),
  };

  factory YearSettings.fromJson(Map<String, dynamic> json) => YearSettings(
    year: json['year'],
    dailyBudget: (json['dailyBudget'] as num).toDouble(),
    trackingStartOverride: json['trackingStartOverride'] != null ? DateTime.parse(json['trackingStartOverride']) : null,
    trackingEndOverride: json['trackingEndOverride'] != null ? DateTime.parse(json['trackingEndOverride']) : null,
  );
}
