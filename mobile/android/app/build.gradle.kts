import java.util.Base64
import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// What the app was built with: env/*.json, which Flutter hands on like this.
val dartDefines: Map<String, String> = (findProperty("dart-defines") as String?).orEmpty()
    .split(",").filter(String::isNotEmpty)
    .map { String(Base64.getDecoder().decode(it)) }
    .associate { it.substringBefore("=") to it.substringAfter("=") }

// Only a build for Google Play (tools/store_build.py) takes the upload key. All others keep the debug keys, so that they
// can be put over each other on a phone.
val uploadKey: Properties? = if (hasProperty("shop")) {
    Properties().apply { rootProject.file("key.properties").inputStream().use(::load) }
} else {
    null
}

android {
    namespace = "com.fixmob.litline"
    // flutter_local_notifications needs a newer one than Flutter's own (flutter.compileSdkVersion).
    compileSdk = maxOf(37, flutter.compileSdkVersion)
    ndkVersion = flutter.ndkVersion

    compileOptions {
        // flutter_local_notifications works with java.time, which old phones do not have.
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "com.fixmob.litline"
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
        // Empty only while Gradle looks at the project without building it. The app does not start then: see Env.
        manifestPlaceholders["adsAppId"] = dartDefines["ADS_APP_ID_ANDROID"].orEmpty()
    }

    signingConfigs {
        uploadKey?.let { key ->
            create("upload") {
                storeFile = file(key.getProperty("storeFile"))
                storePassword = key.getProperty("storePassword")
                keyAlias = key.getProperty("keyAlias")
                keyPassword = key.getProperty("keyPassword")
            }
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName(if (uploadKey == null) "debug" else "upload")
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

    constraints {
        // The library of the ads asks for 2.7.0. Its rules, and those of the Room it brings, are from before
        // `-keep class` stopped to keep the empty constructor, and the app of the shops closed itself at the start:
        // https://developer.android.com/build/releases/agp-9-0-0-release-notes (strictFullModeForKeepRules).
        implementation("androidx.work:work-runtime:2.11.2")
    }
}
