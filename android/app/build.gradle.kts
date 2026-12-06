import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Release signing: android/key.properties (git-ignored; written by the Release workflow from its
// secrets, or by hand on a release PC) names the upload keystore. Without it the release build is
// signed with the debug key, so `flutter run --release` and test APKs still work.
val keyProperties = Properties().apply {
    val file = rootProject.file("key.properties")
    if (file.exists()) file.inputStream().use { load(it) }
}
val hasReleaseKey = keyProperties.getProperty("storeFile") != null

android {
    namespace = "com.karimelabasy.synapse"
    compileSdk = 37
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
        isCoreLibraryDesugaringEnabled = true
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.karimelabasy.synapse"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (hasReleaseKey) {
            create("release") {
                storeFile = rootProject.file(keyProperties.getProperty("storeFile"))
                storePassword = keyProperties.getProperty("storePassword")
                keyAlias = keyProperties.getProperty("keyAlias")
                keyPassword = keyProperties.getProperty("keyPassword")
            }
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName(if (hasReleaseKey) "release" else "debug")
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

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
    // Store-only install: the Play Integrity token the lease function verifies (MainActivity.kt).
    implementation("com.google.android.play:integrity:1.4.0")
}
// Development: before every debug build, keep the announcer's voice ready on this computer and
// reachable from the connected devices over USB (tool/tts_mirror.sh), so a fresh install gets it in
// seconds instead of downloading it. Never fails the build. Off with SYNAPSE_NO_TTS_MIRROR=1.
val ttsVoiceMirror = tasks.register<Exec>("ttsVoiceMirror") {
    workingDir = rootProject.projectDir.parentFile
    commandLine("bash", "tool/tts_mirror.sh")
    environment("ANDROID_SDK", android.sdkDirectory.path)
    isIgnoreExitValue = true
    onlyIf {
        !System.getProperty("os.name").lowercase().contains("windows") &&
            System.getenv("CI") == null &&
            System.getenv("SYNAPSE_NO_TTS_MIRROR") == null
    }
}
tasks.matching { it.name == "preDebugBuild" }.configureEach { dependsOn(ttsVoiceMirror) }
