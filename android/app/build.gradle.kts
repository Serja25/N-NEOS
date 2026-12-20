plugins {
    id("com.android.application")
    id("dev.flutter.flutter-gradle-plugin")
    id("com.google.gms.google-services")
}

android {
    namespace = "com.novavpn.app"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    defaultConfig {
        applicationId = "com.novavpn.app"
        minSdk = maxOf(flutter.minSdkVersion, 24)
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        multiDexEnabled = true
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName("debug")
            isMinifyEnabled = false
            isShrinkResources = false
        }
        debug {
            signingConfig = signingConfigs.getByName("debug")
        }
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_1_8
        targetCompatibility = JavaVersion.VERSION_1_8
        isCoreLibraryDesugaringEnabled = true
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_1_8
    }
}

flutter {
    source = "../.."
}

dependencies {
    implementation("org.jetbrains.kotlin:kotlin-stdlib-jdk7")
    implementation("androidx.core:core-ktx:1.12.0")
    implementation("androidx.appcompat:appcompat:1.6.1")
    implementation("com.google.firebase:firebase-messaging:23.4.0")
    implementation("com.google.firebase:firebase-analytics:21.5.0")
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.0.4")
}

// Flutter can package the plugin libraries without registering them when
// building a new checkout with --no-pub. Fail before producing a broken APK.
val registrantFile = layout.projectDirectory.file("src/main/java/io/flutter/plugins/GeneratedPluginRegistrant.java")
val checkNeosPlugins by tasks.registering {
    doLast {
        val file = registrantFile.asFile
        check(file.isFile) { "Run flutter pub get to generate Android plugin registration." }
        val text = file.readText()
        for (plugin in listOf("SharedPreferencesPlugin", "FlutterSecureStoragePlugin",
                              "FlutterWireguardTunnelPlugin", "MobileScannerPlugin")) {
            check(text.contains(".$plugin()")) { "Missing $plugin. Run flutter pub get before building." }
        }
    }
}
tasks.named("preBuild") { dependsOn(checkNeosPlugins) }
