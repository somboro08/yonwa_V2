# Connexion Google native

La connexion mobile utilise le sélecteur de comptes Google du téléphone, puis transmet les jetons à Supabase. Le site web conserve OAuth.

## Identifiants à configurer

Dans Google Cloud Console, crée les identifiants OAuth nécessaires :

- **Web client ID** : configure cet identifiant et son secret dans Supabase, sous **Authentication → Sign In / Providers → Google**.
- **Android client** : utilise le package `com.yonwa.app` et ajoute les empreintes SHA-1 des certificats de debug et de publication.
- **iOS client** : utilise le Bundle ID `com.yonwa.app`.

Ajoute les identifiants publics dans `config.local.json`, copié depuis `config.example.json` (ne mets jamais le secret OAuth dans l'application) :

```json
{
  "GOOGLE_WEB_CLIENT_ID": "xxxx.apps.googleusercontent.com",
  "GOOGLE_IOS_CLIENT_ID": "xxxx.apps.googleusercontent.com"
}
```

Sur iOS, ajoute aussi le schéma inversé de l’identifiant OAuth iOS dans `CFBundleURLTypes` de `ios/Runner/Info.plist`, comme indiqué dans la configuration Flutter du plugin Google Sign-In. Android s’appuie sur le package et les empreintes SHA-1 enregistrés dans Google Cloud.

Passe `--dart-define-from-file=config.local.json` à `flutter run` et aux builds. L’identifiant OAuth Web et son secret vont dans Supabase ; seul l’identifiant client est utilisé par l’application. Si les identifiants manquent, le bouton Google indique que la configuration est nécessaire.

## Signature Android (local et GitHub Actions)

Les APK release sont signés avec une keystore fixe. Ne la versionne jamais et garde-en une sauvegarde : sans elle, impossible de mettre à jour une application déjà installée.

Secrets GitHub (**Settings → Secrets and variables → Actions**) :

| Nom | Contenu |
| --- | --- |
| `ANDROID_KEYSTORE_BASE64` | fichier `.jks` encodé en base64 |
| `ANDROID_KEYSTORE_PASSWORD` | mot de passe de la keystore |
| `ANDROID_KEY_ALIAS` | alias de la clé |
| `ANDROID_KEY_PASSWORD` | mot de passe de la clé |
| `SUPABASE_URL`, `SUPABASE_ANON_KEY` | projet Supabase |
| `GOOGLE_WEB_CLIENT_ID` | client OAuth de type Web |
| `KKIAPAY_PUBLIC_KEY` | clé publique KKiaPay |
| `SUPABASE_SERVICE_ROLE` | publication des APK dans Supabase Storage |

La variable `KKIAPAY_SANDBOX` (facultative) vaut `true` par défaut.

En local, copie `mobile/android/key.properties.example` en `mobile/android/key.properties` et pointe vers la même keystore. `flutter build apk --release` produit alors la même signature que GitHub Actions.

Le SHA-1 à enregistrer dans le client OAuth Android (`com.yonwa.app`) est affiché dans le résumé de chaque build GitHub Actions. Les builds `flutter run` en mode debug utilisent la clé debug : enregistre aussi son SHA-1 dans un second client Android.
