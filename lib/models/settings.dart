class AppSettings {
  const AppSettings({
    this.onboardingDone = false,
    this.pinSalt = '',
    this.pinHash = '',
    this.autoLock = true,
    this.maxVolume = true,
  });

  final bool onboardingDone;
  final String pinSalt;
  final String pinHash;
  final bool autoLock;
  final bool maxVolume;

  bool get hasPin => pinHash.isNotEmpty;

  AppSettings copyWith({
    bool? onboardingDone,
    String? pinSalt,
    String? pinHash,
    bool? autoLock,
    bool? maxVolume,
  }) {
    return AppSettings(
      onboardingDone: onboardingDone ?? this.onboardingDone,
      pinSalt: pinSalt ?? this.pinSalt,
      pinHash: pinHash ?? this.pinHash,
      autoLock: autoLock ?? this.autoLock,
      maxVolume: maxVolume ?? this.maxVolume,
    );
  }

  Map<String, dynamic> toJson() => {
        'onboardingDone': onboardingDone,
        'pinSalt': pinSalt,
        'pinHash': pinHash,
        'autoLock': autoLock,
        'maxVolume': maxVolume,
      };

  factory AppSettings.fromJson(Map<String, dynamic> json) => AppSettings(
        onboardingDone: json['onboardingDone'] as bool? ?? false,
        pinSalt: json['pinSalt'] as String? ?? '',
        pinHash: json['pinHash'] as String? ?? '',
        autoLock: json['autoLock'] as bool? ?? true,
        maxVolume: json['maxVolume'] as bool? ?? true,
      );
}
