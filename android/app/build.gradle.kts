plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val releaseKeys = java.util.Properties()
val releaseKeyFile = rootProject.file("key.properties")
if (releaseKeyFile.exists()) {
    releaseKeyFile.inputStream().use { releaseKeys.load(it) }
}

val eosRoot = rootProject.file("../native/eos")
val eosAar = eosRoot.resolve("sdk/android/eos-sdk.aar")
val eosEnabled = eosAar.exists() && eosRoot.resolve("sdk/android/include/eos_sdk.h").exists()

android {
    namespace = "com.wonjongseo.puzmori"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_17.toString()
    }

    if (eosEnabled) {
        externalNativeBuild { cmake { path = eosRoot.resolve("CMakeLists.txt") } }
        packaging { jniLibs.pickFirsts += "**/libEOSSDK.so" }
    }
    defaultConfig {
        if (eosEnabled) {
            ndk { abiFilters += listOf("arm64-v8a", "x86_64") }
            resValue("string", "eos_login_protocol_scheme", "eos." + providers.gradleProperty("eosClientId").orElse("unconfigured").get().lowercase())
        }
        applicationId = "com.wonjongseo.puzmori"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = maxOf(flutter.minSdkVersion, 23)
        // Puzmori production App ID; override only for a separate AdMob app (see RELEASE.md).
        manifestPlaceholders["admobAppId"] = providers.gradleProperty("admobAppId").orElse("ca-app-pub-9712392194582442~6789141649").get()
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (releaseKeyFile.exists()) {
            create("release") {
                keyAlias = releaseKeys.getProperty("keyAlias")
                keyPassword = releaseKeys.getProperty("keyPassword")
                storeFile = rootProject.file(releaseKeys.getProperty("storeFile"))
                storePassword = releaseKeys.getProperty("storePassword")
            }
        }
    }

    buildTypes {
        release {
            // Local test builds may use debug signing; store builds require key.properties.
            signingConfig = signingConfigs.getByName(if (releaseKeyFile.exists()) "release" else "debug")
        }
    }
}

flutter {
    source = "../.."
}



dependencies {
    implementation("com.google.android.gms:play-services-nearby:19.5.1")
    if (eosEnabled) {
        implementation(files(eosAar))
        implementation("androidx.browser:browser:1.8.0")
        implementation("androidx.security:security-crypto:1.1.0")
        implementation("androidx.webkit:webkit:1.7.0")
    }
}
