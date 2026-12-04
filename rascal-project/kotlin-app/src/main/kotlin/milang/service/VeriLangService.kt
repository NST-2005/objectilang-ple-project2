package milang.service

import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import kotlinx.serialization.SerializationException
import kotlinx.serialization.json.Json
import milang.model.RunResult
import java.io.File
import java.nio.file.Files
import java.util.concurrent.TimeUnit

/** Ejecuta Objectilang y lee el archivo JSON generado por Rascal. */
class VeriLangService {
    private val json = Json { ignoreUnknownKeys = true }

    // sube un nivel desde kotlin-app/ para llegar a la raíz del proyecto
    private val projectRoot: File by lazy {
        val cwd = File(System.getProperty("user.dir"))
        val candidate = cwd.resolve("../rascal-shell-stable.jar")
        if (candidate.exists()) cwd.resolve("..").canonicalFile
        else {
            val alt = cwd.parentFile
            if (alt?.resolve("rascal-shell-stable.jar")?.exists() == true) alt
            else cwd.resolve("..").canonicalFile
        }
    }

    val examplesDirectory: File
        get() = projectRoot.resolve("Pruebas-p3").takeIf { it.isDirectory } ?: projectRoot

    fun resolveSource(path: String): File {
        val file = File(path.trim())
        if (file.isAbsolute) return file
        val relativeToProject = projectRoot.resolve(file)
        if (relativeToProject.isFile || file.parent != null) return relativeToProject
        return examplesDirectory.resolve(file)
    }

    private val rascalJar: File get() = projectRoot.resolve("rascal-shell-stable.jar")
    private val srcDir: File get() = projectRoot.resolve("src/main/rascal")

    suspend fun run(filePath: String): RunResult = withContext(Dispatchers.IO) {
        try {
            val source = resolveSource(filePath)
            require(source.isFile) { "El archivo seleccionado no existe: ${source.absolutePath}" }
            val runDirectory = Files.createTempDirectory("objectilang-").toFile()
            try {
                val output = runDirectory.resolve("resultado.json")
                val log = runDirectory.resolve("rascal.log")
                executeRascal(source, output, log)
                check(output.isFile && output.length() > 0) {
                    "Rascal no generó el archivo JSON.\n${log.readText()}"
                }
                json.decodeFromString<RunResult>(output.readText(Charsets.UTF_8))
            } finally {
                runDirectory.deleteRecursively()
            }
        } catch (e: CancellationException) {
            throw e
        } catch (e: SerializationException) {
            RunResult(error = "El archivo JSON de Rascal no se pudo leer: ${e.message}")
        } catch (e: Exception) {
            RunResult(error = e.message ?: "Error desconocido al ejecutar Rascal.")
        }
    }

    private fun executeRascal(source: File, output: File, log: File) {
        check(rascalJar.isFile) { "No se encontró el JAR de Rascal en ${rascalJar.absolutePath}" }
        check(srcDir.isDirectory) { "No se encontró el directorio de Rascal en ${srcDir.absolutePath}" }

        val javaName = if (File.separatorChar == '\\') "java.exe" else "java"
        val java = File(System.getProperty("java.home"), "bin/$javaName")
        val process = ProcessBuilder(
            java.absolutePath,
            "-Dfile.encoding=UTF-8",
            "-jar", rascalJar.absolutePath,
            "objectilang::RunnerJson",
            source.absolutePath,
            output.absolutePath
        )
            .directory(projectRoot)
            .redirectErrorStream(true)
            .redirectOutput(log)
            .start()

        try {
            process.outputStream.close()
            if (!process.waitFor(180, TimeUnit.SECONDS)) {
                error("Rascal tardó más de 180 segundos y fue detenido.")
            }
            check(process.exitValue() == 0) {
                "Rascal terminó con código ${process.exitValue()}.\n${log.readText()}"
            }
        } finally {
            if (process.isAlive) {
                process.destroyForcibly()
                process.waitFor(5, TimeUnit.SECONDS)
            }
        }
    }
}
