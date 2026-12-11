package com.caloriq.app.core.network

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class SearchTextTest {
    @Test
    fun removesRomanianDiacriticsAndPunctuation() {
        assertEquals("branza de vaci", SearchText.normalize("  Brânză, de VACI! "))
        assertEquals("sasta tara", SearchText.normalize("șașță ţară"))
        assertEquals("a b", SearchText.normalize("a\"(b)"))
    }

    @Test
    fun tokensSplitOnWhitespace() {
        assertEquals(listOf("lapte", "zuzu"), SearchText.tokens("Lapte  Zuzu"))
        assertEquals(emptyList<String>(), SearchText.tokens("  !! "))
    }

    @Test
    fun detectsBarcodes() {
        assertTrue(SearchText.isBarcode("5941355000688"))
        assertTrue(SearchText.isBarcode(" 01017241 "))
        assertFalse(SearchText.isBarcode("1234567"))
        assertFalse(SearchText.isBarcode("12345678901234567"))
        assertFalse(SearchText.isBarcode("lapte12345678"))
    }
}
