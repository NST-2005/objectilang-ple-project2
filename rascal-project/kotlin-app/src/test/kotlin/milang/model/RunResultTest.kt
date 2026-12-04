package milang.model

import kotlinx.serialization.json.Json
import kotlin.test.Test
import kotlin.test.assertEquals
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
        assertEquals(PhaseStatus.OK, result.phaseStatus("parse", result.parseOk))
        assertTrue(result.output.contains("5"))
    }

    @Test
    fun deserializesInvalidRascalJson() {
        val result = json.decodeFromString<RunResult>(fixture("run-result-invalid.json"))

        assertFalse(result.success)
        assertFalse(result.parseOk)
        assertEquals(PhaseStatus.FAILED, result.phaseStatus("parse", result.parseOk))
        assertEquals(PhaseStatus.NOT_RUN, result.phaseStatus("typeCheck", result.typeCheckOk))
        assertTrue(result.error.contains("parsing"))
        assertTrue(result.output.isEmpty())
    }
}
