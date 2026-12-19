plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.jankubasiak.planer_treningow"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.jankubasiak.planer_treningow"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    // Klucz podpisu przychodzi z sekretów GitHuba (pipeline zapisuje go do
    // pliku tymczasowego). Ten sam klucz w każdej wersji pozwala instalować
    // aktualizacje bez odinstalowania aplikacji i utraty danych.
    val keystore = System.getenv("ANDROID_KEYSTORE_PATH")
    // Hasło wklejone na Windows może mieć na końcu niewidoczny znak końca
    // wiersza, którego nie ma w samym kluczu.
    val keystorePassword = System.getenv("ANDROID_KEYSTORE_PASSWORD")
        ?.filterNot { it == '\r' || it == '\n' }
    if (keystore != null) {
        signingConfigs {
            create("release") {
                storeFile = file(keystore)
                storeType = "pkcs12"
                storePassword = keystorePassword
                keyAlias = "planer"
                keyPassword = keystorePassword
            }
        }
    }

    buildTypes {
        release {
            // Bez sekretów, np. przy budowaniu u siebie, zostaje klucz testowy,
            // który jest inny na każdym komputerze.
            signingConfig = signingConfigs.findByName("release")
                ?: signingConfigs.getByName("debug")
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}
