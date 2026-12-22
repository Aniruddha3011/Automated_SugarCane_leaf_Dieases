allprojects {
    repositories {
        google()
        mavenCentral()
    }
}

val newBuildDir: Directory =
    rootProject.layout.buildDirectory
        .dir(java.io.File(System.getProperty("java.io.tmpdir"), "canevision_android_build").absolutePath)
        .get()
rootProject.layout.buildDirectory.value(newBuildDir)

subprojects {
    val newSubprojectBuildDir: Directory = newBuildDir.dir(project.name)
    project.layout.buildDirectory.value(newSubprojectBuildDir)
}
subprojects {
    project.evaluationDependsOn(":app")
}

project(":app") {
    tasks.configureEach {
        if (name == "assembleDebug" || name == "assembleRelease") {
            doLast {
                val srcDir = newBuildDir.dir("app/outputs/flutter-apk").asFile
                val dstDir = java.io.File(rootProject.projectDir.parentFile, "build/app/outputs/flutter-apk")
                if (srcDir.exists()) {
                    dstDir.mkdirs()
                    srcDir.copyRecursively(dstDir, overwrite = true)
                }
            }
        }
    }
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
