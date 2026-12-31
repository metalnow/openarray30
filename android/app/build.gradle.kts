import org.jetbrains.kotlin.gradle.dsl.JvmTarget

plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.android")
}

val appVersion = providers.gradleProperty("appVersion").getOrElse("0.1.0")

android {
    namespace = "org.openarray30.android"
    compileSdk = 36

    defaultConfig {
        applicationId = "org.openarray30.android"
        minSdk = 26
        targetSdk = 36
        versionName = appVersion
        // 1.2.3 → 10203
        versionCode = appVersion.split(".").fold(0) { code, part -> code * 100 + part.toInt() }
    }

    buildTypes {
        release {
            // 尚未設定正式簽章金鑰，先用除錯金鑰，讓 APK 可以直接安裝試用。
            signingConfig = signingConfigs.getByName("debug")
        }
    }

    // 與 macOS 版共用同一份對照表。
    sourceSets.getByName("main").assets.srcDir(rootProject.file("../DataTables"))

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
    testOptions.unitTests.isIncludeAndroidResources = true
}

kotlin { compilerOptions { jvmTarget.set(JvmTarget.JVM_17) } }

dependencies {
    implementation(project(":core"))
    testImplementation("junit:junit:4.13.2")
    testImplementation("org.robolectric:robolectric:4.16")
}
