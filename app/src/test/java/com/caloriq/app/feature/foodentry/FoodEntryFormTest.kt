package com.caloriq.app.feature.foodentry

import com.caloriq.app.core.model.MeasureUnit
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
        quantity = "40",
    )

    private fun errorsOf(form: FoodEntryForm) = (form.validate() as FormValidation.Invalid).errors

    @Test
    fun validFormParsesCommaAndDotAndTrimsName() {
        val entry = (valid.validate() as FormValidation.Valid).entry
        assertEquals("Rolled oats", entry.name)
        assertEquals(16.9, entry.per100.protein!!, 0.0)
        assertEquals(40.0, entry.quantity, 0.0)
    }

    @Test
    fun blankFiberIsUnknownNotZero() {
        val entry = (valid.validate() as FormValidation.Valid).entry
        assertNull(entry.per100.fiber)
    }

    @Test
    fun requiredFieldsAreReported() {
        val errors = errorsOf(FoodEntryForm())
        assertEquals(
            setOf(FormField.NAME, FormField.ENERGY, FormField.PROTEIN, FormField.CARBS, FormField.FAT, FormField.QUANTITY),
            errors.keys,
        )
        assertTrue(errors.values.all { it == FieldError.REQUIRED })
    }

    @Test
    fun rejectsInvalidAndOutOfRangeValues() {
        val errors = errorsOf(valid.copy(energyKcal = "1.2.3", fat = "101", quantity = "0"))
        assertEquals(FieldError.INVALID_NUMBER, errors[FormField.ENERGY])
        assertEquals(FieldError.OUT_OF_RANGE, errors[FormField.FAT])
        assertEquals(FieldError.OUT_OF_RANGE, errors[FormField.QUANTITY])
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
        assertNull(valid.copy(quantity = "").preview())
    }

    @Test
    fun importedProductMayLeaveCoreValuesUnknown() {
        val form = FoodEntryForm(name = "Product", quantity = "50", salt = "0,8")
        assertTrue(form.validate() is FormValidation.Invalid) // a manual food needs all values
        val entry = (form.validate(requireCore = false) as FormValidation.Valid).entry
        assertNull(entry.per100.energyKcal)
        assertNull(entry.per100.protein)
        assertEquals(0.8, entry.per100.salt!!, 0.0)
        assertNull(entry.per100.sugars)
    }

    @Test
    fun optionalNutrientsAreRangeChecked() {
        val errors = (valid.copy(sugars = "120").validate() as FormValidation.Invalid).errors
        assertEquals(FieldError.OUT_OF_RANGE, errors[FormField.SUGARS])
    }

    @Test
    fun millilitreFoodKeepsItsUnits() {
        val entry = (valid.copy(nutritionUnit = MeasureUnit.MILLILITER).validate() as FormValidation.Valid).entry
        assertEquals(MeasureUnit.MILLILITER, entry.nutritionUnit)
        assertEquals(MeasureUnit.MILLILITER, entry.quantityUnit)
        assertNull(entry.densityGPerMl)
    }

    @Test
    fun unknownReferenceUnitMustBeChosen() {
        val form = valid.copy(nutritionUnit = null)
        assertEquals(FieldError.REQUIRED, errorsOf(form)[FormField.UNIT])
        assertNull(form.preview())
    }

    @Test
    fun convertingNeedsAPlausibleDensity() {
        val form = valid.copy(nutritionUnit = MeasureUnit.MILLILITER, quantityUnit = MeasureUnit.GRAM, quantity = "103")
        assertEquals(FieldError.DENSITY_NEEDED, errorsOf(form)[FormField.DENSITY])
        assertNull(form.preview())
        assertEquals(FieldError.OUT_OF_RANGE, errorsOf(form.copy(density = "30"))[FormField.DENSITY])

        val dense = form.copy(density = "1,03")
        val entry = (dense.validate() as FormValidation.Valid).entry
        assertEquals(MeasureUnit.GRAM, entry.quantityUnit)
        assertEquals(103.0, entry.quantity, 0.0) // stored as typed, not converted
        assertEquals(389.0, dense.preview()!!.energyKcal!!, 1e-9) // 103 g = 100 ml
    }

    @Test
    fun denseLiquidsMayExceed100GramsPer100Millilitres() {
        val syrup = valid.copy(protein = "0", carbs = "120", fat = "0")
        assertTrue(syrup.validate() is FormValidation.Invalid)
        assertTrue(syrup.copy(nutritionUnit = MeasureUnit.MILLILITER).validate() is FormValidation.Valid)
    }

    @Test
    fun inputTextDropsTrailingZero() {
        assertEquals("150", 150.0.toInputText())
        assertEquals("16.9", 16.9.toInputText())
        assertEquals("", (null as Double?).toInputText())
    }
}
