#!/usr/bin/env python3
"""Prépare le projet Android généré par `flutter create` : signature de publication,
permission Internet, nom de l'application. Échoue bruyamment si un motif est introuvable."""
import re
import shutil
import sys
from pathlib import Path

gradle = Path("android/app/build.gradle.kts")
manifest = Path("android/app/src/main/AndroidManifest.xml")


def must(cond, msg):
    if not cond:
        print(f"::error::{msg}")
        sys.exit(1)


g = gradle.read_text()

if "keystoreProperties" not in g:
    g = (
        "import java.util.Properties\n\n"
        "val keystoreProperties = Properties().apply {\n"
        "    val f = rootProject.file(\"key.properties\")\n"
        "    if (f.exists()) f.inputStream().use { load(it) }\n"
        "}\n\n" + g
    )

must("signingConfig = signingConfigs.getByName(\"debug\")" in g, "build.gradle.kts : ligne de signature debug introuvable")
g = g.replace(
    "signingConfig = signingConfigs.getByName(\"debug\")",
    "signingConfig = if (keystoreProperties.isNotEmpty()) signingConfigs.getByName(\"release\") else signingConfigs.getByName(\"debug\")",
)

signing = (
    "    signingConfigs {\n"
    "        create(\"release\") {\n"
    "            if (keystoreProperties.isNotEmpty()) {\n"
    "                storeFile = file(keystoreProperties[\"storeFile\"] as String)\n"
    "                storePassword = keystoreProperties[\"storePassword\"] as String\n"
    "                keyAlias = keystoreProperties[\"keyAlias\"] as String\n"
    "                keyPassword = keystoreProperties[\"keyPassword\"] as String\n"
    "            }\n"
    "        }\n"
    "    }\n\n"
)
must("    buildTypes {" in g, "build.gradle.kts : bloc buildTypes introuvable")
if "signingConfigs {" not in g:
    g = g.replace("    buildTypes {", signing + "    buildTypes {", 1)
gradle.write_text(g)

m = manifest.read_text()
must("<application" in m, "AndroidManifest : balise application introuvable")
if "android.permission.INTERNET" not in m:
    m = m.replace("<application", '<uses-permission android:name="android.permission.INTERNET"/>\n    <application', 1)
m = re.sub(r'android:label="[^"]*"', 'android:label="Prix2Gros"', m, count=1)

# Retour depuis la page de paiement Wave : prix2gros://wave-return rouvre l'application existante.
if 'android:scheme="prix2gros"' not in m:
    must('android:launchMode="singleTop"' in m, "AndroidManifest : launchMode introuvable")
    m = m.replace('android:launchMode="singleTop"', 'android:launchMode="singleTask"', 1)
    m = re.sub(r'\s*android:taskAffinity=""', "", m)
    link = (
        '    <meta-data android:name="flutter_deeplinking_enabled" android:value="false"/>\n'
        '            <intent-filter>\n'
        '                <action android:name="android.intent.action.VIEW"/>\n'
        '                <category android:name="android.intent.category.DEFAULT"/>\n'
        '                <category android:name="android.intent.category.BROWSABLE"/>\n'
        '                <data android:scheme="prix2gros" android:host="wave-return"/>\n'
        '            </intent-filter>\n'
        '        </activity>'
    )
    must("</activity>" in m, "AndroidManifest : activité introuvable")
    m = m.replace("</activity>", link, 1)
manifest.write_text(m)

# Icône et écran de démarrage au logo P2G (remplacent ceux de Flutter).
shutil.copytree("android_res", "android/app/src/main/res", dirs_exist_ok=True)

appid = re.search(r'applicationId\s*=\s*"([^"]+)"', g)
must(appid is not None, "applicationId introuvable")
print("applicationId =", appid.group(1))
must(appid.group(1) == "com.prix2gros", f"applicationId attendu com.prix2gros, trouvé {appid.group(1)}")
