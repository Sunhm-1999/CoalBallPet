buildscript {
    repositories {
        google()
        mavenCentral()
    }
    dependencies {
        classpath("com.android.tools.build:gradle:9.0.1")
    }
}

allprojects {
    repositories {
        google()
        mavenCentral()
    }
    configurations.all {
        resolutionStrategy.force(
            "com.amap.api:3dmap-location-search:11.2.100_loc11.2.100_sea9.8.1"
        )
    }
}

val newBuildDir: Directory =
    rootProject.layout.buildDirectory
        .dir("../../build")
        .get()
rootProject.layout.buildDirectory.value(newBuildDir)

subprojects {
    val newSubprojectBuildDir: Directory = newBuildDir.dir(project.name)
    project.layout.buildDirectory.value(newSubprojectBuildDir)
}
subprojects {
    project.evaluationDependsOn(":app")
}

// 部分 Flutter/Android 插件（如 csp_amap_flutter_map）仍把 compileSdk 固定为 35，
// 而 flutter_plugin_android_lifecycle 的新版本 AAR 元数据要求 compileSdk >= 36。
// 这里统一把 Android library/application 子项目的 compileSdk 提升到 36，避免构建失败。
fun forceCompileSdk(project: Project) {
    val androidExtension = project.extensions.findByName("android") ?: return
    val getter = androidExtension.javaClass.methods.firstOrNull {
        it.name == "getCompileSdk" && it.parameterTypes.isEmpty()
    } ?: return
    val currentCompileSdk = (getter.invoke(androidExtension) as? Number)?.toInt()
    if (currentCompileSdk == null || currentCompileSdk < 36) {
        val setter = androidExtension.javaClass.methods.firstOrNull {
            it.name == "setCompileSdk" && it.parameterTypes.size == 1
        }
        setter?.invoke(androidExtension, 36)
    }
}

subprojects {
    forceCompileSdk(project)
    project.plugins.withId("com.android.library") {
        forceCompileSdk(project)
    }
    project.plugins.withId("com.android.application") {
        forceCompileSdk(project)
    }
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
