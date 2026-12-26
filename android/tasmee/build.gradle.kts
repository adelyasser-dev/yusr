plugins {
    id("com.android.library")
    id("org.jetbrains.kotlin.android")
}

// محرّك التسميع (Tasmee engine) — مكتبة الأندرويد الرسمية من Golden-Quran،
// جوّه المشروع كـmodule محلي عشان البناء ما يحتاجش نت.
//
// الكود العام ملك عام (Unlicense) والموديل CC BY-SA 4.0 — شوف NOTICE في أصول التطبيق.
// النسخة الأصلية: https://github.com/Golden-Quran/tasmee-engine (android/tasmee, 0.4.9)
group = "org.goldenquran"
version = "0.4.9"

android {
    namespace = "org.goldenquran.tasmee"
    compileSdk = 36

    // نفس الـNDK اللي عندنا في البيئة (المكتبة الأصلية بتطلب 30).
    ndkVersion = "28.2.13676358"

    defaultConfig {
        // المكتبة نفسها عايزة 24 — التطبيق كله بيفضل على 21 والتسميع بيتقفل قبله.
        minSdk = 24
        consumerProguardFiles("consumer-rules.pro")
        ndk { abiFilters += listOf("arm64-v8a", "armeabi-v7a", "x86_64") }
    }
    // محرّك الـC وطبقة الـJNI، كـlibtasmee.so.
    externalNativeBuild {
        cmake { path = file("src/main/cpp/CMakeLists.txt") }
    }
    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
    kotlinOptions {
        jvmTarget = "17"
    }
    // جدول الكلمات (1.7 ميجا) والرموز جوه الأصول. الموديل نفسه مش هنا:
    // بينزل مرة واحدة على الجهاز (قرار آدل) وبينزل من ملف في filesDir.
    sourceSets["main"].assets.srcDir("src/main/assets")
}

dependencies {
    implementation("org.jetbrains.kotlinx:kotlinx-coroutines-android:1.7.3")
}
