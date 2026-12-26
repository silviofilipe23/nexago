import com.android.build.api.variant.LibraryAndroidComponentsExtension

allprojects {
    repositories {
        google()
        mavenCentral()
        // SDK nativo do Mapbox (usado pelo `mapbox_maps_flutter`). O repositorio
        // e autenticado: exige um token SECRETO de download (`sk.*`) com escopo
        // DOWNLOADS:READ. Ele NAO mora no repositorio -- ponha em
        // `~/.gradle/gradle.properties` como MAPBOX_DOWNLOADS_TOKEN, ou exporte
        // a variavel de ambiente de mesmo nome na maquina de CI.
        maven {
            url = uri("https://api.mapbox.com/downloads/v2/releases/maven")
            authentication { create<BasicAuthentication>("basic") }
            credentials {
                username = "mapbox"
                password =
                    (project.findProperty("MAPBOX_DOWNLOADS_TOKEN") as String?)
                        ?: System.getenv("MAPBOX_DOWNLOADS_TOKEN")
                        ?: ""
            }
        }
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
// O `mapbox_maps_flutter` 2.x supoe que AGP 9 sempre traz o Kotlin embutido e nao
// aplica o plugin do Kotlin. Como o app usa `android.builtInKotlin=false` (outros
// plugins ainda dependem do `kotlin-android`), aplicamos aqui so para ele.
subprojects {
    if (name == "mapbox_maps_flutter") {
        pluginManager.withPlugin("com.android.library") {
            pluginManager.apply("org.jetbrains.kotlin.android")
        }
    }
}
// Alguns plugins fixam `compileSdk` 34/35, mas dependem de bibliotecas que exigem 36.
// Sobe so a API de compilacao deles; minSdk e targetSdk continuam os do app.
val minPluginCompileSdk = 36
subprojects {
    pluginManager.withPlugin("com.android.library") {
        extensions.configure<LibraryAndroidComponentsExtension>("androidComponents") {
            finalizeDsl { library ->
                if ((library.compileSdk ?: 0) < minPluginCompileSdk) {
                    library.compileSdk = minPluginCompileSdk
                }
            }
        }
    }
}
subprojects {
    project.evaluationDependsOn(":app")
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
