import org.jetbrains.kotlin.gradle.dsl.JvmTarget

plugins { id("org.jetbrains.kotlin.jvm") }

java {
    sourceCompatibility = JavaVersion.VERSION_17
    targetCompatibility = JavaVersion.VERSION_17
}
kotlin { compilerOptions { jvmTarget.set(JvmTarget.JVM_17) } }

dependencies { testImplementation("junit:junit:4.13.2") }

tasks.test {
    // 與 macOS 版共用同一份對照表。
    systemProperty("dataTables", rootProject.file("../DataTables").path)
}
