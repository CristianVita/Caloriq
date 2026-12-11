package com.caloriq.app.feature.foodentry

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class FoodEntryFormTest {

    private val valid = FoodEntryForm(
        name = "  Rolled oats ",
        energyKcal = "389",
        protein = "16,9",
        carbs = "66.3",
        fat = "6.9",
        fiber = "",
        grams = "40",
    )

    private fun errorsOf(form: FoodEntryForm) = (form.validate() as FormValidation.Invalid).errors

    @Test
    fun validFormParsesCommaAndDotAndTrimsName() {
        val entry = (valid.validate() as FormValidation.Valid).entry
        assertEquals("Rolled oats", entry.name)
        assertEquals(16.9, entry.per100g.protein!!, 0.0)
        assertEquals(40.0, entry.grams, 0.0)
    }

    @Test
    fun blankFiberIsUnknownNotZero() {
        val entry = (valid.validate() as FormValidation.Valid).entry
        assertNull(entry.per100g.fiber)
    }

    @Test
    fun requiredFieldsAreReported() {
        val errors = errorsOf(FoodEntryForm())
        assertEquals(
            setOf(FormField.NAME, FormField.ENERGY, FormField.PROTEIN, FormField.CARBS, FormField.FAT, FormField.GRAMS),
            errors.keys,
        )
        assertTrue(errors.values.all { it == FieldError.REQUIRED })
    }

    @Test
    fun rejectsInvalidAndOutOfRangeValues() {
        val errors = errorsOf(valid.copy(energyKcal = "1.2.3", fat = "101", grams = "0"))
        assertEquals(FieldError.INVALID_NUMBER, errors[FormField.ENERGY])
        assertEquals(FieldError.OUT_OF_RANGE, errors[FormField.FAT])
        assertEquals(FieldError.OUT_OF_RANGE, errors[FormField.GRAMS])
    }

    @Test
    fun rejectsMacrosAbove100gPer100g() {
        val errors = errorsOf(valid.copy(protein = "50", carbs = "40", fat = "20"))
        assertEquals(FieldError.MACROS_EXCEED_100, errors[FormField.MACROS])
    }

    @Test
    fun previewScalesTypedValuesAndKeepsUnknowns() {
        val preview = valid.copy(fiber = "").preview()!!
        assertEquals(155.6, preview.energyKcal!!, 1e-9)
        assertNull(preview.fiber)
        assertNull(valid.copy(grams = "").preview())
    }

    @Test
    fun inputTextDropsTrailingZero() {
        assertEquals("150", 150.0.toInputText())
        assertEquals("16.9", 16.9.toInputText())
        assertEquals("", (null as Double?).toInputText())
    }
}
