package milang.model

import kotlinx.serialization.json.Json
import kotlin.test.Test
import kotlin.test.assertFalse
import kotlin.test.assertTrue

class RunResultTest {
    private val json = Json { ignoreUnknownKeys = true }

    private fun fixture(name: String): String =
        checkNotNull(javaClass.classLoader.getResource(name)).readText()

    @Test
    fun deserializesValidRascalJson() {
        val result = json.decodeFromString<RunResult>(fixture("run-result-valid.json"))

        assertTrue(result.success)
        assertTrue(result.parseOk)
        assertTrue(result.typeCheckOk)
        assertTrue(result.semanticOk)
        assertTrue(result.output.contains("5"))
    }

    @Test
    fun deserializesInvalidRascalJson() {
        val result = json.decodeFromString<RunResult>(fixture("run-result-invalid.json"))

        assertFalse(result.success)
        assertFalse(result.parseOk)
        assertTrue(result.error.contains("parsing"))
        assertTrue(result.output.isEmpty())
    }
}
