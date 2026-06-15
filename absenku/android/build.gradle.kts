allprojects {
    repositories {
        google()
        mavenCentral()
    }
}

val newBuildDir: Directory = rootProject.layout.buildDirectory.dir("../../build").get()
rootProject.layout.buildDirectory.value(newBuildDir)

subprojects {
    val newSubprojectBuildDir: Directory = newBuildDir.dir(project.name)
    project.layout.buildDirectory.value(newSubprojectBuildDir)
}
subprojects {
    project.evaluationDependsOn(":app")
}

subprojects {
    val projectOverride = this
    val configureSdk = {
        if (projectOverride.extensions.findByName("android") != null) {
            val android = projectOverride.extensions.getByName("android")
            try {
                android.javaClass.getMethod("setCompileSdk", Int::class.javaPrimitiveType ?: Integer.TYPE).invoke(android, 35)
            } catch (e: Exception) {
                try {
                    android.javaClass.getMethod("compileSdkVersion", Int::class.javaPrimitiveType ?: Integer.TYPE).invoke(android, 35)
                } catch (ex: Exception) {}
            }
        }
    }
    if (projectOverride.state.executed) {
        configureSdk()
    } else {
        projectOverride.afterEvaluate {
            configureSdk()
        }
    }
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
