package com.caloriq.app.core.model

/** EAN-13, EAN-8, UPC-A and UPC-E product codes. */
object Barcodes {
    /**
     * The form used for lookups and storage, or null when [raw] is not a valid
     * product code (wrong length or check digit), e.g. a misread.
     *
     * UPC-A and UPC-E become their 13-digit EAN form, as Open Food Facts stores
     * them; EAN-8 stays as it is. [isUpcE] is needed because a UPC-E code has
     * 8 digits like an EAN-8.
     */
    fun canonical(raw: String, isUpcE: Boolean = false): String? {
        if (raw.isEmpty() || !raw.all { it in '0'..'9' }) return null
        val code = if (isUpcE) expandUpcE(raw) ?: return null else raw
        if (code.length != 8 && code.length != 12 && code.length != 13) return null
        if (!hasValidCheckDigit(code)) return null
        return if (code.length == 12) "0$code" else code
    }

    /** Every way [barcode] may have been stored. */
    fun variants(barcode: String): List<String> = when {
        barcode.length == 13 && barcode.startsWith("0") -> listOf(barcode, barcode.drop(1))
        barcode.length == 12 -> listOf(barcode, "0$barcode")
        else -> listOf(barcode)
    }

    /** UPC-E (number system, six digits, check digit) is a zero-suppressed UPC-A. */
    private fun expandUpcE(code: String): String? {
        if (code.length != 8 || code[0] !in "01") return null
        val d = code.substring(1, 7)
        val body = when (val last = d[5]) {
            '0', '1', '2' -> "${d.take(2)}${last}0000${d.substring(2, 5)}"
            '3' -> "${d.take(3)}00000${d.substring(3, 5)}"
            '4' -> "${d.take(4)}00000${d[4]}"
            else -> "${d.take(5)}0000$last"
        }
        return "${code[0]}$body${code[7]}"
    }

    /** GS1 rule: digits left of the check digit weigh 3, 1, 3, 1… from the right. */
    private fun hasValidCheckDigit(code: String): Boolean {
        val sum = code.dropLast(1).reversed().withIndex()
            .sumOf { (index, char) -> char.digitToInt() * if (index % 2 == 0) 3 else 1 }
        return (10 - sum % 10) % 10 == code.last().digitToInt()
    }
}
