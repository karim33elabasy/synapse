plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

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

    buildTypes {
        release {
            // TODO: Add your own signing config for the release build.
            // Signing with the debug keys for now, so `flutter run --release` works.
            signingConfig = signingConfigs.getByName("debug")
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
