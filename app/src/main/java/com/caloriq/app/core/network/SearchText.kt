package com.caloriq.app.core.network

import java.text.Normalizer

/** Query normalisation shared by local and online food search. */
object SearchText {
    private val marks = Regex("\\p{M}+")
    private val separators = Regex("[^\\p{L}\\p{N}]+")

    /**
     * Lower-case, without diacritics (ă â î ș ț -> a a i s t) and without
     * punctuation, so "Brânză" and "branza" match and no search-syntax
     * characters reach the server.
     */
    fun normalize(text: String): String =
        Normalizer.normalize(text, Normalizer.Form.NFD)
            .replace(marks, "")
            .lowercase()
            .replace(separators, " ")
            .trim()

    fun tokens(text: String): List<String> = normalize(text).split(' ').filter { it.isNotEmpty() }

    /** EAN-8, UPC-A, EAN-13 and GTIN-14 are 8 to 14 digits. */
    fun isBarcode(text: String): Boolean = text.trim().let { it.length in 8..14 && it.all(Char::isDigit) }
}
