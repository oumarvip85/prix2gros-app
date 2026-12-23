# Prix2Gros (Flutter)

Application Android Prix2Gros. API : https://prix2gros.fr/api/v1

Le dossier `android/` n'est pas versionné : le workflow `.github/workflows/mobile.yml` le génère
(`flutter create`, package `com.prix2gros`) puis applique `tool/ci_setup.py` (signature, permission Internet).

Secrets GitHub requis : ANDROID_KEYSTORE_BASE64, ANDROID_KEYSTORE_PASSWORD, ANDROID_KEY_ALIAS, ANDROID_KEY_PASSWORD.
Le numéro de build (versionCode) = 1000 + numéro d'exécution ; il doit rester supérieur à celui du Play Store.
