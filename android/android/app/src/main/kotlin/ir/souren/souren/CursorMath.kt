package ir.souren.souren

/** Converts a selection inside an ExtractedText window to an absolute editor offset. */
internal object CursorMath {
    fun targetOffset(
        startOffset: Int,
        selectionStart: Int,
        extractedLength: Int,
        delta: Int
    ): Int? {
        if (startOffset < 0 || selectionStart !in 0..extractedLength) return null
        return startOffset + (selectionStart + delta).coerceIn(0, extractedLength)
    }
}
