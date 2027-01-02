"""Aggiunge permessi di posizione/sensori ai progetti generati da `flutter create`."""
import os, re

# Android
p = "android/app/src/main/AndroidManifest.xml"
if os.path.exists(p):
    s = open(p, encoding="utf8").read()
    if "ACCESS_FINE_LOCATION" not in s:
        perms = ('<uses-permission android:name="android.permission.ACCESS_FINE_LOCATION"/>\n'
                 '    <uses-permission android:name="android.permission.ACCESS_COARSE_LOCATION"/>\n'
                 '    <uses-permission android:name="android.permission.INTERNET"/>\n    ')
        s = s.replace("<application", perms + "<application", 1)
        open(p, "w", encoding="utf8").write(s)

# macOS: sandbox con rete e posizione
for name in ("DebugProfile", "Release"):
    p = f"macos/Runner/{name}.entitlements"
    if os.path.exists(p):
        s = open(p, encoding="utf8").read()
        add = ""
        for k in ("com.apple.security.network.client", "com.apple.security.personal-information.location", "com.apple.security.files.user-selected.read-write", "com.apple.security.files.downloads.read-write"):
            if k not in s:
                add += f"\t<key>{k}</key>\n\t<true/>\n"
        s = s.replace("</dict>", add + "</dict>", 1)
        open(p, "w", encoding="utf8").write(s)

p = "macos/Runner/Info.plist"
if os.path.exists(p):
    s = open(p, encoding="utf8").read()
    if "NSLocationUsageDescription" not in s:
        add = ("\t<key>NSLocationUsageDescription</key>\n\t<string>GeoTrek usa la posizione per mostrare cielo, luogo e strumenti.</string>\n"
               "\t<key>NSLocationWhenInUseUsageDescription</key>\n\t<string>GeoTrek usa la posizione per mostrare cielo, luogo e strumenti.</string>\n")
        s = s.replace("</dict>", add + "</dict>", 1)
        open(p, "w", encoding="utf8").write(s)

# Android: firma fissa, così gli aggiornamenti si installano sopra la versione precedente
import shutil
for g in ("android/app/build.gradle.kts", "android/app/build.gradle"):
    if not os.path.exists(g):
        continue
    os.makedirs("android/app", exist_ok=True)
    shutil.copy("signing/geotrek.jks", "android/app/geotrek.jks")
    s = open(g, encoding="utf8").read()
    if g.endswith(".kts"):
        cfg = ('    signingConfigs {\n        create("geotrek") {\n            storeFile = file("geotrek.jks")\n'
               '            storePassword = "geotrek123"\n            keyAlias = "geotrek"\n            keyPassword = "geotrek123"\n        }\n    }\n')
        s = s.replace('signingConfigs.getByName("debug")', 'signingConfigs.getByName("geotrek")')
    else:
        cfg = ('    signingConfigs {\n        geotrek {\n            storeFile file("geotrek.jks")\n'
               '            storePassword "geotrek123"\n            keyAlias "geotrek"\n            keyPassword "geotrek123"\n        }\n    }\n')
        s = s.replace("signingConfigs.debug", "signingConfigs.geotrek")
    if "geotrek.jks" not in s:
        s = s.replace("    buildTypes {", cfg + "    buildTypes {", 1)
    open(g, "w", encoding="utf8").write(s)
