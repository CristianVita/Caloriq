package com.caloriq.app.core.database.entity

import androidx.room.ColumnInfo
import androidx.room.Entity
import androidx.room.Index
import androidx.room.PrimaryKey
import com.caloriq.app.core.model.FoodSource
import java.time.Instant

/**
 * A reusable food. Nutrient columns are per 100 g and nullable: `null` means
 * unknown. [source], [externalId] and [barcode] identify foods imported from
 * other sources later.
 */
@Entity(
    tableName = "foods",
    indices = [
        Index("name"),
        Index("barcode"),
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
    val source: FoodSource,
    @ColumnInfo(name = "external_id") val externalId: String? = null,
    val barcode: String? = null,
    @ColumnInfo(name = "created_at") val createdAt: Instant,
    @ColumnInfo(name = "updated_at") val updatedAt: Instant,
)
