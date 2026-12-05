set -e
cd ~/jarvis

# 1. pubspec.yaml — latest plugins that need SDK 35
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
  speech_to_text: ^7.4.0
  flutter_tts: ^4.0.2
  permission_handler: ^11.3.1
  android_intent_plus: ^5.1.0
  url_launcher: ^6.3.0
  shared_preferences: ^2.3.2
  cupertino_icons: ^1.0.8

flutter:
  uses-material-design: true
EOF

# 2. android/app/build.gradle — compileSdk 35, jvmTarget 17
cat > android/app/build.gradle <<'EOF'
plugins {
    id "com.android.application"
    id "kotlin-android"
    id "dev.flutter.flutter-gradle-plugin"
}
android {
    namespace = "com.chef.jarvis"
    compileSdk = 35
    ndkVersion = flutter.ndkVersion
    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
    kotlinOptions {
        jvmTarget = '17'
    }
    defaultConfig {
        applicationId = "com.chef.jarvis"
        minSdk = 21
        targetSdk = 35
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }
    buildTypes {
        release {
            signingConfig = signingConfigs.debug
        }
    }
}
flutter {
    source = "../.."
}
EOF

# 3. android/build.gradle — AGP 8.1.4, Kotlin 1.9.10
cat > android/build.gradle <<'EOF'
allprojects {
    repositories {
        google()
        mavenCentral()
    }
}
rootProject.buildDir = '../build'
subprojects {
    project.buildDir = "${rootProject.buildDir}/${project.name}"
}
subprojects {
    project.evaluationDependsOn(':app')
}
tasks.register("clean", Delete) {
    delete rootProject.buildDir
}
EOF

# 4. settings.gradle — pin plugin versions
cat > android/settings.gradle <<'EOF'
pluginManagement {
    def flutterSdkPath = {
        def properties = new Properties()
        file("local.properties").withInputStream { properties.load(it) }
        def flutterSdkPath = properties.getProperty("flutter.sdk")
        assert flutterSdkPath != null, "flutter.sdk not set in local.properties"
        return flutterSdkPath
    }()
    includeBuild("$flutterSdkPath/packages/flutter_tools/gradle")
    repositories {
        google()
        mavenCentral()
        gradlePluginPortal()
    }
}
plugins {
    id "dev.flutter.flutter-plugin-loader" version "1.0.0"
    id "com.android.application" version "8.1.4" apply false
    id "org.jetbrains.kotlin.android" version "1.9.10" apply false
}
include ":app"
EOF

# 5. wrapper — Gradle 8.3
cat > android/gradle/wrapper/gradle-wrapper.properties <<'EOF'
distributionBase=GRADLE_USER_HOME
distributionPath=wrapper/dists
zipStoreBase=GRADLE_USER_HOME
zipStorePath=wrapper/dists
distributionUrl=https\://services.gradle.org/distributions/gradle-8.3-all.zip
EOF

echo "=== all updated ==="
grep -E "compileSdk|speech_to_text|flutter_tts" android/app/build.gradle pubspec.yaml
