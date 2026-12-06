import java.io.FileInputStream
import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// 发布签名：从 android/key.properties 读取（该文件与 keystore 不纳入版本库）。
// 文件缺失时回落到 debug 签名，保证没有密钥的机器依然能 `flutter build`。
val keystorePropertiesFile = rootProject.file("key.properties")
val keystoreProperties = Properties()
val hasReleaseKeystore = keystorePropertiesFile.exists()
if (hasReleaseKeystore) {
    FileInputStream(keystorePropertiesFile).use { keystoreProperties.load(it) }
}

// Flutter CLI 会注入版本属性；直接执行 Gradle 原生构建时没有这些属性，
// 其默认值会退回 1.0+1。因此从项目唯一版本源 pubspec.yaml 读取默认值，
// 同时允许 `flutter build apk --build-name/--build-number` 显式覆盖。
val pubspecVersion = Regex("""(?m)^version:\s*([0-9]+\.[0-9]+\.[0-9]+)(?:\+([0-9]+))?\s*$""")
    .find(rootProject.file("../pubspec.yaml").readText())
    ?: error("pubspec.yaml 缺少有效的 version: 名称+构建号")
val pubspecVersionName = pubspecVersion.groupValues[1]
val pubspecVersionCode = pubspecVersion.groupValues[2].ifEmpty { "1" }.toInt()
val requestedVersionName = project.findProperty("flutter.versionName") as? String
val requestedVersionCode = (project.findProperty("flutter.versionCode") as? String)?.toIntOrNull()

android {
    namespace = "com.yinjunqian.studentscore"
    // 显式固定构建平台，便于 CI、迁移与本机环境检查可靠复现。
    compileSdk = 36
    buildToolsVersion = "36.0.0"
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "com.yinjunqian.studentscore"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // 优先尊重 Flutter CLI 显式传入的值，否则使用 pubspec.yaml。
        versionCode = requestedVersionCode ?: pubspecVersionCode
        versionName = requestedVersionName ?: pubspecVersionName
    }

    signingConfigs {
        if (hasReleaseKeystore) {
            create("release") {
                keyAlias = keystoreProperties.getProperty("keyAlias")
                keyPassword = keystoreProperties.getProperty("keyPassword")
                storeFile = file(keystoreProperties.getProperty("storeFile"))
                storePassword = keystoreProperties.getProperty("storePassword")
            }
        }
    }

    buildTypes {
        release {
            // 有正式密钥就用正式密钥，否则回落到 debug，避免他人无法构建。
            signingConfig = if (hasReleaseKeystore) {
                signingConfigs.getByName("release")
            } else {
                signingConfigs.getByName("debug")
            }
            isMinifyEnabled = false
            isShrinkResources = false
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

dependencies {
    // FileProvider：系统分享时把应用缓存中的文件安全地暴露给其他应用。
    implementation("androidx.core:core:1.13.1")
}

flutter {
    source = "../.."
}
