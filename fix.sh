set -e

cat > pubspec.yaml <<'EOF'
name: jarvis
description: Jarvis voice assistant
publish_to: 'none'
version: 1.0.0+1

environment:
  sdk: ">=3.3.0 <4.0.0"

dependencies:
  flutter:
    sdk: flutter
  google_generative_ai: ^0.4.6
  speech_to_text: ^6.6.2
  flutter_tts: ^3.8.5
  permission_handler: ^11.3.1
  android_intent_plus: ^4.0.3
  url_launcher: ^6.2.6
  shared_preferences: ^2.2.3
  cupertino_icons: ^1.0.8

flutter:
  uses-material-design: true
EOF

cat > .github/workflows/build.yml <<'EOF'
name: Build Jarvis APK
on:
  push:
    branches: [ main ]
  workflow_dispatch:

jobs:
  build:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - uses: actions/setup-java@v4
        with:
          distribution: 'temurin'
          java-version: '17'
      - uses: subosito/flutter-action@v2
        with:
          flutter-version: '3.29.0'
          channel: 'stable'
      - name: Scaffold if missing
        run: |
          if [ ! -d android ]; then
            flutter create --org com.chef --project-name jarvis --platforms=android .
          fi
      - name: Pin Gradle + AGP + compileSdk
        run: |
          python3 - <<'PY'
          import re, pathlib

          p = pathlib.Path('android/build.gradle')
          s = p.read_text()
          s = re.sub(r'com\.android\.application[^\n]*',
                     "com.android.application' version '8.1.4' apply false", s)
          s = re.sub(r'org\.jetbrains\.kotlin\.android[^\n]*',
                     "org.jetbrains.kotlin.android' version '1.9.10' apply false", s)
          p.write_text(s)

          p = pathlib.Path('android/gradle/wrapper/gradle-wrapper.properties')
          s = p.read_text()
          s = re.sub(r'gradle-[0-9.]+-all\.zip', 'gradle-8.3-all.zip', s)
          p.write_text(s)

          p = pathlib.Path('android/app/build.gradle')
          s = p.read_text()
          s = re.sub(r'compileSdk\s*\d+', 'compileSdk 34', s)
          s = re.sub(r'minSdk\s*\d+', 'minSdk 21', s)
          s = re.sub(r'targetSdk\s*\d+', 'targetSdk 34', s)
          if 'jvmTarget' not in s:
              s = s.replace('android {', "android {\n    kotlinOptions { jvmTarget = '17' }", 1)
          p.write_text(s)
          PY
      - run: flutter pub get
      - name: Patch permissions
        run: |
          python3 - <<'PY'
          import re
          p='android/app/src/main/AndroidManifest.xml'
          s=open(p).read()
          perms='''    <uses-permission android:name="android.permission.INTERNET"/>
              <uses-permission android:name="android.permission.RECORD_AUDIO"/>
              <uses-permission android:name="android.permission.CALL_PHONE"/>
              <uses-permission android:name="android.permission.SEND_SMS"/>
              <uses-permission android:name="android.permission.FLASHLIGHT"/>
          '''
          if 'RECORD_AUDIO' not in s:
              s=re.sub(r'(<manifest[^>]*>)', r'\1\n'+perms, s, count=1)
          open(p,'w').write(s)
          PY
      - run: flutter build apk --release --split-per-abi
      - uses: actions/upload-artifact@v4
        with:
          name: jarvis-apk
          path: build/app/outputs/flutter-apk/*.apk
      - uses: softprops/action-gh-release@v2
        if: github.ref == 'refs/heads/main'
        with:
          tag_name: build-${{ github.run_number }}
          files: build/app/outputs/flutter-apk/*.apk
EOF

echo "=== দুটো ফাইল আপডেট ==="
head -5 pubspec.yaml
echo "---"
head -5 .github/workflows/build.yml
