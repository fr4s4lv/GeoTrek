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
        for k in ("com.apple.security.network.client", "com.apple.security.personal-information.location"):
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
