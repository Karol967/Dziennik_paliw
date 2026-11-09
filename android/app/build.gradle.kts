plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
    id("com.google.gms.google-services")
}

googleServices {
    // Nieskonfigurowany wariant pokazuje ekran konfiguracji; testy używają osobnej sesji.
    missingGoogleServicesStrategy = com.google.gms.googleservices.GoogleServicesPlugin.MissingGoogleServicesStrategy.WARN
}

val flutterTarget = providers.gradleProperty("target").orNull?.replace('\\', '/') ?: ""
if ((flutterTarget.startsWith("integration_test/") || flutterTarget.contains("/integration_test/")) &&
    gradle.startParameter.taskNames.any { it.contains("production", ignoreCase = true) }) {
    throw GradleException("Testy integracyjne wymagaja --flavor integration. Zablokowano budowanie dla pakietu uzytkownika.")
}

android {
    namespace = "pl.edu.fueltrack.fueltrack"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "pl.edu.fueltrack.fueltrack"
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

    buildTypes {
        release {
            // TODO: Add your own signing config for the release build.
            // Signing with the debug keys for now, so `flutter run --release` works.
            signingConfig = signingConfigs.getByName("debug")
        }
    }

    // Testy natywne mają oddzielny pakiet i katalog danych Androida.
    flavorDimensions += "environment"
    productFlavors {
        create("production") {
            dimension = "environment"
            manifestPlaceholders["appLabel"] = "FuelTrack"
        }
        create("integration") {
            dimension = "environment"
            applicationIdSuffix = ".integration"
            manifestPlaceholders["appLabel"] = "FuelTrack Test"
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
