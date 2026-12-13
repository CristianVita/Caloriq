package com.caloriq.app.core.database.entity

import androidx.room.ColumnInfo
import androidx.room.Entity
import androidx.room.ForeignKey
import androidx.room.Index
import androidx.room.PrimaryKey
import com.caloriq.app.core.model.FoodSource
import com.caloriq.app.core.model.MeasureUnit
import java.time.Instant

/**
 * A logged portion. Name, per-100 nutrients, units and density are copied from the food at
 * save time (snapshot), so editing or deleting the food never rewrites history.
 * [foodId] becomes null if the food is deleted; entries without a food (e.g.
 * future AI estimates) are allowed. Deleting the meal deletes its entries.
 */
@Entity(
    tableName = "food_entries",
    foreignKeys = [
        ForeignKey(
            entity = FoodEntity::class,
            parentColumns = ["id"],
            childColumns = ["food_id"],
            onDelete = ForeignKey.SET_NULL,
        ),
        ForeignKey(
            entity = MealEntity::class,
            parentColumns = ["id"],
            childColumns = ["meal_id"],
            onDelete = ForeignKey.CASCADE,
        ),
    ],
    indices = [
        Index("food_id"),
        Index("meal_id"),
    ],
)
data class FoodEntryEntity(
    @PrimaryKey(autoGenerate = true) val id: Long = 0,
    @ColumnInfo(name = "food_id") val foodId: Long?,
    @ColumnInfo(name = "meal_id") val mealId: Long,
    /** In [quantityUnit] (the column name predates millilitre support). */
    @ColumnInfo(name = "quantity_g") val quantity: Double,
    @ColumnInfo(name = "quantity_unit", defaultValue = "GRAM") val quantityUnit: MeasureUnit = MeasureUnit.GRAM,
    @ColumnInfo(name = "nutrition_unit", defaultValue = "GRAM") val nutritionUnit: MeasureUnit = MeasureUnit.GRAM,
    @ColumnInfo(name = "density_g_per_ml") val densityGPerMl: Double? = null,
    @ColumnInfo(name = "food_name") val foodName: String,
    @ColumnInfo(name = "food_brand") val foodBrand: String? = null,
    @ColumnInfo(name = "energy_kcal_100g") val energyKcalPer100g: Double?,
    @ColumnInfo(name = "protein_g_100g") val proteinPer100g: Double?,
    @ColumnInfo(name = "carbs_g_100g") val carbsPer100g: Double?,
    @ColumnInfo(name = "fat_g_100g") val fatPer100g: Double?,
    @ColumnInfo(name = "fiber_g_100g") val fiberPer100g: Double?,
    @ColumnInfo(name = "saturated_fat_g_100g") val saturatedFatPer100g: Double? = null,
    @ColumnInfo(name = "sugars_g_100g") val sugarsPer100g: Double? = null,
    @ColumnInfo(name = "salt_g_100g") val saltPer100g: Double? = null,
    val source: FoodSource,
    @ColumnInfo(name = "created_at") val createdAt: Instant,
    @ColumnInfo(name = "updated_at") val updatedAt: Instant,
)
