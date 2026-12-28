package com.caloriq.app.core.model

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class BarcodesTest {
    @Test
    fun eanCodesAreKept() {
        assertEquals("4006381333931", Barcodes.canonical("4006381333931"))
        assertEquals("96385074", Barcodes.canonical("96385074"))
    }

    @Test
    fun upcABecomesItsEan13Form() {
        assertEquals("0036000291452", Barcodes.canonical("036000291452"))
    }

    @Test
    fun upcEIsExpandedForEveryZeroSuppressionRule() {
        // Last digit of the six middle ones: 0-2, 3, 4, 5-9.
        assertEquals("0042100005264", Barcodes.canonical("04252614", isUpcE = true))
        assertEquals("0012300000451", Barcodes.canonical("01234531", isUpcE = true))
        assertEquals("0012340000053", Barcodes.canonical("01234543", isUpcE = true))
        assertEquals("0012345000058", Barcodes.canonical("01234558", isUpcE = true))
    }

    @Test
    fun misreadsAndOtherCodesAreRejected() {
        assertNull(Barcodes.canonical("4006381333932")) // wrong check digit
        assertNull(Barcodes.canonical("04252615", isUpcE = true))
        assertNull(Barcodes.canonical("12345"))
        assertNull(Barcodes.canonical("https://example.com"))
        assertNull(Barcodes.canonical(""))
    }

    @Test
    fun upcAMatchesWithAndWithoutLeadingZero() {
        assertEquals(listOf("0036000291452", "036000291452"), Barcodes.variants("0036000291452"))
        assertEquals(listOf("036000291452", "0036000291452"), Barcodes.variants("036000291452"))
        assertEquals(listOf("96385074"), Barcodes.variants("96385074"))
    }
}
