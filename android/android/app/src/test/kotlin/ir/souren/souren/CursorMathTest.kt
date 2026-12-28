package ir.souren.souren

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class CursorMathTest {
    @Test fun addsExtractedWindowStartToSelection() {
        assertEquals(12_345, CursorMath.targetOffset(12_000, 345, 800, 0))
    }

    @Test fun movesAndClampsWithinExtractedWindow() {
        assertEquals(12_000, CursorMath.targetOffset(12_000, 5, 800, -20))
        assertEquals(12_800, CursorMath.targetOffset(12_000, 795, 800, 20))
    }

    @Test fun rejectsInvalidOffsets() {
        assertNull(CursorMath.targetOffset(-1, 0, 10, 1))
        assertNull(CursorMath.targetOffset(0, 11, 10, 1))
    }
}
