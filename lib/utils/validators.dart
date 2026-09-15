/// Validateurs centralisés pour tous les formulaires de Caniv'Alert.
class Validators {
  // ─────────────────────────────────────────────
  // EMAIL
  // ─────────────────────────────────────────────

  /// Valide une adresse email.
  static String? validateEmail(String? value) {
    if (value == null || value.trim().isEmpty) {
      return "L'email est requis";
    }

    final email = value.trim();
    final emailRegExp = RegExp(r'^[\w\-\.]+@([\w\-]+\.)+[\w\-]{2,4}$');

    if (!emailRegExp.hasMatch(email)) {
      return "Format d'email invalide";
    }

    return null;
  }

  // ─────────────────────────────────────────────
  // MOT DE PASSE
  // ─────────────────────────────────────────────

  /// Valide un mot de passe (minimum 6 caractères).
  static String? validatePassword(String? value) {
    if (value == null || value.isEmpty) {
      return "Le mot de passe est requis";
    }

    if (value.length < 6) {
      return "Le mot de passe doit contenir au moins 6 caractères";
    }

    return null;
  }

  /// Valide la confirmation du mot de passe.
  static String? validateConfirmPassword(String? value, String password) {
    if (value == null || value.isEmpty) {
      return "Veuillez confirmer votre mot de passe";
    }

    if (value != password) {
      return "Les mots de passe ne correspondent pas";
    }

    return null;
  }

  // ─────────────────────────────────────────────
  // NOM
  // ─────────────────────────────────────────────

  /// Valide un nom complet (minimum 2 caractères).
  static String? validateName(String? value) {
    if (value == null || value.trim().isEmpty) {
      return "Le nom est requis";
    }

    if (value.trim().length < 2) {
      return "Le nom doit contenir au moins 2 caractères";
    }

    return null;
  }

  // ─────────────────────────────────────────────
  // OBSERVATION
  // ─────────────────────────────────────────────

  /// Valide une observation de signalement (minimum 3 caractères).
  static String? validateObservation(String? value) {
    if (value == null || value.trim().isEmpty) {
      return "L'observation est requise";
    }

    if (value.trim().length < 3) {
      return "L'observation doit contenir au moins 3 caractères";
    }

    return null;
  }

  // ─────────────────────────────────────────────
  // TÉLÉPHONE
  // ─────────────────────────────────────────────

  /// Valide un numéro de téléphone.
  static String? validatePhone(String? value) {
    if (value == null || value.trim().isEmpty) {
      return "Le numéro de téléphone est requis";
    }

    final phoneRegExp = RegExp(r'^\+?[0-9]{7,15}$');
    if (!phoneRegExp.hasMatch(value.replaceAll(' ', ''))) {
      return "Format de téléphone invalide";
    }

    return null;
  }

  // ─────────────────────────────────────────────
  // CHAMP OBLIGATOIRE GÉNÉRIQUE
  // ─────────────────────────────────────────────

  /// Valide qu'un champ n'est pas vide.
  static String? validateRequired(String? value, {String fieldName = "Ce champ"}) {
    if (value == null || value.trim().isEmpty) {
      return "$fieldName est requis";
    }
    return null;
  }
}