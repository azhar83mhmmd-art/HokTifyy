/// Saklar saat build (bukan pengaturan pengguna).
///
/// Pop-up update dimatikan untuk build uji coba. Saat aplikasi siap
/// dipublikasikan, build dengan:
///   flutter build apk --dart-define=VYNORA_UPDATE_POPUP=true
const bool kUpdatePopupEnabled =
    bool.fromEnvironment('VYNORA_UPDATE_POPUP', defaultValue: false);
