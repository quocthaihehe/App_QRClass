import java.awt.RenderingHints
import java.awt.image.BufferedImage
import java.io.ByteArrayInputStream
import java.util.Base64
import javax.imageio.ImageIO
import org.gradle.api.DefaultTask
import org.gradle.api.file.DirectoryProperty
import org.gradle.api.file.RegularFileProperty
import org.gradle.api.tasks.InputFile
import org.gradle.api.tasks.OutputDirectory
import org.gradle.api.tasks.TaskAction

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.example.qrclass"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.example.qrclass"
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

abstract class GenerateQrclassLauncher : DefaultTask() {
    @get:InputFile
    abstract val logoFile: RegularFileProperty

    @get:OutputDirectory
    abstract val outputDirectory: DirectoryProperty

    @TaskAction
    fun generate() {
        val bytes = Base64.getDecoder().decode(logoFile.get().asFile.readText())
        val source = ImageIO.read(ByteArrayInputStream(bytes))
            ?: error("Không đọc được ảnh logo QRClass")
        val sizes = mapOf("mdpi" to 48, "hdpi" to 72, "xhdpi" to 96,
            "xxhdpi" to 144, "xxxhdpi" to 192)
        for ((density, size) in sizes) {
            val output = outputDirectory.get().file("mipmap-$density/qrclass_launcher.png").asFile
            output.parentFile.mkdirs()
            val icon = BufferedImage(size, size, BufferedImage.TYPE_INT_ARGB)
            val graphics = icon.createGraphics()
            graphics.setRenderingHint(RenderingHints.KEY_INTERPOLATION,
                RenderingHints.VALUE_INTERPOLATION_BICUBIC)
            graphics.drawImage(source, 0, 0, size, size, null)
            graphics.dispose()
            ImageIO.write(icon, "png", output)
        }
    }
}

androidComponents {
    onVariants(selector().all()) { variant ->
        val task = tasks.register<GenerateQrclassLauncher>(
            "generate${variant.name.replaceFirstChar { it.uppercase() }}QrclassLauncher"
        ) {
            logoFile.set(file("../../assets/app_logo.b64"))
            outputDirectory.set(layout.buildDirectory.dir("generated/qrclassLauncher/${variant.name}"))
        }
        variant.sources.res?.addGeneratedSourceDirectory(
            task, GenerateQrclassLauncher::outputDirectory
        )
    }
}
