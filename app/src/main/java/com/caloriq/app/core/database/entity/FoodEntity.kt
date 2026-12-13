package com.caloriq.app.core.database.entity

import androidx.room.ColumnInfo
import androidx.room.Entity
import androidx.room.Index
import androidx.room.PrimaryKey
import com.caloriq.app.core.model.FoodSource
import com.caloriq.app.core.model.MeasureUnit
import java.time.Instant

/**
 * A reusable food. Nutrient columns are per 100 g or 100 ml ([nutritionUnit];
 * the `_100g` column suffix is historical) and nullable: `null` means
 * unknown. [source], [externalId] and [barcode] identify foods imported from
 * other sources later.
 */
@Entity(
    tableName = "foods",
    indices = [
        Index("name"),
        // One saved food per barcode (several NULLs are allowed).
        Index("barcode", unique = true),
        Index(value = ["source", "external_id"]),
    ],
)
data class FoodEntity(
    @PrimaryKey(autoGenerate = true) val id: Long = 0,
    val name: String,
    val brand: String? = null,
    @ColumnInfo(name = "energy_kcal_100g") val energyKcalPer100g: Double?,
    @ColumnInfo(name = "protein_g_100g") val proteinPer100g: Double?,
    @ColumnInfo(name = "carbs_g_100g") val carbsPer100g: Double?,
    @ColumnInfo(name = "fat_g_100g") val fatPer100g: Double?,
    @ColumnInfo(name = "fiber_g_100g") val fiberPer100g: Double?,
    @ColumnInfo(name = "saturated_fat_g_100g") val saturatedFatPer100g: Double? = null,
    @ColumnInfo(name = "sugars_g_100g") val sugarsPer100g: Double? = null,
    @ColumnInfo(name = "salt_g_100g") val saltPer100g: Double? = null,
    /** Reference unit of the values above; null = unknown, ask the user. */
    @ColumnInfo(name = "nutrition_unit") val nutritionUnit: MeasureUnit? = null,
    @ColumnInfo(name = "density_g_per_ml") val densityGPerMl: Double? = null,
    val source: FoodSource,
    @ColumnInfo(name = "external_id") val externalId: String? = null,
    val barcode: String? = null,
    @ColumnInfo(name = "image_url") val imageUrl: String? = null,
    /** True once the user edited the values of an imported food. */
    @ColumnInfo(name = "is_corrected", defaultValue = "0") val isCorrected: Boolean = false,
    @ColumnInfo(name = "last_used_at") val lastUsedAt: Instant? = null,
    @ColumnInfo(name = "created_at") val createdAt: Instant,
    @ColumnInfo(name = "updated_at") val updatedAt: Instant,
)
