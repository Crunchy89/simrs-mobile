import java.util.Properties
import java.io.FileInputStream

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}

android {
    namespace = "com.example.simrs_mobile"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // Must match Play Console package name exactly.
        applicationId = "com.ferdy.SimCare"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        create("release") {
            check(keystorePropertiesFile.exists()) {
                "Missing android/key.properties — required for Play Store release signing."
            }
            keyAlias = keystoreProperties.getProperty("keyAlias")
                ?: error("keyAlias missing in key.properties")
            keyPassword = keystoreProperties.getProperty("keyPassword")
                ?: error("keyPassword missing in key.properties")
            storePassword = keystoreProperties.getProperty("storePassword")
                ?: error("storePassword missing in key.properties")
            val storeFilePath = keystoreProperties.getProperty("storeFile")
                ?: error("storeFile missing in key.properties")
            // Paths in key.properties are relative to android/ (project root).
            storeFile = rootProject.file(storeFilePath)
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName("release")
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
